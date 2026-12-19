import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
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
    final sedeActual = _sedeSeleccionada;
    final esOrdenLlegada = (widget.modalidadInicial ?? sedeActual?.modalidadAtencion) == 'orden_llegada';

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: isEs ? 'Volver' : 'Back',
          onPressed: _volverAtras,
        ),
        title: Text(
          isEs ? 'Confirmar Solicitud de Cita' : 'Confirm Appointment Request',
          style: GoogleFonts.mooli(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: theme.secondaryBackground,
        foregroundColor: theme.primaryText,
        elevation: 0.5,
      ),
      body: _isLoading
          ? _buildFormSkeleton()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(backgroundColor: Color(0xFF0284C7), child: Icon(Icons.person, color: Colors.white)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Dr(a). ${widget.nombreDoctor ?? (isEs ? "Especialista" : "Specialist")}',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: theme.primaryText),
                              ),
                              Text(
                                widget.especialidadDoctor ?? (isEs ? 'Medicina General' : 'General Medicine'),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Selector "¿Para quién es la cita?" (Tarea 3.1)
                  if (SupaFlow.client.auth.currentUser != null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEs ? '¿Para quién es la cita?' : 'Who is this appointment for?',
                          style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: const Color(0xFF0284C7),
                          ),
                          icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                          label: Text(
                            isEs ? 'Agregar familiar' : 'Add relative',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.person_rounded, size: 16),
                          label: Text(isEs ? 'Para mí' : 'For me', style: const TextStyle(fontSize: 12.5)),
                          selected: _pacienteSeleccionadoId == null ||
                              _pacienteSeleccionadoId == SupaFlow.client.auth.currentUser?.id,
                          selectedColor: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.35 : 0.16),
                          onSelected: (_) => setState(
                            () => _pacienteSeleccionadoId = SupaFlow.client.auth.currentUser?.id,
                          ),
                        ),
                        ..._familiares.map((fam) {
                          final sel = _pacienteSeleccionadoId == fam.idPaciente;
                          return ChoiceChip(
                            avatar: const Icon(Icons.family_restroom_rounded, size: 16),
                            label: Text(
                              '${fam.nombre}${fam.parentesco != null && fam.parentesco!.isNotEmpty ? " (${fam.parentesco})" : ""}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            selected: sel,
                            selectedColor: const Color(0xFF7C3AED).withValues(alpha: theme.isDark ? 0.35 : 0.16),
                            onSelected: (_) => setState(
                              () => _pacienteSeleccionadoId = fam.idPaciente,
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    esOrdenLlegada
                        ? (isEs ? '1. Fecha de Consulta:' : '1. Consultation Date:')
                        : (isEs ? '1. Fecha y Horario de Atención:' : '1. Date & Appointment Time:'),
                    style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          icon: const Icon(Icons.calendar_month, size: 18),
                          label: Text('${_fechaSeleccionada.day}/${_fechaSeleccionada.month}/${_fechaSeleccionada.year}'),
                          onPressed: () async {
                            final f = await showDatePicker(context: context, initialDate: _fechaSeleccionada, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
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
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                            icon: const Icon(Icons.access_time, size: 18),
                            label: Text(_horaSeleccionada.format(context)),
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
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: theme.isDark ? 0.18 : 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.groups_rounded, size: 16, color: Color(0xFF16A34A)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isEs
                                  ? 'Atención por orden de llegada (no requiere seleccionar hora).'
                                  : 'Walk-in / First-come first-served (no time slot needed).',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (sedeActual != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      isEs ? '2. Lugar de Consulta:' : '2. Clinic Location:',
                      style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 20, color: Color(0xFF0284C7)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sedeActual.nombreSede ?? (isEs ? 'Consultorio' : 'Clinic'),
                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: theme.primaryText),
                                ),
                                if ((sedeActual.direccion ?? '').trim().isNotEmpty || (sedeActual.ciudad ?? '').trim().isNotEmpty)
                                  Text(
                                    [
                                      if ((sedeActual.direccion ?? '').trim().isNotEmpty) sedeActual.direccion!.trim(),
                                      if ((sedeActual.ciudad ?? '').trim().isNotEmpty) sedeActual.ciudad!.trim(),
                                    ].join(' • '),
                                    style: TextStyle(fontSize: 12, color: theme.secondaryText),
                                  ),
                              ],
                            ),
                          ),
                          if ((sedeActual.direccion != null && sedeActual.direccion!.isNotEmpty) || (sedeActual.latitud != null && sedeActual.longitud != null))
                            TextButton(
                              onPressed: () => LocationMapsService.abrirGoogleMaps(direccion: sedeActual.direccion, ciudad: sedeActual.ciudad, estado: sedeActual.estado, latitud: sedeActual.latitud, longitud: sedeActual.longitud),
                              child: Text(isEs ? 'Ver Mapa' : 'View Map', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    isEs ? '3. ¿Qué sientes o cuál es el motivo de tu consulta?' : '3. What are your symptoms or reason for visit?',
                    style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _motivoCtrl,
                    maxLines: 3,
                    onChanged: _evaluarSintomas,
                    decoration: InputDecoration(
                      labelText: isEs ? 'Describe tus síntomas o motivo' : 'Describe your symptoms or reason',
                      hintText: isEs ? 'Ej. Fiebre desde hace 2 días, dolor de garganta, control...' : 'E.g., Fever for 2 days, sore throat, checkup...',
                      filled: true,
                      fillColor: theme.cardSurface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  if (_triageResult != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (_triageResult!.requiereHospital ? Colors.red : Colors.teal)
                              .withValues(alpha: theme.isDark ? 0.18 : 0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _triageResult!.requiereHospital ? Colors.redAccent : Colors.teal),
                        ),
                        child: Row(
                          children: [
                            Icon(_triageResult!.requiereHospital ? Icons.warning : Icons.info_outline, color: _triageResult!.requiereHospital ? Colors.redAccent : Colors.teal, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _triageResult!.mensajeOrientacion,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    isEs ? '4. Cortesía Profesional:' : '4. Professional Courtesy:',
                    style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Column(
                      children: [
                        CheckboxListTile(
                          title: Text(
                            isEs ? '🩺 ¿Es familiar de un médico o colega?' : '🩺 Relative of a physician or colleague?',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: theme.primaryText),
                          ),
                          subtitle: Text(
                            isEs ? 'Para consideración de cortesía profesional.' : 'For professional courtesy consideration.',
                            style: TextStyle(fontSize: 11, color: theme.secondaryText),
                          ),
                          value: _esFamiliarMedico,
                          activeColor: theme.primary,
                          onChanged: (val) => setState(() => _esFamiliarMedico = val ?? false),
                        ),
                        if (_esFamiliarMedico) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            child: DropdownButtonFormField<String>(
                              initialValue: _lazoFamiliar,
                              decoration: InputDecoration(
                                labelText: isEs ? 'Lazo Familiar con el Médico' : 'Relationship with Physician',
                                border: const OutlineInputBorder(),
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
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: TextField(
                              controller: _doctorRefCtrl,
                              decoration: InputDecoration(
                                labelText: isEs ? 'Nombre del Médico Colega' : 'Colleague Physician Name',
                                hintText: 'Ej. Dr. Carlos Mendoza',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_datosPagoDoctor != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      isEs ? '5. Datos de Pago y Comprobante (Opcional):' : '5. Payment Details & Receipt (Optional):',
                      style: GoogleFonts.mooli(fontWeight: FontWeight.bold, color: theme.primaryText),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.account_balance_wallet_outlined,
                                  size: 18, color: Color(0xFF0284C7)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isEs
                                      ? 'Si ya realizaste el pago o abono, puedes adjuntar tu captura o referencia para que recepción lo verifique.'
                                      : 'If you already made a payment or deposit, attach your screenshot or reference number for reception to verify.',
                                  style: TextStyle(fontSize: 12, color: theme.secondaryText),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (_datosPagoDoctor!.tienePagoMovil)
                            _buildPaymentInfoBox(
                              'Pago Móvil',
                              [
                                if (_datosPagoDoctor!.pagoMovilBanco.isNotEmpty)
                                  '${isEs ? "Banco" : "Bank"}: ${_datosPagoDoctor!.pagoMovilBanco}',
                                '${isEs ? "Teléfono" : "Phone"}: ${_datosPagoDoctor!.pagoMovilTelefono}',
                                '${isEs ? "Cédula / RIF" : "ID"}: ${_datosPagoDoctor!.pagoMovilCedula}',
                              ].join('  •  '),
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
                              ].join('  •  '),
                            ),
                          if (_datosPagoDoctor!.tieneZelle)
                            _buildPaymentInfoBox(
                              'Zelle',
                              [
                                '${isEs ? "Correo" : "Email"}: ${_datosPagoDoctor!.zelleCorreo}',
                                if (_datosPagoDoctor!.zelleTitular.isNotEmpty)
                                  '${isEs ? "Titular" : "Holder"}: ${_datosPagoDoctor!.zelleTitular}',
                              ].join('  •  '),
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
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: theme.secondaryText,
                                ),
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
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: sel ? Colors.white : theme.primaryText,
                                  ),
                                ),
                                selected: sel,
                                selectedColor: const Color(0xFF0284C7),
                                onSelected: (_) => setState(() => _metodoPagoSeleccionado = metodo),
                              );
                            }).toList(),
                          ),
                          if (_metodoPagoSeleccionado != 'Efectivo en consultorio') ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _referenciaPagoCtrl,
                              decoration: InputDecoration(
                                labelText: isEs ? 'Nro. de Referencia (Opcional)' : 'Reference Number (Optional)',
                                hintText: 'Ej. 00458912',
                                prefixIcon: const Icon(Icons.tag_rounded, size: 18),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
                                          ? Icons.check_circle_rounded
                                          : Icons.upload_file_rounded,
                                      size: 18,
                                      color: _comprobanteBytes != null
                                          ? const Color(0xFF059669)
                                          : const Color(0xFF0284C7),
                                    ),
                                    label: Text(
                                      _comprobanteFileName != null
                                          ? '${isEs ? "Captura" : "Receipt"}: $_comprobanteFileName'
                                          : (isEs
                                              ? 'Adjuntar Captura o PDF (máx. 5 MB)'
                                              : 'Attach Screenshot or PDF (max 5 MB)'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _comprobanteBytes != null
                                            ? const Color(0xFF059669)
                                            : const Color(0xFF0284C7),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                      side: BorderSide(
                                        color: _comprobanteBytes != null
                                            ? const Color(0xFF34D399)
                                            : const Color(0xFF0284C7).withValues(alpha: 0.45),
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                if (_comprobanteBytes != null) ...[
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: isEs ? 'Quitar comprobante' : 'Remove receipt',
                                    icon: const Icon(Icons.close_rounded, color: Colors.redAccent, size: 20),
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
                  LoadingButton.fullWidth(
                    label: isEs ? 'Enviar Solicitud de Cita' : 'Submit Appointment Request',
                    loadingLabel: isEs ? 'Enviando solicitud...' : 'Submitting request...',
                    isLoading: _isSaving,
                    backgroundColor: const Color(0xFF0284C7),
                    borderRadius: 12.0,
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    onPressed: _solicitarCita,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : _volverAtras,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: Text(isEs ? 'Cancelar y Volver' : 'Cancel & Go Back'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPaymentInfoBox(String title, String details) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0284C7).withValues(alpha: theme.isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: theme.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  style: TextStyle(fontSize: 12, color: theme.primaryText),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isEs ? 'Copiar datos' : 'Copy details',
            icon: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF0284C7)),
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
