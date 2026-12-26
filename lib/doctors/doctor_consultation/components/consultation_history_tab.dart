import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../components/medical_exam_viewer_dialog.dart';

/// Pestaña 2: Historial Clínico y Evolución del Paciente.
/// Permite al médico revisar todas las consultas anteriores, antecedentes y
/// estudios previos agrupados cronológicamente con destaque del estudio más actual.
class ConsultationHistoryTab extends StatefulWidget {
  final String idDoctor;
  final String? idPaciente;
  final UsuariosRow? paciente;

  const ConsultationHistoryTab({
    super.key,
    required this.idDoctor,
    required this.idPaciente,
    required this.paciente,
  });

  @override
  State<ConsultationHistoryTab> createState() => _ConsultationHistoryTabState();
}

class _ConsultationHistoryTabState extends State<ConsultationHistoryTab> {
  bool _isLoading = true;
  List<HistoriasClinicasRow> _historias = [];
  List<ExamenesMedicosRow> _examenes = [];
  List<ExamenesMedicosRow> _ultimosPorTipo = [];

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  Future<void> _cargarHistorial() async {
    final pacId = widget.idPaciente;
    if (pacId == null || pacId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final hList = await ClinicalHistoryService().obtenerHistorialPaciente(
        idPaciente: pacId,
        idDoctor: widget.idDoctor,
      );
      final eList = await MedicalExamService().obtenerExamenesPaciente(pacId);
      final ultimos = MedicalExamService.filtrarUltimoPorCadaTipo(eList);

      if (mounted) {
        setState(() {
          _historias = hList;
          _examenes = eList;
          _ultimosPorTipo = ultimos;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final pacId = widget.idPaciente;
    if (pacId == null || pacId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            isEs
                ? 'No hay identificador de paciente disponible para consultar antecedentes.'
                : 'No patient ID available to load medical history.',
            style: theme.bodyMd.copyWith(color: theme.secondaryText),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTarjetaEvolucionEstudios(theme, isEs),
              const SizedBox(height: 18),
              _buildSeccionConsultasAnteriores(theme, isEs),
              const SizedBox(height: 18),
              _buildSeccionTodosLosEstudios(theme, isEs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTarjetaEvolucionEstudios(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.secondary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded,
                  color: theme.onSecondaryContainer, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Evolución reciente: últimos estudios realizados'
                      : 'Recent progress: latest medical studies',
                  style: theme.titleMd
                      .copyWith(color: theme.onSecondaryContainer),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isEs
                ? 'Muestra el estudio más actual de cada categoría para evaluar rápidamente el progreso clínico.'
                : 'Displays the most recent study per category to quickly assess clinical progress.',
            style: theme.bodySm.copyWith(
              color: theme.onSecondaryContainer.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 12),
          if (_ultimosPorTipo.isEmpty)
            Text(
              isEs
                  ? 'No hay exámenes médicos registrados previamente.'
                  : 'No previous medical exams registered.',
              style: theme.bodySm.copyWith(color: theme.onSecondaryContainer),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _ultimosPorTipo.map((ex) {
                final fechaStr = ex.fechaEstudio != null
                    ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!)
                    : (isEs ? 'Reciente' : 'Recent');
                return InkWell(
                  onTap: () => MedicalExamViewerDialog.show(
                    context,
                    examen: ex,
                    paciente: widget.paciente,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: theme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.file_present_outlined,
                            size: 16, color: theme.secondary),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex.tipoExamen ??
                                  ex.titulo ??
                                  (isEs ? 'Estudio' : 'Study'),
                              style: theme.labelMd,
                            ),
                            Text(
                              '${isEs ? "Más actual" : "Latest"}: $fechaStr',
                              style: theme.bodySm.copyWith(
                                fontSize: 11,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.open_in_new_rounded,
                            size: 13, color: theme.primary),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildSeccionConsultasAnteriores(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_edu_rounded, color: theme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                isEs
                    ? 'Historial de consultas previas (${_historias.length})'
                    : 'Previous consultations history (${_historias.length})',
                style: theme.titleMd,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_historias.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                isEs
                    ? 'No hay consultas previas documentadas para este paciente.'
                    : 'No prior consultations documented for this patient.',
                style: theme.bodySm,
              ),
            )
          else
            Column(
              children: _historias.map((h) {
                final fechaStr =
                    DateFormat('dd/MM/yyyy · hh:mm a', isEs ? 'es' : 'en')
                        .format(h.createdAt.toLocal());
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            fechaStr,
                            style: theme.labelMd.copyWith(
                              color: theme.primary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isEs ? 'Completada' : 'Completed',
                              style: theme.labelSm.copyWith(
                                fontSize: 10.5,
                                color: theme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (h.motivoConsulta != null &&
                          h.motivoConsulta!.isNotEmpty)
                        Text(
                          '${isEs ? "Motivo" : "Reason"}: ${h.motivoConsulta!}',
                          style: theme.labelMd,
                        ),
                      if (h.diagnostico != null &&
                          h.diagnostico!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${isEs ? "Diagnóstico" : "Diagnosis"}: ${h.diagnostico!}',
                          style: theme.bodyMd,
                        ),
                      ],
                      if (h.tratamiento != null &&
                          h.tratamiento!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${isEs ? "Tratamiento" : "Treatment"}: ${h.tratamiento!}',
                          style: theme.bodySm,
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildSeccionTodosLosEstudios(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.folder_shared_outlined,
                  color: theme.warning, size: 20),
              const SizedBox(width: 8),
              Text(
                isEs
                    ? 'Expediente de todos los estudios (${_examenes.length})'
                    : 'All medical studies (${_examenes.length})',
                style: theme.titleMd,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_examenes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                isEs
                    ? 'No hay archivos de exámenes subidos para este paciente.'
                    : 'No exam files uploaded for this patient.',
                style: theme.bodySm,
              ),
            )
          else
            Column(
              children: _examenes.map((ex) {
                final fechaStr = ex.fechaEstudio != null
                    ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!)
                    : (isEs ? 'Sin fecha' : 'No date');
                final esActual = _ultimosPorTipo.any((u) => u.id == ex.id);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        ex.formato == 'pdf'
                            ? Icons.picture_as_pdf_outlined
                            : Icons.image_outlined,
                        color: ex.formato == 'pdf' ? theme.error : theme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  ex.titulo ??
                                      ex.tipoExamen ??
                                      (isEs ? 'Estudio' : 'Study'),
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.labelMd,
                                ),
                                if (esActual)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: theme.successContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isEs ? 'Más actual' : 'Latest',
                                      style: theme.labelSm.copyWith(
                                        fontSize: 9.5,
                                        color: theme.onSuccessContainer,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              '${isEs ? "Fecha" : "Date"}: $fechaStr · ${ex.tipoExamen ?? "General"}',
                              style: theme.bodySm.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isEs ? 'Abrir en visor' : 'Open viewer',
                        icon: Icon(Icons.visibility_outlined,
                            color: theme.primary, size: 18),
                        onPressed: () => MedicalExamViewerDialog.show(
                          context,
                          examen: ex,
                          paciente: widget.paciente,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
