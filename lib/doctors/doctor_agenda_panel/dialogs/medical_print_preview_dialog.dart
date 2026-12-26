import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/doctor_print_template_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/web_print_helper.dart';

/// Estudio interactivo y editable de previsualización e impresión de documentos médicos:
/// - 6 tipos diferenciados: Récipe/Receta, Informe Médico (legal/seguros), Reposo Médico
///   (días/semanas/meses), Constancia Médica, Orden de Estudios e Interconsulta.
/// - Modo "Por Bloques" (cada bloque editable, activable y reordenable) y modo "Texto Completo"
///   (narrativa unificada sin repetir información).
/// - Botón "Guardar como plantilla" para recordar la estructura preferida del médico por tipo.
/// - Integración directa con logotipo, firma digital y sello profesional del médico.
class MedicalPrintPreviewDialog extends StatefulWidget {
  final String tituloDocumento;
  final String? tipoDocumento;
  final String? idDoctor;
  final String? idCita;
  final String? idHistoria;
  final String doctorNombre;
  final String? doctorEspecialidad;
  final String? doctorLogoUrl;
  final String? doctorColegiatura;
  final String? doctorClinica;
  final String pacienteNombre;
  final String? pacienteIdentificacion;
  final String? diagnostico;
  final String contenidoPrincipal;
  final String? medicamentos;
  final String? tiempoTratamiento;
  final String? indicacionesAdicionales;
  final String? diasReposo;
  final String? reposoUnidad;
  final DateTime? reposoInicio;
  final String? destinatario;
  final String? motivoConsulta;
  final String? antecedentes;
  final String? examenFisico;
  final String? estudiosResultados;
  final DateTime fecha;
  final DateTime? fechaValidez;
  final bool? iniciarEnTextoLibre;

  const MedicalPrintPreviewDialog({
    super.key,
    required this.tituloDocumento,
    this.tipoDocumento,
    this.idDoctor,
    this.idCita,
    this.idHistoria,
    required this.doctorNombre,
    this.doctorEspecialidad,
    this.doctorLogoUrl,
    this.doctorColegiatura,
    this.doctorClinica,
    required this.pacienteNombre,
    this.pacienteIdentificacion,
    this.diagnostico,
    required this.contenidoPrincipal,
    this.medicamentos,
    this.tiempoTratamiento,
    this.indicacionesAdicionales,
    this.diasReposo,
    this.reposoUnidad,
    this.reposoInicio,
    this.destinatario,
    this.motivoConsulta,
    this.antecedentes,
    this.examenFisico,
    this.estudiosResultados,
    required this.fecha,
    this.fechaValidez,
    this.iniciarEnTextoLibre,
  });

  static Future<void> show(
    BuildContext context, {
    required String tituloDocumento,
    String? tipoDocumento,
    String? idDoctor,
    String? idCita,
    String? idHistoria,
    required String doctorNombre,
    String? doctorEspecialidad,
    String? doctorLogoUrl,
    String? doctorColegiatura,
    String? doctorClinica,
    required String pacienteNombre,
    String? pacienteIdentificacion,
    String? diagnostico,
    required String contenidoPrincipal,
    String? medicamentos,
    String? tiempoTratamiento,
    String? indicacionesAdicionales,
    String? diasReposo,
    String? reposoUnidad,
    DateTime? reposoInicio,
    String? destinatario,
    String? motivoConsulta,
    String? antecedentes,
    String? examenFisico,
    String? estudiosResultados,
    DateTime? fecha,
    DateTime? fechaValidez,
    bool? iniciarEnTextoLibre,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => MedicalPrintPreviewDialog(
        tituloDocumento: tituloDocumento,
        tipoDocumento: tipoDocumento,
        idDoctor: idDoctor,
        idCita: idCita,
        idHistoria: idHistoria,
        doctorNombre: doctorNombre,
        doctorEspecialidad: doctorEspecialidad,
        doctorLogoUrl: doctorLogoUrl,
        doctorColegiatura: doctorColegiatura,
        doctorClinica: doctorClinica,
        pacienteNombre: pacienteNombre,
        pacienteIdentificacion: pacienteIdentificacion,
        diagnostico: diagnostico,
        contenidoPrincipal: contenidoPrincipal,
        medicamentos: medicamentos,
        tiempoTratamiento: tiempoTratamiento,
        indicacionesAdicionales: indicacionesAdicionales,
        diasReposo: diasReposo,
        reposoUnidad: reposoUnidad,
        reposoInicio: reposoInicio,
        destinatario: destinatario,
        motivoConsulta: motivoConsulta,
        antecedentes: antecedentes,
        examenFisico: examenFisico,
        estudiosResultados: estudiosResultados,
        fecha: fecha ?? DateTime.now(),
        fechaValidez: fechaValidez,
        iniciarEnTextoLibre: iniciarEnTextoLibre,
      ),
    );
  }

  @override
  State<MedicalPrintPreviewDialog> createState() => _MedicalPrintPreviewDialogState();
}

class _MedicalPrintPreviewDialogState extends State<MedicalPrintPreviewDialog> {
  late String _tipoDoc;
  late String _doctorNombre;
  String? _doctorEspecialidad;
  String? _doctorLogoUrl;
  String? _doctorFirmaUrl;
  String? _doctorSelloUrl;
  String? _doctorColegiatura;
  String? _doctorClinica;
  String _resolvedDoctorId = '';

  late DoctorDocumentTemplate _template;
  bool _mostrarConfigBloques = false;
  bool _guardandoPlantilla = false;
  bool _guardandoHistoria = false;

  late final TextEditingController _pacienteNombreCtrl;
  late final TextEditingController _pacienteIdCtrl;
  late final TextEditingController _diagCtrl;
  late final TextEditingController _medsCtrl;
  late final TextEditingController _duracionCtrl;
  late final TextEditingController _indicacionesCtrl;
  late final TextEditingController _reposoCantidadCtrl;
  String _reposoUnidad = 'días';
  late DateTime _reposoInicio;
  late final TextEditingController _destinatarioCtrl;
  late final TextEditingController _asistenciaCtrl;
  late final TextEditingController _motivoCtrl;
  late final TextEditingController _antecedentesCtrl;
  late final TextEditingController _examenCtrl;
  late final TextEditingController _estudiosCtrl;
  late final TextEditingController _observacionesCtrl;
  late final TextEditingController _pieCtrl;
  late final TextEditingController _textoLibreCtrl;
  DateTime? _fechaValidez;

  String _inferirTipoDocumento(String? explicit, String titulo) {
    final e = (explicit ?? '').toLowerCase().trim();
    if (DoctorDocumentTypes.all.contains(e)) return e;
    final t = titulo.toLowerCase();
    if (t.contains('constancia')) return DoctorDocumentTypes.constancia;
    if (t.contains('reposo') || t.contains('permiso') || t.contains('sick')) return DoctorDocumentTypes.reposo;
    if (t.contains('informe') || t.contains('report')) return DoctorDocumentTypes.informe;
    if (t.contains('orden') || t.contains('estudio') || t.contains('lab')) return DoctorDocumentTypes.orden;
    if (t.contains('interconsulta') || t.contains('referencia') || t.contains('deriv')) {
      return DoctorDocumentTypes.interconsulta;
    }
    return DoctorDocumentTypes.receta;
  }

  @override
  void initState() {
    super.initState();
    _tipoDoc = _inferirTipoDocumento(widget.tipoDocumento, widget.tituloDocumento);
    _template = DoctorDocumentTemplate.defaults(_tipoDoc);
    if (widget.iniciarEnTextoLibre != null) {
      _template.usarTextoLibre = widget.iniciarEnTextoLibre!;
    }

    _doctorNombre = widget.doctorNombre;
    _doctorEspecialidad = widget.doctorEspecialidad;
    _doctorLogoUrl = widget.doctorLogoUrl;
    _doctorColegiatura = widget.doctorColegiatura;
    _doctorClinica = widget.doctorClinica;
    _resolvedDoctorId = (widget.idDoctor?.trim().isNotEmpty ?? false)
        ? widget.idDoctor!.trim()
        : (SupaFlow.client.auth.currentUser?.id ?? '');

    _fechaValidez = widget.fechaValidez;
    _reposoInicio = widget.reposoInicio ?? widget.fecha;
    _reposoUnidad = DoctorDocumentTypes.unidadesReposo.contains(widget.reposoUnidad)
        ? widget.reposoUnidad!
        : 'días';

    final cleanPrincipal = _sanitizePlaceholder(widget.contenidoPrincipal);
    final cleanMeds = _sanitizePlaceholder(widget.medicamentos ?? '');
    final cleanInd = _sanitizePlaceholder(widget.indicacionesAdicionales ?? '');
    final cleanDiag = _sanitizePlaceholder(widget.diagnostico ?? '');

    _pacienteNombreCtrl = TextEditingController(text: widget.pacienteNombre);
    _pacienteIdCtrl = TextEditingController(text: widget.pacienteIdentificacion ?? '');
    _diagCtrl = TextEditingController(text: cleanDiag);
    _medsCtrl = TextEditingController(
      text: _tipoDoc == DoctorDocumentTypes.receta
          ? (cleanMeds.isNotEmpty ? cleanMeds : cleanPrincipal)
          : cleanMeds,
    );
    _duracionCtrl = TextEditingController(text: widget.tiempoTratamiento?.trim() ?? '');
    _indicacionesCtrl = TextEditingController(
      text: _tipoDoc == DoctorDocumentTypes.receta
          ? cleanInd
          : (cleanInd.isNotEmpty ? cleanInd : (_tipoDoc == DoctorDocumentTypes.reposo ? cleanPrincipal : '')),
    );

    // IMPORTANTE: Nunca prellenar ni filtrar diasReposo fuera del tipo 'reposo'
    final rawReposo = _tipoDoc == DoctorDocumentTypes.reposo ? (widget.diasReposo?.trim() ?? '') : '';
    _reposoCantidadCtrl = TextEditingController(text: _extractLeadingNumber(rawReposo));
    if (rawReposo.toLowerCase().contains('mes')) {
      _reposoUnidad = 'meses';
    } else if (rawReposo.toLowerCase().contains('sem')) {
      _reposoUnidad = 'semanas';
    }

    final fechaEmisionStr = DateFormat('dd/MM/yyyy').format(widget.fecha.toLocal());
    final horaEmisionStr = DateFormat('hh:mm a').format(widget.fecha.toLocal());

    _destinatarioCtrl = TextEditingController(
      text: (widget.destinatario?.trim().isNotEmpty ?? false)
          ? widget.destinatario!.trim()
          : (_tipoDoc == DoctorDocumentTypes.constancia ? 'A quien pueda interesar' : ''),
    );
    _asistenciaCtrl = TextEditingController(
      text: _tipoDoc == DoctorDocumentTypes.constancia
          ? (cleanPrincipal.isNotEmpty
              ? cleanPrincipal
              : 'Se hace constar que el/la paciente ${widget.pacienteNombre} asistió a consulta médica en fecha $fechaEmisionStr ($horaEmisionStr) por motivo de: ${widget.motivoConsulta?.trim().isNotEmpty == true ? widget.motivoConsulta!.trim() : "evaluación médica presencial"}.')
          : '',
    );
    _motivoCtrl = TextEditingController(
      text: widget.motivoConsulta?.trim().isNotEmpty == true
          ? widget.motivoConsulta!.trim()
          : (_tipoDoc == DoctorDocumentTypes.interconsulta ? cleanPrincipal : ''),
    );
    _antecedentesCtrl = TextEditingController(text: widget.antecedentes?.trim() ?? '');
    _examenCtrl = TextEditingController(text: widget.examenFisico?.trim() ?? '');
    _estudiosCtrl = TextEditingController(
      text: widget.estudiosResultados?.trim().isNotEmpty == true
          ? widget.estudiosResultados!.trim()
          : (_tipoDoc == DoctorDocumentTypes.orden ? cleanPrincipal : ''),
    );
    _observacionesCtrl = TextEditingController(
      text: _tipoDoc == DoctorDocumentTypes.informe || _tipoDoc == DoctorDocumentTypes.interconsulta
          ? (cleanInd.isNotEmpty ? cleanInd : cleanPrincipal)
          : cleanInd,
    );
    _pieCtrl = TextEditingController();
    _textoLibreCtrl = TextEditingController(text: _composeFreeTextFromBlocks(isEs: true));

    _cargarPerfilYPlantilla();
  }

  String _sanitizePlaceholder(String raw) {
    final t = raw.trim();
    if (t == 'Tratamiento indicado.' ||
        t == 'Emisión de documento autorizada.' ||
        t.startsWith('Emisión de ')) {
      return '';
    }
    return t;
  }

  String _extractLeadingNumber(String raw) {
    final m = RegExp(r'\d+').firstMatch(raw);
    return m?.group(0) ?? raw.trim();
  }

  @override
  void dispose() {
    _pacienteNombreCtrl.dispose();
    _pacienteIdCtrl.dispose();
    _diagCtrl.dispose();
    _medsCtrl.dispose();
    _duracionCtrl.dispose();
    _indicacionesCtrl.dispose();
    _reposoCantidadCtrl.dispose();
    _destinatarioCtrl.dispose();
    _asistenciaCtrl.dispose();
    _motivoCtrl.dispose();
    _antecedentesCtrl.dispose();
    _examenCtrl.dispose();
    _estudiosCtrl.dispose();
    _observacionesCtrl.dispose();
    _pieCtrl.dispose();
    _textoLibreCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarPerfilYPlantilla() async {
    try {
      final uid = _resolvedDoctorId;
      if (uid.isEmpty) return;

      final tpl = await DoctorPrintTemplateService.instance.getTemplate(uid, _tipoDoc);
      final branding = await DoctorPrintTemplateService.instance.loadBranding(uid);

      final uRows = await UsuariosTable().queryRows(queryFn: (q) => q.eq('id', uid).limit(1));
      if (uRows.isNotEmpty && (uRows.first.nombre?.trim().isNotEmpty ?? false)) {
        final rawNom = uRows.first.nombre!.trim();
        final gen = (uRows.first.genero ?? '').toLowerCase();
        final pref = (gen.startsWith('f') || gen.contains('muj')) ? 'Dra.' : 'Dr.';
        final clean = rawNom.replaceAll(RegExp(r'^(dr\.|dra\.|doctor|doctora)\s+', caseSensitive: false), '');
        _doctorNombre = '$pref $clean';
      }

      final dRows = await DoctoresTable().queryRows(queryFn: (q) => q.eq('id', uid).limit(1));
      if (dRows.isNotEmpty) {
        final d = dRows.first;
        if (d.especialidad?.trim().isNotEmpty ?? false) _doctorEspecialidad = d.especialidad!.trim();
        if (d.nroColegiatura?.trim().isNotEmpty ?? false) _doctorColegiatura = d.nroColegiatura!.trim();
        if (d.clinicasReferencia?.trim().isNotEmpty ?? false) _doctorClinica = d.clinicasReferencia!.trim();
      }

      if (_doctorClinica == null || _doctorClinica!.trim().isEmpty) {
        try {
          final sedes = await DoctorSedesTable().queryRows(queryFn: (q) => q.eq('id_doctor', uid).limit(1));
          if (sedes.isNotEmpty) {
            final s = sedes.first;
            _doctorClinica = [
              if (s.nombreSede?.trim().isNotEmpty ?? false) s.nombreSede!.trim(),
              if (s.direccion?.trim().isNotEmpty ?? false) s.direccion!.trim(),
            ].join(' · ');
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _template = tpl;
        if (widget.iniciarEnTextoLibre != null) {
          _template.usarTextoLibre = widget.iniciarEnTextoLibre!;
        }
        _doctorLogoUrl = branding.logoUrl ?? _doctorLogoUrl;
        _doctorFirmaUrl = branding.firmaUrl;
        _doctorSelloUrl = branding.selloUrl;
        _pieCtrl.text = _template.piePersonalizado ?? branding.piePersonalizado ?? '';
        if (_template.usarTextoLibre && widget.iniciarEnTextoLibre != true) {
          _textoLibreCtrl.text = _composeFreeTextFromBlocks(isEs: I18nService.instance.isSpanish);
        } else if (widget.iniciarEnTextoLibre == true && widget.contenidoPrincipal.trim().isNotEmpty) {
          _textoLibreCtrl.text = widget.contenidoPrincipal.trim();
        }
      });
    } catch (e) {
      debugPrint('Error cargando perfil y plantilla de impresión: $e');
    }
  }

  Future<void> _cambiarTipoDocumento(String nuevoTipo) async {
    if (nuevoTipo == _tipoDoc) return;
    final isEs = context.isEs;
    DoctorDocumentTemplate tpl = DoctorDocumentTemplate.defaults(nuevoTipo);
    if (_resolvedDoctorId.isNotEmpty) {
      tpl = await DoctorPrintTemplateService.instance.getTemplate(_resolvedDoctorId, nuevoTipo);
    }
    if (!mounted) return;
    setState(() {
      _tipoDoc = nuevoTipo;
      _template = tpl;
      if (_tipoDoc == DoctorDocumentTypes.constancia && _asistenciaCtrl.text.trim().isEmpty) {
        final fStr = DateFormat('dd/MM/yyyy').format(widget.fecha.toLocal());
        _asistenciaCtrl.text = isEs
            ? 'Se hace constar que el/la paciente ${_pacienteNombreCtrl.text.trim()} asistió a consulta médica en fecha $fStr.'
            : 'This certifies that patient ${_pacienteNombreCtrl.text.trim()} attended a medical consultation on $fStr.';
      }
      if (_tipoDoc == DoctorDocumentTypes.constancia && _destinatarioCtrl.text.trim().isEmpty) {
        _destinatarioCtrl.text = isEs ? 'A quien pueda interesar' : 'To whom it may concern';
      }
      if (_template.usarTextoLibre) {
        _textoLibreCtrl.text = _composeFreeTextFromBlocks(isEs: isEs);
      }
    });
  }

  /// Construye la lista ordenada y sin duplicados de bloques visibles con su contenido real.
  List<Map<String, String>> _buildVisibleBlocks({required bool isEs}) {
    final catalog = {for (final d in DoctorDocumentTemplate.blockCatalogFor(_tipoDoc)) d.key: d};
    final List<Map<String, String>> result = [];

    for (final key in _template.ordenBloques) {
      if (_template.bloquesVisibles[key] != true) continue;
      final def = catalog[key];
      if (def == null) continue;
      final label = isEs ? def.labelEs : def.labelEn;
      final value = _valueForBlock(key, isEs: isEs).trim();
      if (value.isEmpty) continue;
      result.add({'key': key, 'titulo': label, 'contenido': value});
    }
    return result;
  }

  String _valueForBlock(String key, {required bool isEs}) {
    switch (key) {
      case 'diagnostico':
        return _diagCtrl.text.trim();
      case 'medicamentos':
        return _medsCtrl.text.trim();
      case 'duracion':
        return _duracionCtrl.text.trim();
      case 'indicaciones':
        return _indicacionesCtrl.text.trim();
      case 'periodo_reposo':
        final cant = _reposoCantidadCtrl.text.trim();
        if (cant.isEmpty) return '';
        final durLabel = DoctorDocumentTypes.formatReposoDuration(cant, _reposoUnidad, isEs: isEs);
        final iniStr = DateFormat('dd/MM/yyyy').format(_reposoInicio);
        final reintegro = DoctorDocumentTypes.calculateReturnDate(_reposoInicio, cant, _reposoUnidad);
        final reintStr = reintegro != null ? DateFormat('dd/MM/yyyy').format(reintegro) : null;
        return isEs
            ? 'Se indica reposo médico por $durLabel, a partir del $iniStr${reintStr != null ? ' (reintegro estimado: $reintStr)' : ''}.'
            : 'Medical leave prescribed for $durLabel starting $iniStr${reintStr != null ? ' (estimated return: $reintStr)' : ''}.';
      case 'destinatario':
        return _destinatarioCtrl.text.trim();
      case 'asistencia':
        return _asistenciaCtrl.text.trim();
      case 'motivo':
        return _motivoCtrl.text.trim();
      case 'antecedentes':
        return _antecedentesCtrl.text.trim();
      case 'examen_fisico':
        return _examenCtrl.text.trim();
      case 'estudios':
        return _estudiosCtrl.text.trim();
      case 'plan':
        return [
          if (_medsCtrl.text.trim().isNotEmpty) _medsCtrl.text.trim(),
          if (_indicacionesCtrl.text.trim().isNotEmpty &&
              _indicacionesCtrl.text.trim() != _medsCtrl.text.trim())
            _indicacionesCtrl.text.trim(),
        ].join('\n');
      case 'resumen':
      case 'observaciones':
        return _observacionesCtrl.text.trim();
      default:
        return '';
    }
  }

  String _composeFreeTextFromBlocks({required bool isEs}) {
    final blocks = _buildVisibleBlocks(isEs: isEs);
    if (blocks.isEmpty) return '';
    return blocks
        .map((b) => '${b['titulo']!.toUpperCase()}:\n${b['contenido']}')
        .join('\n\n');
  }

  Future<void> _guardarComoPlantilla() async {
    if (_resolvedDoctorId.isEmpty) return;
    final isEs = context.isEs;
    setState(() => _guardandoPlantilla = true);
    try {
      _template.piePersonalizado = _pieCtrl.text.trim().isNotEmpty ? _pieCtrl.text.trim() : null;
      await DoctorPrintTemplateService.instance.saveTemplate(_resolvedDoctorId, _template);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).success,
            content: Text(
              isEs
                  ? 'Plantilla guardada para "${DoctorDocumentTypes.shortLabel(_tipoDoc, isEs: true)}". Se usará automáticamente en tus próximos documentos.'
                  : 'Template saved for "${DoctorDocumentTypes.shortLabel(_tipoDoc, isEs: false)}".',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardandoPlantilla = false);
    }
  }

  bool get _puedeGuardarEnHistoria =>
      (widget.idCita != null && widget.idCita!.trim().isNotEmpty) ||
      (widget.idHistoria != null && widget.idHistoria!.trim().isNotEmpty);

  Future<void> _guardarEnHistoria({bool silent = false}) async {
    if (!_puedeGuardarEnHistoria) return;
    final isEs = context.isEs;
    setState(() => _guardandoHistoria = true);
    try {
      final allBlockEntries = _buildVisibleBlocks(isEs: isEs);
      final blocksMap = <String, String>{
        for (final b in allBlockEntries)
          if ((b['key'] ?? '').isNotEmpty && (b['contenido'] ?? '').isNotEmpty)
            b['key']!: b['contenido']!,
        if (_diagCtrl.text.trim().isNotEmpty) 'diagnostico': _diagCtrl.text.trim(),
        if (_medsCtrl.text.trim().isNotEmpty) 'medicamentos': _medsCtrl.text.trim(),
        if (_duracionCtrl.text.trim().isNotEmpty) 'duracion': _duracionCtrl.text.trim(),
        if (_indicacionesCtrl.text.trim().isNotEmpty) 'indicaciones': _indicacionesCtrl.text.trim(),
        if (_destinatarioCtrl.text.trim().isNotEmpty) 'destinatario': _destinatarioCtrl.text.trim(),
        if (_asistenciaCtrl.text.trim().isNotEmpty) 'asistencia': _asistenciaCtrl.text.trim(),
        if (_motivoCtrl.text.trim().isNotEmpty) 'motivo': _motivoCtrl.text.trim(),
        if (_antecedentesCtrl.text.trim().isNotEmpty) 'antecedentes': _antecedentesCtrl.text.trim(),
        if (_examenCtrl.text.trim().isNotEmpty) 'examen_fisico': _examenCtrl.text.trim(),
        if (_estudiosCtrl.text.trim().isNotEmpty) 'estudios': _estudiosCtrl.text.trim(),
        if (_observacionesCtrl.text.trim().isNotEmpty) 'observaciones': _observacionesCtrl.text.trim(),
      };
      final blocks = _template.usarTextoLibre ? null : allBlockEntries;
      final cuerpo = _template.usarTextoLibre
          ? _textoLibreCtrl.text.trim()
          : _composeFreeTextFromBlocks(isEs: isEs);
      await ClinicalHistoryService().anexarDocumentoAHistoria(
        idCita: widget.idCita,
        idHistoria: widget.idHistoria,
        documento: {
          'tipo': _tipoDoc,
          'titulo': DoctorDocumentTypes.title(_tipoDoc, isEs: isEs),
          'modo': _template.usarTextoLibre ? 'texto_libre' : 'bloques',
          'bloques': blocks,
          'bloques_map': blocksMap,
          'cuerpo_texto': cuerpo,
          if (_tipoDoc == DoctorDocumentTypes.reposo) ...{
            'reposo_cantidad': _reposoCantidadCtrl.text.trim(),
            'reposo_unidad': _reposoUnidad,
            'reposo_inicio': _reposoInicio.toIso8601String(),
          },
          if (_fechaValidez != null) 'valido_hasta': _fechaValidez!.toIso8601String(),
        },
      );
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).secondary,
            content: Text(
              isEs
                  ? 'Documento guardado en el expediente de esta consulta.'
                  : 'Document saved to this visit record.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardandoHistoria = false);
    }
  }

  Future<void> _ejecutarImpresion() async {
    final isEs = context.isEs;
    final fechaStr = DateFormat('dd/MM/yyyy').format(widget.fecha.toLocal());
    final validoHastaStr = _template.mostrarFechaValidez && _fechaValidez != null
        ? DateFormat('dd/MM/yyyy').format(_fechaValidez!)
        : null;
    final folioStr = 'DOC-${widget.fecha.millisecondsSinceEpoch.toString().substring(7)}';
    final blocks = _template.usarTextoLibre ? null : _buildVisibleBlocks(isEs: isEs);
    final cuerpo = _template.usarTextoLibre
        ? _textoLibreCtrl.text.trim()
        : _composeFreeTextFromBlocks(isEs: isEs);

    if ((blocks == null || blocks.isEmpty) && cuerpo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).error,
          content: Text(
            isEs
                ? 'Completa al menos un bloque o escribe el contenido antes de imprimir.'
                : 'Please fill in the document content before printing.',
          ),
        ),
      );
      return;
    }

    // Respaldar automáticamente en la historia de la consulta si existe idCita o idHistoria
    if (_puedeGuardarEnHistoria) {
      _guardarEnHistoria(silent: true);
    }

    await printHtmlDocument(
      tituloDocumento: DoctorDocumentTypes.title(_tipoDoc, isEs: isEs),
      doctorNombre: _doctorNombre,
      doctorEspecialidad: _doctorEspecialidad,
      doctorColegiatura: _doctorColegiatura,
      doctorClinica: _doctorClinica,
      logoUrl: _doctorLogoUrl,
      firmaUrl: _doctorFirmaUrl,
      selloUrl: _doctorSelloUrl,
      piePersonalizado: _pieCtrl.text.trim().isNotEmpty ? _pieCtrl.text.trim() : null,
      pacienteNombre: _pacienteNombreCtrl.text.trim().isEmpty
          ? widget.pacienteNombre
          : _pacienteNombreCtrl.text.trim(),
      pacienteIdentificacion: _pacienteIdCtrl.text.trim(),
      fechaStr: fechaStr,
      validoHastaStr: validoHastaStr,
      folioStr: folioStr,
      cuerpoTexto: cuerpo,
      bloques: blocks,
      esMediaHoja: _template.esMediaHoja,
      mostrarLogo: _template.mostrarLogo,
      mostrarColegiatura: _template.mostrarColegiatura,
      mostrarClinica: _template.mostrarClinica,
      mostrarDatosPaciente: _template.mostrarDatosPaciente,
      mostrarFirma: _template.mostrarFirma,
      mostrarSello: _template.mostrarSello,
    );
  }

  Widget _buildEditableBlockCard(String key, PrintBlockDef def, bool isEs) {
    final label = isEs ? def.labelEs : def.labelEn;

    Widget fieldBody;
    switch (key) {
      case 'periodo_reposo':
        final reintegro = DoctorDocumentTypes.calculateReturnDate(
          _reposoInicio,
          _reposoCantidadCtrl.text,
          _reposoUnidad,
        );
        fieldBody = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: _reposoCantidadCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Cantidad' : 'Amount',
                      hintText: 'Ej. 3',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                SizedBox(
                  width: 135,
                  child: DropdownButtonFormField<String>(
                    initialValue: _reposoUnidad,
                    isDense: true,
                    dropdownColor: Colors.white,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      labelText: isEs ? 'Unidad' : 'Unit',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: DoctorDocumentTypes.unidadesReposo
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _reposoUnidad = v);
                    },
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _reposoInicio,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null && mounted) setState(() => _reposoInicio = picked);
                  },
                  icon: const Icon(Icons.event_outlined, size: 15, color: Color(0xFF0369A1)),
                  label: Text(
                    '${isEs ? "Desde" : "From"}: ${DateFormat('dd/MM/yyyy').format(_reposoInicio)}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                ),
              ],
            ),
            if (reintegro != null) ...[
              const SizedBox(height: 6),
              Text(
                '${isEs ? "Reintegro estimado" : "Estimated return"}: ${DateFormat('dd/MM/yyyy').format(reintegro)} (${DoctorDocumentTypes.formatReposoDuration(_reposoCantidadCtrl.text, _reposoUnidad, isEs: isEs)})',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
              ),
            ],
          ],
        );
        break;
      case 'diagnostico':
        fieldBody = _paperTextField(_diagCtrl, hint: isEs ? 'Escribe el diagnóstico clínico...' : 'Enter clinical diagnosis...', maxLines: 2);
        break;
      case 'medicamentos':
        fieldBody = _paperTextField(_medsCtrl, hint: isEs ? 'Ej: Losartán 50 mg — 1 tableta cada 12 horas...' : 'Enter medications and dosage...', maxLines: 4);
        break;
      case 'duracion':
        fieldBody = _paperTextField(_duracionCtrl, hint: isEs ? 'Ej: 30 días / Continuo hasta control' : 'E.g. 14 days / Continuous', maxLines: 1);
        break;
      case 'indicaciones':
        fieldBody = _paperTextField(_indicacionesCtrl, hint: isEs ? 'Pautas, cuidados, signos de alarma o recomendaciones...' : 'General instructions and warnings...', maxLines: 3);
        break;
      case 'destinatario':
        fieldBody = _paperTextField(_destinatarioCtrl, hint: isEs ? 'Ej: A quien pueda interesar / Cardiología / Seguro...' : 'Addressed to / Target specialist...', maxLines: 1);
        break;
      case 'asistencia':
        fieldBody = _paperTextField(_asistenciaCtrl, hint: isEs ? 'Detalle de asistencia y motivo de consulta...' : 'Attendance details and visit reason...', maxLines: 3);
        break;
      case 'motivo':
        fieldBody = _paperTextField(_motivoCtrl, hint: isEs ? 'Motivo principal de consulta o referencia...' : 'Chief complaint or referral reason...', maxLines: 2);
        break;
      case 'antecedentes':
        fieldBody = _paperTextField(_antecedentesCtrl, hint: isEs ? 'Antecedentes personales, patológicos o quirúrgicos...' : 'Relevant clinical history...', maxLines: 2);
        break;
      case 'examen_fisico':
        fieldBody = _paperTextField(_examenCtrl, hint: isEs ? 'Hallazgos al examen físico y signos vitales...' : 'Physical exam findings and vitals...', maxLines: 3);
        break;
      case 'estudios':
        fieldBody = _paperTextField(_estudiosCtrl, hint: isEs ? 'Estudios solicitados o resultados paraclínicos...' : 'Ordered studies or diagnostic findings...', maxLines: 3);
        break;
      case 'plan':
        fieldBody = Column(
          children: [
            _paperTextField(_medsCtrl, hint: isEs ? 'Plan terapéutico / Medicación indicada...' : 'Treatment plan / Medications...', maxLines: 3),
            const SizedBox(height: 6),
            _paperTextField(_indicacionesCtrl, hint: isEs ? 'Conducta adicional / Seguimiento...' : 'Additional plan / Follow-up...', maxLines: 2),
          ],
        );
        break;
      case 'resumen':
      case 'observaciones':
      default:
        fieldBody = _paperTextField(_observacionesCtrl, hint: isEs ? 'Pronóstico, observaciones para seguro o notas clínicas...' : 'Prognosis, insurance notes, or remarks...', maxLines: 3);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Color(0xFF0369A1),
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _template.bloquesVisibles[key] = false),
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.visibility_off_outlined, size: 15, color: Color(0xFF94A3B8)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          fieldBody,
        ],
      ),
    );
  }

  Widget _paperTextField(TextEditingController ctrl, {required String hint, int maxLines = 2}) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      minLines: 1,
      style: const TextStyle(fontSize: 12.8, color: Color(0xFF0F172A), height: 1.4),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFF0369A1), width: 1.3),
        ),
      ),
    );
  }

  Widget _buildTemplateCustomizer(FlutterFlowTheme theme, bool isEs) {
    final catalog = {for (final d in DoctorDocumentTemplate.blockCatalogFor(_tipoDoc)) d.key: d};

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 17, color: theme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Personaliza qué aparece y en qué orden (${DoctorDocumentTypes.shortLabel(_tipoDoc, isEs: true)})'
                      : 'Customize visible sections & order (${DoctorDocumentTypes.shortLabel(_tipoDoc, isEs: false)})',
                  style: theme.labelLg,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _guardandoPlantilla ? null : _guardarComoPlantilla,
                icon: _guardandoPlantilla
                    ? SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: theme.onPrimary))
                    : const Icon(Icons.bookmark_added_outlined, size: 15),
                label: Text(isEs ? 'Guardar como plantilla' : 'Save as template', style: const TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.secondary,
                  foregroundColor: theme.onSecondary,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _toggleChip(theme, isEs ? 'Logo' : 'Logo', _template.mostrarLogo, (v) => setState(() => _template.mostrarLogo = v)),
              _toggleChip(theme, isEs ? 'Colegiatura' : 'License', _template.mostrarColegiatura, (v) => setState(() => _template.mostrarColegiatura = v)),
              _toggleChip(theme, isEs ? 'Clínica' : 'Clinic', _template.mostrarClinica, (v) => setState(() => _template.mostrarClinica = v)),
              _toggleChip(theme, isEs ? 'Datos paciente' : 'Patient info', _template.mostrarDatosPaciente, (v) => setState(() => _template.mostrarDatosPaciente = v)),
              _toggleChip(theme, isEs ? 'Fecha validez' : 'Expiry date', _template.mostrarFechaValidez, (v) => setState(() => _template.mostrarFechaValidez = v)),
              _toggleChip(theme, isEs ? 'Firma digital' : 'Signature', _template.mostrarFirma, (v) => setState(() => _template.mostrarFirma = v)),
              _toggleChip(theme, isEs ? 'Sello' : 'Stamp', _template.mostrarSello, (v) => setState(() => _template.mostrarSello = v)),
            ],
          ),
          if (!_template.usarTextoLibre) ...[
            const SizedBox(height: 10),
            Text(
              isEs ? 'Bloques del cuerpo (activa/desactiva o cambia el orden):' : 'Body blocks (toggle or reorder):',
              style: theme.labelSm,
            ),
            const SizedBox(height: 6),
            ...List.generate(_template.ordenBloques.length, (i) {
              final key = _template.ordenBloques[i];
              final def = catalog[key];
              if (def == null) return const SizedBox.shrink();
              final enabled = _template.bloquesVisibles[key] == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: enabled,
                        activeColor: theme.primary,
                        onChanged: (v) => setState(() => _template.bloquesVisibles[key] = v ?? false),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(isEs ? def.labelEs : def.labelEn, style: theme.bodySm.copyWith(color: theme.primaryText)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      icon: Icon(Icons.arrow_upward_rounded, color: i > 0 ? theme.primaryText : theme.secondaryText.withValues(alpha: 0.3)),
                      onPressed: i > 0
                          ? () => setState(() {
                                final item = _template.ordenBloques.removeAt(i);
                                _template.ordenBloques.insert(i - 1, item);
                              })
                          : null,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      icon: Icon(
                        Icons.arrow_downward_rounded,
                        color: i < _template.ordenBloques.length - 1 ? theme.primaryText : theme.secondaryText.withValues(alpha: 0.3),
                      ),
                      onPressed: i < _template.ordenBloques.length - 1
                          ? () => setState(() {
                                final item = _template.ordenBloques.removeAt(i);
                                _template.ordenBloques.insert(i + 1, item);
                              })
                          : null,
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 6),
          TextField(
            controller: _pieCtrl,
            style: theme.bodySm.copyWith(color: theme.primaryText),
            decoration: InputDecoration(
              labelText: isEs ? 'Pie de página personalizado (opcional)' : 'Custom footer note (optional)',
              hintText: isEs ? 'Ej: Consultorio 304 · Tel: 0212-9451120 · Cita previa' : 'E.g. Office 304 · Phone...',
              isDense: true,
              filled: true,
              fillColor: theme.cardSurface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleChip(FlutterFlowTheme theme, String label, bool selected, ValueChanged<bool> onChanged) {
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: 11.5, color: selected ? theme.onPrimaryContainer : theme.secondaryText)),
      selected: selected,
      selectedColor: theme.primaryContainer,
      checkmarkColor: theme.onPrimaryContainer,
      backgroundColor: theme.cardSurface,
      side: BorderSide(color: selected ? theme.primary : theme.borderColor),
      visualDensity: VisualDensity.compact,
      onSelected: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final fechaStr = DateFormat('dd/MM/yyyy').format(widget.fecha.toLocal());
    final folioStr = 'DOC-${widget.fecha.millisecondsSinceEpoch.toString().substring(7)}';
    final catalog = {for (final d in DoctorDocumentTemplate.blockCatalogFor(_tipoDoc)) d.key: d};

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 780),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barra superior de controles
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                border: Border(bottom: BorderSide(color: theme.borderColor)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.print_rounded, color: theme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isEs ? 'Editor e Impresión de Documentos Médicos' : 'Medical Document Editor & Print Studio',
                          style: theme.titleMd,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Selector de los 6 tipos de documento separados
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: DoctorDocumentTypes.all.map((t) {
                        final active = _tipoDoc == t;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              DoctorDocumentTypes.shortLabel(t, isEs: isEs),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                color: active ? theme.onPrimary : theme.primaryText,
                              ),
                            ),
                            selected: active,
                            selectedColor: theme.primary,
                            backgroundColor: theme.cardSurface,
                            side: BorderSide(color: active ? theme.primary : theme.borderColor),
                            onSelected: (_) => _cambiarTipoDocumento(t),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Controles de formato: Por Bloques / Texto Completo + A4/A5 + Personalizar bloques
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment<bool>(
                            value: false,
                            icon: const Icon(Icons.view_agenda_outlined, size: 15),
                            label: Text(isEs ? 'Por Bloques' : 'By Blocks', style: const TextStyle(fontSize: 12)),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            icon: const Icon(Icons.article_outlined, size: 15),
                            label: Text(isEs ? 'Texto Completo' : 'Full Text', style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                        selected: {_template.usarTextoLibre},
                        onSelectionChanged: (s) {
                          final toFreeText = s.first;
                          setState(() {
                            _template.usarTextoLibre = toFreeText;
                            if (toFreeText) {
                              // Sincroniza limpiamente desde los bloques visibles SIN duplicar
                              _textoLibreCtrl.text = _composeFreeTextFromBlocks(isEs: isEs);
                            }
                          });
                        },
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: WidgetStateProperty.resolveWith((states) =>
                              states.contains(WidgetState.selected) ? theme.primaryContainer : theme.cardSurface),
                        ),
                      ),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(value: false, label: Text('A4', style: TextStyle(fontSize: 12))),
                          ButtonSegment<bool>(value: true, label: Text('A5', style: TextStyle(fontSize: 12))),
                        ],
                        selected: {_template.esMediaHoja},
                        onSelectionChanged: (s) => setState(() => _template.esMediaHoja = s.first),
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: WidgetStateProperty.resolveWith((states) =>
                              states.contains(WidgetState.selected) ? theme.primaryContainer : theme.cardSurface),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _mostrarConfigBloques = !_mostrarConfigBloques),
                        icon: Icon(_mostrarConfigBloques ? Icons.expand_less_rounded : Icons.tune_rounded, size: 16),
                        label: Text(isEs ? 'Plantilla y bloques' : 'Template & blocks', style: const TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.primary,
                          side: BorderSide(color: _mostrarConfigBloques ? theme.primary : theme.borderColor),
                          backgroundColor: _mostrarConfigBloques ? theme.primaryContainer.withValues(alpha: 0.4) : theme.cardSurface,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Contenido scrollable: Personalizador opcional + Hoja médica editable
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (_mostrarConfigBloques) _buildTemplateCustomizer(theme, isEs),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        width: _template.esMediaHoja ? 520 : double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Encabezado oficial del médico
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_template.mostrarLogo) ...[
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE7F2FF),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: (_doctorLogoUrl != null && _doctorLogoUrl!.isNotEmpty)
                                        ? Image.network(
                                            _doctorLogoUrl!,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) => const Icon(Icons.medical_services_rounded, color: Color(0xFF0369A1), size: 28),
                                          )
                                        : const Icon(Icons.medical_services_rounded, color: Color(0xFF0369A1), size: 28),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _doctorNombre,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      if (_doctorEspecialidad?.isNotEmpty ?? false)
                                        Text(
                                          _doctorEspecialidad!,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0369A1)),
                                        ),
                                      if (_template.mostrarColegiatura && (_doctorColegiatura?.isNotEmpty ?? false))
                                        Text(
                                          'M.P.P.S / Colegiatura: $_doctorColegiatura',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                                        ),
                                      if (_template.mostrarClinica && (_doctorClinica?.isNotEmpty ?? false))
                                        Text(
                                          _doctorClinica!,
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
                                        ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('Folio: $folioStr', style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                                    Text(
                                      '${isEs ? "Emisión" : "Date"}: $fechaStr',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                                    ),
                                    if (_template.mostrarFechaValidez) ...[
                                      const SizedBox(height: 4),
                                      InkWell(
                                        onTap: () async {
                                          final picked = await showDatePicker(
                                            context: context,
                                            initialDate: _fechaValidez ?? widget.fecha.add(const Duration(days: 30)),
                                            firstDate: DateTime(2020),
                                            lastDate: DateTime.now().add(const Duration(days: 730)),
                                          );
                                          if (picked != null && mounted) setState(() => _fechaValidez = picked);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFFBEB),
                                            borderRadius: BorderRadius.circular(5),
                                            border: Border.all(color: const Color(0xFFFCD34D)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _fechaValidez != null
                                                    ? '${isEs ? "Válido hasta" : "Valid until"}: ${DateFormat('dd/MM/yyyy').format(_fechaValidez!)}'
                                                    : (isEs ? '+ Fecha de validez' : '+ Expiry date'),
                                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                                              ),
                                              if (_fechaValidez != null) ...[
                                                const SizedBox(width: 4),
                                                InkWell(
                                                  onTap: () => setState(() => _fechaValidez = null),
                                                  child: const Icon(Icons.close, size: 12, color: Color(0xFF92400E)),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 22, thickness: 1.5, color: Color(0xFF0369A1)),

                            // Título oficial del documento
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE7F2FF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  DoctorDocumentTypes.title(_tipoDoc, isEs: isEs),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                    color: const Color(0xFF003352),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Caja editable de datos del paciente
                            if (_template.mostrarDatosPaciente) ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: _paperTextField(
                                        _pacienteNombreCtrl,
                                        hint: isEs ? 'Nombre del paciente' : 'Patient name',
                                        maxLines: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: _paperTextField(
                                        _pacienteIdCtrl,
                                        hint: isEs ? 'C.I. / ID' : 'National ID',
                                        maxLines: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // CUERPO EDITABLE: Por Bloques vs Texto Completo (100% excluyentes, cero repetición!)
                            if (_template.usarTextoLibre)
                              TextField(
                                controller: _textoLibreCtrl,
                                maxLines: 14,
                                minLines: 8,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), height: 1.5),
                                decoration: InputDecoration(
                                  hintText: isEs
                                      ? 'Escribe o edita aquí el texto completo del documento tal como deseas imprimirlo...'
                                      : 'Write or edit the full document text exactly as you want to print it...',
                                  filled: true,
                                  fillColor: const Color(0xFFF8FAFC),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                ),
                              )
                            else
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ..._template.ordenBloques
                                      .where((k) => _template.bloquesVisibles[k] == true && catalog.containsKey(k))
                                      .map((k) => _buildEditableBlockCard(k, catalog[k]!, isEs)),
                                  if (_template.ordenBloques.every((k) => _template.bloquesVisibles[k] != true))
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Text(
                                        isEs
                                            ? 'Activa al menos un bloque en "Plantilla y bloques".'
                                            : 'Enable at least one block under "Template & blocks".',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Color(0xFF64748B)),
                                      ),
                                    ),
                                ],
                              ),

                            const SizedBox(height: 20),
                            const Divider(color: Color(0xFFCBD5E1)),
                            const SizedBox(height: 8),

                            // Pie con firma digital y sello en vivo
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Text(
                                    _pieCtrl.text.trim().isNotEmpty
                                        ? _pieCtrl.text.trim()
                                        : (isEs
                                            ? 'Documento médico emitido electrónicamente.'
                                            : 'Electronically issued medical document.'),
                                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                                  ),
                                ),
                                if (_template.mostrarSello && (_doctorSelloUrl?.isNotEmpty ?? false)) ...[
                                  const SizedBox(width: 10),
                                  Image.network(
                                    _doctorSelloUrl!,
                                    height: 54,
                                    width: 78,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ],
                                if (_template.mostrarFirma) ...[
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 170,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_doctorFirmaUrl?.isNotEmpty ?? false)
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 4),
                                            child: Image.network(
                                              _doctorFirmaUrl!,
                                              height: 44,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, __, ___) => const SizedBox(height: 24),
                                            ),
                                          )
                                        else
                                          const SizedBox(height: 26),
                                        Container(height: 1, color: const Color(0xFF334155)),
                                        const SizedBox(height: 4),
                                        Text(
                                          _doctorNombre,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                        ),
                                        Text(
                                          isEs ? 'Firma y Sello Profesional' : 'Signature & Stamp',
                                          style: const TextStyle(fontSize: 9.5, color: Color(0xFF64748B)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Barra inferior de acciones
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(17)),
                border: Border(top: BorderSide(color: theme.borderColor)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final texto = _template.usarTextoLibre
                          ? _textoLibreCtrl.text.trim()
                          : _composeFreeTextFromBlocks(isEs: isEs);
                      await Clipboard.setData(ClipboardData(text: texto));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isEs ? 'Texto copiado al portapapeles.' : 'Copied to clipboard.'),
                            backgroundColor: theme.secondary,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(isEs ? 'Copiar texto' : 'Copy text'),
                  ),
                  if (_puedeGuardarEnHistoria)
                    OutlinedButton.icon(
                      onPressed: _guardandoHistoria ? null : () => _guardarEnHistoria(),
                      icon: _guardandoHistoria
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.save_outlined, size: 16),
                      label: Text(isEs ? 'Guardar en historia' : 'Save to chart'),
                    ),
                  ElevatedButton.icon(
                    onPressed: _ejecutarImpresion,
                    icon: const Icon(Icons.print_rounded, size: 17),
                    label: Text(isEs ? 'Imprimir / Guardar PDF' : 'Print / Save PDF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
