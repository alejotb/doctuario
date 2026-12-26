import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/doctor_print_template_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../../services/signos_vitales_service.dart';
import '../../components/medical_exam_viewer_dialog.dart';
import '../../doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';

/// Pestaña 2 (o panel lateral en vista dividida): Historial Clínico,
/// documentos médicos emitidos, seguimiento horario de signos vitales y estudios.
/// Permite leer consultas previas, reabrir/reimprimir informes emitidos en cada
/// consulta y redactar un nuevo Informe Médico o documento mientras se consulta el expediente.
class ConsultationHistoryTab extends StatefulWidget {
  final String idDoctor;
  final String? idPaciente;
  final String? idCitaActual;
  final UsuariosRow? paciente;

  const ConsultationHistoryTab({
    super.key,
    required this.idDoctor,
    required this.idPaciente,
    this.idCitaActual,
    required this.paciente,
  });

  @override
  State<ConsultationHistoryTab> createState() => _ConsultationHistoryTabState();
}

class _ConsultationHistoryTabState extends State<ConsultationHistoryTab>
    with AutomaticKeepAliveClientMixin {
  bool _isLoading = true;
  List<HistoriasClinicasRow> _historias = [];
  List<ExamenesMedicosRow> _examenes = [];
  List<ExamenesMedicosRow> _ultimosPorTipo = [];
  List<VitalSignReading> _tomasVitales = [];
  DoctoresRow? _doctorInfo;
  String? _doctorNombre;

  @override
  bool get wantKeepAlive => true;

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
      final results = await Future.wait([
        ClinicalHistoryService().obtenerHistorialPaciente(
          idPaciente: pacId,
          idDoctor: widget.idDoctor,
        ),
        MedicalExamService().obtenerExamenesPaciente(pacId),
        SignosVitalesService.instance.obtenerTomasPorPaciente(
          idPaciente: pacId,
          limit: 30,
        ),
        DoctoresTable().queryRows(
          queryFn: (q) => q.eq('id', widget.idDoctor).limit(1),
        ),
        UsuariosTable().queryRows(
          queryFn: (q) => q.eq('id', widget.idDoctor).limit(1),
        ),
      ]);

      final hList = results[0] as List<HistoriasClinicasRow>;
      final eList = results[1] as List<ExamenesMedicosRow>;
      final vList = results[2] as List<VitalSignReading>;
      final dList = results[3] as List<DoctoresRow>;
      final uList = results[4] as List<UsuariosRow>;
      final ultimos = MedicalExamService.filtrarUltimoPorCadaTipo(eList);

      if (mounted) {
        setState(() {
          _historias = hList;
          _examenes = eList;
          _ultimosPorTipo = ultimos;
          _tomasVitales = vList;
          _doctorInfo = dList.isNotEmpty ? dList.first : null;
          _doctorNombre = uList.isNotEmpty ? uList.first.nombre : null;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _abrirNuevoDocumentoDesdeHistorial({
    required String tipo,
    HistoriasClinicasRow? historia,
  }) async {
    final isEs = context.isEs;
    final h = historia ?? (_historias.isNotEmpty ? _historias.first : null);
    final estudiosResumen = _ultimosPorTipo
        .map((e) {
          final f = e.fechaEstudio != null
              ? DateFormat('dd/MM/yyyy').format(e.fechaEstudio!)
              : '';
          return '• ${e.tipoExamen ?? e.titulo ?? "Estudio"}${f.isNotEmpty ? " ($f)" : ""}';
        })
        .join('\n');

    final extras = h?.datosHistoriaJson is Map
        ? Map<String, dynamic>.from(h!.datosHistoriaJson as Map)
        : <String, dynamic>{};

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: DoctorDocumentTypes.title(tipo, isEs: isEs),
      tipoDocumento: tipo,
      idDoctor: widget.idDoctor,
      idCita: h?.idCita ?? widget.idCitaActual,
      idHistoria: h?.id,
      doctorNombre: _doctorNombre ?? 'Médico Tratante',
      doctorEspecialidad: _doctorInfo?.especialidad,
      doctorLogoUrl: _doctorInfo?.logoUrl,
      doctorColegiatura: _doctorInfo?.nroColegiatura,
      pacienteNombre: widget.paciente?.nombre ?? 'Paciente',
      pacienteIdentificacion: widget.paciente?.cedula,
      diagnostico: h?.diagnostico,
      contenidoPrincipal: tipo == DoctorDocumentTypes.informe
          ? (h?.tratamiento ?? '')
          : (h?.tratamiento ?? ''),
      medicamentos: tipo == DoctorDocumentTypes.receta
          ? (extras['medicamentos']?.toString() ?? h?.tratamiento)
          : null,
      tiempoTratamiento: tipo == DoctorDocumentTypes.receta
          ? extras['tiempo_tratamiento']?.toString()
          : null,
      diasReposo: tipo == DoctorDocumentTypes.reposo
          ? extras['dias_reposo']?.toString()
          : null,
      reposoUnidad: tipo == DoctorDocumentTypes.reposo
          ? extras['reposo_unidad']?.toString()
          : null,
      motivoConsulta: h?.motivoConsulta,
      examenFisico: h?.examenFisico ?? h?.sintomas,
      estudiosResultados:
          estudiosResumen.isNotEmpty ? estudiosResumen : null,
      fecha: h?.fechaEfectiva.toLocal() ?? DateTime.now(),
    );

    if (mounted) {
      await _cargarHistorial();
    }
  }

  Future<void> _reabrirDocumentoEmitido(
    HistoriasClinicasRow h,
    Map<String, dynamic> doc,
  ) async {
    final isEs = context.isEs;
    final tipo = doc['tipo']?.toString() ?? DoctorDocumentTypes.receta;
    final bloques = DoctorDocumentTypes.extractSavedDocBlocks(doc);
    final rawEmit = doc['emitido_en'] ?? doc['fecha_emision'];
    final fechaEmit = rawEmit != null
        ? DateTime.tryParse(rawEmit.toString())?.toLocal()
        : h.fechaEfectiva.toLocal();
    final rawVal = doc['valido_hasta'] ?? doc['fecha_validez'];
    final fechaVal = rawVal != null
        ? DateTime.tryParse(rawVal.toString())?.toLocal()
        : null;
    final rawRepIni = doc['reposo_inicio'];
    final reposoIni = rawRepIni != null
        ? DateTime.tryParse(rawRepIni.toString())?.toLocal()
        : null;
    final modoRaw = (doc['modo']?.toString() ?? '').toLowerCase();
    final esTextoLibre = modoRaw == 'texto_libre' || modoRaw == 'texto';

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento:
          doc['titulo']?.toString() ?? DoctorDocumentTypes.title(tipo, isEs: isEs),
      tipoDocumento: tipo,
      idDoctor: widget.idDoctor,
      idCita: h.idCita ?? widget.idCitaActual,
      idHistoria: h.id,
      doctorNombre: _doctorNombre ?? 'Médico Tratante',
      doctorEspecialidad: _doctorInfo?.especialidad,
      doctorLogoUrl: _doctorInfo?.logoUrl,
      doctorColegiatura: _doctorInfo?.nroColegiatura,
      pacienteNombre: widget.paciente?.nombre ?? 'Paciente',
      pacienteIdentificacion: widget.paciente?.cedula,
      diagnostico: bloques['diagnostico'] ?? h.diagnostico,
      contenidoPrincipal: doc['cuerpo_texto']?.toString() ??
          doc['texto_libre']?.toString() ??
          bloques['plan'] ??
          bloques['indicaciones'] ??
          bloques['asistencia'] ??
          bloques['resumen'] ??
          bloques['observaciones'] ??
          '',
      medicamentos: bloques['medicamentos'],
      tiempoTratamiento: bloques['duracion'],
      indicacionesAdicionales:
          bloques['indicaciones'] ?? bloques['observaciones'],
      diasReposo: doc['reposo_cantidad']?.toString() ?? doc['dias_reposo']?.toString(),
      reposoUnidad: doc['reposo_unidad']?.toString(),
      reposoInicio: reposoIni,
      destinatario:
          bloques['destinatario'] ?? bloques['especialidad_destino'],
      motivoConsulta:
          bloques['motivo'] ?? bloques['motivo_referencia'] ?? h.motivoConsulta,
      antecedentes: bloques['antecedentes'],
      examenFisico: bloques['examen_fisico'],
      estudiosResultados: bloques['estudios'],
      fecha: fechaEmit ?? h.fechaEfectiva.toLocal(),
      fechaValidez: fechaVal,
      iniciarEnTextoLibre: esTextoLibre,
    );

    if (mounted) {
      await _cargarHistorial();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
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

    return RefreshIndicator(
      onRefresh: _cargarHistorial,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAccionesRapidasDocumentos(theme, isEs),
                const SizedBox(height: 14),
                if (_tomasVitales.isNotEmpty) ...[
                  _buildSeguimientoVitalesReciente(theme, isEs),
                  const SizedBox(height: 14),
                ],
                _buildTarjetaEvolucionEstudios(theme, isEs),
                const SizedBox(height: 14),
                _buildSeccionConsultasAnteriores(theme, isEs),
                const SizedBox(height: 14),
                _buildSeccionTodosLosEstudios(theme, isEs),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccionesRapidasDocumentos(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description_outlined, size: 18, color: theme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Crear documento mientras lees la historia'
                      : 'Draft document while reading history',
                  style: theme.labelLg.copyWith(color: theme.primaryText),
                ),
              ),
              IconButton(
                tooltip: isEs ? 'Actualizar historial' : 'Refresh history',
                icon: Icon(Icons.refresh_rounded,
                    size: 18, color: theme.primary),
                visualDensity: VisualDensity.compact,
                onPressed: _cargarHistorial,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tipo in DoctorDocumentTypes.all)
                ActionChip(
                  avatar: Icon(
                    tipo == DoctorDocumentTypes.informe
                        ? Icons.article_outlined
                        : tipo == DoctorDocumentTypes.reposo
                            ? Icons.hotel_outlined
                            : tipo == DoctorDocumentTypes.constancia
                                ? Icons.verified_outlined
                                : tipo == DoctorDocumentTypes.orden
                                    ? Icons.biotech_outlined
                                    : tipo == DoctorDocumentTypes.interconsulta
                                        ? Icons.alt_route_rounded
                                        : Icons.medication_outlined,
                    size: 14,
                    color: theme.primary,
                  ),
                  label: Text(
                    DoctorDocumentTypes.shortLabel(tipo, isEs: isEs),
                    style: theme.labelSm,
                  ),
                  backgroundColor: theme.cardSurface,
                  side: BorderSide(color: theme.borderColor),
                  onPressed: () =>
                      _abrirNuevoDocumentoDesdeHistorial(tipo: tipo),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeguimientoVitalesReciente(FlutterFlowTheme theme, bool isEs) {
    final ultimas = _tomasVitales.take(6).toList();
    return Container(
      padding: const EdgeInsets.all(14),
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
              Icon(Icons.monitor_heart_outlined,
                  color: theme.primary, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Seguimiento horario de signos vitales (${_tomasVitales.length})'
                      : 'Hourly vital signs history (${_tomasVitales.length})',
                  style: theme.titleMd,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...ultimas.map((r) {
            final fechaStr = DateFormat('dd/MM · hh:mm a', isEs ? 'es' : 'en')
                .format(r.fechaRegistro);
            final metrics = <String>[
              if (r.pa?.isNotEmpty ?? false) 'PA ${r.pa}',
              if (r.fc?.isNotEmpty ?? false) 'FC ${r.fc}',
              if (r.fr?.isNotEmpty ?? false) 'FR ${r.fr}',
              if (r.temp?.isNotEmpty ?? false) 'T ${r.temp}',
              if (r.spo2?.isNotEmpty ?? false) 'SpO₂ ${r.spo2}',
              if (r.glucemia?.isNotEmpty ?? false) 'Gluc ${r.glucemia}',
            ];
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        fechaStr,
                        style: theme.labelSm.copyWith(
                          color: theme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          metrics.join(' · '),
                          style: theme.bodySm.copyWith(
                            color: theme.primaryText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (r.medicamentoONota != null &&
                      r.medicamentoONota!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '💊 ${r.medicamentoONota!}',
                      style: theme.bodySm.copyWith(
                        fontSize: 11.5,
                        color: theme.secondaryText,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTarjetaEvolucionEstudios(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 10),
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
      padding: const EdgeInsets.all(14),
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
              Expanded(
                child: Text(
                  isEs
                      ? 'Historial de consultas previas (${_historias.length})'
                      : 'Previous consultations history (${_historias.length})',
                  style: theme.titleMd,
                ),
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
                        .format(h.fechaEfectiva.toLocal());
                final docsEmitidos = h.documentosJson is List
                    ? (h.documentosJson as List)
                        .whereType<Map>()
                        .map((m) => Map<String, dynamic>.from(m))
                        .toList()
                    : <Map<String, dynamic>>[];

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
                        children: [
                          Expanded(
                            child: Text(
                              fechaStr,
                              style: theme.labelMd.copyWith(
                                color: theme.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: isEs
                                ? 'Crear documento desde esta consulta'
                                : 'Create document from this visit',
                            onSelected: (tipo) =>
                                _abrirNuevoDocumentoDesdeHistorial(
                              tipo: tipo,
                              historia: h,
                            ),
                            itemBuilder: (_) => DoctorDocumentTypes.all
                                .map((t) => PopupMenuItem<String>(
                                      value: t,
                                      child: Text(
                                        DoctorDocumentTypes.shortLabel(t,
                                            isEs: isEs),
                                      ),
                                    ))
                                .toList(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: theme.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.print_outlined,
                                      size: 13,
                                      color: theme.onPrimaryContainer),
                                  const SizedBox(width: 4),
                                  Text(
                                    isEs ? 'Informe / Doc' : 'Report / Doc',
                                    style: theme.labelSm.copyWith(
                                      fontSize: 10.5,
                                      color: theme.onPrimaryContainer,
                                    ),
                                  ),
                                ],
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
                      if (h.sintomas != null && h.sintomas!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${isEs ? "Evolución" : "Notes"}: ${h.sintomas!}',
                          style: theme.bodySm,
                        ),
                      ],
                      if (h.examenFisico != null &&
                          h.examenFisico!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${isEs ? "Vitales / Ex. Físico" : "Vitals / Exam"}: ${h.examenFisico!}',
                          style: theme.bodySm.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      if (h.diagnostico != null &&
                          h.diagnostico!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          '${isEs ? "Diagnóstico" : "Diagnosis"}: ${h.diagnostico!}',
                          style: theme.bodyMd
                              .copyWith(fontWeight: FontWeight.w600),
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
                      if (docsEmitidos.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: docsEmitidos.map((doc) {
                            final tipo =
                                doc['tipo']?.toString() ?? 'receta';
                            return ActionChip(
                              avatar: Icon(Icons.description_outlined,
                                  size: 13, color: theme.secondary),
                              label: Text(
                                DoctorDocumentTypes.shortLabel(tipo,
                                    isEs: isEs),
                                style: theme.labelSm
                                    .copyWith(color: theme.secondary),
                              ),
                              backgroundColor: theme.cardSurface,
                              side: BorderSide(
                                  color: theme.secondary
                                      .withValues(alpha: 0.4)),
                              onPressed: () =>
                                  _reabrirDocumentoEmitido(h, doc),
                            );
                          }).toList(),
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
      padding: const EdgeInsets.all(14),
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
                  color: theme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Expediente de todos los estudios (${_examenes.length})'
                      : 'All medical studies (${_examenes.length})',
                  style: theme.titleMd,
                ),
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
