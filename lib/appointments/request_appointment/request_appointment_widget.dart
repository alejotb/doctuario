import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../flutter_flow/flutter_flow_util.dart';
import '../../index.dart';
import '../../my_account/my_account/family_linking_modal.dart';
import '../../services/i18n_service.dart';
import '../../services/patient_account_linking_service.dart';
import '../../services/payment_proof_service.dart';
import '../../services/symptom_triage_service.dart';
import '../../services/location_maps_service.dart';
import '../../services/appointment_sync_service.dart';
import '../../services/doctors_service.dart';
import '../../components/loading_button.dart';
import '../../components/skeleton_shimmer.dart';

class RequestAppointmentWidget extends StatefulWidget {
  final String idDoctor;
  final String? alias;
  final String? nombreDoctor;
  final String? especialidadDoctor;
  final DateTime? fechaHoraInicial;
  final String? idSedeInicial;
  final String? modalidadInicial;

  const RequestAppointmentWidget({
    super.key,
    this.idDoctor = '',
    this.alias,
    this.nombreDoctor,
    this.especialidadDoctor,
    this.fechaHoraInicial,
    this.idSedeInicial,
    this.modalidadInicial,
  });

  static String routeName = 'RequestAppointment';
  static String routePath = '/requestAppointment';

  @override
  State<RequestAppointmentWidget> createState() =>
      _RequestAppointmentWidgetState();
}

class _RequestAppointmentWidgetState extends State<RequestAppointmentWidget> {
  late String _resolvedDoctorId;
  List<DoctorSedesRow> _sedes = [];
  String? _sedeSeleccionadaId;
  DateTime _fechaSeleccionada = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _horaSeleccionada = const TimeOfDay(hour: 9, minute: 0);

  final _motivoCtrl = TextEditingController();
  final _doctorRefCtrl = TextEditingController();
  final _referenciaPagoCtrl = TextEditingController();
  String _lazoFamiliar = 'Hijo(a)';
  String _ciudadPaciente = '';

  // Grupo familiar dependiente (Tarea 3.1)
  UsuariosRow? _usuarioTitular;
  List<FamiliarDependiente> _familiares = [];
  String? _pacienteSeleccionadoId;

  // Datos y comprobante opcional de pago (Tarea 3.4)
  DoctorPaymentMethods? _datosPagoDoctor;
  String _metodoPagoSeleccionado = 'Pago Móvil';
  Uint8List? _comprobanteBytes;
  String? _comprobanteFileName;

  bool _esFamiliarMedico = false;
  bool _isLoading = true;
  bool _isSaving = false;
  int _duracionCitaMinutos = 30;
  SymptomTriageResult? _triageResult;

  @override
  void initState() {
    super.initState();
    _resolvedDoctorId = widget.idDoctor;
    if (widget.fechaHoraInicial != null) {
      _fechaSeleccionada = widget.fechaHoraInicial!;
      _horaSeleccionada = TimeOfDay(
        hour: widget.fechaHoraInicial!.hour,
        minute: widget.fechaHoraInicial!.minute,
      );
    }
    if (widget.idSedeInicial != null) {
      _sedeSeleccionadaId = widget.idSedeInicial;
    }
    _cargarDatosDoctor();
  }

  @override
  void dispose() {
    _motivoCtrl.dispose();
    _doctorRefCtrl.dispose();
    _referenciaPagoCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarFamiliares(String uid) async {
    try {
      final fams = await PatientAccountLinkingService.instance
          .obtenerFamiliaresDependientes(uid);
      if (mounted) {
        setState(() {
          _familiares = fams;
          _pacienteSeleccionadoId ??= uid;
        });
      }
    } catch (_) {}
  }

  Future<void> _cargarDatosDoctor() async {
    setState(() => _isLoading = true);
    try {
      _resolvedDoctorId = await DoctorsService.instance.resolveDoctorId(
        idDoctor: widget.idDoctor,
        alias: widget.alias,
      );
      _sedes = await DoctorSedesTable().queryRows(
        queryFn: (q) => q.eq('id_doctor', _resolvedDoctorId),
      );
      if (_sedes.isNotEmpty) {
        _detectarSedeParaFecha(_fechaSeleccionada);
      }

      try {
        final docRow = await SupaFlow.client
            .from('doctores')
            .select('duracion_cita_minutos, datos_pago')
            .eq('id', _resolvedDoctorId)
            .maybeSingle();
        final dur = (docRow?['duracion_cita_minutos'] as num?)?.toInt();
        if (dur != null && dur >= 10 && dur <= 240) {
          _duracionCitaMinutos = dur;
        }
        final rawPago = docRow?['datos_pago'];
        if (rawPago is Map) {
          final parsed = DoctorPaymentMethods.fromJson(
            Map<String, dynamic>.from(rawPago),
          );
          if (parsed.tieneAlgunMetodo) {
            _datosPagoDoctor = parsed;
            if (parsed.tienePagoMovil) {
              _metodoPagoSeleccionado = 'Pago Móvil';
            } else if (parsed.tieneTransferencia) {
              _metodoPagoSeleccionado = 'Transferencia';
            } else if (parsed.tieneZelle) {
              _metodoPagoSeleccionado = 'Zelle';
            } else {
              _metodoPagoSeleccionado = 'Efectivo en consultorio';
            }
          }
        }
      } catch (_) {}

      final currentUserId = SupaFlow.client.auth.currentUser?.id;
      if (currentUserId != null) {
        _pacienteSeleccionadoId ??= currentUserId;
        final u = await UsuariosTable().querySingleRow(
          queryFn: (q) => q.eq('id', currentUserId),
        );
        if (u.isNotEmpty) {
          final user = u.first;
          _usuarioTitular = user;
          _esFamiliarMedico = user.esFamiliarMedico ?? false;
          _doctorRefCtrl.text = user.doctorReferenciaNombre ?? user.nombreDoctorColega ?? '';
          _lazoFamiliar = user.lazoFamiliar ?? 'Hijo(a)';
          _ciudadPaciente = user.ciudadOrigen ?? '';
        }
        await _cargarFamiliares(currentUserId);
      }
    } catch (e) {
      debugPrint('Error cargando datos para agendar: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _seleccionarComprobante() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      withData: true,
    );
    if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;
    final file = res.files.first;
    if (file.bytes!.lengthInBytes > PaymentProofService.maxFileBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('El comprobante supera el límite de 5 MB.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }
    setState(() {
      _comprobanteBytes = file.bytes;
      _comprobanteFileName = file.name;
    });
  }

  void _detectarSedeParaFecha(DateTime fecha) {
    if (_sedes.isEmpty) return;
    if (_sedes.length == 1) {
      _sedeSeleccionadaId = _sedes.first.id;
      return;
    }
    const diasCortos = ['', 'lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'];
    const diasLargos = ['', 'lunes', 'martes', 'miércoles', 'miercoles', 'jueves', 'viernes', 'sábado', 'sabado', 'domingo'];
    final dIdx = fecha.weekday;
    for (final s in _sedes) {
      final d = (s.diasAtencion ?? '').toLowerCase();
      if (d.contains(diasCortos[dIdx]) ||
          d.contains(diasLargos[dIdx]) ||
          (d.contains('lunes a viernes') && dIdx <= 5) ||
          d.contains('todos los d')) {
        _sedeSeleccionadaId = s.id;
        return;
      }
    }
    _sedeSeleccionadaId ??= _sedes.first.id;
  }

  DoctorSedesRow? get _sedeSeleccionada {
    if (_sedeSeleccionadaId == null) return null;
    final matches = _sedes.where((s) => s.id == _sedeSeleccionadaId);
    return matches.isNotEmpty ? matches.first : null;
  }

  void _evaluarSintomas(String texto) {
    if (texto.trim().length < 4) {
      setState(() => _triageResult = null);
      return;
    }
    final res = SymptomTriageService().evaluarSintomas(texto);
    setState(() => _triageResult = res);
  }

  Future<void> _solicitarCita() async {
    final currentUserId = SupaFlow.client.auth.currentUser?.id;
    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor inicia sesión para solicitar tu cita.')),
      );
      return;
    }

    final pacienteObjetivoId = _pacienteSeleccionadoId ?? currentUserId;

    if (currentUserId == _resolvedDoctorId && pacienteObjetivoId == currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No puedes solicitar una cita médica contigo mismo.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    if (_sedeSeleccionadaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El médico aún no tiene una sede configurada para esta fecha.')),
      );
      return;
    }

    final now = DateTime.now();
    final hoy = DateTime(now.year, now.month, now.day);
    final fechaElegida = DateTime(_fechaSeleccionada.year, _fechaSeleccionada.month, _fechaSeleccionada.day);
    if (fechaElegida.isBefore(hoy)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pueden solicitar citas en fechas anteriores al día de hoy.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final sede = _sedeSeleccionada;
      final modalidad = widget.modalidadInicial ?? (sede?.modalidadAtencion ?? 'hora_fija');

      bool esForaneoAuto = false;
      if (_ciudadPaciente.trim().isNotEmpty && sede != null) {
        final ciudadSede = (sede.ciudad ?? '').toLowerCase().trim();
        final ciudadPac = _ciudadPaciente.toLowerCase().trim();
        if (ciudadSede.isNotEmpty && !ciudadPac.contains(ciudadSede) && !ciudadSede.contains(ciudadPac)) {
          esForaneoAuto = true;
        }
      }

      await UsuariosTable().update(
        data: {
          'es_familiar_medico': _esFamiliarMedico,
          'doctor_referencia_nombre': _esFamiliarMedico ? _doctorRefCtrl.text.trim() : null,
          'nombre_doctor_colega': _esFamiliarMedico ? _doctorRefCtrl.text.trim() : null,
          'lazo_familiar': _esFamiliarMedico ? _lazoFamiliar : null,
          'es_foraneo': esForaneoAuto,
        },
        matchingRows: (q) => q.eq('id', currentUserId),
      );

      final fechaHoraCompleta = DateTime(
        _fechaSeleccionada.year,
        _fechaSeleccionada.month,
        _fechaSeleccionada.day,
        _horaSeleccionada.hour,
        _horaSeleccionada.minute,
      );

      final duracionEfectiva =
          (sede?.duracionConsultaMinutos != null && sede!.duracionConsultaMinutos! >= 10)
              ? sede.duracionConsultaMinutos!
              : _duracionCitaMinutos;

      // Subir comprobante de pago opcional al bucket privado si el paciente adjuntó captura
      String? comprobantePath;
      if (_comprobanteBytes != null && _comprobanteFileName != null) {
        comprobantePath = await PaymentProofService.instance.subirComprobantePago(
          idPaciente: pacienteObjetivoId,
          fileName: _comprobanteFileName!,
          bytes: _comprobanteBytes!,
        );
      }

      final refPago = _referenciaPagoCtrl.text.trim();
      final tieneComprobanteORef = (comprobantePath != null && comprobantePath.isNotEmpty) || refPago.isNotEmpty;

      final motivoTexto = _motivoCtrl.text.trim();
      final res = await AppointmentSyncService.instance.solicitarCitaPaciente(
        idDoctor: _resolvedDoctorId,
        idPaciente: pacienteObjetivoId,
        idSede: _sedeSeleccionadaId!,
        fechaHora: fechaHoraCompleta,
        modalidadAtencion: modalidad,
        motivo: motivoTexto.isEmpty ? 'Consulta Médica Presencial' : motivoTexto,
        duracionMinutos: duracionEfectiva,
        tratoEspecial: _esFamiliarMedico,
        comprobantePagoUrl: comprobantePath,
        referenciaPago: refPago.isNotEmpty ? refPago : null,
        metodoPago: tieneComprobanteORef ? _metodoPagoSeleccionado : null,
      );

      if (motivoTexto.isNotEmpty && _triageResult != null) {
        await SymptomTriageService().guardarTriage(
          idPaciente: pacienteObjetivoId,
          idCita: res['id'] as String,
          descripcionSintomas: motivoTexto,
          resultado: _triageResult!,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tieneComprobanteORef
                  ? '🟡 ¡Solicitud y comprobante enviados! Recepción verificará tu pago y confirmará la cita.'
                  : '🟡 ¡Solicitud de cita enviada! En espera de confirmación del consultorio.',
            ),
            backgroundColor: const Color(0xFFD97706),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al agendar: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildFormSkeleton() {
    return const SkeletonShimmer(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: double.infinity, height: 75),
            SizedBox(height: 18),
            SkeletonLine(width: 140, height: 16),
            SizedBox(height: 8),
            SkeletonBox(width: double.infinity, height: 48),
            SizedBox(height: 18),
            SkeletonLine(width: 160, height: 16),
            SizedBox(height: 8),
            SkeletonBox(width: double.infinity, height: 100),
            SizedBox(height: 18),
            SkeletonLine(width: 180, height: 16),
            SizedBox(height: 8),
            SkeletonBox(width: double.infinity, height: 60),
            SizedBox(height: 24),
            SkeletonBox(width: double.infinity, height: 48),
          ],
        ),
      ),
    );
  }

  void _volverAtras() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.goNamed(HomeWidget.routeName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final sedeActual = _sedeSeleccionada;
    final esOrdenLlegada = (widget.modalidadInicial ?? sedeActual?.modalidadAtencion) == 'orden_llegada';

    final quickReasons = isEs
        ? ['Control preventivo', 'Seguimiento médico', 'Revisión de exámenes']
        : ['Preventive checkup', 'Medical follow-up', 'Lab review'];

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardSurface,
            border: Border(bottom: BorderSide(color: theme.borderColor)),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back_rounded, color: theme.primaryText),
                        tooltip: isEs ? 'Volver' : 'Back',
                        onPressed: _volverAtras,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          isEs ? 'Solicitar Cita Médica' : 'Request Medical Appointment',
                          style: theme.headlineMd,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _buildFormSkeleton(),
              ),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24.0 : 16.0,
                vertical: isDesktop ? 28.0 : 16.0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Container(
                    padding: EdgeInsets.all(isDesktop ? 24.0 : 16.0),
                    decoration: BoxDecoration(
                      color: theme.cardSurface,
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Specialist summary banner
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.primaryContainer.withValues(alpha: theme.isDark ? 0.45 : 0.6),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.primary.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: theme.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(Icons.medical_services_outlined, color: theme.onPrimary, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Dr(a). ${widget.nombreDoctor ?? (isEs ? "Especialista" : "Specialist")}',
                                      style: theme.titleMd,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.especialidadDoctor ?? (isEs ? 'Medicina General' : 'General Medicine'),
                                      style: theme.labelLg.copyWith(color: theme.primary, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Selector "¿Para quién es la cita?"
                        if (SupaFlow.client.auth.currentUser != null) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isEs ? '¿Para quién es la cita?' : 'Who is this appointment for?',
                                style: theme.titleMd.copyWith(fontSize: 15),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: theme.primary,
                                ),
                                icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                                label: Text(
                                  isEs ? 'Agregar familiar' : 'Add relative',
                                  style: theme.labelMd.copyWith(color: theme.primary),
                                ),
                                onPressed: () async {
                                  final uid = SupaFlow.client.auth.currentUser?.id;
                                  if (uid == null) return;
                                  await FamilyLinkingModal.show(
                                    context,
                                    idUsuario: uid,
                                    nombreUsuario: _usuarioTitular?.nombre ?? (isEs ? 'Titular' : 'Primary'),
                                    cedulaUsuario: _usuarioTitular?.cedula,
                                    telefonoUsuario: _usuarioTitular?.telefono,
                                    emailUsuario: _usuarioTitular?.email,
                                  );
                                  await _cargarFamiliares(uid);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                avatar: Icon(
                                  Icons.person_outline_rounded,
                                  size: 16,
                                  color: (_pacienteSeleccionadoId == null ||
                                          _pacienteSeleccionadoId == SupaFlow.client.auth.currentUser?.id)
                                      ? theme.onPrimary
                                      : theme.secondaryText,
                                ),
                                label: Text(
                                  isEs ? 'Para mí' : 'For me',
                                  style: theme.labelMd.copyWith(
                                    color: (_pacienteSeleccionadoId == null ||
                                            _pacienteSeleccionadoId == SupaFlow.client.auth.currentUser?.id)
                                        ? theme.onPrimary
                                        : theme.primaryText,
                                  ),
                                ),
                                selected: _pacienteSeleccionadoId == null ||
                                    _pacienteSeleccionadoId == SupaFlow.client.auth.currentUser?.id,
                                selectedColor: theme.primary,
                                backgroundColor: theme.surfaceVariant,
                                side: BorderSide(color: theme.borderColor),
                                onSelected: (_) => setState(
                                  () => _pacienteSeleccionadoId = SupaFlow.client.auth.currentUser?.id,
                                ),
                              ),
                              ..._familiares.map((fam) {
                                final sel = _pacienteSeleccionadoId == fam.idPaciente;
                                return ChoiceChip(
                                  avatar: Icon(
                                    Icons.family_restroom_rounded,
                                    size: 16,
                                    color: sel ? theme.onSecondary : theme.secondaryText,
                                  ),
                                  label: Text(
                                    '${fam.nombre}${fam.parentesco != null && fam.parentesco!.isNotEmpty ? " (${fam.parentesco})" : ""}',
                                    style: theme.labelMd.copyWith(
                                      color: sel ? theme.onSecondary : theme.primaryText,
                                    ),
                                  ),
                                  selected: sel,
                                  selectedColor: theme.secondary,
                                  backgroundColor: theme.surfaceVariant,
                                  side: BorderSide(color: theme.borderColor),
                                  onSelected: (_) => setState(
                                    () => _pacienteSeleccionadoId = fam.idPaciente,
                                  ),
                                );
                              }),
                            ],
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Paso 1: Fecha y Hora
                        Text(
                          esOrdenLlegada
                              ? (isEs ? '1. Fecha de consulta' : '1. Consultation date')
                              : (isEs ? '1. Fecha y horario de atención' : '1. Date & appointment time'),
                          style: theme.titleMd.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: theme.primaryText,
                                  backgroundColor: theme.primaryBackground,
                                  side: BorderSide(color: theme.borderColor),
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: Icon(Icons.calendar_month_outlined, size: 18, color: theme.primary),
                                label: Text(
                                  '${_fechaSeleccionada.day.toString().padLeft(2, '0')}/${_fechaSeleccionada.month.toString().padLeft(2, '0')}/${_fechaSeleccionada.year}',
                                  style: theme.labelLg.copyWith(
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                onPressed: () async {
                                  final f = await showDatePicker(
                                    context: context,
                                    initialDate: _fechaSeleccionada,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(const Duration(days: 90)),
                                  );
                                  if (f != null) {
                                    setState(() {
                                      _fechaSeleccionada = f;
                                      _detectarSedeParaFecha(f);
                                    });
                                  }
                                },
                              ),
                            ),
                            if (!esOrdenLlegada) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: theme.primaryText,
                                    backgroundColor: theme.primaryBackground,
                                    side: BorderSide(color: theme.borderColor),
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  icon: Icon(Icons.access_time_rounded, size: 18, color: theme.primary),
                                  label: Text(
                                    _horaSeleccionada.format(context),
                                    style: theme.labelLg.copyWith(
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  onPressed: () async {
                                    final h = await showTimePicker(context: context, initialTime: _horaSeleccionada);
                                    if (h != null) setState(() => _horaSeleccionada = h);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (esOrdenLlegada) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: theme.successContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.groups_outlined, size: 17, color: theme.onSuccessContainer),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isEs
                                        ? 'Atención por orden de llegada (no requiere seleccionar hora).'
                                        : 'Walk-in / First-come first-served (no time slot needed).',
                                    style: theme.labelMd.copyWith(color: theme.onSuccessContainer),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Paso 2: Sede
                        if (sedeActual != null) ...[
                          const SizedBox(height: 20),
                          Text(
                            isEs ? '2. Lugar de consulta' : '2. Clinic location',
                            style: theme.titleMd.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.primaryBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.location_on_outlined, size: 20, color: theme.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sedeActual.nombreSede ?? (isEs ? 'Consultorio' : 'Clinic'),
                                        style: theme.labelLg,
                                      ),
                                      if ((sedeActual.direccion ?? '').trim().isNotEmpty ||
                                          (sedeActual.ciudad ?? '').trim().isNotEmpty)
                                        Text(
                                          [
                                            if ((sedeActual.direccion ?? '').trim().isNotEmpty)
                                              sedeActual.direccion!.trim(),
                                            if ((sedeActual.ciudad ?? '').trim().isNotEmpty)
                                              sedeActual.ciudad!.trim(),
                                          ].join(' · '),
                                          style: theme.bodySm,
                                        ),
                                    ],
                                  ),
                                ),
                                if ((sedeActual.direccion != null && sedeActual.direccion!.isNotEmpty) ||
                                    (sedeActual.latitud != null && sedeActual.longitud != null))
                                  TextButton(
                                    onPressed: () => LocationMapsService.abrirGoogleMaps(
                                      direccion: sedeActual.direccion,
                                      ciudad: sedeActual.ciudad,
                                      estado: sedeActual.estado,
                                      latitud: sedeActual.latitud,
                                      longitud: sedeActual.longitud,
                                    ),
                                    child: Text(
                                      isEs ? 'Ver mapa' : 'View map',
                                      style: theme.labelMd.copyWith(color: theme.primary),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        // Paso 3: Motivo de consulta + chips rápidos + triage de síntomas
                        const SizedBox(height: 20),
                        Text(
                          isEs ? '3. Motivo de consulta o síntomas' : '3. Reason for visit or symptoms',
                          style: theme.titleMd.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: quickReasons.map((chipText) {
                            final active = _motivoCtrl.text.trim() == chipText;
                            return ActionChip(
                              label: Text(
                                chipText,
                                style: theme.labelSm.copyWith(
                                  color: active ? theme.onPrimaryContainer : theme.secondaryText,
                                ),
                              ),
                              backgroundColor: active ? theme.primaryContainer : theme.surfaceVariant,
                              side: BorderSide(color: active ? theme.primary.withValues(alpha: 0.4) : theme.borderColor),
                              onPressed: () {
                                _motivoCtrl.text = chipText;
                                _evaluarSintomas(chipText);
                                setState(() {});
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _motivoCtrl,
                          maxLines: 3,
                          onChanged: _evaluarSintomas,
                          style: theme.bodyMd,
                          decoration: InputDecoration(
                            hintText: isEs
                                ? 'Describe brevemente tus síntomas o motivo (ej. control, fiebre, dolor de cabeza)...'
                                : 'Briefly describe your symptoms or reason (e.g. checkup, fever, headache)...',
                            hintStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                            filled: true,
                            fillColor: theme.primaryBackground,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: theme.borderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(color: theme.borderColor),
                            ),
                          ),
                        ),
                        if (_triageResult != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 10.0),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _triageResult!.requiereHospital
                                    ? theme.errorContainer
                                    : theme.secondaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _triageResult!.requiereHospital ? Icons.warning_amber_rounded : Icons.info_outline,
                                    color: _triageResult!.requiereHospital
                                        ? theme.onErrorContainer
                                        : theme.onSecondaryContainer,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _triageResult!.mensajeOrientacion,
                                      style: theme.labelMd.copyWith(
                                        color: _triageResult!.requiereHospital
                                            ? theme.onErrorContainer
                                            : theme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Paso 4: Cortesía profesional
                        const SizedBox(height: 20),
                        Text(
                          isEs ? '4. Cortesía profesional' : '4. Professional courtesy',
                          style: theme.titleMd.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          decoration: BoxDecoration(
                            color: theme.primaryBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: Column(
                            children: [
                              CheckboxListTile(
                                title: Text(
                                  isEs ? '¿Es familiar de un médico o colega?' : 'Relative of a physician or colleague?',
                                  style: theme.labelLg,
                                ),
                                subtitle: Text(
                                  isEs
                                      ? 'Para consideración de cortesía profesional en consulta.'
                                      : 'For professional courtesy consideration.',
                                  style: theme.bodySm,
                                ),
                                value: _esFamiliarMedico,
                                activeColor: theme.primary,
                                onChanged: (val) => setState(() => _esFamiliarMedico = val ?? false),
                              ),
                              if (_esFamiliarMedico) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _lazoFamiliar,
                                    dropdownColor: theme.cardSurface,
                                    style: theme.bodyMd,
                                    decoration: InputDecoration(
                                      labelText: isEs ? 'Lazo familiar con el médico' : 'Relationship with physician',
                                      filled: true,
                                      fillColor: theme.cardSurface,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                      isDense: true,
                                    ),
                                    items: [
                                      DropdownMenuItem(value: 'Hijo(a)', child: Text(isEs ? 'Hijo(a)' : 'Child')),
                                      DropdownMenuItem(value: 'Padre/Madre', child: Text(isEs ? 'Padre/Madre' : 'Parent')),
                                      DropdownMenuItem(value: 'Cónyuge', child: Text(isEs ? 'Cónyuge / Pareja' : 'Spouse / Partner')),
                                      DropdownMenuItem(value: 'Hermano(a)', child: Text(isEs ? 'Hermano(a)' : 'Sibling')),
                                      DropdownMenuItem(value: 'Otro', child: Text(isEs ? 'Otro familiar' : 'Other relative')),
                                    ],
                                    onChanged: (val) => (val != null) ? setState(() => _lazoFamiliar = val) : null,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                                  child: TextField(
                                    controller: _doctorRefCtrl,
                                    style: theme.bodyMd,
                                    decoration: InputDecoration(
                                      labelText: isEs ? 'Nombre del médico colega' : 'Colleague physician name',
                                      hintText: 'Ej. Dr. Carlos Mendoza',
                                      filled: true,
                                      fillColor: theme.cardSurface,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Paso 5: Datos de pago y comprobante opcional
                        if (_datosPagoDoctor != null) ...[
                          const SizedBox(height: 20),
                          Text(
                            isEs ? '5. Datos de pago y comprobante (Opcional)' : '5. Payment details & receipt (Optional)',
                            style: theme.titleMd.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.primaryBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.account_balance_wallet_outlined, size: 18, color: theme.primary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        isEs
                                            ? 'Si ya realizaste el pago o abono, puedes adjuntar tu captura o referencia para que recepción lo verifique.'
                                            : 'If you already made a payment or deposit, attach your screenshot or reference number for reception to verify.',
                                        style: theme.bodySm,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (_datosPagoDoctor!.tienePagoMovil)
                                  _buildPaymentInfoBox(
                                    'Pago Móvil',
                                    [
                                      if (_datosPagoDoctor!.pagoMovilBanco.isNotEmpty)
                                        '${isEs ? "Banco" : "Bank"}: ${_datosPagoDoctor!.pagoMovilBanco}',
                                      '${isEs ? "Teléfono" : "Phone"}: ${_datosPagoDoctor!.pagoMovilTelefono}',
                                      '${isEs ? "Cédula / RIF" : "ID"}: ${_datosPagoDoctor!.pagoMovilCedula}',
                                    ].join('  ·  '),
                                  ),
                                if (_datosPagoDoctor!.tieneTransferencia)
                                  _buildPaymentInfoBox(
                                    isEs ? 'Transferencia Bancaria' : 'Bank Transfer',
                                    [
                                      if (_datosPagoDoctor!.transferenciaBanco.isNotEmpty)
                                        '${isEs ? "Banco" : "Bank"}: ${_datosPagoDoctor!.transferenciaBanco}',
                                      '${isEs ? "Cuenta" : "Account"}: ${_datosPagoDoctor!.transferenciaCuenta}',
                                      if (_datosPagoDoctor!.transferenciaTitular.isNotEmpty)
                                        '${isEs ? "Titular" : "Holder"}: ${_datosPagoDoctor!.transferenciaTitular}',
                                      if (_datosPagoDoctor!.transferenciaRif.isNotEmpty)
                                        'CI/RIF: ${_datosPagoDoctor!.transferenciaRif}',
                                    ].join('  ·  '),
                                  ),
                                if (_datosPagoDoctor!.tieneZelle)
                                  _buildPaymentInfoBox(
                                    'Zelle',
                                    [
                                      '${isEs ? "Correo" : "Email"}: ${_datosPagoDoctor!.zelleCorreo}',
                                      if (_datosPagoDoctor!.zelleTitular.isNotEmpty)
                                        '${isEs ? "Titular" : "Holder"}: ${_datosPagoDoctor!.zelleTitular}',
                                    ].join('  ·  '),
                                  ),
                                if (_datosPagoDoctor!.aceptaEfectivo)
                                  _buildPaymentInfoBox(
                                    isEs ? 'Efectivo' : 'Cash',
                                    isEs
                                        ? 'Acepta pago en efectivo directamente en consultorio.'
                                        : 'Accepts cash payment directly at the clinic.',
                                  ),
                                if (_datosPagoDoctor!.notasAdicionales.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      '${isEs ? "Nota del consultorio" : "Clinic note"}: ${_datosPagoDoctor!.notasAdicionales}',
                                      style: theme.bodySm.copyWith(fontStyle: FontStyle.italic),
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (_datosPagoDoctor!.tienePagoMovil) 'Pago Móvil',
                                    if (_datosPagoDoctor!.tieneTransferencia) 'Transferencia',
                                    if (_datosPagoDoctor!.tieneZelle) 'Zelle',
                                    if (_datosPagoDoctor!.aceptaEfectivo) 'Efectivo en consultorio',
                                  ].map((metodo) {
                                    final sel = _metodoPagoSeleccionado == metodo;
                                    final label = metodo == 'Efectivo en consultorio'
                                        ? (isEs ? 'Efectivo en consultorio' : 'Cash at clinic')
                                        : (metodo == 'Transferencia'
                                            ? (isEs ? 'Transferencia' : 'Bank Transfer')
                                            : metodo);
                                    return ChoiceChip(
                                      label: Text(
                                        label,
                                        style: theme.labelMd.copyWith(
                                          color: sel ? theme.onPrimary : theme.primaryText,
                                        ),
                                      ),
                                      selected: sel,
                                      selectedColor: theme.primary,
                                      backgroundColor: theme.cardSurface,
                                      side: BorderSide(color: theme.borderColor),
                                      onSelected: (_) => setState(() => _metodoPagoSeleccionado = metodo),
                                    );
                                  }).toList(),
                                ),
                                if (_metodoPagoSeleccionado != 'Efectivo en consultorio') ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _referenciaPagoCtrl,
                                    style: theme.bodyMd,
                                    decoration: InputDecoration(
                                      labelText: isEs ? 'Nro. de referencia (Opcional)' : 'Reference number (Optional)',
                                      hintText: 'Ej. 00458912',
                                      prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                                      filled: true,
                                      fillColor: theme.cardSurface,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                      isDense: true,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: _seleccionarComprobante,
                                          icon: Icon(
                                            _comprobanteBytes != null
                                                ? Icons.check_circle_outline_rounded
                                                : Icons.upload_file_outlined,
                                            size: 18,
                                            color: _comprobanteBytes != null ? theme.success : theme.primary,
                                          ),
                                          label: Text(
                                            _comprobanteFileName != null
                                                ? '${isEs ? "Captura" : "Receipt"}: $_comprobanteFileName'
                                                : (isEs
                                                    ? 'Adjuntar captura o PDF (máx. 5 MB)'
                                                    : 'Attach screenshot or PDF (max 5 MB)'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.labelMd.copyWith(
                                              color: _comprobanteBytes != null ? theme.success : theme.primary,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            backgroundColor: theme.cardSurface,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                            side: BorderSide(
                                              color: _comprobanteBytes != null ? theme.success : theme.borderColor,
                                            ),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                        ),
                                      ),
                                      if (_comprobanteBytes != null) ...[
                                        const SizedBox(width: 6),
                                        IconButton(
                                          tooltip: isEs ? 'Quitar comprobante' : 'Remove receipt',
                                          icon: Icon(Icons.close_rounded, color: theme.error, size: 20),
                                          onPressed: () => setState(() {
                                            _comprobanteBytes = null;
                                            _comprobanteFileName = null;
                                          }),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),
                        Divider(height: 1, color: theme.borderColor),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: OutlinedButton(
                                onPressed: _isSaving ? null : _volverAtras,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: theme.primaryText,
                                  side: BorderSide(color: theme.borderColor),
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(
                                  isEs ? 'Cancelar' : 'Cancel',
                                  style: theme.labelLg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 4,
                              child: LoadingButton.fullWidth(
                                label: isEs ? 'Enviar solicitud de cita' : 'Submit appointment request',
                                loadingLabel: isEs ? 'Enviando solicitud...' : 'Submitting request...',
                                isLoading: _isSaving,
                                backgroundColor: theme.primary,
                                borderRadius: 8.0,
                                icon: Icon(Icons.send_rounded, color: theme.onPrimary, size: 17),
                                onPressed: _solicitarCita,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildPaymentInfoBox(String title, String details) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.labelMd.copyWith(color: theme.primary)),
                const SizedBox(height: 2),
                Text(details, style: theme.bodySm.copyWith(color: theme.primaryText)),
              ],
            ),
          ),
          IconButton(
            tooltip: isEs ? 'Copiar datos' : 'Copy details',
            icon: Icon(Icons.copy_rounded, size: 16, color: theme.primary),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '$title: $details'));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isEs ? 'Datos de $title copiados' : '$title details copied'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
