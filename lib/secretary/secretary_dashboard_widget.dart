import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/backend/supabase/supabase.dart';
import '/doctors/doctor_agenda_panel/dialogs/doctor_delay_broadcast_dialog.dart';
import '/doctors/doctor_agenda_panel/dialogs/manage_day_appointments_dialog.dart';
import '/doctors/doctor_agenda_panel/dialogs/manual_appointment_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/doctor_subscription_service.dart';
import '/services/secretary_management_service.dart';
import '/services/appointment_sync_service.dart';
import '/services/queue_schedule_service.dart';
import 'components/secretary_doctor_switcher_banner.dart';
import 'components/secretary_patient_queue_card.dart';
import 'dialogs/secretary_patient_detail_modal.dart';
import 'dialogs/upload_patient_study_dialog.dart';

class SecretaryDashboardWidget extends StatefulWidget {
  final String idSecretaria;
  const SecretaryDashboardWidget({super.key, required this.idSecretaria});

  static String routeName = 'SecretaryDashboard';
  static String routePath = '/secretaryDashboard';

  @override
  State<SecretaryDashboardWidget> createState() => _SecretaryDashboardWidgetState();
}

class _SecretaryDashboardWidgetState extends State<SecretaryDashboardWidget> {
  List<UsuariosRow> _doctoresAsignados = [];
  String? _doctorSeleccionadoId, _sedeSeleccionadaId;
  List<DoctorSedesRow> _sedesDoctor = [];
  DateTime _fecha = DateTime.now();
  late DateTime _inicioSemana;
  List<CitasRow> _citas = [], _citasDeLaSemana = [];
  final Map<String, UsuariosRow> _pacientesMap = {};
  bool _isLoading = true;
  bool _isWeeklyView = true;
  String _dayListFilter = 'all';
  RealtimeChannel? _citasChannel;

  @override
  void initState() {
    super.initState();
    _inicioSemana = _calcularInicioSemana(_fecha);
    _cargarDoctores();
  }

  @override
  void dispose() {
    if (_citasChannel != null) {
      SupaFlow.client.removeChannel(_citasChannel!);
      _citasChannel = null;
    }
    super.dispose();
  }

  void _suscribirRealtimeCitas(String idDoctor) {
    if (_citasChannel != null) {
      SupaFlow.client.removeChannel(_citasChannel!);
      _citasChannel = null;
    }
    _citasChannel = SupaFlow.client
        .channel('sec-citas-$idDoctor')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'citas',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id_doctor',
            value: idDoctor,
          ),
          callback: (_) {
            if (mounted) {
              _cargarSedesYCitas().then((_) {
                if (mounted) setState(() {});
              });
            }
          },
        )
        .subscribe();
  }

  DateTime _calcularInicioSemana(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

  void _cambiarSemana(int delta) {
    setState(() {
      _inicioSemana = _inicioSemana.add(Duration(days: 7 * delta));
      _fecha = _inicioSemana;
    });
    _cargarSedesYCitas().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _cambiarDia(int delta) {
    final nuevo = _fecha.add(Duration(days: delta));
    setState(() {
      _fecha = nuevo;
      _inicioSemana = _calcularInicioSemana(nuevo);
    });
    _cargarSedesYCitas().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _irAHoy() {
    final now = DateTime.now();
    setState(() {
      _fecha = now;
      _inicioSemana = _calcularInicioSemana(now);
    });
    _cargarSedesYCitas().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _seleccionarDia(DateTime dia) async {
    final ini = _calcularInicioSemana(dia);
    setState(() {
      if (ini != _inicioSemana) _inicioSemana = ini;
      _fecha = dia;
    });
    await _cargarSedesYCitas();
    if (mounted) setState(() {});
  }

  Future<void> _cargarDoctores() async {
    setState(() => _isLoading = true);
    try {
      final docContexts =
          await SecretaryManagementService().obtenerDoctoresDeSecretaria(widget.idSecretaria);
      if (docContexts.isNotEmpty) {
        _doctoresAsignados = docContexts.map((c) => c.doctor).toList();
        _doctorSeleccionadoId = _doctoresAsignados.first.id;
        _sedeSeleccionadaId = docContexts.first.idSedeAsignada;
      } else {
        final asignaciones = await SecretariaDoctoresTable().queryRows(
          queryFn: (q) => q.eq('id_secretaria', widget.idSecretaria).eq('activo', true),
        );
        final ids = asignaciones.map((a) => a.idDoctor).whereType<String>().toList();
        if (ids.isNotEmpty) {
          _doctoresAsignados =
              await UsuariosTable().queryRows(queryFn: (q) => q.inFilter('id', ids));
          if (_doctoresAsignados.isNotEmpty) {
            _doctorSeleccionadoId = _doctoresAsignados.first.id;
          }
        }
      }
      if (_doctorSeleccionadoId != null) {
        await DualDatabaseConfig.instance
            .consultarYConectarTenantDoctor(_doctorSeleccionadoId!);
        await DoctorSubscriptionService.instance
            .verificarEstadoDoctor(idDoctor: _doctorSeleccionadoId!, forzar: true);
        await QueueScheduleService.instance
            .marcarCitasPasadasComoAusentes(_doctorSeleccionadoId!);
        _suscribirRealtimeCitas(_doctorSeleccionadoId!);
        await _cargarSedesYCitas();
      }
    } catch (e) {
      debugPrint('Error cargando doctores: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _bloquearSiSoloLectura() {
    if (!DoctorSubscriptionService.instance.isReadOnly) return false;
    if (mounted) {
      final isEs = I18nService.instance.isSpanish;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: FlutterFlowTheme.of(context).warning,
          content: Text(
            isEs
                ? 'Este consultorio está en Modo Solo Lectura por suscripción pendiente. Solo se permite consultar información.'
                : 'This clinic is in Read-Only Mode due to a pending subscription. Only viewing records is allowed.',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          action: SnackBarAction(
            label: isEs ? 'Detalles' : 'Details',
            textColor: Colors.white,
            onPressed: () =>
                DoctorSubscriptionService.instance.mostrarModalRestriccionPago(context),
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _cargarSedesYCitas() async {
    if (_doctorSeleccionadoId == null) return;
    try {
      List<DoctorSedesRow> sedes = [];
      try {
        sedes = await DoctorSedesTable()
            .queryRows(queryFn: (q) => q.eq('id_doctor', _doctorSeleccionadoId!));
      } catch (_) {}
      for (final client in [
        DualDatabaseConfig.instance.doctorClient,
        DualDatabaseConfig.instance.patientClient,
      ]) {
        if (sedes.isNotEmpty) break;
        try {
          final res = await client.from('doctor_sedes').select();
          final all = (res as List)
              .map((r) => DoctorSedesRow(Map<String, dynamic>.from(r)))
              .toList();
          sedes = all.where((s) => s.idDoctor == _doctorSeleccionadoId).toList();
          if (sedes.isEmpty) sedes = all;
        } catch (_) {}
      }
      if (sedes.isEmpty && _sedeSeleccionadaId != null) {
        try {
          final byId = await DoctorSedesTable()
              .queryRows(queryFn: (q) => q.eq('id', _sedeSeleccionadaId!));
          if (byId.isNotEmpty) sedes = byId;
        } catch (_) {}
      }
      _sedesDoctor = sedes;
      if (_sedesDoctor.isNotEmpty) {
        if (_sedesDoctor.length == 1 ||
            _sedeSeleccionadaId == null ||
            !_sedesDoctor.any((s) => s.id == _sedeSeleccionadaId)) {
          _sedeSeleccionadaId = _sedesDoctor.first.id;
        }
      } else {
        _sedeSeleccionadaId = null;
      }

      final finSem = _inicioSemana.add(const Duration(days: 7, seconds: -1));
      _citasDeLaSemana = await CitasTable().queryRows(queryFn: (q) {
        var query = q
            .eq('id_doctor', _doctorSeleccionadoId!)
            .gte('fecha_hora', _inicioSemana.toUtc().toIso8601String())
            .lte('fecha_hora', finSem.toUtc().toIso8601String())
            .neq('estado', 'cancelada');
        return _sedeSeleccionadaId != null
            ? query.or('id_sede.eq.$_sedeSeleccionadaId,id_sede.is.null')
            : query;
      });

      final iDia = DateTime(_fecha.year, _fecha.month, _fecha.day, 0, 0, 0);
      final fDia = DateTime(_fecha.year, _fecha.month, _fecha.day, 23, 59, 59);
      final rawDay = await CitasTable().queryRows(queryFn: (q) {
        var query = q
            .eq('id_doctor', _doctorSeleccionadoId!)
            .gte('fecha_hora', iDia.toUtc().toIso8601String())
            .lte('fecha_hora', fDia.toUtc().toIso8601String())
            .neq('estado', 'cancelada');
        if (_sedeSeleccionadaId != null) {
          query = query.or('id_sede.eq.$_sedeSeleccionadaId,id_sede.is.null');
        }
        return query.order('fecha_hora_estimada_actual', ascending: true);
      });
      _citas = QueueScheduleService.ordenarCitasPorLlegadaYTurno(rawDay);

      final idsPac = {
        ..._citasDeLaSemana.map((c) => c.idPaciente).whereType<String>(),
        ..._citas.map((c) => c.idPaciente).whereType<String>(),
      }.toList();
      if (idsPac.isNotEmpty) {
        try {
          final resPac = await DualDatabaseConfig.instance.doctorClient
              .from('pacientes')
              .select()
              .inFilter('id', idsPac);
          for (final p in (resPac as List)) {
            _pacientesMap[p['id'].toString()] =
                UsuariosRow(Map<String, dynamic>.from(p));
          }
          final usrs = await UsuariosTable()
              .queryRows(queryFn: (q) => q.inFilter('id', idsPac));
          for (final u in usrs) {
            if (_pacientesMap.containsKey(u.id)) {
              final m = Map<String, dynamic>.from(_pacientesMap[u.id]!.data);
              if (u.nombre != null && u.nombre!.isNotEmpty) m['nombre'] = u.nombre;
              if (u.fotoUrl != null && u.fotoUrl!.isNotEmpty) {
                m['foto_url'] = u.fotoUrl;
              }
              if (u.cedula != null && u.cedula!.isNotEmpty) m['cedula'] = u.cedula;
              if (u.telefono != null && u.telefono!.isNotEmpty) {
                m['telefono'] = u.telefono;
              }
              _pacientesMap[u.id] = UsuariosRow(m);
            } else {
              _pacientesMap[u.id] = u;
            }
          }
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Error cargando citas: $e');
    }
  }

  void _abrirAgendarCita([DateTime? dia, bool esSobrecita = false]) {
    if (_doctorSeleccionadoId == null) return;
    if (_bloquearSiSoloLectura()) return;
    ManualAppointmentDialog.show(
      context: context,
      idDoctor: _doctorSeleccionadoId!,
      sedes: _sedesDoctor,
      initialSedeId: _sedeSeleccionadaId,
      initialFecha: dia ?? _fecha,
      esSobrecita: esSobrecita,
      onCitaCreada: ([f]) {
        if (f != null) {
          setState(() {
            _fecha = f;
            _inicioSemana = _calcularInicioSemana(f);
          });
        }
        _cargarSedesYCitas().then((_) {
          if (mounted) setState(() {});
        });
      },
    );
  }

  void _abrirSubirEstudio() {
    if (_bloquearSiSoloLectura()) return;
    UploadPatientStudyDialog.show(
      context: context,
      idSecretaria: widget.idSecretaria,
      idDoctor: _doctorSeleccionadoId,
      onExamenSubido: () => _cargarSedesYCitas().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _abrirAvisarRetraso() {
    if (_doctorSeleccionadoId == null) return;
    if (_bloquearSiSoloLectura()) return;
    DoctorDelayBroadcastDialog.show(
      context,
      idDoctor: _doctorSeleccionadoId!,
      onNotificado: () => _cargarSedesYCitas().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _abrirGestionarDia() {
    if (_doctorSeleccionadoId == null) return;
    if (_bloquearSiSoloLectura()) return;
    ManageDayAppointmentsDialog.show(
      context,
      idDoctor: _doctorSeleccionadoId!,
      fecha: _fecha,
      citasDelDia: _citas,
      onActualizado: () => _cargarSedesYCitas().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  Future<void> _marcarLlegada(CitasRow cita) async {
    if (_bloquearSiSoloLectura()) return;
    final orden =
        await QueueScheduleService.instance.confirmarLlegadaOrdenada(cita);
    await _cargarSedesYCitas();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            orden != null
                ? 'Llegada confirmada · Paciente en sala de espera (Orden #$orden).'
                : 'Paciente registrado en sala de espera.',
          ),
          backgroundColor: FlutterFlowTheme.of(context).secondary,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _cambiarEstadoCita(CitasRow cita, String nuevo) async {
    if (_bloquearSiSoloLectura()) return;
    final norm = nuevo.toLowerCase().trim();
    if (norm == 'en_espera' && (cita.llegadaConfirmada != true)) {
      await _marcarLlegada(cita);
      return;
    }
    final data = <String, dynamic>{'estado': norm};
    final estadoAnterior = (cita.estado ?? '').toLowerCase();
    if (norm == 'confirmada' &&
        (estadoAnterior == 'por_confirmar' || estadoAnterior == 'solicitada') &&
        cita.idDoctor != null) {
      final slot = await QueueScheduleService.instance.calcularSiguienteHoraDisponible(
        idDoctor: cita.idDoctor!,
        fecha: cita.fechaHora ?? _fecha,
        idSede: cita.idSede,
      );
      data['fecha_hora'] = slot.fechaHora.toUtc().toIso8601String();
      data['fecha_hora_estimada_actual'] = slot.fechaHora.toUtc().toIso8601String();
      data['turno_numero'] = slot.turnoNumero;
      data['posicion_cola'] = slot.turnoNumero;
    }
    await CitasTable().update(data: data, matchingRows: (q) => q.eq('id', cita.id));
    if (cita.idDoctor != null) {
      await AppointmentSyncService.instance.actualizarEstadoCita(
        idCita: cita.id,
        idDoctor: cita.idDoctor!,
        nuevoEstado: norm,
      );
    }
    await _cargarSedesYCitas();
    if (mounted) setState(() {});
  }

  void _abrirDetallePaciente(CitasRow cita, UsuariosRow doc) =>
      SecretaryPatientDetailModal.show(
        context,
        cita: cita,
        paciente: _pacientesMap[cita.idPaciente],
        doctorActual: doc,
        sedesDoctor: _sedesDoctor,
        onCambiarEstado: _cambiarEstadoCita,
        onMarcarLlegada: _marcarLlegada,
        onActualizar: () => _cargarSedesYCitas().then((_) {
          if (mounted) setState(() {});
        }),
      );

  Future<void> _mostrarDialogoVincularDoctor() async {
    final emailCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    await showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: theme.cardSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.medical_services_outlined,
                  color: theme.onPrimaryContainer, size: 20),
            ),
            const SizedBox(width: 10),
            Text(isEs ? 'Vincular médico' : 'Link doctor', style: theme.headlineMd),
          ]),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              style: theme.bodyMd,
              decoration: InputDecoration(
                labelText: isEs ? 'Correo del médico' : 'Doctor email',
                prefixIcon: Icon(Icons.email_outlined, size: 20, color: theme.secondaryText),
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
              validator: (v) => (v == null || !v.contains('@'))
                  ? (isEs ? 'Ingresa un correo válido' : 'Enter a valid email')
                  : null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text(isEs ? 'Cancelar' : 'Cancel', style: theme.labelLg),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDlgState(() => saving = true);
                      try {
                        await SecretaryManagementService()
                            .vincularSecretariaConDoctorPorEmail(
                          idSecretaria: widget.idSecretaria,
                          emailDoctor: emailCtrl.text.trim(),
                        );
                        if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                        await _cargarDoctores();
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(
                            content: Text(isEs
                                ? 'Solicitud enviada al médico.'
                                : 'Request sent to the doctor.'),
                            backgroundColor: theme.primary,
                          ));
                        }
                      } catch (e) {
                        setDlgState(() => saving = false);
                        if (dlgCtx.mounted) {
                          ScaffoldMessenger.of(dlgCtx).showSnackBar(SnackBar(
                            content: Text(e
                                .toString()
                                .replaceFirst(RegExp(r'^Exception:\s*'), '')),
                            backgroundColor: theme.error,
                          ));
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: theme.onPrimary, strokeWidth: 2),
                    )
                  : Text(isEs ? 'Enviar solicitud' : 'Send request'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoDoctoresView(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: theme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.support_agent_rounded,
                    size: 36, color: theme.onPrimaryContainer),
              ),
              const SizedBox(height: 18),
              Text(
                isEs ? 'Bienvenida a Recepción Doctuario' : 'Welcome to Doctuario Reception',
                textAlign: TextAlign.center,
                style: theme.headlineMd,
              ),
              const SizedBox(height: 8),
              Text(
                isEs
                    ? 'Aún no estás vinculada a ningún consultorio. Envía una solicitud de vinculación con el correo de tu especialista:'
                    : 'You are not linked to any clinic yet. Send a link request using your specialist email:',
                textAlign: TextAlign.center,
                style: theme.bodyMd.copyWith(color: theme.secondaryText),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: _mostrarDialogoVincularDoctor,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(
                  isEs ? 'Vincularme con un médico' : 'Link with a doctor',
                  style: theme.labelLg.copyWith(color: theme.onPrimary),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: theme.onPrimary,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Vista Stitch "Lista del día": navegación por fecha, filtros de estado y tarjetas operativas.
  Widget _buildDayListView(
      BuildContext context, bool isEs, UsuariosRow doctorActual) {
    final theme = FlutterFlowTheme.of(context);
    final fechaLarga =
        DateFormat("EEEE, d 'de' MMMM 'de' yyyy", isEs ? 'es' : 'en').format(_fecha);
    final fechaCapitalizada =
        fechaLarga.isNotEmpty ? fechaLarga[0].toUpperCase() + fechaLarga.substring(1) : fechaLarga;

    final filtered = _citas.where((c) {
      final st = (c.estado ?? 'solicitada').toLowerCase();
      switch (_dayListFilter) {
        case 'pending':
          return st == 'por_confirmar' || st == 'solicitada';
        case 'waiting':
          return st == 'en_espera' || (c.llegadaConfirmada == true && st != 'completada' && st != 'en_consulta' && st != 'ausente' && st != 'no_asistio');
        case 'confirmed':
          return st == 'confirmada';
        case 'absent':
          return st == 'ausente' || st == 'no_asistio';
        default:
          return true;
      }
    }).toList();

    final countAll = _citas.length;
    final countPending = _citas
        .where((c) => (c.estado ?? '') == 'por_confirmar' || (c.estado ?? '') == 'solicitada')
        .length;
    final countWaiting = _citas
        .where((c) =>
            (c.estado == 'en_espera' || (c.llegadaConfirmada ?? false)) &&
            c.estado != 'completada' &&
            c.estado != 'en_consulta' &&
            c.estado != 'ausente' &&
            c.estado != 'no_asistio')
        .length;
    final countConfirmed = _citas.where((c) => c.estado == 'confirmada').length;
    final countAbsent = _citas
        .where((c) => (c.estado ?? '') == 'ausente' || (c.estado ?? '') == 'no_asistio')
        .length;

    Widget filterPill(String key, String label) {
      final selected = _dayListFilter == key;
      return InkWell(
        onTap: () => setState(() => _dayListFilter = key),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? theme.primary : theme.cardSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? theme.primary : theme.borderColor),
          ),
          child: Text(
            label,
            style: theme.labelMd.copyWith(
              color: selected ? theme.onPrimary : theme.primaryText,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra de navegación por día
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: theme.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.borderColor),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.chevron_left_rounded, color: theme.primaryText),
                    onPressed: () => _cambiarDia(-1),
                    style: IconButton.styleFrom(
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    fechaCapitalizada,
                    style: theme.titleMd.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: Icon(Icons.chevron_right_rounded, color: theme.primaryText),
                    onPressed: () => _cambiarDia(1),
                    style: IconButton.styleFrom(
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _abrirAgendarCita(_fecha),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(isEs ? 'Nueva cita' : 'New appt',
                        style: theme.labelMd.copyWith(color: theme.onPrimary)),
                  ),
                  OutlinedButton(
                    onPressed: _irAHoy,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(isEs ? 'Ir a hoy' : 'Go to today',
                        style: theme.labelMd.copyWith(color: theme.primary)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Filtros de estado
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            filterPill('all', isEs ? 'Todas ($countAll)' : 'All ($countAll)'),
            filterPill('pending', isEs ? 'Por confirmar ($countPending)' : 'Pending ($countPending)'),
            filterPill('waiting', isEs ? 'En espera ($countWaiting)' : 'Waiting ($countWaiting)'),
            filterPill('confirmed', isEs ? 'Confirmadas ($countConfirmed)' : 'Confirmed ($countConfirmed)'),
            if (countAbsent > 0)
              filterPill('absent', isEs ? 'Ausentes ($countAbsent)' : 'No-show ($countAbsent)'),
          ],
        ),
        const SizedBox(height: 12),

        // Lista de pacientes del día
        Expanded(
          child: filtered.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(36),
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.event_available_outlined,
                          size: 42, color: theme.secondaryText),
                      const SizedBox(height: 12),
                      Text(
                        isEs
                            ? 'No hay citas en esta vista para el día seleccionado'
                            : 'No appointments for the selected day',
                        textAlign: TextAlign.center,
                        style: theme.titleMd,
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: () => _abrirAgendarCita(_fecha),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.primary,
                          foregroundColor: theme.onPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(isEs ? 'Registrar cita' : 'Book appointment'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, idx) {
                    final cita = filtered[idx];
                    return InkWell(
                      onTap: () => _abrirDetallePaciente(cita, doctorActual),
                      borderRadius: BorderRadius.circular(12),
                      child: SecretaryPatientQueueCard(
                        cita: cita,
                        paciente: _pacientesMap[cita.idPaciente],
                        doctorActual: doctorActual,
                        sedesDoctor: _sedesDoctor,
                        onCambiarEstado: _cambiarEstadoCita,
                        onMarcarLlegada: _marcarLlegada,
                        onActualizar: () => _cargarSedesYCitas().then((_) {
                          if (mounted) setState(() {});
                        }),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// Contenedor único combinado: cabecera de navegación semanal + tira de 7 días + rejilla cuadriculada de citas.
  Widget _buildUnifiedScheduleGrid(
    BuildContext context,
    bool isEs,
    UsuariosRow doctorActual,
    String tituloMes,
    String rangoSemanaStr,
  ) {
    final theme = FlutterFlowTheme.of(context);
    const diasEs = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    const diasEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    Widget buildGridTable() => Column(children: [
          Container(
            decoration: BoxDecoration(
              color: theme.surfaceVariant.withValues(alpha: 0.55),
              border: Border(bottom: BorderSide(color: theme.borderColor, width: 1)),
            ),
            child: Row(
                children: List.generate(7, (i) {
              final dia = _inicioSemana.add(Duration(days: i));
              final esHoy = DateUtils.isSameDay(dia, DateTime.now()),
                  esSel = DateUtils.isSameDay(dia, _fecha);
              final count = _citasDeLaSemana
                  .where((c) => c.fechaHora != null && DateUtils.isSameDay(c.fechaHora!.toLocal(), dia))
                  .length;
              final nomDia = isEs ? diasEs[i] : diasEn[i];
              return Expanded(
                child: InkWell(
                  onTap: () => _seleccionarDia(dia),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                    decoration: BoxDecoration(
                      color: esSel
                          ? theme.primary
                          : (esHoy ? theme.primaryContainer.withValues(alpha: 0.6) : Colors.transparent),
                      border: Border(
                        right: i < 6
                            ? BorderSide(color: theme.borderColor, width: 1)
                            : BorderSide.none,
                      ),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        nomDia.toUpperCase(),
                        style: theme.labelSm.copyWith(
                          fontSize: 10.5,
                          color: esSel
                              ? theme.onPrimary.withValues(alpha: 0.9)
                              : (esHoy ? theme.primary : theme.secondaryText),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(
                          '${dia.day}',
                          style: theme.titleMd.copyWith(
                            fontWeight: FontWeight.w700,
                            color: esSel
                                ? theme.onPrimary
                                : (esHoy ? theme.primary : theme.primaryText),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: esSel
                                  ? theme.onPrimary.withValues(alpha: 0.22)
                                  : theme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.onPrimary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ]),
                    ]),
                  ),
                ),
              );
            })),
          ),
          Expanded(
            child: CustomPaint(
              painter: _ScheduleGridBackgroundPainter(
                lineColor: theme.borderColor.withValues(alpha: theme.isDark ? 0.35 : 0.55),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(7, (i) {
                  final dia = _inicioSemana.add(Duration(days: i));
                  final esSel = DateUtils.isSameDay(dia, _fecha);
                  final citasDia = _citasDeLaSemana
                      .where((c) =>
                          c.fechaHora != null && DateUtils.isSameDay(c.fechaHora!, dia))
                      .toList()
                    ..sort((a, b) => (a.fechaHoraEstimadaActual ?? a.fechaHora ?? DateTime.now())
                        .compareTo(b.fechaHoraEstimadaActual ?? b.fechaHora ?? DateTime.now()));

                  return Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: esSel
                            ? theme.primaryContainer.withValues(alpha: theme.isDark ? 0.14 : 0.22)
                            : Colors.transparent,
                        border: Border(
                          right: i < 6
                              ? BorderSide(color: theme.borderColor, width: 1)
                              : BorderSide.none,
                        ),
                      ),
                      child: citasDia.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _abrirAgendarCita(dia),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: theme.cardSurface,
                                      foregroundColor: theme.primary,
                                      side: BorderSide(
                                          color: theme.primary.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 10),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 15),
                                    label: Text(
                                      isEs ? 'Agendar' : 'Book',
                                      textAlign: TextAlign.center,
                                      style: theme.labelSm.copyWith(color: theme.primary),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.all(6),
                              children: [
                                ...citasDia.map((c) {
                                  final hora = c.fechaHoraEstimadaActual ?? c.fechaHora;
                                  final horaStr = hora != null
                                      ? '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}'
                                      : '--:--';
                                  final pac = _pacientesMap[c.idPaciente];
                                  final estado = c.estado ?? 'solicitada';
                                  final esSobrecita = estado == 'solicitada' ||
                                      estado == 'por_confirmar' ||
                                      (c.motivo ?? '').contains('[SOBRECITA]');

                                  final cardBg = esSobrecita
                                      ? theme.warningContainer
                                      : (estado == 'en_espera'
                                          ? theme.secondaryContainer.withValues(alpha: theme.isDark ? 0.35 : 0.65)
                                          : (estado == 'en_consulta'
                                              ? theme.primaryContainer.withValues(alpha: theme.isDark ? 0.45 : 0.75)
                                              : theme.cardSurface));

                                  final cardBorder = esSobrecita
                                      ? theme.warning
                                      : (estado == 'en_espera'
                                          ? theme.secondary
                                          : (estado == 'en_consulta'
                                              ? theme.primary
                                              : theme.borderColor));

                                  return InkWell(
                                    onTap: () => _abrirDetallePaciente(c, doctorActual),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: cardBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: cardBorder),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                horaStr,
                                                style: theme.labelSm.copyWith(
                                                  fontSize: 10.5,
                                                  color: esSobrecita
                                                      ? theme.onWarningContainer
                                                      : theme.primary,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures()
                                                  ],
                                                ),
                                              ),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (c.estadoPagoCita == 'por_verificar')
                                                    Tooltip(
                                                      message: isEs
                                                          ? 'Comprobante de pago por verificar'
                                                          : 'Payment proof pending review',
                                                      child: Padding(
                                                        padding: const EdgeInsets.only(right: 4),
                                                        child: Icon(
                                                          Icons.receipt_long_rounded,
                                                          size: 13,
                                                          color: theme.warning,
                                                        ),
                                                      ),
                                                    )
                                                  else if (c.estadoPagoCita == 'verificado')
                                                    Tooltip(
                                                      message: isEs
                                                          ? 'Pago verificado'
                                                          : 'Payment verified',
                                                      child: Padding(
                                                        padding: const EdgeInsets.only(right: 4),
                                                        child: Icon(
                                                          Icons.verified_rounded,
                                                          size: 13,
                                                          color: theme.success,
                                                        ),
                                                      ),
                                                    )
                                                  else if (c.estadoPagoCita == 'rechazado')
                                                    Tooltip(
                                                      message: isEs
                                                          ? 'Comprobante rechazado'
                                                          : 'Receipt rejected',
                                                      child: Padding(
                                                        padding: const EdgeInsets.only(right: 4),
                                                        child: Icon(
                                                          Icons.report_problem_rounded,
                                                          size: 13,
                                                          color: theme.error,
                                                        ),
                                                      ),
                                                    ),
                                                  if (c.llegadaConfirmada == true)
                                                    Icon(Icons.check_circle,
                                                        size: 12, color: theme.success)
                                                  else if (esSobrecita)
                                                    Icon(Icons.hourglass_top_rounded,
                                                        size: 12, color: theme.warning),
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            pac?.nombre ?? (isEs ? 'Paciente' : 'Patient'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.labelMd.copyWith(fontSize: 11.5),
                                          ),
                                          if (esSobrecita)
                                            Text(
                                              isEs ? 'Por confirmar' : 'Pending confirm',
                                              style: theme.labelSm.copyWith(
                                                fontSize: 9.5,
                                                color: theme.onWarningContainer,
                                              ),
                                            ),
                                          if (c.motivo != null && c.motivo!.isNotEmpty)
                                            Text(
                                              c.motivo!.replaceFirst('[SOBRECITA] ', ''),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.bodySm.copyWith(
                                                fontSize: 10,
                                                color: theme.secondaryText,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 4),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _abrirAgendarCita(dia, false),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: theme.surfaceVariant.withValues(alpha: 0.45),
                                      foregroundColor: theme.primaryText,
                                      side: BorderSide(color: theme.borderColor),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 7),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 14),
                                    label: Text(
                                      isEs ? 'Agregar cita' : 'Add appt',
                                      textAlign: TextAlign.center,
                                      style: theme.labelSm.copyWith(fontSize: 10),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _abrirAgendarCita(dia, true),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: theme.warningContainer,
                                      foregroundColor: theme.onWarningContainer,
                                      side: BorderSide(
                                          color: theme.warning.withValues(alpha: 0.4)),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 7),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: const Icon(Icons.person_add_alt_1_outlined,
                                        size: 13),
                                    label: Text(
                                      isEs ? 'Sobrecitar' : 'Overbook',
                                      textAlign: TextAlign.center,
                                      style: theme.labelSm.copyWith(
                                        fontSize: 10,
                                        color: theme.onWarningContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ]);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.cardSurface,
              border: Border(bottom: BorderSide(color: theme.borderColor)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    isEs ? 'Agenda semanal' : 'Weekly schedule',
                    style: theme.titleMd,
                  ),
                  Text(
                    '$rangoSemanaStr · $tituloMes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.bodySm.copyWith(
                      color: theme.secondaryText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(44, 34),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      side: BorderSide(color: theme.borderColor),
                    ),
                    onPressed: _irAHoy,
                    child: Text(isEs ? 'Hoy' : 'Today',
                        style: theme.labelMd.copyWith(color: theme.primary)),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: Icon(Icons.chevron_left_rounded, size: 20, color: theme.primaryText),
                    onPressed: () => _cambiarSemana(-1),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(34, 34),
                      padding: EdgeInsets.zero,
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.chevron_right_rounded, size: 20, color: theme.primaryText),
                    onPressed: () => _cambiarSemana(1),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(34, 34),
                      padding: EdgeInsets.zero,
                      side: BorderSide(color: theme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth < 740
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: 860,
                        height: constraints.maxHeight,
                        child: buildGridTable(),
                      ),
                    )
                  : buildGridTable(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildViewSegmentedToggle(FlutterFlowTheme theme, bool isEs) {
    Widget tabBtn({
      required bool active,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active ? theme.cardSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: active ? Border.all(color: theme.borderColor) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 16, color: active ? theme.primary : theme.secondaryText),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.labelMd.copyWith(
                  color: active ? theme.primaryText : theme.secondaryText,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          tabBtn(
            active: !_isWeeklyView,
            icon: Icons.view_agenda_outlined,
            label: isEs ? 'Lista del día' : 'Day list',
            onTap: () => setState(() => _isWeeklyView = false),
          ),
          const SizedBox(width: 3),
          tabBtn(
            active: _isWeeklyView,
            icon: Icons.calendar_view_week_outlined,
            label: isEs ? 'Agenda semanal' : 'Weekly',
            onTap: () => setState(() => _isWeeklyView = true),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final doctorActual = _doctoresAsignados.firstWhere(
      (d) => d.id == _doctorSeleccionadoId,
      orElse: () => UsuariosRow({'nombre': 'Doctor'}),
    );
    final enEsperaCount = _citas
        .where((c) =>
            (c.estado == 'en_espera' || (c.llegadaConfirmada ?? false)) &&
            c.estado != 'completada' &&
            c.estado != 'en_consulta')
        .length;
    final enConsultaCount = _citas.where((c) => c.estado == 'en_consulta').length;
    final pendientesCount = _citas
        .where((c) =>
            c.estado == 'solicitada' ||
            c.estado == 'por_confirmar' ||
            c.estado == 'confirmada')
        .length;
    final finSemana = _inicioSemana.add(const Duration(days: 6));
    final tituloMes =
        DateFormat('MMMM yyyy', isEs ? 'es' : 'en').format(_fecha).toUpperCase();
    final rangoSemanaStr =
        '${_inicioSemana.day} – ${finSemana.day} ${DateFormat('MMM', isEs ? 'es' : 'en').format(finSemana)}';

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: SafeArea(
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: theme.primary))
            : _doctoresAsignados.isEmpty
                ? _buildNoDoctoresView(context)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 24 : 14,
                          isDesktop ? 20 : 14,
                          isDesktop ? 24 : 14,
                          14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Cabecera Stitch: Agenda del consultorio + acciones operativas
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 10,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isEs
                                          ? 'Agenda del consultorio'
                                          : 'Clinic schedule',
                                      style: isDesktop
                                          ? theme.headlineLg
                                          : theme.headlineMd,
                                    ),
                                    Text(
                                      isEs
                                          ? 'Gestión operativa de citas y recepción por especialista'
                                          : 'Appointment and waiting room operations by specialist',
                                      style: theme.bodySm
                                          .copyWith(color: theme.secondaryText),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    _buildViewSegmentedToggle(theme, isEs),
                                    OutlinedButton.icon(
                                      onPressed: _abrirSubirEstudio,
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: theme.cardSurface,
                                        foregroundColor: theme.primaryText,
                                        side: BorderSide(color: theme.borderColor),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        minimumSize: const Size(0, 40),
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: Icon(Icons.upload_file_outlined,
                                          size: 17, color: theme.secondary),
                                      label: Text(
                                        isEs ? 'Subir estudio' : 'Upload study',
                                        style: theme.labelMd,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: isEs ? 'Más acciones' : 'More actions',
                                      color: theme.cardSurface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(color: theme.borderColor),
                                      ),
                                      onSelected: (val) {
                                        if (val == 'retraso') _abrirAvisarRetraso();
                                        if (val == 'gestionar_dia') _abrirGestionarDia();
                                      },
                                      itemBuilder: (ctx) => [
                                        PopupMenuItem(
                                          value: 'retraso',
                                          child: Row(children: [
                                            Icon(Icons.campaign_outlined,
                                                color: theme.warning, size: 19),
                                            const SizedBox(width: 10),
                                            Text(
                                              isEs
                                                  ? 'Notificar retraso'
                                                  : 'Broadcast delay',
                                              style: theme.labelMd,
                                            ),
                                          ]),
                                        ),
                                        PopupMenuItem(
                                          value: 'gestionar_dia',
                                          child: Row(children: [
                                            Icon(Icons.edit_calendar_outlined,
                                                color: theme.primary, size: 19),
                                            const SizedBox(width: 10),
                                            Text(
                                              isEs
                                                  ? 'Ajustar citas del día'
                                                  : 'Manage day schedule',
                                              style: theme.labelMd,
                                            ),
                                          ]),
                                        ),
                                      ],
                                      child: Container(
                                        height: 40,
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        decoration: BoxDecoration(
                                          color: theme.cardSurface,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: theme.borderColor),
                                        ),
                                        child: Icon(Icons.more_horiz_rounded,
                                            color: theme.primaryText, size: 20),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: () => _abrirAgendarCita(_fecha),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: theme.primary,
                                        foregroundColor: theme.onPrimary,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 10),
                                        minimumSize: const Size(0, 40),
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8)),
                                      ),
                                      icon: const Icon(Icons.add_rounded, size: 19),
                                      label: Text(
                                        isEs ? 'Registrar cita' : 'New appointment',
                                        style: theme.labelLg
                                            .copyWith(color: theme.onPrimary),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Banner Médico en pantalla + KPIs
                            SecretaryDoctorSwitcherBanner(
                              doctoresAsignados: _doctoresAsignados,
                              doctorSeleccionadoId: _doctorSeleccionadoId,
                              sedesDoctor: _sedesDoctor,
                              sedeSeleccionadaId: _sedeSeleccionadaId,
                              enEsperaCount: enEsperaCount,
                              enConsultaCount: enConsultaCount,
                              pendientesCount: pendientesCount,
                              onVincularDoctor: _mostrarDialogoVincularDoctor,
                              onDoctorChanged: (val) async {
                                if (val != null) {
                                  await DualDatabaseConfig.instance
                                      .consultarYConectarTenantDoctor(val);
                                  await DoctorSubscriptionService.instance
                                      .verificarEstadoDoctor(
                                          idDoctor: val, forzar: true);
                                  _suscribirRealtimeCitas(val);
                                }
                                if (!mounted) return;
                                setState(() {
                                  _doctorSeleccionadoId = val;
                                  _sedeSeleccionadaId = null;
                                });
                                _cargarSedesYCitas().then((_) {
                                  if (mounted) setState(() {});
                                });
                              },
                              onSedeChanged: (val) {
                                setState(() => _sedeSeleccionadaId = val);
                                _cargarSedesYCitas().then((_) {
                                  if (mounted) setState(() {});
                                });
                              },
                            ),

                            if (DoctorSubscriptionService.instance.isReadOnly) ...[
                              const SizedBox(height: 10),
                              const DoctorReadOnlyBannerWidget(),
                            ],

                            const SizedBox(height: 14),

                            Expanded(
                              child: _isWeeklyView
                                  ? _buildUnifiedScheduleGrid(
                                      context,
                                      isEs,
                                      doctorActual,
                                      tituloMes,
                                      rangoSemanaStr,
                                    )
                                  : _buildDayListView(context, isEs, doctorActual),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _ScheduleGridBackgroundPainter extends CustomPainter {
  final Color lineColor;
  const _ScheduleGridBackgroundPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;
    for (double y = 48.0; y < size.height; y += 48.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScheduleGridBackgroundPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
