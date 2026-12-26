import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/appointment_sync_service.dart';
import '../../../services/citas_service.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/doctor_consultation_draft_service.dart';
import '../../../services/doctor_print_template_service.dart';
import '../../../services/doctor_studies_service.dart';
import '../../../services/doctor_subscription_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../../services/queue_schedule_service.dart';
import '../../../services/signos_vitales_service.dart';
import '../../components/medical_exam_viewer_dialog.dart';
import '../../doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';
import '../../doctor_agenda_panel/dialogs/schedule_control_dialog.dart';

/// Pestaña 1: Consulta Actual (Atención de Hoy).
/// Permite redactar la evolución médica, registrar seguimiento horario de signos vitales,
/// emitir cualquiera de los 6 documentos médicos con vista previa editable, agregar
/// estudios con recálculo automático de la agenda, subir resultados y guardar borrador.
class ConsultationActiveTab extends StatefulWidget {
  final String idDoctor;
  final CitasRow cita;
  final UsuariosRow? paciente;
  final VoidCallback onConsultaFinalizada;

  const ConsultationActiveTab({
    super.key,
    required this.idDoctor,
    required this.cita,
    required this.paciente,
    required this.onConsultaFinalizada,
  });

  @override
  State<ConsultationActiveTab> createState() => _ConsultationActiveTabState();
}

class _ConsultationActiveTabState extends State<ConsultationActiveTab>
    with AutomaticKeepAliveClientMixin {
  final _motivoCtrl = TextEditingController();
  final _evolucionCtrl = TextEditingController();
  final _diagnosticoCtrl = TextEditingController();
  final _tratamientoCtrl = TextEditingController();
  final _textoCompletoCtrl = TextEditingController();
  final _medicamentosCtrl = TextEditingController();
  final _tiempoTratamientoCtrl = TextEditingController();
  final _diasReposoCtrl = TextEditingController();
  final _destinatarioCtrl = TextEditingController();
  final _observacionesDocCtrl = TextEditingController();
  final _paCtrl = TextEditingController();
  final _fcCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _spo2Ctrl = TextEditingController();
  final _frCtrl = TextEditingController();
  final _glucemiaCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController();
  final _tallaCtrl = TextEditingController();

  // Alertas clínicas fijas del paciente
  String _tipoSangre = '';
  String _alergias = '';
  String _antecedentes = '';

  // Estado del documento médico
  DateTime? _fechaValidez;
  String _reposoUnidad = 'días';
  late DateTime _reposoInicio;

  // Catálogo de estudios (con duración) y seguimiento horario de vitales
  DoctoresRow? _doctorInfo;
  String? _doctorNombre;
  List<DoctorEstudioConfig> _estudiosConfigDoctor = [];
  List<String> _estudiosSeleccionados = [];
  List<Map<String, dynamic>> _examenesSubidos = [];
  List<VitalSignReading> _tomasVitales = [];
  int? _duracionEstimadaMin;

  bool _esConsultaYaFinalizada = false;
  bool _isLoading = true;
  bool _isSavingDraft = false;
  bool _isFinalizing = false;
  bool _subiendoArchivo = false;
  bool _recalculandoCola = false;
  bool _mostrarEstudios = false;
  bool _modoTextoCompleto = false;
  bool _mostrarDocumentos = true;
  String _tipoDocumento = DoctorDocumentTypes.receta;
  Timer? _autoSaveTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _esConsultaYaFinalizada = CitaEstadoHelper.esFinalizada(widget.cita.estado);
    _reposoInicio = widget.cita.fechaHora?.toLocal() ?? DateTime.now();
    _duracionEstimadaMin = widget.cita.duracionMinutos;
    _inicializarDatos();
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _motivoCtrl,
      _evolucionCtrl,
      _diagnosticoCtrl,
      _tratamientoCtrl,
      _textoCompletoCtrl,
      _medicamentosCtrl,
      _tiempoTratamientoCtrl,
      _diasReposoCtrl,
      _destinatarioCtrl,
      _observacionesDocCtrl,
      _paCtrl,
      _fcCtrl,
      _tempCtrl,
      _spo2Ctrl,
      _frCtrl,
      _glucemiaCtrl,
      _pesoCtrl,
      _tallaCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ({double valor, String categoria, Color color})? _calcularImc() {
    final peso = double.tryParse(_pesoCtrl.text.trim().replaceAll(',', '.'));
    final tallaRaw =
        double.tryParse(_tallaCtrl.text.trim().replaceAll(',', '.'));
    if (peso == null || tallaRaw == null || peso <= 0 || tallaRaw <= 0) {
      return null;
    }
    final metros = tallaRaw > 3.0 ? tallaRaw / 100.0 : tallaRaw;
    if (metros <= 0.3 || metros > 2.6) return null;
    final imc = peso / (metros * metros);
    if (imc < 18.5) {
      return (valor: imc, categoria: 'Bajo peso', color: const Color(0xFF0284C7));
    } else if (imc < 25.0) {
      return (valor: imc, categoria: 'Normal', color: const Color(0xFF059669));
    } else if (imc < 30.0) {
      return (valor: imc, categoria: 'Sobrepeso', color: const Color(0xFF6366F1));
    }
    return (valor: imc, categoria: 'Obesidad', color: const Color(0xFFE11D48));
  }

  String _construirCadenaVitales() {
    final imc = _calcularImc();
    final parts = <String>[
      if (_paCtrl.text.trim().isNotEmpty) 'PA: ${_paCtrl.text.trim()}',
      if (_fcCtrl.text.trim().isNotEmpty) 'FC: ${_fcCtrl.text.trim()}',
      if (_tempCtrl.text.trim().isNotEmpty) 'T: ${_tempCtrl.text.trim()}',
      if (_spo2Ctrl.text.trim().isNotEmpty) 'SpO2: ${_spo2Ctrl.text.trim()}',
      if (_frCtrl.text.trim().isNotEmpty) 'FR: ${_frCtrl.text.trim()}',
      if (_glucemiaCtrl.text.trim().isNotEmpty)
        'Gluc: ${_glucemiaCtrl.text.trim()}',
      if (_pesoCtrl.text.trim().isNotEmpty) 'Peso: ${_pesoCtrl.text.trim()} kg',
      if (_tallaCtrl.text.trim().isNotEmpty)
        'Talla: ${_tallaCtrl.text.trim()} cm',
      if (imc != null) 'IMC: ${imc.valor.toStringAsFixed(1)} (${imc.categoria})',
    ];
    return parts.join(' | ');
  }

  void _programarAutoGuardado() {
    if (_isLoading ||
        _isFinalizing ||
        _esConsultaYaFinalizada ||
        DoctorSubscriptionService.instance.isReadOnly) {
      return;
    }
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), () {
      if (mounted &&
          !_isFinalizing &&
          !_esConsultaYaFinalizada &&
          !DoctorSubscriptionService.instance.isReadOnly) {
        _guardarBorradorManual(mostrarSnack: false);
      }
    });
  }

  void _restaurarSignosVitales(
    ConsultaBorrador? borrador,
    HistoriasClinicasRow? historiaExistente,
  ) {
    if (borrador != null) {
      if (borrador.peso.isNotEmpty) _pesoCtrl.text = borrador.peso;
      if (borrador.talla.isNotEmpty) _tallaCtrl.text = borrador.talla;
      if (borrador.frecuenciaRespiratoria.isNotEmpty) {
        _frCtrl.text = borrador.frecuenciaRespiratoria;
      }
    }
    final signosBorrador = borrador?.signosVitales;
    if (signosBorrador != null && signosBorrador.isNotEmpty) {
      for (final p in signosBorrador.split('|')) {
        final t = p.trim();
        if (t.startsWith('PA:')) _paCtrl.text = t.replaceFirst('PA:', '').trim();
        if (t.startsWith('FC:')) _fcCtrl.text = t.replaceFirst('FC:', '').trim();
        if (t.startsWith('T:')) _tempCtrl.text = t.replaceFirst('T:', '').trim();
        if (t.startsWith('SpO2:')) {
          _spo2Ctrl.text = t.replaceFirst('SpO2:', '').trim();
        }
        if (t.startsWith('FR:') && _frCtrl.text.isEmpty) {
          _frCtrl.text = t.replaceFirst('FR:', '').trim();
        }
        if (t.startsWith('Gluc:') && _glucemiaCtrl.text.isEmpty) {
          _glucemiaCtrl.text = t.replaceFirst('Gluc:', '').trim();
        }
        if (t.startsWith('Peso:') && _pesoCtrl.text.isEmpty) {
          _pesoCtrl.text = t.replaceFirst('Peso:', '').replaceAll('kg', '').trim();
        }
        if (t.startsWith('Talla:') && _tallaCtrl.text.isEmpty) {
          _tallaCtrl.text =
              t.replaceFirst('Talla:', '').replaceAll('cm', '').trim();
        }
      }
      return;
    }

    final rawSignos = historiaExistente?.signosVitales ?? widget.cita.signosVitales;
    if (rawSignos is Map) {
      _paCtrl.text = rawSignos['pa']?.toString() ?? '';
      _fcCtrl.text = rawSignos['fc']?.toString() ?? '';
      _tempCtrl.text = rawSignos['temp']?.toString() ?? '';
      _spo2Ctrl.text = rawSignos['spo2']?.toString() ?? '';
      _frCtrl.text = rawSignos['fr']?.toString() ?? '';
      _glucemiaCtrl.text = rawSignos['glucemia']?.toString() ?? '';
      _pesoCtrl.text = rawSignos['peso']?.toString() ?? '';
      _tallaCtrl.text = rawSignos['talla']?.toString() ?? '';
      return;
    }
    final notas = widget.cita.notasMedicas;
    if (notas != null && notas.trim().startsWith('{')) {
      try {
        final d = jsonDecode(notas);
        if (d is Map) {
          _paCtrl.text = d['pa']?.toString() ?? '';
          _fcCtrl.text = d['fc']?.toString() ?? '';
          _tempCtrl.text = d['temp']?.toString() ?? '';
          _spo2Ctrl.text = d['spo2']?.toString() ?? '';
          _frCtrl.text = d['fr']?.toString() ?? '';
          _glucemiaCtrl.text = d['glucemia']?.toString() ?? '';
          _pesoCtrl.text = d['peso']?.toString() ?? '';
          _tallaCtrl.text = d['talla']?.toString() ?? '';
        }
      } catch (_) {}
    }
  }

  Future<void> _cargarAlertasPaciente() async {
    _tipoSangre = widget.paciente?.data['tipo_sangre']?.toString().trim() ?? '';
    _alergias = widget.paciente?.data['alergias']?.toString().trim() ?? '';
    _antecedentes =
        widget.paciente?.data['antecedentes']?.toString().trim() ?? '';
    final pacId = widget.cita.idPaciente ?? widget.paciente?.id;
    if (pacId == null || pacId.isEmpty) return;
    try {
      final row = await DualDatabaseConfig.instance.doctorClient
          .from('pacientes')
          .select('tipo_sangre, alergias, antecedentes')
          .eq('id', pacId)
          .maybeSingle();
      if (row != null) {
        final ts = row['tipo_sangre']?.toString().trim();
        final al = row['alergias']?.toString().trim();
        final ant = row['antecedentes']?.toString().trim();
        if (ts != null && ts.isNotEmpty) _tipoSangre = ts;
        if (al != null && al.isNotEmpty) _alergias = al;
        if (ant != null && ant.isNotEmpty) _antecedentes = ant;
      }
    } catch (_) {}
  }

  Future<void> _editarAlertasPaciente() async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }
    final pacId = widget.cita.idPaciente ?? widget.paciente?.id;
    if (pacId == null || pacId.isEmpty) return;

    final alergiasCtrl = TextEditingController(text: _alergias);
    final antecedentesCtrl = TextEditingController(text: _antecedentes);
    String sangreSel = _tipoSangre;
    bool guardando = false;

    const tiposSangre = ['', 'O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
    if (!tiposSangre.contains(sangreSel)) sangreSel = '';

    final dlgTheme = FlutterFlowTheme.of(context);
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: dlgTheme.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: dlgTheme.borderColor),
          ),
          title: Row(
            children: [
              Icon(Icons.health_and_safety_rounded, color: dlgTheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Alergias y antecedentes',
                  style: dlgTheme.headlineMd,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: sangreSel,
                  decoration: const InputDecoration(
                    labelText: 'Grupo Sanguíneo',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: tiposSangre
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.isEmpty ? 'No especificado' : t),
                          ))
                      .toList(),
                  onChanged: (v) => setDlgState(() => sangreSel = v ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: alergiasCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alergias conocidas (medicamentos / alimentos)',
                    hintText: 'Ej. Penicilina, AINES, látex...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: antecedentesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText:
                        'Antecedentes Patológicos / Crónicos / Quirúrgicos',
                    hintText:
                        'Ej. HTA controlada, Diabetes tipo 2, Apendicectomía...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: guardando ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: guardando
                  ? null
                  : () async {
                      setDlgState(() => guardando = true);
                      try {
                        final payload = {
                          'tipo_sangre': sangreSel.isEmpty ? null : sangreSel,
                          'alergias': alergiasCtrl.text.trim().isEmpty
                              ? null
                              : alergiasCtrl.text.trim(),
                          'antecedentes': antecedentesCtrl.text.trim().isEmpty
                              ? null
                              : antecedentesCtrl.text.trim(),
                        };
                        await DualDatabaseConfig.instance.doctorClient
                            .from('pacientes')
                            .update(payload)
                            .eq('id', pacId);
                        if (mounted) {
                          setState(() {
                            _tipoSangre = sangreSel;
                            _alergias = alergiasCtrl.text.trim();
                            _antecedentes = antecedentesCtrl.text.trim();
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setDlgState(() => guardando = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('No se pudieron guardar las alertas: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: dlgTheme.primary,
                foregroundColor: dlgTheme.onPrimary,
              ),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _inicializarDatos() async {
    setState(() => _isLoading = true);
    await DoctorSubscriptionService.instance
        .verificarEstadoDoctor(idDoctor: widget.idDoctor);
    await _cargarAlertasPaciente();

    // Perfil del doctor para previsualización/impresión real
    try {
      final docRows = await DoctoresTable().queryRows(
        queryFn: (q) => q.eq('id', widget.idDoctor).limit(1),
      );
      if (docRows.isNotEmpty) _doctorInfo = docRows.first;
      final usrRows = await UsuariosTable().queryRows(
        queryFn: (q) => q.eq('id', widget.idDoctor).limit(1),
      );
      if (usrRows.isNotEmpty) _doctorNombre = usrRows.first.nombre;
    } catch (_) {}

    // Catálogo de estudios conservando la duración configurada de cada uno
    final configs = await DoctorStudiesService.instance
        .obtenerEstudiosConfigurados(widget.idDoctor);
    final activos = configs.where((c) => c.activo).toList();
    _estudiosConfigDoctor = activos.isNotEmpty
        ? activos
        : [
            DoctorEstudioConfig(
                id: 'def_1',
                titulo: 'Hemograma Completo',
                categoria: 'Laboratorio',
                duracionMinutos: 15),
            DoctorEstudioConfig(
                id: 'def_2',
                titulo: 'Perfil Lipídico',
                categoria: 'Laboratorio',
                duracionMinutos: 15),
            DoctorEstudioConfig(
                id: 'def_3',
                titulo: 'Química Sanguínea',
                categoria: 'Laboratorio',
                duracionMinutos: 15),
            DoctorEstudioConfig(
                id: 'def_4',
                titulo: 'Ecografía Abdominal',
                categoria: 'Imagenología',
                duracionMinutos: 25),
            DoctorEstudioConfig(
                id: 'def_5',
                titulo: 'Radiografía de Tórax',
                categoria: 'Imagenología',
                duracionMinutos: 20),
            DoctorEstudioConfig(
                id: 'def_6',
                titulo: 'Electrocardiograma (ECG)',
                categoria: 'Cardiología',
                duracionMinutos: 20),
          ];

    // Cargar historia clínica ya registrada para esta cita (si existe)
    final historiaExistente =
        await ClinicalHistoryService().obtenerHistoriaPorCita(widget.cita.id);
    final borrador = _esConsultaYaFinalizada
        ? null
        : await DoctorConsultationDraftService.instance
            .obtenerBorrador(widget.cita.id);

    if (borrador != null && borrador.tieneContenido) {
      _motivoCtrl.text = borrador.motivo;
      _evolucionCtrl.text = borrador.evolucion;
      _diagnosticoCtrl.text = borrador.diagnostico;
      _tratamientoCtrl.text = borrador.tratamiento;
      _textoCompletoCtrl.text = borrador.textoCompleto;
      _medicamentosCtrl.text = borrador.medicamentos;
      _tiempoTratamientoCtrl.text = borrador.tiempoTratamiento;
      _diasReposoCtrl.text = borrador.diasReposo;
      if (DoctorDocumentTypes.unidadesReposo.contains(borrador.reposoUnidad)) {
        _reposoUnidad = borrador.reposoUnidad;
      }
      _destinatarioCtrl.text = borrador.destinatario;
      _observacionesDocCtrl.text = borrador.observacionesDoc;
      _modoTextoCompleto = borrador.modoTextoCompleto;
      _tipoDocumento = DoctorDocumentTypes.all.contains(borrador.tipoDocumento)
          ? borrador.tipoDocumento
          : DoctorDocumentTypes.receta;
      if (borrador.fechaValidez != null && borrador.fechaValidez!.isNotEmpty) {
        _fechaValidez = DateTime.tryParse(borrador.fechaValidez!)?.toLocal();
      }
      _estudiosSeleccionados = List.from(borrador.estudiosSeleccionados);
      _examenesSubidos = List.from(borrador.examenesSubidos);
    } else if (historiaExistente != null) {
      final extras = historiaExistente.datosHistoriaJson is Map
          ? Map<String, dynamic>.from(historiaExistente.datosHistoriaJson as Map)
          : <String, dynamic>{};
      _motivoCtrl.text =
          historiaExistente.motivoConsulta ?? widget.cita.motivo ?? '';
      _evolucionCtrl.text = historiaExistente.sintomas ?? '';
      _diagnosticoCtrl.text = historiaExistente.diagnostico ?? '';
      _tratamientoCtrl.text = historiaExistente.tratamiento ?? '';
      _modoTextoCompleto = extras['modo_texto_completo'] == true;
      if (_modoTextoCompleto) {
        _textoCompletoCtrl.text = historiaExistente.sintomas ?? '';
      }
      if (extras['tipo_documento'] != null &&
          DoctorDocumentTypes.all
              .contains(extras['tipo_documento'].toString())) {
        _tipoDocumento = extras['tipo_documento'].toString();
      }
      _medicamentosCtrl.text = extras['medicamentos']?.toString() ?? '';
      _tiempoTratamientoCtrl.text =
          extras['tiempo_tratamiento']?.toString() ?? '';
      _diasReposoCtrl.text = extras['dias_reposo']?.toString() ?? '';
      if (extras['reposo_unidad'] != null &&
          DoctorDocumentTypes.unidadesReposo
              .contains(extras['reposo_unidad'].toString())) {
        _reposoUnidad = extras['reposo_unidad'].toString();
      }
      _destinatarioCtrl.text = extras['destinatario']?.toString() ?? '';
      _observacionesDocCtrl.text =
          extras['observaciones_doc']?.toString() ?? '';
      if (extras['valido_hasta'] != null) {
        _fechaValidez =
            DateTime.tryParse(extras['valido_hasta'].toString())?.toLocal();
      }
      if (extras['estudios_solicitados'] is List) {
        _estudiosSeleccionados = (extras['estudios_solicitados'] as List)
            .map((e) => e.toString())
            .toList();
      }
    } else {
      _motivoCtrl.text = widget.cita.motivo ?? 'Consulta Médica';
    }

    // Restaurar estudios aplicados directamente en la cita (si se agregaron desde la agenda)
    if (widget.cita.estudiosAplicadosJson is List) {
      for (final item in (widget.cita.estudiosAplicadosJson as List)) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty &&
            !_estudiosSeleccionados
                .any((e) => e.toLowerCase() == s.toLowerCase())) {
          _estudiosSeleccionados.add(s);
        }
      }
    }

    _restaurarSignosVitales(borrador, historiaExistente);

    // Cargar seguimiento horario de signos vitales de esta consulta
    try {
      _tomasVitales = await SignosVitalesService.instance.obtenerTomasPorCita(
        idCita: widget.cita.id,
        fallbackCitaSignosJson: widget.cita.signosVitales,
        idPaciente: widget.cita.idPaciente ?? '',
        idDoctor: widget.idDoctor,
      );
    } catch (_) {}

    // Cargar exámenes subidos vinculados a la cita
    try {
      final examenesDb =
          await MedicalExamService().obtenerExamenesPorCita(widget.cita.id);
      for (final ex in examenesDb) {
        if (!_examenesSubidos.any((e) => e['id'] == ex.id)) {
          _examenesSubidos.add({
            'id': ex.id,
            'titulo': ex.titulo ?? 'Estudio',
            'tipo_examen': ex.tipoExamen ?? 'General',
            'archivo_url': ex.archivoUrl ?? '',
            'formato': ex.formato ?? 'pdf',
          });
          if (ex.tipoExamen != null &&
              !_estudiosSeleccionados.any(
                  (e) => e.toLowerCase() == ex.tipoExamen!.toLowerCase())) {
            _estudiosSeleccionados.add(ex.tipoExamen!);
          }
        }
      }
    } catch (_) {}

    for (final c in [
      _motivoCtrl,
      _evolucionCtrl,
      _diagnosticoCtrl,
      _tratamientoCtrl,
      _textoCompletoCtrl,
      _medicamentosCtrl,
      _tiempoTratamientoCtrl,
      _diasReposoCtrl,
      _destinatarioCtrl,
      _observacionesDocCtrl,
      _paCtrl,
      _fcCtrl,
      _tempCtrl,
      _spo2Ctrl,
      _frCtrl,
      _glucemiaCtrl,
      _pesoCtrl,
      _tallaCtrl,
    ]) {
      c.addListener(_programarAutoGuardado);
    }
    _pesoCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _tallaCtrl.addListener(() {
      if (mounted) setState(() {});
    });

    if (mounted) {
      setState(() {
        _mostrarEstudios =
            _estudiosSeleccionados.isNotEmpty || _examenesSubidos.isNotEmpty;
        _isLoading = false;
      });
    }
  }

  Future<void> _guardarBorradorManual({bool mostrarSnack = true}) async {
    if (_esConsultaYaFinalizada) {
      if (mostrarSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Esta consulta ya fue finalizada. Usa "Actualizar historia" para guardar cambios sin alterar su fecha.'),
          ),
        );
      }
      return;
    }
    if (DoctorSubscriptionService.instance.isReadOnly) {
      if (mostrarSnack && mounted) {
        DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      }
      return;
    }
    if (_isSavingDraft || _isFinalizing) return;
    setState(() => _isSavingDraft = true);
    final vitalsStr = _construirCadenaVitales();

    await DoctorConsultationDraftService.instance.guardarBorrador(
      idCita: widget.cita.id,
      idPaciente: widget.cita.idPaciente,
      idDoctor: widget.idDoctor,
      motivo: _motivoCtrl.text.trim(),
      evolucion: _evolucionCtrl.text.trim(),
      diagnostico: _diagnosticoCtrl.text.trim(),
      tratamiento: _tratamientoCtrl.text.trim(),
      signosVitales: vitalsStr,
      estudiosSeleccionados: _estudiosSeleccionados,
      examenesSubidos: _examenesSubidos,
      modoTextoCompleto: _modoTextoCompleto,
      textoCompleto: _textoCompletoCtrl.text.trim(),
      tipoDocumento: _tipoDocumento,
      medicamentos: _medicamentosCtrl.text.trim(),
      tiempoTratamiento: _tiempoTratamientoCtrl.text.trim(),
      diasReposo: _diasReposoCtrl.text.trim(),
      reposoUnidad: _reposoUnidad,
      destinatario: _destinatarioCtrl.text.trim(),
      observacionesDoc: _observacionesDocCtrl.text.trim(),
      peso: _pesoCtrl.text.trim(),
      talla: _tallaCtrl.text.trim(),
      frecuenciaRespiratoria: _frCtrl.text.trim(),
      fechaValidez: _fechaValidez?.toIso8601String(),
    );

    if (mounted) {
      setState(() => _isSavingDraft = false);
      if (mostrarSnack) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text(
              'Borrador guardado. Esta consulta permanece pendiente hasta que la finalices.'),
          backgroundColor: FlutterFlowTheme.of(context).primary,
          duration: const Duration(seconds: 2),
        ));
      }
    }
  }

  /// Sincroniza estudios seleccionados con la tabla `citas`, actualiza duración y empuja citas posteriores.
  Future<void> _sincronizarEstudiosYCascada() async {
    if (_recalculandoCola || DoctorSubscriptionService.instance.isReadOnly) {
      return;
    }
    setState(() => _recalculandoCola = true);
    try {
      final result =
          await QueueScheduleService.instance.sincronizarEstudiosYDuracionCita(
        idDoctor: widget.idDoctor,
        cita: widget.cita,
        titulosEstudiosSeleccionados: _estudiosSeleccionados,
        catalogoDoctor: _estudiosConfigDoctor,
        notificarPacientes: true,
      );
      if (!mounted) return;
      setState(() {
        _duracionEstimadaMin = result.nuevaDuracion;
        _recalculandoCola = false;
      });
      final isEs = context.isEs;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.citasDesplazadas > 0
                ? (isEs
                    ? 'Duración recalculada a ${result.nuevaDuracion} min · Se reajustaron ${result.citasDesplazadas} citas posteriores.'
                    : 'Duration updated to ${result.nuevaDuracion} min · ${result.citasDesplazadas} later appointments shifted.')
                : (isEs
                    ? 'Duración estimada de esta consulta actualizada a ${result.nuevaDuracion} min.'
                    : 'Estimated visit duration updated to ${result.nuevaDuracion} min.'),
          ),
          backgroundColor: FlutterFlowTheme.of(context).secondary,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _recalculandoCola = false);
    }
  }

  /// Abre el modal para registrar una nueva toma horaria de signos vitales con medicamento/nota.
  Future<void> _abrirDialogoTomaHoraria() async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }
    final pacId = widget.cita.idPaciente ?? widget.paciente?.id ?? '';
    if (pacId.isEmpty) return;

    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final pa = TextEditingController(text: _paCtrl.text.trim());
    final fc = TextEditingController(text: _fcCtrl.text.trim());
    final fr = TextEditingController(text: _frCtrl.text.trim());
    final temp = TextEditingController(text: _tempCtrl.text.trim());
    final spo2 = TextEditingController(text: _spo2Ctrl.text.trim());
    final gluc = TextEditingController(text: _glucemiaCtrl.text.trim());
    final nota = TextEditingController();
    TimeOfDay horaSel = TimeOfDay.now();
    bool guardando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) => AlertDialog(
          backgroundColor: theme.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Row(
            children: [
              Icon(Icons.schedule_rounded, color: theme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Registrar toma horaria de vitales'
                      : 'Log hourly vital signs reading',
                  style: theme.headlineMd,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEs
                        ? 'Registra múltiples controles durante la consulta para evaluar respuesta a medicamentos o estabilización.'
                        : 'Log multiple timestamped readings during the visit to track medication response and stabilization.',
                    style: theme.bodySm,
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: horaSel,
                      );
                      if (picked != null) setDlg(() => horaSel = picked);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.surfaceVariant,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.access_time_rounded,
                              size: 18, color: theme.primary),
                          const SizedBox(width: 8),
                          Text(
                            '${isEs ? "Hora de la toma" : "Reading time"}: ${horaSel.format(context)}',
                            style: theme.labelLg,
                          ),
                          const Spacer(),
                          Text(
                            isEs ? 'Cambiar' : 'Change',
                            style:
                                theme.labelSm.copyWith(color: theme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: pa,
                          decoration: InputDecoration(
                            labelText: isEs ? 'PA (mmHg)' : 'BP (mmHg)',
                            hintText: '120/80',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: fc,
                          decoration: InputDecoration(
                            labelText: isEs ? 'FC (lpm)' : 'HR (bpm)',
                            hintText: '78',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: temp,
                          decoration: const InputDecoration(
                            labelText: 'Temp (°C)',
                            hintText: '36.6',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: spo2,
                          decoration: const InputDecoration(
                            labelText: 'SpO₂ (%)',
                            hintText: '98',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: fr,
                          decoration: InputDecoration(
                            labelText: isEs ? 'FR (rpm)' : 'RR (rpm)',
                            hintText: '16',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: gluc,
                          decoration: InputDecoration(
                            labelText:
                                isEs ? 'Glucemia (mg/dL)' : 'Glucose (mg/dL)',
                            hintText: '110',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nota,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isEs
                          ? 'Medicamento administrado / Observación clínica'
                          : 'Medication given / Clinical note',
                      hintText: isEs
                          ? 'Ej: 30 min post Captopril 25mg SL · Paciente refiere mejoría'
                          : 'E.g., 30 min post Captopril 25mg SL · Patient feeling better',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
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
                      setDlg(() => guardando = true);
                      final now = DateTime.now();
                      final fechaToma = DateTime(
                        now.year,
                        now.month,
                        now.day,
                        horaSel.hour,
                        horaSel.minute,
                      );
                      final imc = _calcularImc();
                      final creada =
                          await SignosVitalesService.instance.registrarToma(
                        idPaciente: pacId,
                        idDoctor: widget.idDoctor,
                        idCita: widget.cita.id,
                        fechaRegistro: fechaToma,
                        pa: pa.text.trim(),
                        fc: fc.text.trim(),
                        fr: fr.text.trim(),
                        temp: temp.text.trim(),
                        spo2: spo2.text.trim(),
                        glucemia: gluc.text.trim(),
                        peso: _pesoCtrl.text.trim(),
                        talla: _tallaCtrl.text.trim(),
                        imc: imc != null
                            ? '${imc.valor.toStringAsFixed(1)} (${imc.categoria})'
                            : null,
                        medicamentoONota: nota.text.trim(),
                      );
                      if (mounted) {
                        setState(() {
                          if (pa.text.trim().isNotEmpty) {
                            _paCtrl.text = pa.text.trim();
                          }
                          if (fc.text.trim().isNotEmpty) {
                            _fcCtrl.text = fc.text.trim();
                          }
                          if (fr.text.trim().isNotEmpty) {
                            _frCtrl.text = fr.text.trim();
                          }
                          if (temp.text.trim().isNotEmpty) {
                            _tempCtrl.text = temp.text.trim();
                          }
                          if (spo2.text.trim().isNotEmpty) {
                            _spo2Ctrl.text = spo2.text.trim();
                          }
                          if (gluc.text.trim().isNotEmpty) {
                            _glucemiaCtrl.text = gluc.text.trim();
                          }
                          if (creada != null) {
                            _tomasVitales = [..._tomasVitales, creada]
                              ..sort((a, b) =>
                                  a.fechaRegistro.compareTo(b.fechaRegistro));
                          }
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
              ),
              icon: const Icon(Icons.add_task_rounded, size: 17),
              label: Text(isEs ? 'Guardar toma' : 'Save reading'),
            ),
          ],
        ),
      ),
    );

    pa.dispose();
    fc.dispose();
    fr.dispose();
    temp.dispose();
    spo2.dispose();
    gluc.dispose();
    nota.dispose();
  }

  Future<void> _subirArchivoParaEstudio(String nombreEstudio) async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      if (mounted) {
        DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      }
      return;
    }
    final pacId = widget.cita.idPaciente;
    if (pacId == null || pacId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('No hay paciente asociado para guardar el examen.')));
      return;
    }

    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'dcm', 'dicom'],
        withData: true,
      );
      if (res == null || res.files.isEmpty || res.files.first.bytes == null) {
        return;
      }

      setState(() => _subiendoArchivo = true);
      final file = res.files.first;
      final fechaCita = widget.cita.fechaHora?.toLocal() ?? DateTime.now();

      final nuevoExamen = await MedicalExamService().subirExamen(
        idPaciente: pacId,
        subidoPorUsuarioId: widget.idDoctor,
        idDoctor: widget.idDoctor,
        idCita: widget.cita.id,
        titulo: '$nombreEstudio - ${file.name}',
        tipoExamen: nombreEstudio,
        fileName: file.name,
        fileBytes: file.bytes!,
        fechaEstudio: fechaCita,
        estadoInicial: 'revisado',
        notas:
            'Realizado en consulta del ${DateFormat('dd/MM/yyyy').format(fechaCita)}',
      );

      setState(() {
        _examenesSubidos.add({
          'id': nuevoExamen.id,
          'titulo': nuevoExamen.titulo ?? nombreEstudio,
          'tipo_examen': nombreEstudio,
          'archivo_url': nuevoExamen.archivoUrl ?? '',
          'formato': nuevoExamen.formato ?? 'pdf',
        });
        _subiendoArchivo = false;
      });

      await _guardarBorradorManual(mostrarSnack: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$nombreEstudio subido y vinculado a esta consulta.'),
          backgroundColor: const Color(0xFF059669),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _subiendoArchivo = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al subir examen: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _eliminarEstudio(
      String nombreEstudio, Map<String, dynamic> examen) async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      if (mounted) {
        DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      }
      return;
    }
    final theme = FlutterFlowTheme.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text('Eliminar estudio', style: theme.headlineMd),
        content: Text(
          '¿Deseas eliminar "$nombreEstudio" y su archivo adjunto de esta consulta? Esta acción no se puede deshacer.',
          style: theme.bodyMd,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: theme.error,
                foregroundColor: Colors.white,
                elevation: 0),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    try {
      final idEx = examen['id']?.toString() ?? '';
      if (idEx.isNotEmpty) {
        await MedicalExamService().eliminarExamen(
          idExamen: idEx,
          archivoUrl: examen['archivo_url']?.toString(),
        );
      }
      if (!mounted) return;
      setState(() {
        _examenesSubidos.removeWhere((e) => e['id'] == examen['id']);
        _estudiosSeleccionados
            .removeWhere((e) => e.toLowerCase() == nombreEstudio.toLowerCase());
      });
      await _guardarBorradorManual(mostrarSnack: false);
      await _sincronizarEstudiosYCascada();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Estudio "$nombreEstudio" eliminado.'),
              backgroundColor: theme.secondaryText),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al eliminar estudio: $e'),
              backgroundColor: theme.error),
        );
      }
    }
  }

  Future<void> _abrirVistaPreviaDocumento({String? tipoOverride}) async {
    final isEs = context.isEs;
    final tipo = tipoOverride ?? _tipoDocumento;
    final diag = _modoTextoCompleto
        ? (_textoCompletoCtrl.text.trim().isNotEmpty
            ? _textoCompletoCtrl.text.trim().split('\n').first
            : '')
        : _diagnosticoCtrl.text.trim();
    final trat = _tratamientoCtrl.text.trim();
    final meds = _medicamentosCtrl.text.trim();
    final obs = _observacionesDocCtrl.text.trim();
    final dest = _destinatarioCtrl.text.trim();
    final mot = _motivoCtrl.text.trim();
    final evo = _modoTextoCompleto
        ? _textoCompletoCtrl.text.trim()
        : _evolucionCtrl.text.trim();
    final vitalsStr = _construirCadenaVitales();
    final examenYVit = [
      if (vitalsStr.isNotEmpty) vitalsStr,
      if (evo.isNotEmpty) evo,
    ].join('\n');
    final estudiosTxt = _estudiosSeleccionados.isNotEmpty
        ? _estudiosSeleccionados.map((e) => '• $e').join('\n')
        : '';

    final String contenidoLimpio;
    switch (tipo) {
      case DoctorDocumentTypes.orden:
        contenidoLimpio = [
          if (estudiosTxt.isNotEmpty) estudiosTxt,
          if (obs.isNotEmpty) obs,
        ].join('\n\n');
        break;
      case DoctorDocumentTypes.reposo:
        contenidoLimpio = obs.isNotEmpty ? obs : trat;
        break;
      case DoctorDocumentTypes.constancia:
        contenidoLimpio = obs.isNotEmpty
            ? obs
            : 'Se hace constar que el(la) paciente asistió a consulta médica en la fecha indicada${mot.isNotEmpty ? " por motivo de: $mot" : ""}.';
        break;
      case DoctorDocumentTypes.informe:
        contenidoLimpio = trat.isNotEmpty ? trat : obs;
        break;
      case DoctorDocumentTypes.interconsulta:
        contenidoLimpio = [
          if (evo.isNotEmpty) evo,
          if (obs.isNotEmpty) obs,
        ].join('\n\n');
        break;
      case DoctorDocumentTypes.receta:
      default:
        contenidoLimpio = obs.isNotEmpty
            ? obs
            : (trat.isNotEmpty && trat != meds ? trat : '');
        break;
    }

    await MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: DoctorDocumentTypes.title(tipo, isEs: isEs),
      tipoDocumento: tipo,
      idDoctor: widget.idDoctor,
      idCita: widget.cita.id,
      doctorNombre: _doctorNombre ?? 'Médico Tratante',
      doctorEspecialidad: _doctorInfo?.especialidad,
      doctorLogoUrl: _doctorInfo?.logoUrl,
      doctorColegiatura: _doctorInfo?.nroColegiatura,
      pacienteNombre: widget.paciente?.nombre ?? 'Paciente',
      pacienteIdentificacion: widget.paciente?.cedula,
      diagnostico: diag.isNotEmpty ? diag : null,
      contenidoPrincipal: contenidoLimpio,
      medicamentos: tipo == DoctorDocumentTypes.receta
          ? (meds.isNotEmpty ? meds : (trat.isNotEmpty ? trat : null))
          : null,
      tiempoTratamiento: tipo == DoctorDocumentTypes.receta &&
              _tiempoTratamientoCtrl.text.trim().isNotEmpty
          ? _tiempoTratamientoCtrl.text.trim()
          : null,
      indicacionesAdicionales: obs.isNotEmpty ? obs : null,
      diasReposo: tipo == DoctorDocumentTypes.reposo &&
              _diasReposoCtrl.text.trim().isNotEmpty
          ? _diasReposoCtrl.text.trim()
          : null,
      reposoUnidad: tipo == DoctorDocumentTypes.reposo ? _reposoUnidad : null,
      reposoInicio: tipo == DoctorDocumentTypes.reposo ? _reposoInicio : null,
      destinatario: dest.isNotEmpty ? dest : null,
      motivoConsulta: mot.isNotEmpty ? mot : null,
      antecedentes: _antecedentes.isNotEmpty ? _antecedentes : null,
      examenFisico: examenYVit.isNotEmpty ? examenYVit : null,
      estudiosResultados: estudiosTxt.isNotEmpty ? estudiosTxt : null,
      fecha: widget.cita.fechaHora?.toLocal() ?? DateTime.now(),
      fechaValidez: _fechaValidez,
      iniciarEnTextoLibre: _modoTextoCompleto,
    );
  }

  Future<void> _finalizarConsulta() async {
    await DoctorSubscriptionService.instance
        .verificarEstadoDoctor(idDoctor: widget.idDoctor);
    if (!mounted) return;
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final fullText = _textoCompletoCtrl.text.trim();
    final diag = _modoTextoCompleto
        ? (fullText.isNotEmpty ? fullText.split('\n').first : '')
        : _diagnosticoCtrl.text.trim();
    final evo = _modoTextoCompleto ? fullText : _evolucionCtrl.text.trim();
    final mot = _motivoCtrl.text.trim();
    final trat = _tratamientoCtrl.text.trim();

    if (mot.isEmpty && diag.isEmpty && evo.isEmpty && fullText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text(
            'Por favor ingresa al menos el motivo, evolución o diagnóstico de la consulta.'),
        backgroundColor: theme.warning,
      ));
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(
          _esConsultaYaFinalizada
              ? (isEs ? 'Actualizar historia clínica' : 'Update clinical record')
              : (isEs ? 'Finalizar consulta' : 'Finalize consultation'),
          style: theme.headlineMd,
        ),
        content: Text(
          _esConsultaYaFinalizada
              ? (isEs
                  ? 'Se actualizará este registro manteniendo intacta la fecha original de la consulta.'
                  : 'This record will be updated while preserving its original consultation date.')
              : (isEs
                  ? '¿Deseas cerrar y guardar oficialmente esta atención médica? La cita se marcará como completada con la fecha de finalización y podrás elegir qué documentos imprimir.'
                  : 'Do you want to officially close and save this visit? The appointment will be marked completed and you can choose which documents to print.'),
          style: theme.bodyMd,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isEs ? 'Continuar editando' : 'Keep editing')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: theme.success,
                foregroundColor: Colors.white,
                elevation: 0),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              _esConsultaYaFinalizada
                  ? (isEs ? 'Guardar cambios' : 'Save changes')
                  : (isEs ? 'Guardar y finalizar' : 'Save & finish'),
            ),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    setState(() => _isFinalizing = true);
    try {
      final pacId = widget.cita.idPaciente;
      final imcCalc = _calcularImc();
      final ahora = DateTime.now();
      final vitalsMap = <String, dynamic>{
        if (_paCtrl.text.trim().isNotEmpty) 'pa': _paCtrl.text.trim(),
        if (_fcCtrl.text.trim().isNotEmpty) 'fc': _fcCtrl.text.trim(),
        if (_tempCtrl.text.trim().isNotEmpty) 'temp': _tempCtrl.text.trim(),
        if (_spo2Ctrl.text.trim().isNotEmpty) 'spo2': _spo2Ctrl.text.trim(),
        if (_frCtrl.text.trim().isNotEmpty) 'fr': _frCtrl.text.trim(),
        if (_glucemiaCtrl.text.trim().isNotEmpty)
          'glucemia': _glucemiaCtrl.text.trim(),
        if (_pesoCtrl.text.trim().isNotEmpty) 'peso': _pesoCtrl.text.trim(),
        if (_tallaCtrl.text.trim().isNotEmpty) 'talla': _tallaCtrl.text.trim(),
        if (imcCalc != null)
          'imc': '${imcCalc.valor.toStringAsFixed(1)} (${imcCalc.categoria})',
        'updated_at': ahora.toUtc().toIso8601String(),
      };
      final tieneVitalsCampos = vitalsMap.keys.any((k) => k != 'updated_at');

      // Registrar una toma en el histórico horario si ingresó vitales pero aún no había registrado tomas horarias
      if (pacId != null && tieneVitalsCampos && _tomasVitales.isEmpty) {
        final primera = await SignosVitalesService.instance.registrarToma(
          idPaciente: pacId,
          idDoctor: widget.idDoctor,
          idCita: widget.cita.id,
          fechaRegistro: ahora,
          pa: _paCtrl.text.trim(),
          fc: _fcCtrl.text.trim(),
          fr: _frCtrl.text.trim(),
          temp: _tempCtrl.text.trim(),
          spo2: _spo2Ctrl.text.trim(),
          glucemia: _glucemiaCtrl.text.trim(),
          peso: _pesoCtrl.text.trim(),
          talla: _tallaCtrl.text.trim(),
          imc: imcCalc != null
              ? '${imcCalc.valor.toStringAsFixed(1)} (${imcCalc.categoria})'
              : null,
          medicamentoONota: isEs ? 'Toma de consulta' : 'Consultation reading',
        );
        if (primera != null) {
          _tomasVitales = [primera];
        }
      }

      if (_tomasVitales.isNotEmpty) {
        vitalsMap['historial_horario'] =
            _tomasVitales.map((t) => t.toJson()).toList();
      }
      final tieneVitals = tieneVitalsCampos || _tomasVitales.isNotEmpty;

      if (pacId != null) {
        final vitalsStr = _construirCadenaVitales();
        final meds = _medicamentosCtrl.text.trim();
        final tratFinal = [
          if (meds.isNotEmpty) 'Medicamentos: $meds',
          if (_tiempoTratamientoCtrl.text.trim().isNotEmpty)
            'Duración: ${_tiempoTratamientoCtrl.text.trim()}',
          if (trat.isNotEmpty) trat,
          if (_modoTextoCompleto && trat.isEmpty && meds.isEmpty) fullText,
        ].join(' | ');

        await ClinicalHistoryService().guardarHistoriaClinica(
          idPaciente: pacId,
          idDoctor: widget.idDoctor,
          idCita: widget.cita.id,
          motivoConsulta: mot.isNotEmpty ? mot : 'Consulta Médica',
          sintomas: evo,
          examenFisico: vitalsStr,
          diagnostico: diag.isNotEmpty
              ? diag
              : (mot.isNotEmpty ? mot : 'Consulta Médica'),
          tratamiento: tratFinal,
          signosVitalesJson: tieneVitals ? vitalsMap : null,
          fechaConsulta: widget.cita.fechaHora,
          fechaFinalizacion: ahora,
          datosAdicionalesJson: {
            'tipo_documento': _tipoDocumento,
            'modo_texto_completo': _modoTextoCompleto,
            if (_diasReposoCtrl.text.trim().isNotEmpty) ...{
              'dias_reposo': _diasReposoCtrl.text.trim(),
              'reposo_unidad': _reposoUnidad,
            },
            if (meds.isNotEmpty) 'medicamentos': meds,
            if (_tiempoTratamientoCtrl.text.trim().isNotEmpty)
              'tiempo_tratamiento': _tiempoTratamientoCtrl.text.trim(),
            if (_destinatarioCtrl.text.trim().isNotEmpty)
              'destinatario': _destinatarioCtrl.text.trim(),
            if (_observacionesDocCtrl.text.trim().isNotEmpty)
              'observaciones_doc': _observacionesDocCtrl.text.trim(),
            if (_estudiosSeleccionados.isNotEmpty)
              'estudios_solicitados': _estudiosSeleccionados,
            if (_fechaValidez != null)
              'valido_hasta': _fechaValidez!.toIso8601String(),
          },
        );
      }

      final docClient = DualDatabaseConfig.instance.doctorClient;
      await docClient.from('citas').update({
        'estado': 'completada',
        'es_borrador': false,
        'borrador_consulta': null,
        'notas_medicas': diag.isNotEmpty ? 'Dx: $diag' : null,
        if (tieneVitals) 'signos_vitales': vitalsMap,
      }).eq('id', widget.cita.id);

      await AppointmentSyncService.instance.actualizarEstadoCita(
        idCita: widget.cita.id,
        idDoctor: widget.idDoctor,
        nuevoEstado: 'completada',
      );

      await DoctorConsultationDraftService.instance
          .limpiarBorrador(widget.cita.id);

      if (mounted) {
        setState(() {
          _isFinalizing = false;
          _esConsultaYaFinalizada = true;
        });
        _mostrarDialogoExitoImpresion();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isFinalizing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al finalizar consulta: $e'),
            backgroundColor: theme.error));
      }
    }
  }

  /// Diálogo interactivo tras finalizar: permite al doctor elegir exactamente qué documento(s)
  /// editar e imprimir antes de pasar automáticamente al siguiente paciente en cola.
  void _mostrarDialogoExitoImpresion() {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Row(children: [
          Icon(Icons.check_circle_rounded, color: theme.success, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isEs ? 'Consulta finalizada y guardada' : 'Consultation saved',
              style: theme.headlineMd,
            ),
          ),
        ]),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEs
                    ? 'El registro quedó consolidado en la historia clínica. Selecciona cualquier documento que desees editar, personalizar por bloques e imprimir ahora:'
                    : 'The visit is saved in the patient\'s clinical history. Pick any document you want to edit and print now:',
                style: theme.bodyMd,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DoctorDocumentTypes.all.map((tipo) {
                  return OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      side: BorderSide(color: theme.borderColor),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    icon: Icon(
                      tipo == DoctorDocumentTypes.informe
                          ? Icons.article_outlined
                          : tipo == DoctorDocumentTypes.reposo
                              ? Icons.hotel_outlined
                              : tipo == DoctorDocumentTypes.constancia
                                  ? Icons.verified_outlined
                                  : tipo == DoctorDocumentTypes.orden
                                      ? Icons.biotech_outlined
                                      : tipo ==
                                              DoctorDocumentTypes.interconsulta
                                          ? Icons.alt_route_rounded
                                          : Icons.medication_outlined,
                      size: 16,
                    ),
                    label: Text(
                      DoctorDocumentTypes.shortLabel(tipo, isEs: isEs),
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                    onPressed: () async {
                      await _abrirVistaPreviaDocumento(tipoOverride: tipo);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.end,
        actionsOverflowButtonSpacing: 8,
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.event_repeat_rounded, size: 16),
            label: Text(isEs ? 'Agendar próximo control' : 'Schedule follow-up'),
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.secondary,
              side: BorderSide(color: theme.borderColor),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ScheduleControlDialog.show(
                context,
                idDoctor: widget.idDoctor,
                cita: widget.cita,
                paciente: widget.paciente,
                idSede: widget.cita.idSede,
                onControlAgendado: widget.onConsultaFinalizada,
              );
            },
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
              elevation: 0,
            ),
            icon: const Icon(Icons.skip_next_rounded, size: 18),
            label: Text(isEs
                ? 'Ir al siguiente paciente'
                : 'Next patient / Schedule'),
            onPressed: () {
              Navigator.pop(ctx);
              widget.onConsultaFinalizada();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBannerAlertasClinicas(FlutterFlowTheme theme, bool isEs) {
    final tieneAlergias = _alergias.trim().isNotEmpty;
    final tieneAntecedentes = _antecedentes.trim().isNotEmpty;
    final tieneSangre = _tipoSangre.trim().isNotEmpty;

    final bgColor = tieneAlergias
        ? theme.errorContainer
        : (tieneAntecedentes || tieneSangre
            ? theme.warningContainer
            : theme.cardSurface);
    final fgColor = tieneAlergias
        ? theme.onErrorContainer
        : (tieneAntecedentes || tieneSangre
            ? theme.onWarningContainer
            : theme.primaryText);
    final borderColor = tieneAlergias
        ? theme.error.withValues(alpha: 0.45)
        : (tieneAntecedentes || tieneSangre
            ? theme.warning.withValues(alpha: 0.45)
            : theme.borderColor);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: tieneAlergias ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                tieneAlergias
                    ? Icons.warning_amber_rounded
                    : Icons.health_and_safety_outlined,
                color: fgColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      tieneAlergias
                          ? (isEs
                              ? 'Alerta de alergias y antecedentes'
                              : 'Allergies & medical history alert')
                          : (isEs
                              ? 'Alertas clínicas, alergias y antecedentes'
                              : 'Clinical alerts, allergies & history'),
                      style: theme.titleMd.copyWith(color: fgColor),
                    ),
                    if (tieneSangre)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.errorContainer,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                              color: theme.error.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          '${isEs ? "Grupo" : "Blood"}: $_tipoSangre',
                          style: theme.labelSm
                              .copyWith(color: theme.onErrorContainer),
                        ),
                      ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _editarAlertasPaciente,
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: Text(
                  isEs ? 'Editar' : 'Edit',
                  style: theme.labelMd.copyWith(color: fgColor),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: fgColor,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEs ? 'Alergias: ' : 'Allergies: ',
                style: theme.labelMd.copyWith(
                  color: tieneAlergias
                      ? theme.onErrorContainer
                      : theme.secondaryText,
                ),
              ),
              Expanded(
                child: Text(
                  tieneAlergias
                      ? _alergias
                      : (isEs
                          ? 'Sin alergias conocidas registradas.'
                          : 'No known allergies recorded.'),
                  style: theme.bodyMd.copyWith(
                    fontWeight:
                        tieneAlergias ? FontWeight.w600 : FontWeight.w400,
                    color: tieneAlergias
                        ? theme.onErrorContainer
                        : theme.secondaryText,
                  ),
                ),
              ),
            ],
          ),
          if (tieneAntecedentes) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEs ? 'Antecedentes: ' : 'History: ',
                  style: theme.labelMd.copyWith(color: fgColor),
                ),
                Expanded(
                  child: Text(
                    _antecedentes,
                    style: theme.bodyMd.copyWith(color: fgColor),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (DoctorSubscriptionService.instance.isReadOnly)
                const DoctorReadOnlyBannerWidget(),
              _buildBannerAlertasClinicas(theme, isEs),
              _buildSeccionSignosVitales(theme, isEs),
              const SizedBox(height: 16),
              _buildSeccionClinica(theme, isEs),
              const SizedBox(height: 16),
              _buildSeccionDocumentos(theme, isEs),
              const SizedBox(height: 16),
              _buildSeccionEstudios(theme, isEs),
              const SizedBox(height: 24),
              _buildBarraAccionesInferior(theme, isEs),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSeccionSignosVitales(FlutterFlowTheme theme, bool isEs) {
    final imc = _calcularImc();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.monitor_heart_outlined,
                      color: theme.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    isEs
                        ? 'Signos vitales y seguimiento horario'
                        : 'Vital signs & hourly tracking',
                    style: theme.titleMd,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (imc != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: imc.color
                            .withValues(alpha: theme.isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: imc.color.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        '${isEs ? "IMC" : "BMI"}: ${imc.valor.toStringAsFixed(1)} · ${imc.categoria}',
                        style: theme.labelSm.copyWith(
                          color: imc.color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: _abrirDialogoTomaHoraria,
                    icon: const Icon(Icons.add_alarm_rounded, size: 16),
                    label: Text(
                      isEs ? '+ Toma horaria' : '+ Hourly log',
                      style: theme.labelMd.copyWith(color: theme.primary),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      side: BorderSide(color: theme.primary.withValues(alpha: 0.5)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth >= 640
                  ? (constraints.maxWidth - 36) / 4
                  : (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Presión arterial (PA)' : 'Blood pressure (BP)',
                          _paCtrl,
                          '120/80 mmHg')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Frec. cardíaca (FC)' : 'Heart rate (HR)',
                          _fcCtrl,
                          isEs ? '76 lpm' : '76 bpm')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Temperatura (°C)' : 'Temperature (°C)',
                          _tempCtrl,
                          '36.5 °C')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Saturación (SpO₂)' : 'Oxygen sat (SpO₂)',
                          _spo2Ctrl,
                          '98 %')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Frec. resp. (FR)' : 'Resp. rate (RR)',
                          _frCtrl,
                          '16 rpm')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Glucemia (mg/dL)' : 'Glucose (mg/dL)',
                          _glucemiaCtrl,
                          '105')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(theme,
                          isEs ? 'Peso (kg)' : 'Weight (kg)', _pesoCtrl, '70.5')),
                  SizedBox(
                      width: itemWidth,
                      child: _buildInput(
                          theme,
                          isEs ? 'Talla (cm)' : 'Height (cm)',
                          _tallaCtrl,
                          '172')),
                ],
              );
            },
          ),
          if (_tomasVitales.isNotEmpty) ...[
            const SizedBox(height: 16),
            Divider(color: theme.borderColor),
            const SizedBox(height: 8),
            Text(
              isEs
                  ? 'Evolución horaria en esta consulta (${_tomasVitales.length} tomas)'
                  : 'Hourly evolution in this visit (${_tomasVitales.length} readings)',
              style: theme.labelLg.copyWith(color: theme.primary),
            ),
            const SizedBox(height: 8),
            Column(
              children: List.generate(_tomasVitales.length, (idx) {
                final r = _tomasVitales[idx];
                final prev = idx > 0 ? _tomasVitales[idx - 1] : null;
                final deltas = prev != null
                    ? SignosVitalesService.compararEvolucion(prev, r)
                    : const <String>[];
                final horaStr =
                    DateFormat('hh:mm a', isEs ? 'es' : 'en').format(r.fechaRegistro);
                final metrics = <String>[
                  if (r.pa?.isNotEmpty ?? false) 'PA: ${r.pa}',
                  if (r.fc?.isNotEmpty ?? false) 'FC: ${r.fc}',
                  if (r.temp?.isNotEmpty ?? false) 'T: ${r.temp}°C',
                  if (r.spo2?.isNotEmpty ?? false) 'SpO₂: ${r.spo2}%',
                  if (r.fr?.isNotEmpty ?? false) 'FR: ${r.fr}',
                  if (r.glucemia?.isNotEmpty ?? false) 'Gluc: ${r.glucemia}',
                ];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '#${idx + 1} · $horaStr',
                              style: theme.labelSm.copyWith(
                                color: theme.onPrimaryContainer,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              metrics.join('  ·  '),
                              style: theme.bodySm.copyWith(
                                color: theme.primaryText,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (deltas.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: deltas
                              .map((d) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: theme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      d,
                                      style: theme.labelSm.copyWith(
                                        fontSize: 11,
                                        color: theme.onSecondaryContainer,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
                      ],
                      if (r.medicamentoONota != null &&
                          r.medicamentoONota!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '💊 ${r.medicamentoONota!}',
                          style: theme.bodySm.copyWith(
                            color: theme.secondaryText,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeccionClinica(FlutterFlowTheme theme, bool isEs) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.medical_information_outlined,
                        color: theme.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      isEs
                          ? 'Evolución clínica y diagnóstico'
                          : 'Clinical note & diagnosis',
                      style: theme.titleMd,
                    ),
                  ],
                ),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: false,
                      icon: const Icon(Icons.view_agenda_outlined, size: 15),
                      label: Text(
                        isEs ? 'Por secciones' : 'Structured',
                        style: theme.labelMd,
                      ),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      icon: const Icon(Icons.notes_rounded, size: 15),
                      label: Text(
                        isEs ? 'Párrafo completo' : 'Free text',
                        style: theme.labelMd,
                      ),
                    ),
                  ],
                  selected: {_modoTextoCompleto},
                  onSelectionChanged: (sel) {
                    final activarTexto = sel.first;
                    if (activarTexto &&
                        _textoCompletoCtrl.text.trim().isEmpty) {
                      final partes = <String>[
                        if (_evolucionCtrl.text.trim().isNotEmpty)
                          _evolucionCtrl.text.trim(),
                        if (_diagnosticoCtrl.text.trim().isNotEmpty)
                          '${isEs ? "Diagnóstico" : "Diagnosis"}: ${_diagnosticoCtrl.text.trim()}',
                        if (_tratamientoCtrl.text.trim().isNotEmpty)
                          '${isEs ? "Plan / Indicaciones" : "Plan / Instructions"}: ${_tratamientoCtrl.text.trim()}',
                      ];
                      if (partes.isNotEmpty) {
                        _textoCompletoCtrl.text = partes.join('\n\n');
                      }
                    }
                    setState(() => _modoTextoCompleto = activarTexto);
                    _programarAutoGuardado();
                  },
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildInput(
              theme,
              isEs ? 'Motivo de consulta' : 'Chief complaint',
              _motivoCtrl,
              isEs
                  ? 'Ej: Dolor abdominal recurrente, control preventivo...'
                  : 'E.g., Recurrent abdominal pain, routine follow-up...',
              maxLines: 1,
            ),
            const SizedBox(height: 12),
            if (_modoTextoCompleto) ...[
              _buildInput(
                theme,
                isEs
                    ? 'Nota clínica completa (Evolución, diagnóstico e indicaciones)'
                    : 'Complete clinical note (Progress, diagnosis & plan)',
                _textoCompletoCtrl,
                isEs
                    ? 'Redacta la evolución completa del paciente en párrafos libres...'
                    : 'Write the complete clinical note in free paragraphs...',
                maxLines: 9,
              ),
            ] else ...[
              _buildInput(
                theme,
                isEs
                    ? 'Anamnesis y examen físico'
                    : 'Clinical progress & physical exam',
                _evolucionCtrl,
                isEs
                    ? 'Descripción del estado del paciente en la consulta de hoy...'
                    : 'Description of the patient\'s current status...',
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              _buildInput(
                theme,
                isEs ? 'Diagnóstico principal' : 'Primary diagnosis',
                _diagnosticoCtrl,
                isEs
                    ? 'Ej: Hipertensión arterial esencial, Gastroenteritis aguda...'
                    : 'E.g., Essential hypertension, Acute gastroenteritis...',
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              _buildInput(
                theme,
                isEs
                    ? 'Plan terapéutico, récipe e indicaciones'
                    : 'Treatment plan, prescription & instructions',
                _tratamientoCtrl,
                isEs
                    ? 'Medicamentos, posología, cuidados y próximo control...'
                    : 'Medications, dosage, care instructions and follow-up...',
                maxLines: 4,
              ),
            ],
          ],
        ),
      );

  Widget _buildSeccionDocumentos(FlutterFlowTheme theme, bool isEs) {
    final tipos = <Map<String, dynamic>>[
      {
        'id': DoctorDocumentTypes.receta,
        'label': DoctorDocumentTypes.shortLabel(DoctorDocumentTypes.receta,
            isEs: isEs),
        'icon': Icons.medication_outlined,
      },
      {
        'id': DoctorDocumentTypes.informe,
        'label': DoctorDocumentTypes.shortLabel(DoctorDocumentTypes.informe,
            isEs: isEs),
        'icon': Icons.article_outlined,
      },
      {
        'id': DoctorDocumentTypes.reposo,
        'label': DoctorDocumentTypes.shortLabel(DoctorDocumentTypes.reposo,
            isEs: isEs),
        'icon': Icons.hotel_outlined,
      },
      {
        'id': DoctorDocumentTypes.constancia,
        'label': DoctorDocumentTypes.shortLabel(DoctorDocumentTypes.constancia,
            isEs: isEs),
        'icon': Icons.verified_outlined,
      },
      {
        'id': DoctorDocumentTypes.orden,
        'label': DoctorDocumentTypes.shortLabel(DoctorDocumentTypes.orden,
            isEs: isEs),
        'icon': Icons.assignment_outlined,
      },
      {
        'id': DoctorDocumentTypes.interconsulta,
        'label': DoctorDocumentTypes.shortLabel(
            DoctorDocumentTypes.interconsulta,
            isEs: isEs),
        'icon': Icons.alt_route_rounded,
      },
    ];

    final fechaRetorno = _tipoDocumento == DoctorDocumentTypes.reposo
        ? DoctorDocumentTypes.calculateReturnDate(
            _reposoInicio, _diasReposoCtrl.text.trim(), _reposoUnidad)
        : null;

    return Container(
      padding: const EdgeInsets.all(18),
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
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.description_outlined,
                        color: theme.primary, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isEs
                            ? 'Documentos médicos (Récipe, Informe, Reposo, Constancia...)'
                            : 'Medical documents (Rx, Report, Leave, Certificate...)',
                        style: theme.titleMd,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _mostrarDocumentos,
                activeTrackColor: theme.primary,
                onChanged: (v) => setState(() => _mostrarDocumentos = v),
              ),
            ],
          ),
          if (_mostrarDocumentos) ...[
            const SizedBox(height: 6),
            Text(
              isEs
                  ? 'Elige el documento a emitir. En la vista previa podrás editar el texto, elegir formato Por Bloques o Texto Completo y guardar tu propia plantilla.'
                  : 'Pick the document to issue. In preview you can edit text, switch Blocks vs Full-Text, and save your template.',
              style: theme.bodySm,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tipos.map((t) {
                final selected = _tipoDocumento == t['id'];
                return InkWell(
                  onTap: () {
                    setState(() => _tipoDocumento = t['id'] as String);
                    _programarAutoGuardado();
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.primaryContainer
                          : theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? theme.primary : theme.borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          t['icon'] as IconData,
                          size: 16,
                          color: selected
                              ? theme.onPrimaryContainer
                              : theme.secondaryText,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          t['label'] as String,
                          style: theme.labelMd.copyWith(
                            color: selected
                                ? theme.onPrimaryContainer
                                : theme.primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            if (_tipoDocumento == DoctorDocumentTypes.receta) ...[
              _buildInput(
                theme,
                isEs ? 'Medicamentos y posología' : 'Medications & dosage',
                _medicamentosCtrl,
                'Ej: Losartán 50 mg 1 comp. c/24h...',
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs ? 'Duración del tratamiento' : 'Treatment duration',
                _tiempoTratamientoCtrl,
                isEs ? 'Ej: 30 días' : 'E.g., 30 days',
                maxLines: 1,
              ),
            ] else if (_tipoDocumento == DoctorDocumentTypes.informe) ...[
              _buildInput(
                theme,
                isEs
                    ? 'Dirigido a (Seguro / Institución / A quien pueda interesar)'
                    : 'Addressed to (Insurer / Institution)',
                _destinatarioCtrl,
                isEs
                    ? 'Ej: Seguros Caracas / A quien pueda interesar'
                    : 'E.g., Insurance Company / To Whom It May Concern',
                maxLines: 1,
              ),
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs
                    ? 'Pronóstico y observaciones para el informe legal'
                    : 'Prognosis & report remarks',
                _observacionesDocCtrl,
                isEs
                    ? 'Resumen de evolución, pronóstico o solicitud de aval médico...'
                    : 'Progress summary, prognosis or insurer justification...',
                maxLines: 2,
              ),
            ] else if (_tipoDocumento == DoctorDocumentTypes.reposo) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 2,
                    child: _buildInput(
                      theme,
                      isEs ? 'Duración del reposo' : 'Leave duration',
                      _diasReposoCtrl,
                      'Ej: 5',
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isEs ? 'Unidad' : 'Unit',
                            style: theme.labelMd
                                .copyWith(color: theme.secondaryText)),
                        const SizedBox(height: 5),
                        DropdownButtonFormField<String>(
                          initialValue: _reposoUnidad,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: theme.primaryBackground,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: theme.borderColor),
                            ),
                          ),
                          items: DoctorDocumentTypes.unidadesReposo
                              .map((u) =>
                                  DropdownMenuItem(value: u, child: Text(u)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _reposoUnidad = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isEs ? 'Fecha de inicio' : 'Start date',
                            style: theme.labelMd
                                .copyWith(color: theme.secondaryText)),
                        const SizedBox(height: 5),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _reposoInicio,
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 60)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setState(() => _reposoInicio = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: theme.primaryBackground,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.calendar_today_outlined,
                                    size: 15, color: theme.primary),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat('dd/MM/yyyy')
                                      .format(_reposoInicio),
                                  style: theme.bodyMd.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (fechaRetorno != null) ...[
                const SizedBox(height: 8),
                Text(
                  '${isEs ? "Reposo de" : "Leave"} ${DoctorDocumentTypes.formatReposoDuration(_diasReposoCtrl.text, _reposoUnidad, isEs: isEs)} · ${isEs ? "Reincorporación estimada" : "Return date"}: ${DateFormat('dd/MM/yyyy').format(fechaRetorno)}',
                  style: theme.labelSm.copyWith(color: theme.primary),
                ),
              ],
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs
                    ? 'Recomendaciones durante el reposo'
                    : 'Recommendations during leave',
                _observacionesDocCtrl,
                isEs
                    ? 'Reposo relativo, evitar esfuerzo físico, control al finalizar...'
                    : 'Relative rest, avoid exertion, follow-up on return...',
                maxLines: 2,
              ),
            ] else if (_tipoDocumento == DoctorDocumentTypes.constancia) ...[
              _buildInput(
                theme,
                isEs
                    ? 'Dirigido a (Empresa / Escuela / A quien pueda interesar)'
                    : 'Addressed to (Employer / School)',
                _destinatarioCtrl,
                isEs
                    ? 'Ej: A quien pueda interesar'
                    : 'E.g., To Whom It May Concern',
                maxLines: 1,
              ),
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs
                    ? 'Texto de constancia de asistencia (sin días de reposo)'
                    : 'Attendance statement (no sick leave days)',
                _observacionesDocCtrl,
                isEs
                    ? 'Ej: Se hace constar que el paciente asistió a consulta médica hoy en horario matutino...'
                    : 'E.g., This certifies the patient attended a medical consultation today...',
                maxLines: 2,
              ),
            ] else if (_tipoDocumento == DoctorDocumentTypes.orden) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Text(
                  _estudiosSeleccionados.isEmpty
                      ? (isEs
                          ? 'Selecciona estudios abajo o escríbelos directamente en la vista previa editable.'
                          : 'Select studies below or type them directly in the editable preview.')
                      : '${isEs ? "Estudios incluidos en la orden" : "Studies included"}: ${_estudiosSeleccionados.join(', ')}',
                  style: theme.bodySm,
                ),
              ),
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs
                    ? 'Indicaciones / preparación para el estudio'
                    : 'Preparation / instructions',
                _observacionesDocCtrl,
                isEs ? 'Ej: Acudir en ayunas de 8 horas...' : 'E.g., 8h fasting...',
                maxLines: 2,
              ),
            ] else if (_tipoDocumento ==
                DoctorDocumentTypes.interconsulta) ...[
              _buildInput(
                theme,
                isEs
                    ? 'Especialidad o médico al que refiere'
                    : 'Target specialty or physician',
                _destinatarioCtrl,
                isEs
                    ? 'Ej: Servicio de Cardiología / Endocrinología'
                    : 'E.g., Cardiology / Endocrinology',
                maxLines: 1,
              ),
              const SizedBox(height: 10),
              _buildInput(
                theme,
                isEs ? 'Motivo de referencia / solicitud' : 'Reason for referral',
                _observacionesDocCtrl,
                isEs
                    ? 'Ej: Se refiere para evaluación y conducta especializada...'
                    : 'E.g., Referred for specialized evaluation...',
                maxLines: 2,
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.event_available_outlined,
                    size: 16, color: theme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _fechaValidez != null
                        ? '${isEs ? "Válido hasta" : "Valid until"}: ${DateFormat('dd/MM/yyyy').format(_fechaValidez!)}'
                        : (isEs
                            ? 'Vigencia / Válido hasta (Opcional): Sin vencimiento'
                            : 'Validity / Valid until (Optional): No expiration'),
                    style: theme.labelMd.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(isEs ? 'Sin vencimiento' : 'No expiration',
                      style: theme.labelSm),
                  selected: _fechaValidez == null,
                  onSelected: (_) {
                    setState(() => _fechaValidez = null);
                    _programarAutoGuardado();
                  },
                ),
                ChoiceChip(
                  label: Text(isEs ? '7 días' : '7 days', style: theme.labelSm),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 5 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 7,
                  onSelected: (_) {
                    setState(() => _fechaValidez =
                        DateTime.now().add(const Duration(days: 7)));
                    _programarAutoGuardado();
                  },
                ),
                ChoiceChip(
                  label:
                      Text(isEs ? '15 días' : '15 days', style: theme.labelSm),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 13 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 16,
                  onSelected: (_) {
                    setState(() => _fechaValidez =
                        DateTime.now().add(const Duration(days: 15)));
                    _programarAutoGuardado();
                  },
                ),
                ChoiceChip(
                  label:
                      Text(isEs ? '30 días' : '30 days', style: theme.labelSm),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 28 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 31,
                  onSelected: (_) {
                    setState(() => _fechaValidez =
                        DateTime.now().add(const Duration(days: 30)));
                    _programarAutoGuardado();
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 13),
                  label: Text(isEs ? 'Elegir fecha' : 'Pick date',
                      style: theme.labelSm),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate:
                          _fechaValidez ?? now.add(const Duration(days: 15)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _fechaValidez = picked);
                      _programarAutoGuardado();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: theme.onPrimary,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.print_outlined, size: 17),
                label: Text(
                  isEs
                      ? 'Editar, elegir bloques e imprimir'
                      : 'Edit, customize blocks & print',
                  style: theme.labelMd.copyWith(color: theme.onPrimary),
                ),
                onPressed: () => _abrirVistaPreviaDocumento(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeccionEstudios(FlutterFlowTheme theme, bool isEs) {
    return Container(
      padding: const EdgeInsets.all(18),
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
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.biotech_rounded,
                        color: theme.secondary, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isEs
                            ? 'Estudios y exámenes de esta consulta'
                            : 'Studies & exams for this visit',
                        style: theme.titleMd,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_duracionEstimadaMin != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$_duracionEstimadaMin min',
                          style: theme.labelSm.copyWith(
                            color: theme.onSecondaryContainer,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_subiendoArchivo || _recalculandoCola)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              Switch.adaptive(
                value: _mostrarEstudios,
                activeTrackColor: theme.secondary,
                onChanged: (v) => setState(() => _mostrarEstudios = v),
              ),
            ],
          ),
          if (_mostrarEstudios) ...[
            const SizedBox(height: 6),
            Text(
              isEs
                  ? 'Al agregar estudios aquí se suma automáticamente su duración estimada y se reajustan las citas posteriores del día.'
                  : 'Adding studies here automatically adds their estimated duration and shifts later appointments.',
              style: theme.bodySm,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _estudiosConfigDoctor.map((cfg) {
                final est = cfg.titulo;
                final sel = _estudiosSeleccionados
                    .any((e) => e.toLowerCase() == est.toLowerCase());
                final yaSubido = _examenesSubidos.any(
                  (e) =>
                      (e['tipo_examen']?.toString().toLowerCase() ==
                          est.toLowerCase()) ||
                      (e['titulo']
                              ?.toString()
                              .toLowerCase()
                              .contains(est.toLowerCase()) ??
                          false),
                );
                return FilterChip(
                  label: Text(
                    yaSubido
                        ? '$est (${isEs ? "Subido" : "Uploaded"})'
                        : '$est (+${cfg.duracionMinutos}m)',
                    style: theme.labelMd.copyWith(
                      color: yaSubido
                          ? theme.onSuccessContainer
                          : (sel
                              ? theme.onPrimaryContainer
                              : theme.primaryText),
                    ),
                  ),
                  selected: sel || yaSubido,
                  selectedColor: yaSubido
                      ? theme.successContainer
                      : theme.primaryContainer,
                  backgroundColor: theme.surfaceVariant,
                  checkmarkColor: yaSubido
                      ? theme.onSuccessContainer
                      : theme.onPrimaryContainer,
                  side: BorderSide(
                    color: yaSubido
                        ? theme.success.withValues(alpha: 0.45)
                        : (sel ? theme.primary : theme.borderColor),
                  ),
                  onSelected: yaSubido
                      ? null
                      : (val) async {
                          setState(() {
                            if (val) {
                              if (!_estudiosSeleccionados.any((e) =>
                                  e.toLowerCase() == est.toLowerCase())) {
                                _estudiosSeleccionados.add(est);
                              }
                            } else {
                              _estudiosSeleccionados.removeWhere((e) =>
                                  e.toLowerCase() == est.toLowerCase());
                            }
                          });
                          _programarAutoGuardado();
                          await _sincronizarEstudiosYCascada();
                        },
                );
              }).toList(),
            ),
            if (_estudiosSeleccionados.isNotEmpty) ...[
              const SizedBox(height: 14),
              Divider(color: theme.borderColor),
              const SizedBox(height: 6),
              Text(
                isEs
                    ? 'Estudios elegidos (${_estudiosSeleccionados.length})'
                    : 'Selected studies (${_estudiosSeleccionados.length})',
                style: theme.labelLg,
              ),
              const SizedBox(height: 8),
              Column(
                children: _estudiosSeleccionados.map((est) {
                  final subido = _examenesSubidos
                      .where((e) =>
                          e['tipo_examen'] == est ||
                          (e['titulo'] as String? ?? '').contains(est))
                      .toList();
                  final tieneArchivo = subido.isNotEmpty;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: tieneArchivo
                          ? theme.successContainer
                          : theme.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: tieneArchivo
                            ? theme.success.withValues(alpha: 0.4)
                            : theme.borderColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          tieneArchivo
                              ? Icons.task_alt_rounded
                              : Icons.pending_actions_rounded,
                          size: 18,
                          color: tieneArchivo
                              ? theme.onSuccessContainer
                              : theme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(est, style: theme.labelLg),
                              Text(
                                tieneArchivo
                                    ? (isEs
                                        ? 'Archivo adjunto vinculado'
                                        : 'Attached file linked')
                                    : (isEs
                                        ? 'Pendiente por subir resultado'
                                        : 'Pending result upload'),
                                style: theme.bodySm.copyWith(
                                  color: tieneArchivo
                                      ? theme.onSuccessContainer
                                      : theme.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (tieneArchivo) ...[
                          IconButton(
                            tooltip: isEs ? 'Previsualizar / Imprimir PDF' : 'Preview / Print',
                            icon: Icon(Icons.visibility_outlined,
                                size: 18, color: theme.primary),
                            onPressed: () => MedicalExamViewerDialog.show(
                              context,
                              examen: ExamenesMedicosRow({
                                'id': subido.first['id'],
                                'titulo': subido.first['titulo'],
                                'tipo_examen': subido.first['tipo_examen'],
                                'archivo_url': subido.first['archivo_url'],
                                'formato': subido.first['formato'],
                                'created_at': (widget.cita.fechaHora ??
                                        DateTime.now())
                                    .toUtc()
                                    .toIso8601String(),
                              }),
                              paciente: widget.paciente,
                            ),
                          ),
                          IconButton(
                            tooltip: isEs ? 'Cambiar archivo' : 'Replace file',
                            icon: Icon(Icons.upload_file_outlined,
                                size: 18, color: theme.secondaryText),
                            onPressed: () => _subirArchivoParaEstudio(est),
                          ),
                          IconButton(
                            tooltip: isEs ? 'Eliminar estudio' : 'Delete study',
                            icon: Icon(Icons.delete_outline_rounded,
                                size: 18, color: theme.error),
                            onPressed: () => _eliminarEstudio(est, subido.first),
                          ),
                        ] else ...[
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: theme.primary,
                              side: BorderSide(color: theme.borderColor),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                            ),
                            icon: const Icon(Icons.attach_file_rounded,
                                size: 14),
                            label: Text(
                              isEs ? 'Subir resultado' : 'Upload result',
                              style:
                                  theme.labelMd.copyWith(color: theme.primary),
                            ),
                            onPressed: () => _subirArchivoParaEstudio(est),
                          ),
                          IconButton(
                            tooltip: isEs ? 'Quitar' : 'Remove',
                            icon: Icon(Icons.close_rounded,
                                size: 18, color: theme.secondaryText),
                            onPressed: () async {
                              setState(() {
                                _estudiosSeleccionados.removeWhere((e) =>
                                    e.toLowerCase() == est.toLowerCase());
                              });
                              _programarAutoGuardado();
                              await _sincronizarEstudiosYCascada();
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildBarraAccionesInferior(FlutterFlowTheme theme, bool isEs) {
    return Row(
      children: [
        if (!_esConsultaYaFinalizada) ...[
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: theme.borderColor),
                  foregroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                icon: _isSavingDraft
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined, size: 18),
                label: Text(
                  _isSavingDraft
                      ? (isEs ? 'Guardando...' : 'Saving...')
                      : (isEs ? 'Guardar borrador' : 'Save draft'),
                  style: theme.labelLg.copyWith(color: theme.primary),
                ),
                onPressed: () => _guardarBorradorManual(mostrarSnack: true),
              ),
            ),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              icon: _isFinalizing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          color: theme.onPrimary, strokeWidth: 2))
                  : const Icon(Icons.done_all_rounded, size: 18),
              label: Text(
                _isFinalizing
                    ? (isEs ? 'Guardando...' : 'Saving...')
                    : (_esConsultaYaFinalizada
                        ? (isEs
                            ? 'Actualizar historia clínica'
                            : 'Update clinical record')
                        : (isEs
                            ? 'Finalizar consulta'
                            : 'Finish consultation')),
                style: theme.labelLg.copyWith(color: theme.onPrimary),
              ),
              onPressed: _finalizarConsulta,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInput(FlutterFlowTheme theme, String label,
      TextEditingController controller, String hint,
      {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.labelMd.copyWith(color: theme.secondaryText)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          maxLines: maxLines,
          style: theme.bodyMd,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: theme.bodySm.copyWith(
              color: theme.secondaryText.withValues(alpha: 0.65),
            ),
            filled: true,
            fillColor: theme.primaryBackground,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: theme.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: theme.borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: theme.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
