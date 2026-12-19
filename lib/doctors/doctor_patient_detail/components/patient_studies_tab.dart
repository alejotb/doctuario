import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
    final doctorSubio = widget.doctoresMap[ex.idDoctor] ?? widget.doctorActualUsuario;
    final fechaStr = ex.fechaEstudio != null ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!) : 'No especificada';
    final hallazgosTexto = ex.hallazgos ?? ex.notas ?? 'Sin hallazgos descritos.';
    final textoResumen = [
      'INFORME DE ESTUDIO MÉDICO: ${ex.titulo ?? "Estudio Clínico"}',
      'Tipo de Estudio: ${ex.tipoExamen ?? "General"}',
      'Especialidad: ${ex.especialidad ?? "General"}',
      'Fecha de Realización: $fechaStr',
      '',
      'HALLAZGOS Y CONCLUSIONES:',
      hallazgosTexto,
      if (ex.notas != null && ex.notas!.trim().isNotEmpty && ex.notas!.trim() != hallazgosTexto.trim())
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
          Text('INFORME DE ESTUDIO MÉDICO: ${ex.titulo ?? "Estudio Clínico"}',
              style: GoogleFonts.mooli(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('Tipo: ${ex.tipoExamen ?? "General"}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
              const SizedBox(width: 12),
              Text('Especialidad: ${ex.especialidad ?? "General"}', style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7))),
            ],
          ),
          Text('Fecha de Realización: $fechaStr', style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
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
                Text('HALLAZGOS Y CONCLUSIONES:',
                    style: GoogleFonts.mooli(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                const SizedBox(height: 4),
                Text(hallazgosTexto, style: GoogleFonts.mooli(fontSize: 12, color: const Color(0xFF1E293B))),
              ],
            ),
          ),
          if (ex.archivoUrl != null && ex.archivoUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Archivo adjunto disponible en la plataforma digital.',
                style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.grey.shade600)),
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
        backgroundColor: const Color(0xFF0284C7),
        icon: const Icon(Icons.upload_file, color: Colors.white),
        label: Text(
          isEs ? 'Subir Estudio' : 'Upload Study',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          if (todosLosTipos.length > 2)
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: theme.primaryBackground,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: todosLosTipos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final tipo = todosLosTipos[idx];
                  final isSelected = tipo == _filtroTipo;
                  final count = tipo == 'Todos'
                      ? widget.examenes.length
                      : (agrupadosPorTipo[tipo]?.length ?? 0);
                  final labelTipo = tipo == 'Todos' ? (isEs ? 'Todos' : 'All') : tipo;
                  return ChoiceChip(
                    label: Text('$labelTipo ($count)',
                        style: const TextStyle(fontSize: 11.5)),
                    selected: isSelected,
                    onSelected: (val) {
                      if (val) setState(() => _filtroTipo = tipo);
                    },
                    selectedColor: const Color(0xFF0284C7),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : theme.primaryText,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: widget.examenes.isEmpty
                ? _buildEmptyState(theme, isEs)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 80),
                    children: agrupadosFiltrados.entries.map((entry) {
                      return _buildTipoSection(theme, isEs, entry.key, entry.value);
                    }).toList(),
                  ),
          ),
        ],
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
            Icon(Icons.biotech_outlined, size: 52, color: theme.secondaryText.withValues(alpha: 0.6)),
            const SizedBox(height: 10),
            Text(
              isEs
                  ? 'No hay estudios médicos registrados para este paciente.'
                  : 'No medical studies registered for this patient.',
              style: GoogleFonts.mooli(fontSize: 14, color: theme.secondaryText),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: widget.onSubirEstudio,
              icon: const Icon(Icons.upload_file),
              label: Text(isEs ? 'Subir Primer Estudio' : 'Upload First Study'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTipoSection(FlutterFlowTheme theme, bool isEs, String tipo, List<ExamenesMedicosRow> lista) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.folder_shared_rounded, size: 18, color: Color(0xFF0284C7)),
              ),
              const SizedBox(width: 8),
              Text(
                tipo.toUpperCase(),
                style: GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.5, color: theme.primaryText),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: theme.surfaceTint, borderRadius: BorderRadius.circular(12), border: Border.all(color: theme.borderColor)),
                child: Text('${lista.length}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.primaryText)),
              ),
            ],
          ),
        ),
        ...lista.map((ex) => _buildEstudioCard(theme, isEs, ex)),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildEstudioCard(FlutterFlowTheme theme, bool isEs, ExamenesMedicosRow ex) {
    final fechaStr = ex.fechaEstudio != null
        ? DateFormat('dd/MM/yyyy').format(ex.fechaEstudio!)
        : (isEs ? 'Sin fecha' : 'No date');
    final doctorSubio = widget.doctoresMap[ex.idDoctor];
    final tieneHallazgos =
        ex.hallazgos != null && ex.hallazgos!.trim().isNotEmpty;
    final esPdf = ex.formato?.toLowerCase() == 'pdf';
    final esPorRevisar = (ex.estado ?? 'por_revisar') == 'por_revisar';

    return Card(
      color: theme.cardSurface,
      elevation: theme.isDark ? 0 : 1,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: esPorRevisar
              ? const Color(0xFFF59E0B)
              : theme.borderColor,
          width: esPorRevisar ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                    color: (esPorRevisar ? const Color(0xFFD97706) : const Color(0xFF0284C7))
                        .withValues(alpha: theme.isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    esPdf ? Icons.picture_as_pdf : Icons.image,
                    color: esPorRevisar
                        ? const Color(0xFFD97706)
                        : const Color(0xFF0284C7),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ex.titulo ?? (isEs ? 'Estudio Clínico' : 'Clinical Study'),
                              style: GoogleFonts.mooli(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: theme.primaryText,
                              ),
                            ),
                          ),
                          _buildStatusBadge(theme, isEs, esPorRevisar),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${isEs ? "Fecha" : "Date"}: $fechaStr • ${isEs ? "Tipo" : "Type"}: ${ex.tipoExamen ?? "General"}',
                        style: TextStyle(fontSize: 11.5, color: theme.secondaryText),
                      ),
                      if (doctorSubio != null)
                        Text(
                          '${isEs ? "Médico" : "Doctor"}: Dr(a). ${doctorSubio.nombre}',
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: theme.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.print_outlined,
                      size: 20, color: Color(0xFF0284C7)),
                  onPressed: () => _imprimirEstudio(context, ex),
                  tooltip: isEs ? 'Imprimir informe' : 'Print report',
                ),
              ],
            ),
            const Divider(height: 14),
            _buildHallazgosContainer(theme, isEs, ex, tieneHallazgos),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (ex.archivoUrl != null && ex.archivoUrl!.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => widget.onVerArchivo(
                        ex.archivoUrl!, ex.titulo ?? (isEs ? 'Estudio' : 'Study')),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: Text(isEs ? 'Ver Archivo' : 'View File',
                        style: const TextStyle(fontSize: 11.5)),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF0284C7),
                      visualDensity: VisualDensity.compact,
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
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.done_all_rounded, size: 16),
                    label: Text(
                      isEs ? 'Marcar Revisado' : 'Mark Reviewed',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(FlutterFlowTheme theme, bool isEs, bool esPorRevisar) {
    final accent = esPorRevisar ? const Color(0xFFD97706) : const Color(0xFF10B981);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: theme.isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            esPorRevisar
                ? Icons.pending_actions_rounded
                : Icons.check_circle_rounded,
            size: 13,
            color: accent,
          ),
          const SizedBox(width: 4),
          Text(
            esPorRevisar
                ? (isEs ? 'POR REVISAR' : 'PENDING')
                : (isEs ? 'REVISADO' : 'REVIEWED'),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: accent,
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
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: tieneHallazgos
            ? theme.surfaceTint
            : const Color(0xFFF59E0B).withValues(alpha: theme.isDark ? 0.14 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: tieneHallazgos
              ? theme.borderColor
              : const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isEs ? 'HALLAZGOS DEL ESTUDIO:' : 'STUDY FINDINGS:',
                style: GoogleFonts.mooli(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: tieneHallazgos
                      ? theme.secondaryText
                      : const Color(0xFFD97706),
                ),
              ),
              InkWell(
                onTap: () => widget.onEditarHallazgo(ex),
                child: Row(
                  children: [
                    const Icon(Icons.edit, size: 13, color: Color(0xFF0284C7)),
                    const SizedBox(width: 3),
                    Text(
                      isEs ? 'Editar Hallazgos' : 'Edit Findings',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            tieneHallazgos
                ? (ex.hallazgos ?? ex.notas!)
                : (isEs
                    ? 'Pendiente por registrar hallazgos clínicos.'
                    : 'Clinical findings pending.'),
            style: TextStyle(
              fontSize: 12,
              color: tieneHallazgos
                  ? theme.primaryText
                  : (theme.isDark ? const Color(0xFFFCD34D) : Colors.brown),
              fontStyle:
                  tieneHallazgos ? FontStyle.normal : FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
