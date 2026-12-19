import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../backend/supabase/supabase.dart';
import '../../../flutter_flow/flutter_flow_theme.dart';
import '../../../services/clinical_history_service.dart';
import '../../../services/doctor_consultation_draft_service.dart';
import '../../../services/doctor_studies_service.dart';
import '../../../services/doctor_subscription_service.dart';
import '../../../services/i18n_service.dart';
import '../../../services/medical_exam_service.dart';
import '../../components/medical_exam_viewer_dialog.dart';
import '../../doctor_agenda_panel/dialogs/medical_print_preview_dialog.dart';
import '../../doctor_agenda_panel/dialogs/schedule_control_dialog.dart';

/// Pestaña 1: Consulta Actual (Atención de Hoy).
/// Permite redactar la evolución médica, diagnosticar, prescribir tratamiento,
/// seleccionar estudios clínicos de la cita, subir resultados al instante y guardar borrador.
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

class _ConsultationActiveTabState extends State<ConsultationActiveTab> {
  final _motivoCtrl = TextEditingController(), _evolucionCtrl = TextEditingController();
  final _diagnosticoCtrl = TextEditingController(), _tratamientoCtrl = TextEditingController();
  final _textoCompletoCtrl = TextEditingController();
  final _medicamentosCtrl = TextEditingController(), _tiempoTratamientoCtrl = TextEditingController(), _diasReposoCtrl = TextEditingController();
  final _paCtrl = TextEditingController(), _fcCtrl = TextEditingController();
  final _tempCtrl = TextEditingController(), _spo2Ctrl = TextEditingController();
  final _frCtrl = TextEditingController(), _pesoCtrl = TextEditingController(), _tallaCtrl = TextEditingController();

  // Alertas clínicas fijas del paciente (Tarea 3.2)
  String _tipoSangre = '';
  String _alergias = '';
  String _antecedentes = '';

  // Fecha de caducidad opcional del documento médico (Tarea 3.5)
  DateTime? _fechaValidez;

  List<String> _estudiosDoctor = [], _estudiosSeleccionados = [];
  List<Map<String, dynamic>> _examenesSubidos = [];
  bool _isLoading = true, _isSavingDraft = false, _isFinalizing = false, _subiendoArchivo = false, _mostrarEstudios = false;
  bool _modoTextoCompleto = false, _mostrarDocumentos = false;
  String _tipoDocumento = 'receta';
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    _inicializarDatos();
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _motivoCtrl, _evolucionCtrl, _diagnosticoCtrl, _tratamientoCtrl,
      _textoCompletoCtrl, _medicamentosCtrl, _tiempoTratamientoCtrl, _diasReposoCtrl,
      _paCtrl, _fcCtrl, _tempCtrl, _spo2Ctrl, _frCtrl, _pesoCtrl, _tallaCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ({double valor, String categoria, Color color})? _calcularImc() {
    final peso = double.tryParse(_pesoCtrl.text.trim().replaceAll(',', '.'));
    final tallaRaw = double.tryParse(_tallaCtrl.text.trim().replaceAll(',', '.'));
    if (peso == null || tallaRaw == null || peso <= 0 || tallaRaw <= 0) return null;
    final metros = tallaRaw > 3.0 ? tallaRaw / 100.0 : tallaRaw;
    if (metros <= 0.3 || metros > 2.6) return null;
    final imc = peso / (metros * metros);
    if (imc < 18.5) {
      return (valor: imc, categoria: 'Bajo peso', color: const Color(0xFF0284C7));
    } else if (imc < 25.0) {
      return (valor: imc, categoria: 'Normal', color: const Color(0xFF059669));
    } else if (imc < 30.0) {
      return (valor: imc, categoria: 'Sobrepeso', color: const Color(0xFFD97706));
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
      if (_pesoCtrl.text.trim().isNotEmpty) 'Peso: ${_pesoCtrl.text.trim()} kg',
      if (_tallaCtrl.text.trim().isNotEmpty) 'Talla: ${_tallaCtrl.text.trim()} cm',
      if (imc != null) 'IMC: ${imc.valor.toStringAsFixed(1)} (${imc.categoria})',
    ];
    return parts.join(' | ');
  }

  void _programarAutoGuardado() {
    if (_isLoading || _isFinalizing || DoctorSubscriptionService.instance.isReadOnly) return;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && !_isFinalizing && !DoctorSubscriptionService.instance.isReadOnly) {
        _guardarBorradorManual(mostrarSnack: false);
      }
    });
  }

  void _restaurarSignosVitales(ConsultaBorrador? borrador) {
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
        if (t.startsWith('SpO2:')) _spo2Ctrl.text = t.replaceFirst('SpO2:', '').trim();
        if (t.startsWith('FR:') && _frCtrl.text.isEmpty) _frCtrl.text = t.replaceFirst('FR:', '').trim();
        if (t.startsWith('Peso:') && _pesoCtrl.text.isEmpty) {
          _pesoCtrl.text = t.replaceFirst('Peso:', '').replaceAll('kg', '').trim();
        }
        if (t.startsWith('Talla:') && _tallaCtrl.text.isEmpty) {
          _tallaCtrl.text = t.replaceFirst('Talla:', '').replaceAll('cm', '').trim();
        }
      }
      return;
    }
    final rawSignos = widget.cita.signosVitales;
    if (rawSignos is Map) {
      _paCtrl.text = rawSignos['pa']?.toString() ?? '';
      _fcCtrl.text = rawSignos['fc']?.toString() ?? '';
      _tempCtrl.text = rawSignos['temp']?.toString() ?? '';
      _spo2Ctrl.text = rawSignos['spo2']?.toString() ?? '';
      _frCtrl.text = rawSignos['fr']?.toString() ?? '';
      _pesoCtrl.text = rawSignos['peso']?.toString() ?? '';
      _tallaCtrl.text = rawSignos['talla']?.toString() ?? '';
      return;
    }
    final notas = widget.cita.notasMedicas;
    if (notas != null && notas.trim().startsWith('{')) {
      try {
        final d = jsonDecode(notas);
        if (d is Map) {
          _paCtrl.text = d['pa']?.toString() ?? ''; _fcCtrl.text = d['fc']?.toString() ?? '';
          _tempCtrl.text = d['temp']?.toString() ?? ''; _spo2Ctrl.text = d['spo2']?.toString() ?? '';
          _frCtrl.text = d['fr']?.toString() ?? '';
          _pesoCtrl.text = d['peso']?.toString() ?? '';
          _tallaCtrl.text = d['talla']?.toString() ?? '';
        }
      } catch (_) {}
    }
  }

  Future<void> _cargarAlertasPaciente() async {
    _tipoSangre = widget.paciente?.data['tipo_sangre']?.toString().trim() ?? '';
    _alergias = widget.paciente?.data['alergias']?.toString().trim() ?? '';
    _antecedentes = widget.paciente?.data['antecedentes']?.toString().trim() ?? '';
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

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.health_and_safety_rounded, color: Color(0xFFE11D48)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Alergias y Antecedentes',
                  style: GoogleFonts.mooli(fontSize: 16, fontWeight: FontWeight.bold),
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
                    labelText: 'Antecedentes Patológicos / Crónicos / Quirúrgicos',
                    hintText: 'Ej. HTA controlada, Diabetes tipo 2, Apendicectomía...',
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
                              content: Text('No se pudieron guardar las alertas: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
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
    await DoctorSubscriptionService.instance.verificarEstadoDoctor(idDoctor: widget.idDoctor);
    await _cargarAlertasPaciente();
    final configs = await DoctorStudiesService.instance.obtenerEstudiosConfigurados(widget.idDoctor);
    final activos = configs.where((c) => c.activo).map((c) => c.titulo).toList();
    _estudiosDoctor = activos.isNotEmpty ? activos : [
      'Hemograma Completo', 'Perfil Lipídico', 'Química Sanguínea',
      'Ecografía Abdominal', 'Radiografía de Tórax', 'Electrocardiograma (ECG)',
    ];

    final borrador = await DoctorConsultationDraftService.instance.obtenerBorrador(widget.cita.id);
    if (borrador != null && borrador.tieneContenido) {
      _motivoCtrl.text = borrador.motivo; _evolucionCtrl.text = borrador.evolucion;
      _diagnosticoCtrl.text = borrador.diagnostico; _tratamientoCtrl.text = borrador.tratamiento;
      _textoCompletoCtrl.text = borrador.textoCompleto;
      _medicamentosCtrl.text = borrador.medicamentos;
      _tiempoTratamientoCtrl.text = borrador.tiempoTratamiento;
      _diasReposoCtrl.text = borrador.diasReposo;
      _modoTextoCompleto = borrador.modoTextoCompleto;
      _tipoDocumento = borrador.tipoDocumento;
      if (borrador.fechaValidez != null && borrador.fechaValidez!.isNotEmpty) {
        _fechaValidez = DateTime.tryParse(borrador.fechaValidez!)?.toLocal();
      }
      _estudiosSeleccionados = List.from(borrador.estudiosSeleccionados);
      _examenesSubidos = List.from(borrador.examenesSubidos);
    } else {
      _motivoCtrl.text = widget.cita.motivo ?? 'Consulta Médica';
    }
    _restaurarSignosVitales(borrador);

    try {
      final examenesDb = await MedicalExamService().obtenerExamenesPorCita(widget.cita.id);
      for (final ex in examenesDb) {
        if (!_examenesSubidos.any((e) => e['id'] == ex.id)) {
          _examenesSubidos.add({'id': ex.id, 'titulo': ex.titulo ?? 'Estudio', 'tipo_examen': ex.tipoExamen ?? 'General', 'archivo_url': ex.archivoUrl ?? '', 'formato': ex.formato ?? 'pdf'});
          if (ex.tipoExamen != null && !_estudiosSeleccionados.contains(ex.tipoExamen)) _estudiosSeleccionados.add(ex.tipoExamen!);
        }
      }
    } catch (_) {}

    for (final c in [
      _motivoCtrl, _evolucionCtrl, _diagnosticoCtrl, _tratamientoCtrl,
      _textoCompletoCtrl, _medicamentosCtrl, _tiempoTratamientoCtrl, _diasReposoCtrl,
      _paCtrl, _fcCtrl, _tempCtrl, _spo2Ctrl, _frCtrl, _pesoCtrl, _tallaCtrl,
    ]) {
      c.addListener(_programarAutoGuardado);
    }
    _pesoCtrl.addListener(() { if (mounted) setState(() {}); });
    _tallaCtrl.addListener(() { if (mounted) setState(() {}); });

    if (mounted) {
      setState(() {
        _mostrarEstudios = _estudiosSeleccionados.isNotEmpty || _examenesSubidos.isNotEmpty;
        _mostrarDocumentos = _medicamentosCtrl.text.trim().isNotEmpty || _diasReposoCtrl.text.trim().isNotEmpty || _fechaValidez != null;
        _isLoading = false;
      });
    }
  }

  Future<void> _guardarBorradorManual({bool mostrarSnack = true}) async {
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
      idCita: widget.cita.id, idPaciente: widget.cita.idPaciente, idDoctor: widget.idDoctor,
      motivo: _motivoCtrl.text.trim(), evolucion: _evolucionCtrl.text.trim(),
      diagnostico: _diagnosticoCtrl.text.trim(), tratamiento: _tratamientoCtrl.text.trim(),
      signosVitales: vitalsStr, estudiosSeleccionados: _estudiosSeleccionados,
      examenesSubidos: _examenesSubidos,
      modoTextoCompleto: _modoTextoCompleto,
      textoCompleto: _textoCompletoCtrl.text.trim(),
      tipoDocumento: _tipoDocumento,
      medicamentos: _medicamentosCtrl.text.trim(),
      tiempoTratamiento: _tiempoTratamientoCtrl.text.trim(),
      diasReposo: _diasReposoCtrl.text.trim(),
      peso: _pesoCtrl.text.trim(),
      talla: _tallaCtrl.text.trim(),
      frecuenciaRespiratoria: _frCtrl.text.trim(),
      fechaValidez: _fechaValidez?.toIso8601String(),
    );

    if (mounted) {
      setState(() => _isSavingDraft = false);
      if (mostrarSnack) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('💾 Borrador guardado exitosamente. Puedes salir y continuar luego.'),
          backgroundColor: Color(0xFF0284C7), duration: Duration(seconds: 2),
        ));
      }
    }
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay paciente asociado para guardar el examen.')));
      return;
    }

    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'dcm', 'dicom'], withData: true,
      );
      if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;

      setState(() => _subiendoArchivo = true);
      final file = res.files.first;

      final nuevoExamen = await MedicalExamService().subirExamen(
        idPaciente: pacId, subidoPorUsuarioId: widget.idDoctor, idDoctor: widget.idDoctor, idCita: widget.cita.id,
        titulo: '$nombreEstudio - ${file.name}', tipoExamen: nombreEstudio, fileName: file.name,
        fileBytes: file.bytes!, fechaEstudio: DateTime.now(), estadoInicial: 'revisado',
        notas: 'Realizado en consulta del ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
      );

      setState(() {
        _examenesSubidos.add({
          'id': nuevoExamen.id, 'titulo': nuevoExamen.titulo ?? nombreEstudio,
          'tipo_examen': nombreEstudio, 'archivo_url': nuevoExamen.archivoUrl ?? '', 'formato': nuevoExamen.formato ?? 'pdf',
        });
        _subiendoArchivo = false;
      });

      await _guardarBorradorManual(mostrarSnack: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('✅ $nombreEstudio subido y vinculado a esta consulta.'), backgroundColor: const Color(0xFF10B981),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _subiendoArchivo = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al subir examen: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _eliminarEstudio(String nombreEstudio, Map<String, dynamic> examen) async {
    if (DoctorSubscriptionService.instance.isReadOnly) {
      if (mounted) {
        DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      }
      return;
    }
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Eliminar estudio', style: GoogleFonts.mooli(fontWeight: FontWeight.bold)),
        content: Text('¿Deseas eliminar "$nombreEstudio" y su archivo adjunto de esta consulta? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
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
        _estudiosSeleccionados.removeWhere((e) => e.toLowerCase() == nombreEstudio.toLowerCase());
      });
      await _guardarBorradorManual(mostrarSnack: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('🗑️ Estudio "$nombreEstudio" eliminado.'), backgroundColor: const Color(0xFF475569)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar estudio: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  String get _tituloDocumentoActual {
    switch (_tipoDocumento) {
      case 'orden':
        return 'Orden Médica (Estudios / Laboratorio)';
      case 'reposo':
        return 'Reposo Médico / Constancia';
      case 'interconsulta':
        return 'Interconsulta / Derivación Médica';
      case 'receta':
      default:
        return 'Receta Médica y Plan de Tratamiento';
    }
  }

  void _abrirVistaPreviaDocumento() {
    final diag = _modoTextoCompleto
        ? (_textoCompletoCtrl.text.trim().isNotEmpty ? _textoCompletoCtrl.text.trim().split('\n').first : '')
        : _diagnosticoCtrl.text.trim();
    final trat = _tratamientoCtrl.text.trim();
    final meds = _medicamentosCtrl.text.trim();
    final estudiosTxt = _estudiosSeleccionados.isNotEmpty ? 'Estudios solicitados: ${_estudiosSeleccionados.join(', ')}' : '';

    String contenido = '';
    if (_tipoDocumento == 'orden') {
      contenido = [if (estudiosTxt.isNotEmpty) estudiosTxt, if (trat.isNotEmpty) trat, if (_modoTextoCompleto && _textoCompletoCtrl.text.trim().isNotEmpty) _textoCompletoCtrl.text.trim()].join('\n\n');
    } else if (_tipoDocumento == 'reposo') {
      final dias = _diasReposoCtrl.text.trim();
      contenido = [
        if (dias.isNotEmpty) 'Se indica reposo médico por $dias días.',
        if (diag.isNotEmpty) 'Diagnóstico: $diag',
        if (trat.isNotEmpty) trat,
      ].join('\n\n');
    } else {
      contenido = _modoTextoCompleto
          ? _textoCompletoCtrl.text.trim()
          : [if (trat.isNotEmpty) trat, if (estudiosTxt.isNotEmpty) estudiosTxt].join('\n\n');
    }

    MedicalPrintPreviewDialog.show(
      context,
      tituloDocumento: _tituloDocumentoActual,
      doctorNombre: 'Doctor',
      pacienteNombre: widget.paciente?.nombre ?? 'Paciente',
      pacienteIdentificacion: widget.paciente?.cedula,
      diagnostico: diag.isNotEmpty ? diag : null,
      contenidoPrincipal: contenido.isNotEmpty ? contenido : 'Emisión de $_tituloDocumentoActual.',
      medicamentos: meds.isNotEmpty ? meds : (trat.isNotEmpty ? trat : null),
      tiempoTratamiento: _tiempoTratamientoCtrl.text.trim().isNotEmpty ? _tiempoTratamientoCtrl.text.trim() : null,
      diasReposo: _diasReposoCtrl.text.trim().isNotEmpty ? _diasReposoCtrl.text.trim() : null,
      fechaValidez: _fechaValidez,
    );
  }

  Future<void> _finalizarConsulta() async {
    await DoctorSubscriptionService.instance.verificarEstadoDoctor(idDoctor: widget.idDoctor);
    if (!mounted) return;
    if (DoctorSubscriptionService.instance.isReadOnly) {
      DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context);
      return;
    }
    final fullText = _textoCompletoCtrl.text.trim();
    final diag = _modoTextoCompleto
        ? (fullText.isNotEmpty ? fullText.split('\n').first : '')
        : _diagnosticoCtrl.text.trim();
    final evo = _modoTextoCompleto ? fullText : _evolucionCtrl.text.trim();
    final mot = _motivoCtrl.text.trim();
    final trat = _tratamientoCtrl.text.trim();

    if (mot.isEmpty && diag.isEmpty && evo.isEmpty && fullText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Por favor ingresa al menos el motivo, evolución o diagnóstico de la consulta.'), backgroundColor: Colors.orange,
      ));
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Finalizar Consulta', style: GoogleFonts.mooli(fontWeight: FontWeight.bold)),
        content: const Text('¿Deseas cerrar y guardar oficialmente esta atención médica? El borrador se consolidará en la historia clínica del paciente.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar editando')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar y Finalizar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    setState(() => _isFinalizing = true);
    try {
      final pacId = widget.cita.idPaciente;
      final imcCalc = _calcularImc();
      final vitalsMap = <String, dynamic>{
        if (_paCtrl.text.trim().isNotEmpty) 'pa': _paCtrl.text.trim(),
        if (_fcCtrl.text.trim().isNotEmpty) 'fc': _fcCtrl.text.trim(),
        if (_tempCtrl.text.trim().isNotEmpty) 'temp': _tempCtrl.text.trim(),
        if (_spo2Ctrl.text.trim().isNotEmpty) 'spo2': _spo2Ctrl.text.trim(),
        if (_frCtrl.text.trim().isNotEmpty) 'fr': _frCtrl.text.trim(),
        if (_pesoCtrl.text.trim().isNotEmpty) 'peso': _pesoCtrl.text.trim(),
        if (_tallaCtrl.text.trim().isNotEmpty) 'talla': _tallaCtrl.text.trim(),
        if (imcCalc != null)
          'imc': '${imcCalc.valor.toStringAsFixed(1)} (${imcCalc.categoria})',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      final tieneVitals = vitalsMap.keys.any((k) => k != 'updated_at');

      if (pacId != null) {
        final vitalsStr = _construirCadenaVitales();
        final meds = _medicamentosCtrl.text.trim();
        final tratFinal = [
          if (meds.isNotEmpty) 'Medicamentos: $meds',
          if (_tiempoTratamientoCtrl.text.trim().isNotEmpty) 'Duración: ${_tiempoTratamientoCtrl.text.trim()}',
          if (trat.isNotEmpty) trat,
          if (_modoTextoCompleto && trat.isEmpty && meds.isEmpty) fullText,
        ].join(' | ');

        await ClinicalHistoryService().guardarHistoriaClinica(
          idPaciente: pacId, idDoctor: widget.idDoctor, idCita: widget.cita.id,
          motivoConsulta: mot.isNotEmpty ? mot : 'Consulta Médica', sintomas: evo,
          examenFisico: vitalsStr, diagnostico: diag.isNotEmpty ? diag : (mot.isNotEmpty ? mot : 'Consulta Médica'),
          tratamiento: tratFinal,
          signosVitalesJson: tieneVitals ? vitalsMap : null,
          datosAdicionalesJson: {
            'tipo_documento': _tipoDocumento,
            'modo_texto_completo': _modoTextoCompleto,
            if (_diasReposoCtrl.text.trim().isNotEmpty) 'dias_reposo': _diasReposoCtrl.text.trim(),
            if (meds.isNotEmpty) 'medicamentos': meds,
            if (_tiempoTratamientoCtrl.text.trim().isNotEmpty) 'tiempo_tratamiento': _tiempoTratamientoCtrl.text.trim(),
            if (_estudiosSeleccionados.isNotEmpty) 'estudios_solicitados': _estudiosSeleccionados,
            if (_fechaValidez != null) 'valido_hasta': _fechaValidez!.toIso8601String(),
          },
        );
      }

      final docClient = DualDatabaseConfig.instance.doctorClient;
      await docClient.from('citas').update({
        'estado': 'completada', 'es_borrador': false, 'borrador_consulta': null,
        'notas_medicas': diag.isNotEmpty ? 'Dx: $diag' : null,
        if (tieneVitals) 'signos_vitales': vitalsMap,
      }).eq('id', widget.cita.id);

      await DoctorConsultationDraftService.instance.limpiarBorrador(widget.cita.id);

      if (mounted) {
        setState(() => _isFinalizing = false);
        _mostrarDialogoExitoImpresion();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isFinalizing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al finalizar consulta: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _mostrarDialogoExitoImpresion() {
    showDialog(
      context: context, barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 28),
          const SizedBox(width: 8),
          Text('Consulta Guardada', style: GoogleFonts.mooli(fontWeight: FontWeight.bold, fontSize: 16)),
        ]),
        content: const Text('La consulta ha sido guardada con éxito en la historia clínica del paciente y los exámenes han sido vinculados a esta fecha.'),
        actionsAlignment: MainAxisAlignment.end,
        actionsOverflowButtonSpacing: 8,
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.event_repeat_rounded, size: 16),
            label: const Text('Agendar Próximo Control'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0D9488),
              side: const BorderSide(color: Color(0xFF99F6E4)),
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
          OutlinedButton.icon(
            icon: const Icon(Icons.print_rounded, size: 16), label: const Text('Imprimir Récipe'),
            onPressed: () async {
              Navigator.pop(ctx);
              final trat = _tratamientoCtrl.text.trim();
              final meds = _medicamentosCtrl.text.trim();
              final diag = _modoTextoCompleto
                  ? (_textoCompletoCtrl.text.trim().isNotEmpty ? _textoCompletoCtrl.text.trim().split('\n').first : '')
                  : _diagnosticoCtrl.text.trim();
              await MedicalPrintPreviewDialog.show(
                context,
                tituloDocumento: _tituloDocumentoActual,
                doctorNombre: 'Doctor',
                pacienteNombre: widget.paciente?.nombre ?? 'Paciente',
                pacienteIdentificacion: widget.paciente?.cedula,
                contenidoPrincipal: trat.isNotEmpty
                    ? trat
                    : (_modoTextoCompleto && _textoCompletoCtrl.text.trim().isNotEmpty
                        ? _textoCompletoCtrl.text.trim()
                        : 'Tratamiento indicado.'),
                diagnostico: diag,
                medicamentos: meds.isNotEmpty ? meds : trat,
                tiempoTratamiento: _tiempoTratamientoCtrl.text.trim().isNotEmpty
                    ? _tiempoTratamientoCtrl.text.trim()
                    : null,
                diasReposo: _diasReposoCtrl.text.trim().isNotEmpty
                    ? _diasReposoCtrl.text.trim()
                    : null,
                fechaValidez: _fechaValidez,
              );
              if (mounted) {
                widget.onConsultaFinalizada();
              }
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white),
            onPressed: () { Navigator.pop(ctx); widget.onConsultaFinalizada(); },
            child: const Text('Volver a la Agenda'),
          ),
        ],
      ),
    );
  }

  Widget _buildBannerAlertasClinicas(FlutterFlowTheme theme, bool isEs) {
    final tieneAlergias = _alergias.trim().isNotEmpty;
    final tieneAntecedentes = _antecedentes.trim().isNotEmpty;
    final tieneSangre = _tipoSangre.trim().isNotEmpty;

    final accentColor = tieneAlergias
        ? const Color(0xFFEF4444)
        : (tieneAntecedentes || tieneSangre
            ? const Color(0xFFD97706)
            : theme.secondaryText);
    final bgColor = tieneAlergias
        ? const Color(0xFFEF4444).withValues(alpha: theme.isDark ? 0.16 : 0.08)
        : (tieneAntecedentes || tieneSangre
            ? const Color(0xFFF59E0B).withValues(alpha: theme.isDark ? 0.14 : 0.08)
            : theme.surfaceTint);
    final borderColor = tieneAlergias
        ? const Color(0xFFEF4444).withValues(alpha: 0.5)
        : (tieneAntecedentes || tieneSangre
            ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
            : theme.borderColor);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: tieneAlergias ? 1.4 : 1),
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
                color: accentColor,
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
                              ? 'ALERTA DE ALERGIAS Y ANTECEDENTES'
                              : 'ALLERGIES & MEDICAL HISTORY ALERT')
                          : (isEs
                              ? 'Alertas Clínicas, Alergias y Antecedentes'
                              : 'Clinical Alerts, Allergies & History'),
                      style: GoogleFonts.mooli(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: accentColor,
                      ),
                    ),
                    if (tieneSangre)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withValues(alpha: theme.isDark ? 0.24 : 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          '🩸 ${isEs ? "Grupo" : "Blood"}: $_tipoSangre',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: theme.isDark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C),
                          ),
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
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: accentColor,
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
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: tieneAlergias
                      ? (theme.isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                      : theme.secondaryText,
                ),
              ),
              Expanded(
                child: Text(
                  tieneAlergias
                      ? _alergias
                      : (isEs ? 'Sin alergias conocidas registradas.' : 'No known allergies recorded.'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: tieneAlergias ? FontWeight.w700 : FontWeight.normal,
                    color: tieneAlergias
                        ? (theme.isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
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
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.secondaryText,
                  ),
                ),
                Expanded(
                  child: Text(
                    _antecedentes,
                    style: TextStyle(fontSize: 12, color: theme.primaryText),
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
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (DoctorSubscriptionService.instance.isReadOnly) const DoctorReadOnlyBannerWidget(),
        _buildBannerAlertasClinicas(theme, isEs),
        _buildSeccionSignosVitales(theme, isEs),
        const SizedBox(height: 16),
        _buildSeccionClinica(theme, isEs),
        const SizedBox(height: 16),
        _buildSeccionDocumentos(theme, isEs),
        const SizedBox(height: 16),
        _buildSeccionEstudios(theme, isEs),
        const SizedBox(height: 24),
        _buildBarraAccionesInferior(isEs),
      ],
    );
  }

  Widget _buildSeccionSignosVitales(FlutterFlowTheme theme, bool isEs) {
    final imc = _calcularImc();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor),
        boxShadow: theme.isDark
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.monitor_heart_rounded, color: Color(0xFFE11D48), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEs
                      ? 'Signos Vitales y Antropometría de Esta Consulta'
                      : 'Vital Signs & Anthropometrics',
                  style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
              ),
              if (imc != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: imc.color.withValues(alpha: theme.isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: imc.color.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    '${isEs ? "IMC" : "BMI"}: ${imc.valor.toStringAsFixed(1)} • ${imc.categoria}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: imc.color,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth >= 640
                  ? (constraints.maxWidth - 36) / 4
                  : (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Presión Arterial (PA)' : 'Blood Pressure (BP)', _paCtrl, 'Ej: 120/80 mmHg')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Frec. Cardíaca (FC)' : 'Heart Rate (HR)', _fcCtrl, isEs ? 'Ej: 76 lpm' : 'E.g., 76 bpm')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Temperatura (°C)' : 'Temperature (°C)', _tempCtrl, 'Ej: 36.5 °C')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Saturación (SpO2)' : 'Oxygen Sat (SpO2)', _spo2Ctrl, 'Ej: 98 %')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Frec. Respiratoria (FR)' : 'Resp. Rate (RR)', _frCtrl, 'Ej: 16 rpm')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Peso (kg)' : 'Weight (kg)', _pesoCtrl, 'Ej: 70.5')),
                  SizedBox(width: itemWidth, child: _buildInput(theme, isEs ? 'Talla (cm)' : 'Height (cm)', _tallaCtrl, 'Ej: 172')),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionClinica(FlutterFlowTheme theme, bool isEs) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderColor),
        boxShadow: theme.isDark
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.medical_information_rounded, color: Color(0xFF0284C7), size: 20),
                const SizedBox(width: 8),
                Text(
                  isEs ? 'Evolución y Diagnóstico de Hoy' : 'Today\'s Clinical Note & Diagnosis',
                  style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
                ),
              ],
            ),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  icon: const Icon(Icons.view_agenda_outlined, size: 15),
                  label: Text(isEs ? 'Por Bloques' : 'Structured', style: const TextStyle(fontSize: 12)),
                ),
                ButtonSegment<bool>(
                  value: true,
                  icon: const Icon(Icons.notes_rounded, size: 15),
                  label: Text(isEs ? 'Texto Completo' : 'Free Text', style: const TextStyle(fontSize: 12)),
                ),
              ],
              selected: {_modoTextoCompleto},
              onSelectionChanged: (sel) {
                setState(() => _modoTextoCompleto = sel.first);
                _guardarBorradorManual(mostrarSnack: false);
              },
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildInput(theme, isEs ? 'Motivo de Consulta' : 'Chief Complaint', _motivoCtrl, isEs ? 'Ej: Dolor abdominal recurrente, fiebre...' : 'E.g., Recurrent abdominal pain, fever...', maxLines: 1),
        const SizedBox(height: 10),
        if (_modoTextoCompleto) ...[
          _buildInput(
            theme,
            isEs
                ? 'Nota Clínica Completa (Evolución, Diagnóstico e Indicaciones)'
                : 'Complete Clinical Note (Progress, Diagnosis & Plan)',
            _textoCompletoCtrl,
            isEs
                ? 'Redacta la evolución completa del paciente en párrafos libres...'
                : 'Write the complete clinical note in free paragraphs...',
            maxLines: 9,
          ),
        ] else ...[
          _buildInput(theme, isEs ? 'Evolución / Síntomas Actuales' : 'Clinical Progress / Current Symptoms', _evolucionCtrl, isEs ? 'Descripción del estado del paciente en la consulta de hoy...' : 'Description of the patient\'s current status...', maxLines: 3),
          const SizedBox(height: 10),
          _buildInput(theme, isEs ? 'Diagnóstico' : 'Diagnosis', _diagnosticoCtrl, isEs ? 'Ej: Gastroenteritis aguda, Hipertensión arterial...' : 'E.g., Acute gastroenteritis, Hypertension...', maxLines: 2),
          const SizedBox(height: 10),
          _buildInput(theme, isEs ? 'Tratamiento / Récipe Médico / Indicaciones' : 'Treatment / Prescription / Instructions', _tratamientoCtrl, isEs ? 'Medicamentos, dosis, frecuencia y cuidados indicados...' : 'Medications, dosage, frequency, and care instructions...', maxLines: 4),
        ],
      ]),
    );

  Widget _buildSeccionDocumentos(FlutterFlowTheme theme, bool isEs) {
    final tipos = <Map<String, dynamic>>[
      {'id': 'receta', 'label': isEs ? 'Receta Médica' : 'Prescription', 'icon': Icons.medication_rounded},
      {'id': 'orden', 'label': isEs ? 'Orden de Exámenes' : 'Lab / Study Order', 'icon': Icons.assignment_rounded},
      {'id': 'reposo', 'label': isEs ? 'Reposo Médico' : 'Medical Leave', 'icon': Icons.hotel_rounded},
      {'id': 'interconsulta', 'label': isEs ? 'Interconsulta' : 'Referral', 'icon': Icons.send_rounded},
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.45 : 0.25)),
        boxShadow: theme.isDark
            ? null
            : [BoxShadow(color: const Color(0xFF7C3AED).withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(children: [
                  const Icon(Icons.description_rounded, color: Color(0xFF7C3AED), size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isEs ? 'Documentos Médicos de Esta Consulta' : 'Medical Documents for This Visit',
                      style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
              Switch.adaptive(
                value: _mostrarDocumentos,
                activeTrackColor: const Color(0xFF7C3AED),
                onChanged: (v) => setState(() => _mostrarDocumentos = v),
              ),
            ],
          ),
          if (_mostrarDocumentos) ...[
            const SizedBox(height: 6),
            Text(
              isEs
                  ? 'Prepara e imprime recetas, órdenes de estudios, reposos o interconsultas directamente desde aquí.'
                  : 'Prepare and print prescriptions, study orders, medical leaves, or referrals directly here.',
              style: TextStyle(fontSize: 12, color: theme.secondaryText),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tipos.map((t) {
                final selected = _tipoDocumento == t['id'];
                return ChoiceChip(
                  avatar: Icon(
                    t['icon'] as IconData,
                    size: 16,
                    color: selected ? const Color(0xFF8B5CF6) : theme.secondaryText,
                  ),
                  label: Text(
                    t['label'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      color: selected
                          ? (theme.isDark ? const Color(0xFFDDD6FE) : const Color(0xFF5B21B6))
                          : theme.primaryText,
                    ),
                  ),
                  selected: selected,
                  selectedColor: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.3 : 0.14),
                  backgroundColor: theme.surfaceTint,
                  side: BorderSide(color: selected ? const Color(0xFF7C3AED) : theme.borderColor),
                  onSelected: (_) {
                    setState(() => _tipoDocumento = t['id'] as String);
                    _guardarBorradorManual(mostrarSnack: false);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            if (_tipoDocumento == 'receta') ...[
              _buildInput(theme, isEs ? 'Medicamentos y Dosis (para el Récipe)' : 'Medications & Dosage', _medicamentosCtrl, 'Ej: Amoxicilina 500mg cada 8h, Ibuprofeno 400mg...', maxLines: 2),
              const SizedBox(height: 10),
              _buildInput(theme, isEs ? 'Duración del Tratamiento' : 'Treatment Duration', _tiempoTratamientoCtrl, isEs ? 'Ej: 7 días' : 'E.g., 7 days', maxLines: 1),
            ] else if (_tipoDocumento == 'reposo') ...[
              _buildInput(theme, isEs ? 'Días de Reposo Médico' : 'Days of Medical Leave', _diasReposoCtrl, 'Ej: 3', maxLines: 1),
            ] else if (_tipoDocumento == 'orden') ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.surfaceTint,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.borderColor),
                ),
                child: Text(
                  _estudiosSeleccionados.isEmpty
                      ? (isEs
                          ? 'Tip: Selecciona los estudios abajo en "Estudios y Exámenes" para incluirlos automáticamente en la orden.'
                          : 'Tip: Select studies below under "Studies & Exams" to automatically include them in this order.')
                      : '${isEs ? "Estudios incluidos en la orden" : "Studies included"}: ${_estudiosSeleccionados.join(', ')}',
                  style: TextStyle(fontSize: 12, color: _estudiosSeleccionados.isEmpty ? theme.secondaryText : theme.primaryText),
                ),
              ),
            ],
            const SizedBox(height: 12),
            // Validez / Caducidad opcional del documento (Tarea 3.5)
            Row(
              children: [
                const Icon(Icons.event_available_outlined, size: 16, color: Color(0xFFD97706)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _fechaValidez != null
                        ? '${isEs ? "Válido hasta" : "Valid until"}: ${DateFormat('dd/MM/yyyy').format(_fechaValidez!)}'
                        : (isEs
                            ? 'Vigencia / Válido hasta (Opcional): Sin vencimiento'
                            : 'Validity / Valid until (Optional): No expiration'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.primaryText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(isEs ? 'Sin vencimiento' : 'No expiration', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez == null,
                  onSelected: (_) {
                    setState(() => _fechaValidez = null);
                    _guardarBorradorManual(mostrarSnack: false);
                  },
                ),
                ChoiceChip(
                  label: Text(isEs ? '7 días' : '7 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 5 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 7,
                  onSelected: (_) {
                    setState(() => _fechaValidez = DateTime.now().add(const Duration(days: 7)));
                    _guardarBorradorManual(mostrarSnack: false);
                  },
                ),
                ChoiceChip(
                  label: Text(isEs ? '15 días' : '15 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 13 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 16,
                  onSelected: (_) {
                    setState(() => _fechaValidez = DateTime.now().add(const Duration(days: 15)));
                    _guardarBorradorManual(mostrarSnack: false);
                  },
                ),
                ChoiceChip(
                  label: Text(isEs ? '30 días' : '30 days', style: const TextStyle(fontSize: 11)),
                  selected: _fechaValidez != null &&
                      _fechaValidez!.difference(DateTime.now()).inDays >= 28 &&
                      _fechaValidez!.difference(DateTime.now()).inDays <= 31,
                  onSelected: (_) {
                    setState(() => _fechaValidez = DateTime.now().add(const Duration(days: 30)));
                    _guardarBorradorManual(mostrarSnack: false);
                  },
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_rounded, size: 13),
                  label: Text(isEs ? 'Elegir fecha' : 'Pick date', style: const TextStyle(fontSize: 11)),
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _fechaValidez ?? now.add(const Duration(days: 15)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _fechaValidez = picked);
                      _guardarBorradorManual(mostrarSnack: false);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.print_rounded, size: 17),
                label: Text(
                  isEs
                      ? 'Previsualizar / Imprimir ${_tituloDocumentoActual.split(' ').first}'
                      : 'Preview / Print Document',
                ),
                onPressed: _abrirVistaPreviaDocumento,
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.45 : 0.25)),
        boxShadow: theme.isDark
            ? null
            : [BoxShadow(color: const Color(0xFF0284C7).withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(children: [
                  const Icon(Icons.biotech_rounded, color: Color(0xFF0D9488), size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isEs ? 'Estudios y Exámenes de ESTA Consulta' : 'Studies & Exams for This Visit',
                      style: GoogleFonts.mooli(fontSize: 15, fontWeight: FontWeight.bold, color: theme.primaryText),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
              ),
              if (_subiendoArchivo)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              Switch.adaptive(
                value: _mostrarEstudios,
                activeTrackColor: const Color(0xFF0D9488),
                onChanged: (v) => setState(() => _mostrarEstudios = v),
              ),
            ],
          ),
          if (_mostrarEstudios) ...[
          const SizedBox(height: 6),
          Text(
            isEs
                ? 'Selecciona los estudios de esta cita y sube los resultados directamente para vincularlos.'
                : 'Select studies for this visit and upload results directly to link them.',
            style: TextStyle(fontSize: 12, color: theme.secondaryText),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: _estudiosDoctor.map((est) {
              final sel = _estudiosSeleccionados.any((e) => e.toLowerCase() == est.toLowerCase());
              final yaSubido = _examenesSubidos.any(
                (e) =>
                    (e['tipo_examen']?.toString().toLowerCase() == est.toLowerCase()) ||
                    (e['titulo']?.toString().toLowerCase().contains(est.toLowerCase()) ?? false),
              );
              return FilterChip(
                label: Text(
                  yaSubido ? '$est (${isEs ? "Ya agregado" : "Added"})' : est,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: (sel || yaSubido) ? FontWeight.bold : FontWeight.normal,
                    color: yaSubido
                        ? (theme.isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D))
                        : (sel
                            ? (theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1))
                            : theme.primaryText),
                  ),
                ),
                selected: sel || yaSubido,
                selectedColor: (yaSubido ? const Color(0xFF16A34A) : const Color(0xFF0284C7))
                    .withValues(alpha: theme.isDark ? 0.25 : 0.14),
                backgroundColor: theme.surfaceTint,
                checkmarkColor: yaSubido ? const Color(0xFF16A34A) : const Color(0xFF0284C7),
                side: BorderSide(
                  color: yaSubido
                      ? const Color(0xFF16A34A).withValues(alpha: 0.5)
                      : (sel ? const Color(0xFF0284C7) : theme.borderColor),
                ),
                onSelected: yaSubido
                    ? null
                    : (val) {
                        setState(() {
                          if (val) {
                            if (!_estudiosSeleccionados.any((e) => e.toLowerCase() == est.toLowerCase())) {
                              _estudiosSeleccionados.add(est);
                            }
                          } else {
                            _estudiosSeleccionados.removeWhere((e) => e.toLowerCase() == est.toLowerCase());
                          }
                        });
                        _guardarBorradorManual(mostrarSnack: false);
                      },
              );
            }).toList(),
          ),
          if (_estudiosSeleccionados.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 6),
            Text(
              isEs ? 'Estudios elegidos para esta cita:' : 'Selected studies for this visit:',
              style: GoogleFonts.mooli(fontSize: 13, fontWeight: FontWeight.bold, color: theme.primaryText),
            ),
            const SizedBox(height: 8),
            Column(
              children: _estudiosSeleccionados.map((est) {
                final subido = _examenesSubidos.where((e) => e['tipo_examen'] == est || (e['titulo'] as String? ?? '').contains(est)).toList();
                final tieneArchivo = subido.isNotEmpty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: tieneArchivo
                        ? const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.16 : 0.08)
                        : theme.surfaceTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: tieneArchivo
                          ? const Color(0xFF16A34A).withValues(alpha: 0.45)
                          : theme.borderColor,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(tieneArchivo ? Icons.task_alt_rounded : Icons.pending_actions_rounded, size: 18, color: tieneArchivo ? const Color(0xFF16A34A) : const Color(0xFFF59E0B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(est, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText)),
                            Text(
                              tieneArchivo
                                  ? (isEs ? 'Archivo adjunto vinculado a esta cita' : 'Attached file linked to this visit')
                                  : (isEs ? 'Pendiente por subir resultado' : 'Pending result upload'),
                              style: TextStyle(
                                fontSize: 11,
                                color: tieneArchivo
                                    ? (theme.isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D))
                                    : theme.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (tieneArchivo) ...[
                        IconButton(
                          tooltip: isEs ? 'Previsualizar examen' : 'Preview exam',
                          icon: const Icon(Icons.visibility_rounded, size: 18, color: Color(0xFF0284C7)),
                          onPressed: () => MedicalExamViewerDialog.show(
                            context,
                            examen: ExamenesMedicosRow({
                              'id': subido.first['id'],
                              'titulo': subido.first['titulo'],
                              'tipo_examen': subido.first['tipo_examen'],
                              'archivo_url': subido.first['archivo_url'],
                              'formato': subido.first['formato'],
                              'created_at': DateTime.now().toUtc().toIso8601String(),
                            }),
                            paciente: widget.paciente,
                          ),
                        ),
                        IconButton(
                          tooltip: isEs ? 'Cambiar archivo' : 'Replace file',
                          icon: Icon(Icons.upload_file_rounded, size: 18, color: theme.secondaryText),
                          onPressed: () => _subirArchivoParaEstudio(est),
                        ),
                        IconButton(
                          tooltip: isEs ? 'Eliminar estudio' : 'Delete study',
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                          onPressed: () => _eliminarEstudio(est, subido.first),
                        ),
                      ] else ...[
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7), foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          icon: const Icon(Icons.attach_file_rounded, size: 14),
                          label: Text(isEs ? 'Subir Resultado' : 'Upload Result'),
                          onPressed: () => _subirArchivoParaEstudio(est),
                        ),
                        IconButton(
                          tooltip: isEs ? 'Quitar de esta consulta' : 'Remove from visit',
                          icon: Icon(Icons.close_rounded, size: 18, color: theme.secondaryText),
                          onPressed: () {
                            setState(() {
                              _estudiosSeleccionados.removeWhere((e) => e.toLowerCase() == est.toLowerCase());
                            });
                            _guardarBorradorManual(mostrarSnack: false);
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

  Widget _buildBarraAccionesInferior(bool isEs) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14), side: const BorderSide(color: Color(0xFF0284C7)),
              foregroundColor: const Color(0xFF0284C7), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: _isSavingDraft
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(
              _isSavingDraft
                  ? (isEs ? 'Guardando...' : 'Saving...')
                  : (isEs ? 'Guardar Borrador' : 'Save Draft'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () => _guardarBorradorManual(mostrarSnack: true),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          flex: 3,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14), backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: _isFinalizing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.done_all_rounded, size: 20),
            label: Text(
              _isFinalizing
                  ? (isEs ? 'Finalizando...' : 'Finalizing...')
                  : (isEs ? 'Guardar y Finalizar Consulta' : 'Save & Finish Consultation'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            onPressed: _finalizarConsulta,
          ),
        ),
      ],
    );
  }

  Widget _buildInput(FlutterFlowTheme theme, String label, TextEditingController controller, String hint, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.mooli(fontSize: 12, fontWeight: FontWeight.bold, color: theme.secondaryText)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          maxLines: maxLines,
          style: TextStyle(fontSize: 13, color: theme.primaryText),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 12, color: theme.secondaryText.withValues(alpha: 0.65)),
            filled: true,
            fillColor: theme.surfaceTint,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: theme.borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: theme.borderColor)),
          ),
          onChanged: (_) => _guardarBorradorManual(mostrarSnack: false),
        ),
      ],
    );
  }
}
