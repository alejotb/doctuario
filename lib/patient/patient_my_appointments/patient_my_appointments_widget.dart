import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../backend/supabase/supabase.dart';
import '../../flutter_flow/flutter_flow_theme.dart';
import '../../services/appointment_cancellation_service.dart';
import '../../services/i18n_service.dart';

/// Pantalla donde los pacientes visualizan sus citas médicas en tiempo real,
/// con capacidad de cancelar o reprogramar sus horarios, liberando los cupos automáticamente.
class PatientMyAppointmentsWidget extends StatefulWidget {
  final String idPaciente;

  const PatientMyAppointmentsWidget({super.key, required this.idPaciente});

  static String routeName = 'PatientMyAppointments';
  static String routePath = '/patientMyAppointments';

  @override
  State<PatientMyAppointmentsWidget> createState() =>
      _PatientMyAppointmentsWidgetState();
}

class _PatientMyAppointmentsWidgetState
    extends State<PatientMyAppointmentsWidget> {
  List<Map<String, dynamic>> _citas = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarCitas();
  }

  Future<void> _cargarCitas() async {
    setState(() => _isLoading = true);
    final uid = widget.idPaciente.isNotEmpty
        ? widget.idPaciente
        : (SupaFlow.client.auth.currentUser?.id ?? '');

    if (uid.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final central = DualDatabaseConfig.instance.patientClient;

      // Buscar ficha del usuario y de todos sus familiares dependientes
      final pacRows = await central
          .from('pacientes')
          .select('id, nombre, parentesco, id_usuario_representante')
          .or('id_usuario.eq.$uid,id_usuario_representante.eq.$uid');
      final List<String> pacienteIds = [uid];
      final Map<String, Map<String, String>> familiaresMap = {};
      for (final r in pacRows) {
        final idStr = r['id']?.toString();
        if (idStr == null || idStr.isEmpty) continue;
        if (!pacienteIds.contains(idStr)) pacienteIds.add(idStr);
        if (idStr != uid) {
          familiaresMap[idStr] = {
            'nombre': r['nombre']?.toString().trim() ?? 'Familiar',
            'parentesco': r['parentesco']?.toString().trim() ?? 'Familiar',
          };
        }
      }

      final List<dynamic> res = await central
          .from('citas')
          .select('*, doctores(especialidad), doctor_sedes(nombre_sede, direccion)')
          .inFilter('id_paciente', pacienteIds)
          .order('fecha_hora', ascending: false);

      // Enriquecer con nombres de doctores desde usuarios
      final docIds = res.map((c) => c['id_doctor']?.toString()).whereType<String>().toSet().toList();
      Map<String, Map<String, dynamic>> docUsuarios = {};
      if (docIds.isNotEmpty) {
        final List<dynamic> uDocs = await central
            .from('usuarios')
            .select('id, nombre, foto_url')
            .inFilter('id', docIds);
        for (final u in uDocs) {
          docUsuarios[u['id'].toString()] = Map<String, dynamic>.from(u as Map);
        }
      }

      final list = <Map<String, dynamic>>[];
      for (final r in res) {
        final item = Map<String, dynamic>.from(r as Map);
        final dId = item['id_doctor']?.toString();
        if (dId != null && docUsuarios.containsKey(dId)) {
          item['doctor_nombre'] = docUsuarios[dId]?['nombre'];
          item['doctor_foto'] = docUsuarios[dId]?['foto_url'];
        }
        final pId = item['id_paciente']?.toString();
        if (pId != null && familiaresMap.containsKey(pId)) {
          item['familiar_nombre'] = familiaresMap[pId]!['nombre'];
          item['familiar_parentesco'] = familiaresMap[pId]!['parentesco'];
        }
        list.add(item);
      }

      if (mounted) {
        setState(() {
          _citas = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando citas del paciente: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _citasProximas {
    final now = DateTime.now();
    return _citas.where((c) {
      final st = (c['estado'] ?? '').toString().toLowerCase().trim();
      if (st == 'cancelada' || st == 'rechazada' || st == 'atendida' || st == 'completada') {
        return false;
      }
      final dt = DateTime.tryParse(c['fecha_hora']?.toString() ?? '')?.toLocal();
      if (dt == null) return true;
      return dt.isAfter(now.subtract(const Duration(hours: 3)));
    }).toList();
  }

  List<Map<String, dynamic>> get _citasPasadas {
    final now = DateTime.now();
    return _citas.where((c) {
      final st = (c['estado'] ?? '').toString().toLowerCase().trim();
      if (st == 'cancelada' || st == 'rechazada') return false;
      if (st == 'atendida' || st == 'completada') return true;
      final dt = DateTime.tryParse(c['fecha_hora']?.toString() ?? '')?.toLocal();
      if (dt == null) return false;
      return dt.isBefore(now.subtract(const Duration(hours: 3)));
    }).toList();
  }

  List<Map<String, dynamic>> get _citasCanceladas {
    return _citas.where((c) {
      final st = (c['estado'] ?? '').toString().toLowerCase().trim();
      return st == 'cancelada' || st == 'rechazada';
    }).toList();
  }

  Future<void> _cancelarCita(Map<String, dynamic> cita) async {
    final isEs = context.isEs;
    final motivoCtrl = TextEditingController(
      text: isEs ? 'Imprevisto personal de horario' : 'Personal schedule conflict',
    );
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            Text(
              isEs ? 'Cancelar Cita Médica' : 'Cancel Medical Appointment',
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEs
                  ? '¿Estás seguro de que deseas cancelar esta cita? El horario quedará disponible para otros pacientes.'
                  : 'Are you sure you want to cancel this appointment? The time slot will be freed for other patients.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Text(
              isEs ? 'Motivo de cancelación:' : 'Cancellation reason:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: motivoCtrl,
              maxLines: 2,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.all(10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isEs ? 'Volver' : 'Back'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isEs ? 'Confirmar Cancelación' : 'Confirm Cancellation'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    final idCita = cita['id']?.toString() ?? '';
    final idDoc = cita['id_doctor']?.toString();
    final idPac = cita['id_paciente']?.toString() ?? widget.idPaciente;

    final ok = await AppointmentCancellationService.instance.cancelarCitaIndividual(
      idCita: idCita,
      motivo: motivoCtrl.text.trim(),
      canceladoPorDoctor: false,
      idDoctor: idDoc,
      idPaciente: idPac,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? (isEs
                    ? '✅ Cita cancelada y horario liberado exitosamente.'
                    : '✅ Appointment cancelled and slot released.')
                : (isEs ? 'Error al cancelar la cita.' : 'Error cancelling appointment.'),
          ),
          backgroundColor: ok ? Colors.teal : Colors.red,
        ),
      );
      _cargarCitas();
    }
  }

  Future<void> _reprogramarCita(Map<String, dynamic> cita) async {
    final isEs = context.isEs;
    final dtActual = DateTime.tryParse(cita['fecha_hora']?.toString() ?? '')?.toLocal() ?? DateTime.now();
    DateTime fechaSel = dtActual.add(const Duration(days: 1));
    TimeOfDay horaSel = TimeOfDay(hour: dtActual.hour, minute: dtActual.minute);

    final selDate = await showDatePicker(
      context: context,
      initialDate: fechaSel,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (selDate == null || !mounted) return;

    final selTime = await showTimePicker(
      context: context,
      initialTime: horaSel,
    );
    if (selTime == null || !mounted) return;

    final nuevaFechaHora = DateTime(selDate.year, selDate.month, selDate.day, selTime.hour, selTime.minute);
    final idCita = cita['id']?.toString() ?? '';
    final idDoc = cita['id_doctor']?.toString() ?? '';
    final idPac = cita['id_paciente']?.toString() ?? widget.idPaciente;

    try {
      await AppointmentCancellationService.instance.reprogramarCitaIndividual(
        idCita: idCita,
        nuevaFechaHora: nuevaFechaHora,
        motivo: isEs ? 'Paciente solicitó cambio de horario' : 'Patient requested reschedule',
        reprogramadoPorDoctor: false,
        idDoctor: idDoc,
        idPaciente: idPac,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEs
                  ? '✅ Cita reprogramada exitosamente. Horario anterior liberado.'
                  : '✅ Appointment rescheduled successfully. Previous slot released.',
            ),
            backgroundColor: Colors.teal,
          ),
        );
        _cargarCitas();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEs ? 'No se pudo reprogramar: $e' : 'Could not reschedule: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _statusFilter = 'proximas'; // 'proximas', 'todas', 'historial', 'canceladas'
  String _patientFilter = 'todos'; // 'todos', 'propio', 'familiares'

  List<Map<String, dynamic>> _filtrarPorPaciente(List<Map<String, dynamic>> base) {
    if (_patientFilter == 'propio') {
      return base.where((c) => (c['familiar_nombre']?.toString() ?? '').isEmpty).toList();
    }
    if (_patientFilter == 'familiares') {
      return base.where((c) => (c['familiar_nombre']?.toString() ?? '').isNotEmpty).toList();
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;

    final hasFamilyAppointments = _citas.any((c) => (c['familiar_nombre']?.toString() ?? '').isNotEmpty);
    final proximas = _filtrarPorPaciente(_citasProximas);
    final pasadas = _filtrarPorPaciente(_citasPasadas);
    final canceladas = _filtrarPorPaciente(_citasCanceladas);
    final todas = _filtrarPorPaciente(_citas);

    List<Map<String, dynamic>> visibleItems;
    if (_statusFilter == 'todas') {
      visibleItems = todas;
    } else if (_statusFilter == 'historial') {
      visibleItems = pasadas;
    } else if (_statusFilter == 'canceladas') {
      visibleItems = canceladas;
    } else {
      visibleItems = proximas;
    }

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: RefreshIndicator(
        onRefresh: _cargarCitas,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24.0 : 16.0,
            vertical: isDesktop ? 32.0 : 20.0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEs ? 'Mis Citas' : 'My Appointments',
                            style: isDesktop ? theme.displayLg : theme.displayLgMobile,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isEs
                                ? 'Gestiona tus consultas programadas, reprogramaciones e historial.'
                                : 'Manage your upcoming consultations, reschedules, and history.',
                            style: theme.bodyMd.copyWith(color: theme.secondaryText),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed('/doctorsList'),
                        icon: Icon(Icons.add_rounded, size: 18, color: theme.onPrimary),
                        label: Text(
                          isEs ? 'Agendar nueva cita' : 'Book new appointment',
                          style: theme.labelLg.copyWith(color: theme.onPrimary),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primary,
                          foregroundColor: theme.onPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Status Tabs + Patient Filter
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildFilterPill(
                            theme,
                            label: isEs ? 'Próximas (${proximas.length})' : 'Upcoming (${proximas.length})',
                            selected: _statusFilter == 'proximas',
                            onTap: () => setState(() => _statusFilter = 'proximas'),
                          ),
                          _buildFilterPill(
                            theme,
                            label: isEs ? 'Todas (${todas.length})' : 'All (${todas.length})',
                            selected: _statusFilter == 'todas',
                            onTap: () => setState(() => _statusFilter = 'todas'),
                          ),
                          _buildFilterPill(
                            theme,
                            label: isEs ? 'Historial (${pasadas.length})' : 'History (${pasadas.length})',
                            selected: _statusFilter == 'historial',
                            onTap: () => setState(() => _statusFilter = 'historial'),
                          ),
                          _buildFilterPill(
                            theme,
                            label: isEs ? 'Canceladas (${canceladas.length})' : 'Cancelled (${canceladas.length})',
                            selected: _statusFilter == 'canceladas',
                            onTap: () => setState(() => _statusFilter = 'canceladas'),
                          ),
                        ],
                      ),
                      if (hasFamilyAppointments)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isEs ? 'Paciente:' : 'Patient:',
                              style: theme.labelMd.copyWith(color: theme.secondaryText),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: theme.cardSurface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: theme.borderColor),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _patientFilter,
                                  dropdownColor: theme.cardSurface,
                                  style: theme.labelMd.copyWith(color: theme.primaryText),
                                  items: [
                                    DropdownMenuItem(value: 'todos', child: Text(isEs ? 'Todos' : 'All')),
                                    DropdownMenuItem(value: 'propio', child: Text(isEs ? 'Solo para mí' : 'Only for me')),
                                    DropdownMenuItem(value: 'familiares', child: Text(isEs ? 'Solo familiares' : 'Relatives only')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _patientFilter = v);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Divider(height: 1, color: theme.borderColor),
                  const SizedBox(height: 18),

                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 64),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (visibleItems.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: theme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.event_note_outlined, size: 26, color: theme.onPrimaryContainer),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _statusFilter == 'proximas'
                                ? (isEs ? 'No tienes citas médicas próximas agendadas.' : 'No upcoming appointments scheduled.')
                                : (_statusFilter == 'canceladas'
                                    ? (isEs ? 'No tienes citas canceladas.' : 'No cancelled appointments.')
                                    : (isEs ? 'No hay citas registradas en esta vista.' : 'No appointments in this view.')),
                            textAlign: TextAlign.center,
                            style: theme.bodyMd.copyWith(color: theme.secondaryText),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: visibleItems.map((cita) {
                        final st = (cita['estado'] ?? '').toString().toLowerCase().trim();
                        final esCancelada = st == 'cancelada' || st == 'rechazada';
                        final esAtendida = st == 'atendida' || st == 'completada';
                        final dt = DateTime.tryParse(cita['fecha_hora']?.toString() ?? '')?.toLocal();
                        final esProxima = !esCancelada && !esAtendida && (dt == null || dt.isAfter(DateTime.now().subtract(const Duration(hours: 3))));
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _buildCardCita(
                            cita,
                            esProxima: esProxima,
                            esCancelada: esCancelada,
                            isEs: isEs,
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill(
    FlutterFlowTheme theme, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? theme.primary : theme.cardSurface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: selected ? theme.primary : theme.borderColor),
        ),
        child: Text(
          label,
          style: theme.labelMd.copyWith(
            color: selected ? theme.onPrimary : theme.primaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildCardCita(
    Map<String, dynamic> cita, {
    required bool esProxima,
    bool esCancelada = false,
    required bool isEs,
  }) {
    final theme = FlutterFlowTheme.of(context);
    final locale = isEs ? 'es' : 'en';
    final dt = DateTime.tryParse(cita['fecha_hora']?.toString() ?? '')?.toLocal();
    final fechaStr = dt != null
        ? DateFormat(isEs ? 'EEEE d \'de\' MMMM' : 'EEEE, MMMM d', locale).format(dt)
        : (isEs ? 'Fecha por confirmar' : 'Date TBD');
    final horaStr = dt != null ? DateFormat('hh:mm a').format(dt) : '--:--';
    final monthShort = dt != null ? DateFormat('MMM', locale).format(dt).toUpperCase() : '--';
    final dayNum = dt != null ? dt.day.toString() : '--';
    final estado = (cita['estado'] ?? 'pendiente').toString().toLowerCase();

    final docNombre = cita['doctor_nombre'] ?? (isEs ? 'Médico Especialista' : 'Medical Specialist');
    final docFoto = cita['doctor_foto']?.toString() ?? '';
    final docEsp = (cita['doctores'] as Map<String, dynamic>?)?['especialidad']?.toString() ?? '';
    final sedeData = cita['doctor_sedes'] as Map<String, dynamic>?;
    final nombreSede = sedeData?['nombre_sede'] ?? (isEs ? 'Consultorio Principal' : 'Main Clinic');
    final motivoCancel = cita['motivo_cancelacion']?.toString();

    Color badgeBg = theme.successContainer;
    Color badgeFg = theme.onSuccessContainer;
    String badgeTexto = isEs ? 'Confirmada' : 'Confirmed';

    if (estado == 'por_confirmar' || estado == 'solicitada' || estado == 'pendiente') {
      badgeBg = theme.warningContainer;
      badgeFg = theme.onWarningContainer;
      badgeTexto = isEs ? 'Por confirmar' : 'Pending';
    } else if (estado == 'cancelada' || estado == 'rechazada') {
      badgeBg = theme.errorContainer;
      badgeFg = theme.onErrorContainer;
      badgeTexto = isEs ? 'Cancelada' : 'Cancelled';
    } else if (estado == 'atendida' || estado == 'completada') {
      badgeBg = theme.infoContainer;
      badgeFg = theme.onInfoContainer;
      badgeTexto = isEs ? 'Completada' : 'Completed';
    }

    final famNombre = cita['familiar_nombre']?.toString();
    final famParentesco = cita['familiar_parentesco']?.toString();
    final estadoPagoCita = (cita['estado_pago_cita'] ?? '').toString().toLowerCase().trim();
    final refPago = cita['referencia_pago']?.toString().trim();

    final Color pagoBg = estadoPagoCita == 'verificado'
        ? theme.successContainer
        : (estadoPagoCita == 'rechazado' ? theme.errorContainer : theme.warningContainer);
    final Color pagoFg = estadoPagoCita == 'verificado'
        ? theme.onSuccessContainer
        : (estadoPagoCita == 'rechazado' ? theme.onErrorContainer : theme.onWarningContainer);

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Calendar Date Tile
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: theme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      monthShort,
                      style: theme.labelSm.copyWith(fontSize: 10, color: theme.onPrimaryContainer),
                    ),
                    Text(
                      dayNum,
                      style: theme.metricLg.copyWith(fontSize: 19, height: 1.1, color: theme.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(badgeTexto, style: theme.labelSm.copyWith(fontSize: 11, color: badgeFg)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: (famNombre != null && famNombre.isNotEmpty)
                                ? theme.secondaryContainer
                                : theme.surfaceVariant,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            (famNombre != null && famNombre.isNotEmpty)
                                ? '${isEs ? "Familiar" : "Relative"}: $famNombre${(famParentesco != null && famParentesco.isNotEmpty) ? " ($famParentesco)" : ""}'
                                : (isEs ? 'Para mí' : 'For me'),
                            style: theme.labelSm.copyWith(
                              fontSize: 11,
                              color: (famNombre != null && famNombre.isNotEmpty)
                                  ? theme.onSecondaryContainer
                                  : theme.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: theme.surfaceVariant,
                          backgroundImage: docFoto.isNotEmpty ? NetworkImage(docFoto) : null,
                          child: docFoto.isEmpty
                              ? Icon(Icons.person_outline_rounded, size: 16, color: theme.secondaryText)
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(docNombre, style: theme.titleMd, maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(
                                docEsp.isNotEmpty ? '$docEsp · $nombreSede' : nombreSede,
                                style: theme.bodySm,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.calendar_today_outlined, size: 14, color: theme.primary),
                            const SizedBox(width: 5),
                            Text(
                              fechaStr,
                              style: theme.labelMd.copyWith(
                                color: theme.primaryText,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.access_time_rounded, size: 14, color: theme.primary),
                            const SizedBox(width: 5),
                            Text(
                              horaStr,
                              style: theme.labelMd.copyWith(
                                color: theme.primaryText,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (estadoPagoCita == 'por_verificar' ||
              estadoPagoCita == 'verificado' ||
              estadoPagoCita == 'rechazado') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: pagoBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    estadoPagoCita == 'verificado'
                        ? Icons.verified_rounded
                        : (estadoPagoCita == 'rechazado'
                            ? Icons.error_outline_rounded
                            : Icons.receipt_long_rounded),
                    size: 14,
                    color: pagoFg,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      estadoPagoCita == 'verificado'
                          ? (isEs
                              ? 'Pago verificado${(refPago != null && refPago.isNotEmpty) ? " · Ref: $refPago" : ""}'
                              : 'Payment verified${(refPago != null && refPago.isNotEmpty) ? " · Ref: $refPago" : ""}')
                          : (estadoPagoCita == 'rechazado'
                              ? (isEs
                                  ? 'Comprobante observado — contacta recepción'
                                  : 'Receipt issue — contact reception')
                              : (isEs
                                  ? 'Comprobante en verificación${(refPago != null && refPago.isNotEmpty) ? " · Ref: $refPago" : ""}'
                                  : 'Receipt under review${(refPago != null && refPago.isNotEmpty) ? " · Ref: $refPago" : ""}')),
                      style: theme.labelSm.copyWith(color: pagoFg),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (esCancelada && motivoCancel != null && motivoCancel.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 15, color: theme.onErrorContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isEs ? 'Motivo: $motivoCancel' : 'Reason: $motivoCancel',
                      style: theme.bodySm.copyWith(color: theme.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (esProxima) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: theme.borderColor),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.error,
                    side: BorderSide(color: theme.error.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _cancelarCita(cita),
                  icon: const Icon(Icons.cancel_outlined, size: 15),
                  label: Text(isEs ? 'Cancelar cita' : 'Cancel', style: theme.labelMd.copyWith(color: theme.error)),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                    foregroundColor: theme.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _reprogramarCita(cita),
                  icon: const Icon(Icons.sync_rounded, size: 15),
                  label: Text(
                    isEs ? 'Reprogramar' : 'Reschedule',
                    style: theme.labelMd.copyWith(color: theme.onPrimary),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
