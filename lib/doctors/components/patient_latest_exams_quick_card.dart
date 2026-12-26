import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/i18n_service.dart';
import 'medical_exam_viewer_dialog.dart';

/// Tarjeta de acceso rápido que muestra los últimos exámenes del paciente en consulta,
/// buscador con chips horizontales de exámenes realizados y botón de subida directa.
class PatientLatestExamsQuickCard extends StatefulWidget {
  final String idPaciente;
  final UsuariosRow? paciente;
  final String? idDoctor;
  final VoidCallback? onVerTodosEstudios;

  const PatientLatestExamsQuickCard({
    super.key,
    required this.idPaciente,
    this.paciente,
    this.idDoctor,
    this.onVerTodosEstudios,
  });

  @override
  State<PatientLatestExamsQuickCard> createState() =>
      _PatientLatestExamsQuickCardState();
}

class _PatientLatestExamsQuickCardState
    extends State<PatientLatestExamsQuickCard> {
  List<ExamenesMedicosRow> _ultimosExamenesPorTipo = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarExamenes();
  }

  @override
  void didUpdateWidget(covariant PatientLatestExamsQuickCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.idPaciente != widget.idPaciente) _cargarExamenes();
  }

  Future<void> _cargarExamenes() async {
    if (widget.idPaciente.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final central = DualDatabaseConfig.instance.patientClient;
      final pacRows = await central
          .from('pacientes')
          .select('id, id_usuario')
          .or('id.eq.${widget.idPaciente},id_usuario.eq.${widget.idPaciente}');
      final List<String> pacienteIds = [widget.idPaciente];
      for (final r in (pacRows as List)) {
        final idStr = r['id']?.toString();
        final usrStr = r['id_usuario']?.toString();
        if (idStr != null && idStr.isNotEmpty && !pacienteIds.contains(idStr)) {
          pacienteIds.add(idStr);
        }
        if (usrStr != null &&
            usrStr.isNotEmpty &&
            !pacienteIds.contains(usrStr)) {
          pacienteIds.add(usrStr);
        }
      }
      final List<dynamic> rows = await central
          .from('examenes_medicos')
          .select()
          .inFilter('id_paciente', pacienteIds)
          .order('fecha_estudio', ascending: false);

      final todos = rows
          .map((r) => ExamenesMedicosRow(Map<String, dynamic>.from(r as Map)))
          .where((ex) {
            final compartido =
                ex.getField<bool>('compartir_con_paciente') ?? true;
            final esDelDoctor = widget.idDoctor != null &&
                (ex.idDoctor == widget.idDoctor ||
                    ex.subidoPorUsuarioId == widget.idDoctor);
            return compartido || esDelDoctor;
          })
          .toList()
        ..sort((a, b) {
          final fA = a.fechaEstudio ?? a.createdAt;
          final fB = b.fechaEstudio ?? b.createdAt;
          return fB.compareTo(fA);
        });

      if (mounted) {
        setState(() {
          _ultimosExamenesPorTipo = todos;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[PatientLatestExamsQuickCard] Error cargando exámenes: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  IconData _iconoParaTipo(String tipo) {
    final t = tipo.toLowerCase();
    if (t.contains('lab') || t.contains('sangre')) return Icons.biotech_rounded;
    if (t.contains('rayos') || t.contains('rx')) {
      return Icons.filter_hdr_rounded;
    }
    if (t.contains('eco')) return Icons.waves_rounded;
    if (t.contains('tomo') || t.contains('reson')) {
      return Icons.camera_alt_rounded;
    }
    if (t.contains('cardio') || t.contains('ecg')) {
      return Icons.monitor_heart_rounded;
    }
    return Icons.description_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final locale = context.dateLocale;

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: theme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.biotech_rounded,
                        color: theme.onPrimaryContainer, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isEs ? 'Exámenes del paciente' : 'Patient exams',
                    style: theme.titleMd,
                  ),
                ],
              ),
              if (_ultimosExamenesPorTipo.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_ultimosExamenesPorTipo.length} ${isEs ? "recientes" : "recent"}',
                    style: theme.labelSm.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            )
          else if (_ultimosExamenesPorTipo.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.borderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.assignment_outlined,
                      size: 18, color: theme.secondaryText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isEs
                          ? 'Sin estudios previos registrados aún para este paciente.'
                          : 'No studies recorded yet for this patient.',
                      style: theme.bodySm,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _ultimosExamenesPorTipo.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, idx) =>
                  _buildExamRow(_ultimosExamenesPorTipo[idx], theme, isEs, locale),
            ),
          if (widget.onVerTodosEstudios != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.onVerTodosEstudios,
                icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                label: Text(
                  isEs ? 'Ver todos los estudios' : 'View all studies',
                  style: theme.labelMd.copyWith(color: theme.primary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExamRow(ExamenesMedicosRow ex, FlutterFlowTheme theme, bool isEs,
      String locale) {
    final tipo = (ex.tipoExamen != null && ex.tipoExamen!.isNotEmpty)
        ? ex.tipoExamen!
        : (ex.especialidad ?? 'General');
    final iconoTipo = _iconoParaTipo(tipo);
    final fechaStr = ex.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy', locale).format(ex.fechaEstudio!)
        : DateFormat('dd/MM/yyyy', locale).format(ex.createdAt);
    final esRevisado = ex.estado == 'revisado';
    final subidoPorDoctor = ex.subidoPorUsuarioId != null &&
        (ex.subidoPorUsuarioId == ex.idDoctor ||
            ex.subidoPorUsuarioId == widget.idDoctor);

    return InkWell(
      onTap: () => MedicalExamViewerDialog.show(
        context,
        examen: ex,
        paciente: widget.paciente,
        onActualizado: _cargarExamenes,
      ),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: theme.primaryContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(iconoTipo, color: theme.onPrimaryContainer, size: 16),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ex.titulo ?? (isEs ? 'Estudio clínico' : 'Clinical study'),
                    style: theme.labelMd,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: theme.cardSurface,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: theme.borderColor),
                        ),
                        child: Text(
                          tipo,
                          style: theme.labelSm.copyWith(fontSize: 10),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: subidoPorDoctor
                              ? theme.primaryContainer
                              : theme.secondaryContainer,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          subidoPorDoctor
                              ? (isEs ? 'Médico' : 'Doctor')
                              : (isEs ? 'Paciente' : 'Patient'),
                          style: theme.labelSm.copyWith(
                            fontSize: 10,
                            color: subidoPorDoctor
                                ? theme.onPrimaryContainer
                                : theme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      Text(
                        '· $fechaStr',
                        style: theme.bodySm.copyWith(
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: esRevisado
                    ? theme.successContainer
                    : theme.warningContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                esRevisado
                    ? (isEs ? 'Revisado' : 'Reviewed')
                    : (isEs ? 'Por revisar' : 'Pending'),
                style: theme.labelSm.copyWith(
                  fontSize: 10,
                  color: esRevisado
                      ? theme.onSuccessContainer
                      : theme.onWarningContainer,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.visibility_outlined, size: 16, color: theme.primary),
          ],
        ),
      ),
    );
  }
}
