import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/doctor_print_template_service.dart';
import '../../../services/doctor_subscription_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_report_printer_service.dart';
import '../../doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';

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
          backgroundColor: theme.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Row(
            children: [
              Icon(Icons.note_add_outlined, color: theme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Agregar nota aclaratoria (Addendum)'
                      : 'Add clarifying note (Addendum)',
                  style: theme.headlineMd,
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
                style: theme.bodySm,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 4,
                autofocus: true,
                style: theme.bodyMd,
                decoration: InputDecoration(
                  labelText: isEs
                      ? 'Texto de la nota aclaratoria'
                      : 'Addendum note text',
                  hintText: isEs
                      ? 'Ej. Se reciben resultados de laboratorio confirmando...'
                      : 'E.g. Lab results received confirming...',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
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
                                  ? 'Nota aclaratoria (Addendum) anexada al expediente.'
                                  : 'Clarifying note (Addendum) attached to record.'),
                              backgroundColor: theme.success,
                            ),
                          );
                        }
                        onActualizado?.call();
                      } catch (e) {
                        setDlgState(() => guardando = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  '${isEs ? "No se pudo anexar el addendum" : "Could not attach addendum"}: $e'),
                              backgroundColor: theme.error,
                            ),
                          );
                        }
                      }
                    },
              icon: guardando
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: theme.onPrimary,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_outlined, size: 16),
              label: Text(isEs ? 'Anexar addendum' : 'Attach addendum'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirDocumentoDesdeHistoria(
    BuildContext context,
    HistoriasClinicasRow h,
    String tipo, {
    Map<String, dynamic>? docEmitido,
  }) async {
    final isEs = context.isEs;
    final doctorAtendio = doctoresMap[h.idDoctor] ?? doctorActualUsuario;
    final doctorEspec = doctoresInfoMap[h.idDoctor] ?? doctorActualInfo;
    final bloques = DoctorDocumentTypes.extractSavedDocBlocks(docEmitido);
    final extras = h.datosHistoriaJson is Map
        ? Map<String, dynamic>.from(h.datosHistoriaJson as Map)
        : <String, dynamic>{};
    final rawVal = docEmitido?['valido_hasta'] ?? docEmitido?['fecha_validez'] ?? extras['valido_hasta'];
    final fechaVal = rawVal != null ? DateTime.tryParse(rawVal.toString())?.toLocal() : null;
    final rawRepIni = docEmitido?['reposo_inicio'];
    final reposoIni = rawRepIni != null ? DateTime.tryParse(rawRepIni.toString())?.toLocal() : null;
    final modoRaw = (docEmitido?['modo']?.toString() ?? '').toLowerCase();
    final esTextoLibre = docEmitido != null
        ? (modoRaw == 'texto_libre' || modoRaw == 'texto')
        : null;

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: docEmitido?['titulo']?.toString() ??
          DoctorDocumentTypes.title(tipo, isEs: isEs),
      tipoDocumento: tipo,
      idDoctor: idDoctorActual,
      idCita: h.idCita,
      idHistoria: h.id,
      doctorNombre: doctorAtendio?.nombre ?? 'Médico Tratante',
      doctorEspecialidad: doctorEspec?.especialidad,
      doctorLogoUrl: doctorEspec?.logoUrl,
      doctorColegiatura: doctorEspec?.nroColegiatura,
      pacienteNombre: paciente?.nombre ?? 'Paciente',
      pacienteIdentificacion: paciente?.cedula,
      diagnostico: bloques['diagnostico'] ?? h.diagnostico,
      contenidoPrincipal: docEmitido?['cuerpo_texto']?.toString() ??
          docEmitido?['texto_libre']?.toString() ??
          bloques['plan'] ??
          bloques['indicaciones'] ??
          bloques['asistencia'] ??
          bloques['observaciones'] ??
          h.tratamiento ??
          '',
      medicamentos: tipo == DoctorDocumentTypes.receta
          ? (bloques['medicamentos'] ??
              extras['medicamentos']?.toString() ??
              h.tratamiento)
          : null,
      tiempoTratamiento: tipo == DoctorDocumentTypes.receta
          ? (bloques['duracion'] ??
              extras['tiempo_tratamiento']?.toString())
          : null,
      indicacionesAdicionales: bloques['indicaciones'] ?? bloques['observaciones'],
      diasReposo: tipo == DoctorDocumentTypes.reposo
          ? (docEmitido?['reposo_cantidad']?.toString() ??
              docEmitido?['dias_reposo']?.toString() ??
              extras['dias_reposo']?.toString())
          : null,
      reposoUnidad: tipo == DoctorDocumentTypes.reposo
          ? (docEmitido?['reposo_unidad']?.toString() ??
              extras['reposo_unidad']?.toString())
          : null,
      reposoInicio: reposoIni,
      destinatario: bloques['destinatario'] ??
          bloques['especialidad_destino'] ??
          extras['destinatario']?.toString(),
      motivoConsulta: bloques['motivo'] ?? h.motivoConsulta,
      antecedentes: bloques['antecedentes'] ??
          paciente?.data['antecedentes']?.toString(),
      examenFisico: bloques['examen_fisico'] ??
          [
            if (h.examenFisico?.isNotEmpty ?? false) h.examenFisico!,
            if (h.sintomas?.isNotEmpty ?? false) h.sintomas!,
          ].join('\n'),
      estudiosResultados: bloques['estudios'],
      fecha: h.fechaEfectiva.toLocal(),
      fechaValidez: fechaVal,
      iniciarEnTextoLibre: esTextoLibre,
    );
    onActualizado?.call();
  }

  void _imprimirEvolucionIndividual(
      BuildContext context, HistoriasClinicasRow h) {
    final doctorAtendio = doctoresMap[h.idDoctor] ?? doctorActualUsuario;
    final doctorEspec = doctoresInfoMap[h.idDoctor] ?? doctorActualInfo;
    final fechaStr =
        DateFormat('dd/MM/yyyy HH:mm').format(h.fechaEfectiva.toLocal());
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
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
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
                final dt =
                    DateTime.tryParse(a['fecha']?.toString() ?? '')?.toLocal();
                final f =
                    dt != null ? DateFormat('dd/MM/yyyy HH:mm').format(dt) : '';
                return '[$f - Dr(a). ${a['nombre_doctor'] ?? 'Médico'}]: ${a['texto'] ?? ''}';
              }).join('\n'),
              color: const Color(0xFF0369A1),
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
      ..sort((a, b) => b.fechaEfectiva.compareTo(a.fechaEfectiva));

    final buffer = StringBuffer()
      ..writeln(
          'HISTORIAL COMPLETO DE EVOLUCIONES (${ordenadas.length} consultas registradas)')
      ..writeln();

    for (int i = 0; i < ordenadas.length; i++) {
      final h = ordenadas[i];
      final fechaStr =
          DateFormat('dd/MM/yyyy HH:mm').format(h.fechaEfectiva.toLocal());
      final docNombre = doctoresMap[h.idDoctor]?.nombre ??
          doctorActualUsuario?.nombre ??
          'Médico Tratante';
      buffer.writeln('--------------------------------------------------');
      buffer.writeln(
          'CONSULTA #${ordenadas.length - i} — $fechaStr (Dr(a). $docNombre)');
      if (h.motivoConsulta?.trim().isNotEmpty ?? false) {
        buffer.writeln('Motivo de Consulta: ${h.motivoConsulta!.trim()}');
      }
      if (h.sintomas?.trim().isNotEmpty ?? false) {
        buffer.writeln('Síntomas / Evolución: ${h.sintomas!.trim()}');
      }
      if (h.examenFisico?.trim().isNotEmpty ?? false) {
        buffer.writeln(
            'Examen Físico / Signos Vitales: ${h.examenFisico!.trim()}');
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
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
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
                        'Consulta #${historias.length - i} - ${DateFormat('dd/MM/yyyy HH:mm').format(historias[i].fechaEfectiva.toLocal())}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF0369A1)),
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
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color ??
                  (destacado
                      ? const Color(0xFF0369A1)
                      : const Color(0xFF475569)),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            texto,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampoItem(
    FlutterFlowTheme theme,
    String etiqueta,
    String valor,
    IconData icono, {
    Color? containerBg,
    Color? labelColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: containerBg ?? theme.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, size: 15, color: labelColor ?? theme.secondaryText),
              const SizedBox(width: 6),
              Text(
                etiqueta,
                style: theme.labelMd
                    .copyWith(color: labelColor ?? theme.secondaryText),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(valor, style: theme.bodyMd),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    if (historias.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.history_edu_outlined,
                  size: 48, color: theme.secondaryText),
              const SizedBox(height: 10),
              Text(
                isEs
                    ? 'No hay evoluciones médicas registradas para este paciente.'
                    : 'No clinical evolutions recorded for this patient.',
                style: theme.bodyMd.copyWith(color: theme.secondaryText),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: onNuevaHistoria,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  isEs
                      ? 'Registrar primera evolución'
                      : 'Record first evolution',
                  style: theme.labelLg.copyWith(color: theme.onPrimary),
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
        backgroundColor: theme.primary,
        foregroundColor: theme.onPrimary,
        elevation: 0,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          isEs ? 'Nueva evolución' : 'New evolution',
          style: theme.labelLg.copyWith(color: theme.onPrimary),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEs
                          ? '${historias.length} evoluciones registradas'
                          : '${historias.length} recorded evolutions',
                      style: theme.labelMd.copyWith(
                        color: theme.secondaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _imprimirHistoriaCompleta(context),
                      icon: const Icon(Icons.print_outlined, size: 16),
                      label: Text(
                        isEs
                            ? 'Imprimir historia completa'
                            : 'Print full history',
                        style: theme.labelMd.copyWith(color: theme.primary),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.primary,
                        side: BorderSide(color: theme.borderColor),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.borderColor),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
                  itemCount: historias.length,
                  itemBuilder: (context, index) {
                    final h = historias[index];
                    final fechaStr = DateFormat('dd/MM/yyyy · HH:mm')
                        .format(h.fechaEfectiva.toLocal());
                    final doctorAtendio = doctoresMap[h.idDoctor];
                    final doctorEspec = doctoresInfoMap[h.idDoctor];
                    final esSellada = DateTime.now()
                            .toUtc()
                            .difference(h.createdAt.toUtc())
                            .inHours >=
                        24;
                    final addendums = _parseAddendums(h);
                    final docsEmitidos = h.documentosJson is List
                        ? (h.documentosJson as List)
                            .whereType<Map>()
                            .map((m) => Map<String, dynamic>.from(m))
                            .toList()
                        : <Map<String, dynamic>>[];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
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
                              Flexible(
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.event_outlined,
                                            size: 16, color: theme.primary),
                                        const SizedBox(width: 6),
                                        Text(
                                          fechaStr,
                                          style: theme.labelLg.copyWith(
                                            color: theme.primary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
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
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: theme.surfaceVariant,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                                color: theme.borderColor),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                  Icons.verified_user_outlined,
                                                  size: 11,
                                                  color: theme.secondaryText),
                                              const SizedBox(width: 4),
                                              Text(
                                                isEs
                                                    ? 'Sellado (>24h)'
                                                    : 'Sealed (>24h)',
                                                style: theme.labelSm.copyWith(
                                                    fontSize: 10.5),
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
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: theme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      doctorEspec?.especialidad ??
                                          (isEs
                                              ? 'Medicina General'
                                              : 'General Medicine'),
                                      style: theme.labelSm.copyWith(
                                        color: theme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  PopupMenuButton<String>(
                                    tooltip: isEs
                                        ? 'Emitir Informe Médico / Documento'
                                        : 'Issue Medical Report / Document',
                                    icon: Icon(Icons.description_outlined,
                                        size: 18, color: theme.secondary),
                                    onSelected: (tipo) =>
                                        _abrirDocumentoDesdeHistoria(
                                            context, h, tipo),
                                    itemBuilder: (_) => DoctorDocumentTypes.all
                                        .map((t) => PopupMenuItem<String>(
                                              value: t,
                                              child: Text(
                                                DoctorDocumentTypes.shortLabel(
                                                    t,
                                                    isEs: isEs),
                                              ),
                                            ))
                                        .toList(),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.print_outlined,
                                        size: 18, color: theme.primary),
                                    onPressed: () =>
                                        _imprimirEvolucionIndividual(
                                            context, h),
                                    tooltip: isEs
                                        ? 'Imprimir evolución'
                                        : 'Print evolution',
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${isEs ? "Médico tratante" : "Attending physician"}: Dr(a). ${doctorAtendio?.nombre ?? (isEs ? "Médico tratante" : "Physician")}',
                            style: theme.bodySm,
                          ),
                          Divider(height: 20, color: theme.borderColor),
                          if (h.motivoConsulta != null &&
                              h.motivoConsulta!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs
                                  ? 'Motivo de consulta / anamnesis'
                                  : 'Chief complaint / anamnesis',
                              h.motivoConsulta!,
                              Icons.psychology_outlined,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (h.sintomas != null && h.sintomas!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs ? 'Síntomas' : 'Symptoms',
                              h.sintomas!,
                              Icons.sick_outlined,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (h.examenFisico != null &&
                              h.examenFisico!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs ? 'Exploración física' : 'Physical exam',
                              h.examenFisico!,
                              Icons.accessibility_new_outlined,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (h.diagnostico != null &&
                              h.diagnostico!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs
                                  ? 'Diagnóstico clínico'
                                  : 'Clinical diagnosis',
                              h.diagnostico!,
                              Icons.medical_information_outlined,
                              containerBg: theme.primaryContainer.withValues(
                                  alpha: theme.isDark ? 0.35 : 0.45),
                              labelColor: theme.onPrimaryContainer,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (h.tratamiento != null &&
                              h.tratamiento!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs
                                  ? 'Plan terapéutico y órdenes'
                                  : 'Treatment plan & orders',
                              h.tratamiento!,
                              Icons.medication_outlined,
                              containerBg: theme.secondaryContainer.withValues(
                                  alpha: theme.isDark ? 0.35 : 0.45),
                              labelColor: theme.onSecondaryContainer,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (docsEmitidos.isNotEmpty) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: docsEmitidos.map((doc) {
                                final tipo =
                                    doc['tipo']?.toString() ?? 'receta';
                                return ActionChip(
                                  avatar: Icon(Icons.description_outlined,
                                      size: 14, color: theme.primary),
                                  label: Text(
                                    '${DoctorDocumentTypes.shortLabel(tipo, isEs: isEs)} (${isEs ? "Ver / Reimprimir" : "View / Reprint"})',
                                    style: theme.labelSm
                                        .copyWith(color: theme.primary),
                                  ),
                                  backgroundColor: theme.surfaceVariant,
                                  side: BorderSide(color: theme.borderColor),
                                  onPressed: () => _abrirDocumentoDesdeHistoria(
                                    context,
                                    h,
                                    tipo,
                                    docEmitido: doc,
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (h.idDoctor == idDoctorActual &&
                              h.notasPrivadas != null &&
                              h.notasPrivadas!.isNotEmpty) ...[
                            _buildCampoItem(
                              theme,
                              isEs ? 'Notas confidenciales' : 'Private notes',
                              h.notasPrivadas!,
                              Icons.lock_outline_rounded,
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (addendums.isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.infoContainer.withValues(
                                    alpha: theme.isDark ? 0.35 : 0.55),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: theme.info.withValues(alpha: 0.35)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.note_alt_outlined,
                                          size: 14,
                                          color: theme.onInfoContainer),
                                      const SizedBox(width: 6),
                                      Text(
                                        isEs
                                            ? 'Notas aclaratorias / Addendums (${addendums.length})'
                                            : 'Clarifying notes / Addendums (${addendums.length})',
                                        style: theme.labelMd.copyWith(
                                            color: theme.onInfoContainer),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ...addendums.map((a) {
                                    final dt = DateTime.tryParse(
                                            a['fecha']?.toString() ?? '')
                                        ?.toLocal();
                                    final fechaAdd = dt != null
                                        ? DateFormat('dd/MM/yyyy HH:mm')
                                            .format(dt)
                                        : '';
                                    final docAdd = a['nombre_doctor']
                                            ?.toString() ??
                                        (isEs
                                            ? 'Médico tratante'
                                            : 'Attending physician');
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '$fechaAdd · Dr(a). $docAdd',
                                            style: theme.labelSm.copyWith(
                                              color: theme.onInfoContainer,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                          Text(
                                            a['texto']?.toString() ?? '',
                                            style: theme.bodyMd,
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
                                icon: const Icon(Icons.note_add_outlined,
                                    size: 15),
                                label: Text(
                                  isEs
                                      ? 'Agregar nota aclaratoria (Addendum)'
                                      : 'Add clarifying note (Addendum)',
                                  style: theme.labelMd
                                      .copyWith(color: theme.primary),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: theme.primary,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
