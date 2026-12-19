import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/doctor_subscription_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_report_printer_service.dart';

/// Componente modular: Pestaña de Historia Clínica y Evoluciones con botón de Imprimir y Addendums.
class PatientHistoryTab extends StatelessWidget {
  final List<HistoriasClinicasRow> historias;
  final UsuariosRow? paciente;
  final UsuariosRow? doctorActualUsuario;
  final DoctoresRow? doctorActualInfo;
  final Map<String, UsuariosRow> doctoresMap;
  final Map<String, DoctoresRow> doctoresInfoMap;
  final String idDoctorActual;
  final VoidCallback onNuevaHistoria;
  final VoidCallback? onActualizado;

  const PatientHistoryTab({
    super.key,
    required this.historias,
    required this.paciente,
    required this.doctorActualUsuario,
    required this.doctorActualInfo,
    required this.doctoresMap,
    required this.doctoresInfoMap,
    required this.idDoctorActual,
    required this.onNuevaHistoria,
    this.onActualizado,
  });

  List<Map<String, dynamic>> _parseAddendums(HistoriasClinicasRow h) {
    final raw = h.addendums;
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }
    return const [];
  }

  Future<void> _mostrarDialogoAddendum(
    BuildContext context,
    HistoriasClinicasRow h,
  ) async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }

    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final ctrl = TextEditingController();
    bool guardando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.note_add_outlined, color: Color(0xFF0284C7)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs ? 'Agregar Nota Aclaratoria (Addendum)' : 'Add Clarifying Note (Addendum)',
                  style: GoogleFonts.mooli(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEs
                    ? 'Las evoluciones clínicas son inmutables tras 24 horas por respaldo médico-legal. Esta nota quedará anexada con fecha, hora y firma sin alterar el registro original.'
                    : 'Clinical evolutions become immutable after 24 hours for medico-legal compliance. This note will be appended with timestamp and signature without altering the original record.',
                style: TextStyle(fontSize: 12, color: theme.secondaryText),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 4,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: isEs ? 'Texto de la nota aclaratoria' : 'Addendum note text',
                  hintText: isEs
                      ? 'Ej. Se reciben resultados de laboratorio confirmando...'
                      : 'E.g. Lab results received confirming...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: guardando ? null : () => Navigator.pop(ctx),
              child: Text(isEs ? 'Cancelar' : 'Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: guardando
                  ? null
                  : () async {
                      final texto = ctrl.text.trim();
                      if (texto.isEmpty) return;
                      setDlgState(() => guardando = true);
                      try {
                        final existentes = _parseAddendums(h);
                        final nombreDoc = doctorActualUsuario?.nombre ??
                            doctoresMap[idDoctorActual]?.nombre ??
                            (isEs ? 'Médico Tratante' : 'Attending Physician');
                        final nuevaLista = [
                          ...existentes,
                          {
                            'fecha': DateTime.now().toUtc().toIso8601String(),
                            'id_doctor': idDoctorActual,
                            'nombre_doctor': nombreDoc,
                            'texto': texto,
                          },
                        ];
                        await DualDatabaseConfig.instance.doctorClient
                            .from('historias_clinicas')
                            .update({'addendums': nuevaLista})
                            .eq('id', h.id);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(isEs
                                  ? '✅ Nota aclaratoria (Addendum) anexada al expediente.'
                                  : '✅ Clarifying note (Addendum) attached to record.'),
                              backgroundColor: const Color(0xFF059669),
                            ),
                          );
                        }
                        onActualizado?.call();
                      } catch (e) {
                        setDlgState(() => guardando = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${isEs ? "No se pudo anexar el addendum" : "Could not attach addendum"}: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              icon: guardando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_rounded, size: 16),
              label: Text(isEs ? 'Anexar Addendum' : 'Attach Addendum'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _imprimirEvolucionIndividual(
      BuildContext context, HistoriasClinicasRow h) {
    final doctorAtendio = doctoresMap[h.idDoctor] ?? doctorActualUsuario;
    final doctorEspec = doctoresInfoMap[h.idDoctor] ?? doctorActualInfo;
    final fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(h.createdAt.toLocal());
    final addendums = _parseAddendums(h);

    final buffer = StringBuffer();
    if (h.motivoConsulta?.isNotEmpty ?? false) {
      buffer.writeln('Motivo de Consulta:\n${h.motivoConsulta}\n');
    }
    if (h.sintomas?.isNotEmpty ?? false) {
      buffer.writeln('Síntomas:\n${h.sintomas}\n');
    }
    if (h.examenFisico?.isNotEmpty ?? false) {
      buffer.writeln('Examen Físico:\n${h.examenFisico}\n');
    }
    if (h.diagnostico?.isNotEmpty ?? false) {
      buffer.writeln('Diagnóstico:\n${h.diagnostico}\n');
    }
    if (h.tratamiento?.isNotEmpty ?? false) {
      buffer.writeln('Plan Terapéutico / Récipe:\n${h.tratamiento}\n');
    }
    if (addendums.isNotEmpty) {
      buffer.writeln('Notas Aclaratorias (Addendums):');
      for (final a in addendums) {
        final dt = DateTime.tryParse(a['fecha']?.toString() ?? '')?.toLocal();
        final f = dt != null ? DateFormat('dd/MM/yyyy HH:mm').format(dt) : '';
        final doc = a['nombre_doctor']?.toString() ?? 'Médico';
        buffer.writeln('• [$f - Dr(a). $doc]: ${a['texto'] ?? ''}');
      }
      buffer.writeln();
    }

    MedicalReportPrinterService.instance.mostrarReporteImprimible(
      context: context,
      tituloDocumento: 'Evolución Médica - $fechaStr',
      paciente: paciente,
      doctorUsuario: doctorAtendio,
      doctorInfo: doctorEspec,
      logoUrl: doctorEspec?.logoUrl,
      textoLibreInicial: buffer.toString().trim(),
      contenidoCuerpo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'EVOLUCIÓN CLÍNICA (#${h.id.substring(0, h.id.length > 8 ? 8 : h.id.length).toUpperCase()})',
            style: GoogleFonts.mooli(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          Text('Fecha y Hora de Atención: $fechaStr',
              style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
          const SizedBox(height: 14),
          if (h.motivoConsulta != null && h.motivoConsulta!.isNotEmpty)
            _buildSeccionReporte(
                'Motivo de Consulta / Anamnesis', h.motivoConsulta!),
          if (h.sintomas != null && h.sintomas!.isNotEmpty)
            _buildSeccionReporte('Síntomas Presentados', h.sintomas!),
          if (h.examenFisico != null && h.examenFisico!.isNotEmpty)
            _buildSeccionReporte('Exploración Física', h.examenFisico!),
          if (h.diagnostico != null && h.diagnostico!.isNotEmpty)
            _buildSeccionReporte('Diagnóstico Clínico', h.diagnostico!,
                destacado: true),
          if (h.tratamiento != null && h.tratamiento!.isNotEmpty)
            _buildSeccionReporte(
                'Plan Terapéutico y Órdenes Médicas', h.tratamiento!,
                color: const Color(0xFF0F766E)),
          if (addendums.isNotEmpty)
            _buildSeccionReporte(
              'Notas Aclaratorias (Addendums)',
              addendums.map((a) {
                final dt = DateTime.tryParse(a['fecha']?.toString() ?? '')?.toLocal();
                final f = dt != null ? DateFormat('dd/MM/yyyy HH:mm').format(dt) : '';
                return '[$f - Dr(a). ${a['nombre_doctor'] ?? 'Médico'}]: ${a['texto'] ?? ''}';
              }).join('\n'),
              color: const Color(0xFF7C3AED),
            ),
        ],
      ),
      notasPie:
          'Documento emitido para fines médicos. Válido como constancia de atención clínica.',
    );
  }

  void _imprimirHistoriaCompleta(BuildContext context) {
    if (historias.isEmpty) return;

    final ordenadas = List<HistoriasClinicasRow>.from(historias)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final buffer = StringBuffer()
      ..writeln(
          'HISTORIAL COMPLETO DE EVOLUCIONES (${ordenadas.length} consultas registradas)')
      ..writeln();

    for (int i = 0; i < ordenadas.length; i++) {
      final h = ordenadas[i];
      final fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(h.createdAt.toLocal());
      final docNombre = doctoresMap[h.idDoctor]?.nombre ??
          doctorActualUsuario?.nombre ??
          'Médico Tratante';
      buffer.writeln('--------------------------------------------------');
      buffer.writeln('CONSULTA #${ordenadas.length - i} — $fechaStr (Dr(a). $docNombre)');
      if (h.motivoConsulta?.trim().isNotEmpty ?? false) {
        buffer.writeln('Motivo de Consulta: ${h.motivoConsulta!.trim()}');
      }
      if (h.sintomas?.trim().isNotEmpty ?? false) {
        buffer.writeln('Síntomas / Evolución: ${h.sintomas!.trim()}');
      }
      if (h.examenFisico?.trim().isNotEmpty ?? false) {
        buffer.writeln('Examen Físico / Signos Vitales: ${h.examenFisico!.trim()}');
      }
      if (h.diagnostico?.trim().isNotEmpty ?? false) {
        buffer.writeln('Diagnóstico: ${h.diagnostico!.trim()}');
      }
      if (h.tratamiento?.trim().isNotEmpty ?? false) {
        buffer.writeln('Plan Terapéutico: ${h.tratamiento!.trim()}');
      }
      final adds = _parseAddendums(h);
      for (final a in adds) {
        final dt = DateTime.tryParse(a['fecha']?.toString() ?? '')?.toLocal();
        final f = dt != null ? DateFormat('dd/MM/yyyy HH:mm').format(dt) : '';
        buffer.writeln('Addendum [$f]: ${a['texto'] ?? ''}');
      }
      buffer.writeln();
    }

    MedicalReportPrinterService.instance.mostrarReporteImprimible(
      context: context,
      tituloDocumento: 'Expediente Clínico Completo',
      paciente: paciente,
      doctorUsuario: doctorActualUsuario,
      doctorInfo: doctorActualInfo,
      logoUrl: doctorActualInfo?.logoUrl,
      textoLibreInicial: buffer.toString().trim(),
      contenidoCuerpo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'HISTORIAL COMPLETO DE EVOLUCIONES (${historias.length} consultas registradas)',
            style: GoogleFonts.mooli(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < historias.length; i++) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Consulta #${historias.length - i} - ${DateFormat('dd/MM/yyyy HH:mm').format(historias[i].createdAt.toLocal())}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF0284C7)),
                      ),
                      Text(
                        'Dr. ${doctoresMap[historias[i].idDoctor]?.nombre ?? "Tratante"}',
                        style: const TextStyle(
                            fontSize: 11, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  if (historias[i].diagnostico != null)
                    Text('Diagnóstico: ${historias[i].diagnostico}',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600)),
                  if (historias[i].tratamiento != null)
                    Text('Tratamiento: ${historias[i].tratamiento}',
                        style: const TextStyle(fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeccionReporte(String titulo, String texto,
      {bool destacado = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo.toUpperCase(),
            style: GoogleFonts.mooli(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color ??
                  (destacado ? const Color(0xFF1E40AF) : const Color(0xFF475569)),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            texto,
            style: GoogleFonts.mooli(
              fontSize: 12,
              color: const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampoItem(FlutterFlowTheme theme, String etiqueta, String valor, IconData icono,
      {Color? color}) {
    final effectiveColor = color != null
        ? (theme.isDark ? Color.lerp(color, Colors.white, 0.35)! : color)
        : theme.secondaryText;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color != null
            ? color.withValues(alpha: theme.isDark ? 0.16 : 0.06)
            : theme.surfaceTint,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color != null
              ? color.withValues(alpha: theme.isDark ? 0.45 : 0.2)
              : theme.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 14, color: effectiveColor),
              const SizedBox(width: 6),
              Text(
                etiqueta,
                style: GoogleFonts.mooli(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: effectiveColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            valor,
            style: GoogleFonts.mooli(
              fontSize: 12.5,
              color: theme.primaryText,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final accentBlue = theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final purpleFg = theme.isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9);
    final greenFg = theme.isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534);

    if (historias.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.history_edu, size: 52, color: theme.secondaryText.withValues(alpha: 0.6)),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'No hay evoluciones médicas registradas para este paciente.'
                    : 'No clinical evolutions recorded for this patient.',
                style: GoogleFonts.mooli(fontSize: 14, color: theme.secondaryText),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: onNuevaHistoria,
                icon: const Icon(Icons.add),
                label: Text(isEs ? 'Registrar Primera Evolución' : 'Record First Evolution'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onNuevaHistoria,
        backgroundColor: const Color(0xFF0284C7),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(isEs ? 'Nueva Evolución' : 'New Evolution',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Barra de acciones superiores (Botón imprimir historia completa)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: theme.primaryBackground,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEs
                      ? '${historias.length} evoluciones registradas'
                      : '${historias.length} recorded evolutions',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.secondaryText,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _imprimirHistoriaCompleta(context),
                  icon: const Icon(Icons.print_outlined, size: 16),
                  label: Text(isEs ? 'Imprimir Historia Completa' : 'Print Full History',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: TextButton.styleFrom(
                    foregroundColor: accentBlue,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: theme.borderColor),

          // Lista de evoluciones
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: historias.length,
              itemBuilder: (context, index) {
                final h = historias[index];
                final fechaStr =
                    DateFormat('dd/MM/yyyy HH:mm').format(h.createdAt.toLocal());
                final doctorAtendio = doctoresMap[h.idDoctor];
                final doctorEspec = doctoresInfoMap[h.idDoctor];
                final esSellada =
                    DateTime.now().toUtc().difference(h.createdAt.toUtc()).inHours >= 24;
                final addendums = _parseAddendums(h);

                return Card(
                  color: theme.cardSurface,
                  elevation: 1,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: theme.borderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Encabezado de la evolución
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.event,
                                          size: 16, color: accentBlue),
                                      const SizedBox(width: 6),
                                      Text(
                                        fechaStr,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: accentBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (esSellada)
                                    Tooltip(
                                      message: isEs
                                          ? 'Registro médico inmutable (>24h). Solo admite notas aclaratorias (Addendums).'
                                          : 'Immutable medical record (>24h). Only clarifying notes (Addendums) allowed.',
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: theme.surfaceTint,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: theme.borderColor),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.verified_user_outlined,
                                                size: 11,
                                                color: theme.secondaryText),
                                            const SizedBox(width: 3),
                                            Text(
                                              isEs ? 'Sellado (>24h)' : 'Sealed (>24h)',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: theme.secondaryText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.18 : 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: const Color(0xFF16A34A).withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    doctorEspec?.especialidad ??
                                        (isEs ? 'Medicina General' : 'General Medicine'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: greenFg,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // BOTÓN DE IMPRIMIR ESTA EVOLUCIÓN
                                IconButton(
                                  icon: Icon(Icons.print_outlined,
                                      size: 18, color: accentBlue),
                                  onPressed: () =>
                                      _imprimirEvolucionIndividual(context, h),
                                  tooltip: isEs ? 'Imprimir esta evolución' : 'Print this evolution',
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ],
                        ),
                        Text(
                          '${isEs ? "Médico Tratante" : "Attending Physician"}: Dr(a). ${doctorAtendio?.nombre ?? (isEs ? "Médico Tratante" : "Physician")}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.secondaryText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Divider(height: 16, color: theme.borderColor),

                        // Campos clínicos
                        if (h.motivoConsulta != null &&
                            h.motivoConsulta!.isNotEmpty) ...[
                          _buildCampoItem(
                              theme,
                              isEs ? 'Motivo de Consulta / Anamnesis:' : 'Chief Complaint / Anamnesis:',
                              h.motivoConsulta!,
                              Icons.psychology_outlined),
                          const SizedBox(height: 8),
                        ],
                        if (h.sintomas != null && h.sintomas!.isNotEmpty) ...[
                          _buildCampoItem(
                              theme,
                              isEs ? 'Síntomas:' : 'Symptoms:', h.sintomas!, Icons.sick_outlined),
                          const SizedBox(height: 8),
                        ],
                        if (h.examenFisico != null &&
                            h.examenFisico!.isNotEmpty) ...[
                          _buildCampoItem(theme, isEs ? 'Exploración Física:' : 'Physical Exam:',
                              h.examenFisico!, Icons.accessibility_new_outlined),
                          const SizedBox(height: 8),
                        ],
                        if (h.diagnostico != null &&
                            h.diagnostico!.isNotEmpty) ...[
                          _buildCampoItem(theme, isEs ? 'Diagnóstico Clínico:' : 'Clinical Diagnosis:',
                              h.diagnostico!, Icons.medical_information_outlined,
                              color: const Color(0xFF1E40AF)),
                          const SizedBox(height: 8),
                        ],
                        if (h.tratamiento != null &&
                            h.tratamiento!.isNotEmpty) ...[
                          _buildCampoItem(theme, isEs ? 'Plan Terapéutico y Órdenes:' : 'Treatment Plan & Orders:',
                              h.tratamiento!, Icons.medication_outlined,
                              color: const Color(0xFF0F766E)),
                          const SizedBox(height: 8),
                        ],
                        if (h.idDoctor == idDoctorActual &&
                            h.notasPrivadas != null &&
                            h.notasPrivadas!.isNotEmpty) ...[
                          _buildCampoItem(theme, isEs ? 'Notas Confidenciales:' : 'Private Notes:',
                              h.notasPrivadas!, Icons.lock_outline,
                              color: const Color(0xFF475569)),
                          const SizedBox(height: 8),
                        ],
                        if (addendums.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.16 : 0.06),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.note_alt_outlined,
                                        size: 14, color: purpleFg),
                                    const SizedBox(width: 6),
                                    Text(
                                      isEs
                                          ? 'Notas Aclaratorias / Addendums (${addendums.length})'
                                          : 'Clarifying Notes / Addendums (${addendums.length})',
                                      style: GoogleFonts.mooli(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: purpleFg,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ...addendums.map((a) {
                                  final dt = DateTime.tryParse(
                                          a['fecha']?.toString() ?? '')
                                      ?.toLocal();
                                  final fechaAdd = dt != null
                                      ? DateFormat('dd/MM/yyyy HH:mm').format(dt)
                                      : '';
                                  final docAdd =
                                      a['nombre_doctor']?.toString() ??
                                          (isEs ? 'Médico Tratante' : 'Attending Physician');
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '$fechaAdd • Dr(a). $docAdd',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: purpleFg,
                                          ),
                                        ),
                                        Text(
                                          a['texto']?.toString() ?? '',
                                          style: GoogleFonts.mooli(
                                            fontSize: 12,
                                            color: theme.primaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (h.idDoctor == idDoctorActual)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () =>
                                  _mostrarDialogoAddendum(context, h),
                              icon: const Icon(Icons.note_add_outlined, size: 15),
                              label: Text(
                                isEs
                                    ? 'Agregar Nota Aclaratoria (Addendum)'
                                    : 'Add Clarifying Note (Addendum)',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: purpleFg,
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
