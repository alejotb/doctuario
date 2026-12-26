import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../../services/medical_report_printer_service.dart';

/// Componente modular: Pestaña de Estudios y Exámenes Médicos con agrupación por Tipo de Estudio
/// y botones de acción ("Marcar como Revisado" / "Llenar Hallazgos").
class PatientStudiesTab extends StatefulWidget {
  final List<ExamenesMedicosRow> examenes;
  final UsuariosRow? paciente;
  final UsuariosRow? doctorActualUsuario;
  final DoctoresRow? doctorActualInfo;
  final Map<String, UsuariosRow> doctoresMap;
  final VoidCallback onSubirEstudio;
  final Function(ExamenesMedicosRow) onEditarHallazgo;
  final Function(String url, String titulo) onVerArchivo;
  final Future<void> Function(ExamenesMedicosRow)? onMarcarRevisado;

  const PatientStudiesTab({
    super.key,
    required this.examenes,
    required this.paciente,
    required this.doctorActualUsuario,
    required this.doctorActualInfo,
    required this.doctoresMap,
    required this.onSubirEstudio,
    required this.onEditarHallazgo,
    required this.onVerArchivo,
    this.onMarcarRevisado,
  });

  @override
  State<PatientStudiesTab> createState() => _PatientStudiesTabState();
}

class _PatientStudiesTabState extends State<PatientStudiesTab> {
  String _filtroTipo = 'Todos';

  void _imprimirEstudio(BuildContext context, ExamenesMedicosRow ex) {
    final doctorSubio =
        widget.doctoresMap[ex.idDoctor] ?? widget.doctorActualUsuario;
    final fechaStr = ex.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!)
        : 'No especificada';
    final hallazgosTexto =
        ex.hallazgos ?? ex.notas ?? 'Sin hallazgos descritos.';
    final textoResumen = [
      'INFORME DE ESTUDIO MÉDICO: ${ex.titulo ?? "Estudio Clínico"}',
      'Tipo de Estudio: ${ex.tipoExamen ?? "General"}',
      'Especialidad: ${ex.especialidad ?? "General"}',
      'Fecha de Realización: $fechaStr',
      '',
      'HALLAZGOS Y CONCLUSIONES:',
      hallazgosTexto,
      if (ex.notas != null &&
          ex.notas!.trim().isNotEmpty &&
          ex.notas!.trim() != hallazgosTexto.trim())
        '\nNOTAS ADICIONALES:\n${ex.notas!.trim()}',
    ].join('\n');

    MedicalReportPrinterService.instance.mostrarReporteImprimible(
      context: context,
      tituloDocumento: 'Informe de Estudio Médico',
      paciente: widget.paciente,
      doctorUsuario: doctorSubio,
      doctorInfo: widget.doctorActualInfo,
      logoUrl: widget.doctorActualInfo?.logoUrl,
      textoLibreInicial: textoResumen,
      contenidoCuerpo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'INFORME DE ESTUDIO MÉDICO: ${ex.titulo ?? "Estudio Clínico"}',
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('Tipo: ${ex.tipoExamen ?? "General"}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A))),
              const SizedBox(width: 12),
              Text('Especialidad: ${ex.especialidad ?? "General"}',
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF0369A1))),
            ],
          ),
          Text('Fecha de Realización: $fechaStr',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('HALLAZGOS Y CONCLUSIONES:',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A))),
                const SizedBox(height: 4),
                Text(hallazgosTexto,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF1E293B))),
              ],
            ),
          ),
          if (ex.archivoUrl != null && ex.archivoUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Archivo adjunto disponible en la plataforma digital.',
                style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: Colors.grey.shade600)),
          ],
        ],
      ),
      notasPie: 'Informe emitido para valoración diagnóstica.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final agrupadosPorTipo =
        MedicalExamService.agruparPorTipoEstudio(widget.examenes);
    final todosLosTipos = ['Todos', ...agrupadosPorTipo.keys];

    final Map<String, List<ExamenesMedicosRow>> agrupadosFiltrados = {};
    if (_filtroTipo == 'Todos') {
      agrupadosFiltrados.addAll(agrupadosPorTipo);
    } else if (agrupadosPorTipo.containsKey(_filtroTipo)) {
      agrupadosFiltrados[_filtroTipo] = agrupadosPorTipo[_filtroTipo]!;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onSubirEstudio,
        backgroundColor: theme.primary,
        foregroundColor: theme.onPrimary,
        elevation: 0,
        icon: const Icon(Icons.upload_file_outlined),
        label: Text(
          isEs ? 'Subir estudio' : 'Upload study',
          style: theme.labelLg.copyWith(color: theme.onPrimary),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            children: [
              if (todosLosTipos.length > 2)
                SizedBox(
                  height: 52,
                  child: ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    scrollDirection: Axis.horizontal,
                    itemCount: todosLosTipos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final tipo = todosLosTipos[idx];
                      final isSelected = tipo == _filtroTipo;
                      final count = tipo == 'Todos'
                          ? widget.examenes.length
                          : (agrupadosPorTipo[tipo]?.length ?? 0);
                      final labelTipo =
                          tipo == 'Todos' ? (isEs ? 'Todos' : 'All') : tipo;
                      return InkWell(
                        onTap: () => setState(() => _filtroTipo = tipo),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? theme.primary
                                : theme.cardSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isSelected
                                  ? theme.primary
                                  : theme.borderColor,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$labelTipo ($count)',
                              style: theme.labelMd.copyWith(
                                color: isSelected
                                    ? theme.onPrimary
                                    : theme.primaryText,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Expanded(
                child: widget.examenes.isEmpty
                    ? _buildEmptyState(theme, isEs)
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        children: agrupadosFiltrados.entries.map((entry) {
                          return _buildTipoSection(
                              theme, isEs, entry.key, entry.value);
                        }).toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(FlutterFlowTheme theme, bool isEs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.biotech_outlined, size: 48, color: theme.secondaryText),
            const SizedBox(height: 10),
            Text(
              isEs
                  ? 'No hay estudios médicos registrados para este paciente.'
                  : 'No medical studies registered for this patient.',
              style: theme.bodyMd.copyWith(color: theme.secondaryText),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: widget.onSubirEstudio,
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(
                isEs ? 'Subir primer estudio' : 'Upload first study',
                style: theme.labelLg.copyWith(color: theme.onPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTipoSection(FlutterFlowTheme theme, bool isEs, String tipo,
      List<ExamenesMedicosRow> lista) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: theme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.folder_shared_outlined,
                    size: 16, color: theme.onPrimaryContainer),
              ),
              const SizedBox(width: 8),
              Text(tipo, style: theme.titleMd),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${lista.length}',
                  style: theme.labelSm.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        ...lista.map((ex) => _buildEstudioCard(theme, isEs, ex)),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildEstudioCard(
      FlutterFlowTheme theme, bool isEs, ExamenesMedicosRow ex) {
    final fechaStr = ex.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!)
        : (isEs ? 'Sin fecha' : 'No date');
    final doctorSubio = widget.doctoresMap[ex.idDoctor];
    final tieneHallazgos =
        ex.hallazgos != null && ex.hallazgos!.trim().isNotEmpty;
    final esPdf = ex.formato?.toLowerCase() == 'pdf';
    final esPorRevisar = (ex.estado ?? 'por_revisar') == 'por_revisar';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esPorRevisar ? theme.warning : theme.borderColor,
          width: esPorRevisar ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: esPorRevisar
                      ? theme.warningContainer
                      : theme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  esPdf
                      ? Icons.picture_as_pdf_outlined
                      : Icons.image_outlined,
                  color: esPorRevisar
                      ? theme.onWarningContainer
                      : theme.onPrimaryContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ex.titulo ??
                                (isEs ? 'Estudio clínico' : 'Clinical study'),
                            style: theme.titleMd,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildStatusBadge(theme, isEs, esPorRevisar),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$fechaStr · ${ex.tipoExamen ?? "General"}',
                      style: theme.bodySm.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (doctorSubio != null)
                      Text(
                        '${isEs ? "Médico" : "Doctor"}: Dr(a). ${doctorSubio.nombre}',
                        style: theme.bodySm,
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.print_outlined,
                    size: 20, color: theme.primary),
                onPressed: () => _imprimirEstudio(context, ex),
                tooltip: isEs ? 'Imprimir informe' : 'Print report',
              ),
            ],
          ),
          Divider(height: 20, color: theme.borderColor),
          _buildHallazgosContainer(theme, isEs, ex, tieneHallazgos),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (ex.archivoUrl != null && ex.archivoUrl!.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => widget.onVerArchivo(
                      ex.archivoUrl!, ex.titulo ?? (isEs ? 'Estudio' : 'Study')),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: Text(
                    isEs ? 'Ver archivo' : 'View file',
                    style: theme.labelMd.copyWith(color: theme.primary),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.primary,
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                  ),
                )
              else
                const SizedBox.shrink(),
              if (esPorRevisar)
                ElevatedButton.icon(
                  onPressed: () {
                    if (widget.onMarcarRevisado != null) {
                      widget.onMarcarRevisado!(ex);
                    } else {
                      widget.onEditarHallazgo(ex);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.success,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.done_all_rounded, size: 16),
                  label: Text(
                    isEs ? 'Validar y archivar' : 'Validate & archive',
                    style: theme.labelMd.copyWith(color: Colors.white),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(
      FlutterFlowTheme theme, bool isEs, bool esPorRevisar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color:
            esPorRevisar ? theme.warningContainer : theme.successContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            esPorRevisar
                ? Icons.pending_actions_rounded
                : Icons.check_circle_outline_rounded,
            size: 12,
            color: esPorRevisar
                ? theme.onWarningContainer
                : theme.onSuccessContainer,
          ),
          const SizedBox(width: 4),
          Text(
            esPorRevisar
                ? (isEs ? 'Por revisar' : 'Pending')
                : (isEs ? 'Validado' : 'Reviewed'),
            style: theme.labelSm.copyWith(
              fontSize: 10.5,
              color: esPorRevisar
                  ? theme.onWarningContainer
                  : theme.onSuccessContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHallazgosContainer(
    FlutterFlowTheme theme,
    bool isEs,
    ExamenesMedicosRow ex,
    bool tieneHallazgos,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tieneHallazgos ? theme.surfaceVariant : theme.warningContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: tieneHallazgos
              ? theme.borderColor
              : theme.warning.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEs ? 'Interpretación / hallazgos' : 'Clinical findings',
                style: theme.labelMd.copyWith(
                  color: tieneHallazgos
                      ? theme.secondaryText
                      : theme.onWarningContainer,
                ),
              ),
              InkWell(
                onTap: () => widget.onEditarHallazgo(ex),
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 14, color: theme.primary),
                    const SizedBox(width: 4),
                    Text(
                      isEs ? 'Editar hallazgos' : 'Edit findings',
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tieneHallazgos
                ? (ex.hallazgos ?? ex.notas!)
                : (isEs
                    ? 'Pendiente por registrar interpretación médica.'
                    : 'Clinical findings pending.'),
            style: theme.bodyMd.copyWith(
              color: tieneHallazgos
                  ? theme.primaryText
                  : theme.onWarningContainer,
            ),
          ),
        ],
      ),
    );
  }
}
