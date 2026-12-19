import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../backend/supabase/supabase.dart';

/// Información estructurada del estado de un bloque horario individual
class TimeSlotInfo {
  final String horaTexto; // Ej: "08:30"
  final DateTime fechaHoraCompleta;
  final bool estaOcupado;
  final int duracionMinutos;
  final String? motivoBloqueo;

  const TimeSlotInfo({
    required this.horaTexto,
    required this.fechaHoraCompleta,
    required this.estaOcupado,
    required this.duracionMinutos,
    this.motivoBloqueo,
  });

  @override
  String toString() =>
      'TimeSlotInfo($horaTexto, ocupado: $estaOcupado, duracion: ${duracionMinutos}m)';
}

/// Información del conteo y disponibilidad de cupos por día para modalidad orden de llegada
class DayQuotaInfo {
  final DateTime fecha;
  final int limiteTotal;
  final int citasAgendadas;
  final int cuposDisponibles;
  final bool estaAgotado;

  const DayQuotaInfo({
    required this.fecha,
    required this.limiteTotal,
    required this.citasAgendadas,
    required this.cuposDisponibles,
    required this.estaAgotado,
  });

  @override
  String toString() =>
      'DayQuotaInfo(${fecha.toIso8601String().split('T').first}, disponibles: $cuposDisponibles/$limiteTotal)';
}

/// Servicio integral de sincronización coordinada de citas entre la Base de Datos
/// Central (Catálogo público y semáforo de disponibilidad) y la Base de Datos
/// Privada de cada Doctor (Expediente clínico confidencial y agenda de consultorio).
class AppointmentSyncService {
  AppointmentSyncService._();

  static final AppointmentSyncService instance = AppointmentSyncService._();
  factory AppointmentSyncService() => instance;

  static const _uuid = Uuid();

  /// Solicita una cita desde la aplicación de pacientes de forma atómica vía RPC PostgreSQL
  /// (`public.reservar_cita_segura`), evitando condiciones de carrera (TOCTOU) y validando
  /// solapamientos reales de rangos horarios o cupo máximo diario en el servidor.
  Future<Map<String, dynamic>> solicitarCitaPaciente({
    required String idDoctor,
    required String idPaciente,
    required String idSede,
    required DateTime fechaHora,
    String modalidadAtencion = 'hora_fija',
    String? motivo,
    int duracionMinutos = 30,
    bool tratoEspecial = false,
    String? comprobantePagoUrl,
    String? referenciaPago,
    String? metodoPago,
  }) async {
    final fechaHoraIso = fechaHora.toUtc().toIso8601String();
    final motivoFinal = (motivo != null && motivo.trim().isNotEmpty)
        ? motivo.trim()
        : 'Consulta Médica General';

    debugPrint('AppointmentSyncService: Solicitando cita atómica vía reservar_cita_segura...');

    try {
      final centralClient = DualDatabaseConfig.instance.patientClient;
      final res = await centralClient.rpc(
        'reservar_cita_segura',
        params: {
          'p_id_doctor': idDoctor,
          'p_id_paciente': idPaciente,
          'p_id_sede': idSede,
          'p_fecha_hora': fechaHoraIso,
          'p_modalidad_atencion': modalidadAtencion,
          'p_motivo': motivoFinal,
          'p_duracion_minutos': duracionMinutos,
          'p_trato_especial': tratoEspecial,
          if (comprobantePagoUrl != null && comprobantePagoUrl.trim().isNotEmpty)
            'p_comprobante_pago_url': comprobantePagoUrl.trim(),
          if (referenciaPago != null && referenciaPago.trim().isNotEmpty)
            'p_referencia_pago': referenciaPago.trim(),
          if (metodoPago != null && metodoPago.trim().isNotEmpty)
            'p_metodo_pago': metodoPago.trim(),
        },
      );

      if (res is Map) {
        final mapped = Map<String, dynamic>.from(res);
        mapped['fecha_hora'] = fechaHora;
        return mapped;
      }

      throw Exception('Respuesta inesperada al confirmar la reserva.');
    } catch (e) {
      final errStr = e.toString();
      debugPrint('Error en reservar_cita_segura: $errStr');

      if (errStr.contains('HORARIO_OCUPADO')) {
        throw Exception(
          'El horario seleccionado ya no se encuentra disponible. Por favor elige otro horario libre.',
        );
      }
      if (errStr.contains('CUPO_AGOTADO')) {
        throw Exception(
          'Se agotaron los cupos disponibles para este día. Por favor elige otra fecha.',
        );
      }
      if (errStr.contains('DOCTOR_BLOQUEADO')) {
        throw Exception(
          'El especialista no tiene agenda disponible en la fecha seleccionada.',
        );
      }
      if (errStr.contains('SOLO_LECTURA')) {
        throw Exception(
          'Este consultorio no acepta nuevas reservas temporalmente.',
        );
      }
      if (errStr.contains('AUTO_CITA')) {
        throw Exception('No puedes solicitar una cita médica contigo mismo.');
      }
      throw Exception('No se pudo apartar el horario en la plataforma: $e');
    }
  }

  /// Registra una cita presencial o telefónica creada directamente en el consultorio:
  Future<bool> bloquearHorarioDesdeClinica({
    required String idDoctor,
    required String idSede,
    required DateTime fechaHora,
    int duracionMinutos = 30,
    String? idPaciente,
    String? motivo,
    int? turnoNumero,
  }) async {
    final citaId = _uuid.v4();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final fechaHoraIso = fechaHora.toUtc().toIso8601String();

    final payload = <String, dynamic>{
      'id': citaId,
      'id_doctor': idDoctor,
      if (idPaciente != null) 'id_paciente': idPaciente,
      'id_sede': idSede,
      'fecha_hora': fechaHoraIso,
      'fecha_hora_estimada_actual': fechaHoraIso,
      'duracion_minutos': duracionMinutos,
      'modalidad_atencion': 'hora_fija',
      'estado': 'confirmada',
      'motivo': motivo ?? 'Cita agendada por consultorio',
      if (turnoNumero != null) 'turno_numero': turnoNumero,
      'created_at': nowIso,
    };

    if (idPaciente != null && idPaciente.isNotEmpty) {
      try {
        final client = DualDatabaseConfig.instance.patientClient;
        final pac = await client.from('pacientes').select('id').eq('id', idPaciente).maybeSingle();
        if (pac == null) {
          await client.from('pacientes').insert({
            'id': idPaciente,
            'id_doctor': idDoctor,
            'created_at': nowIso,
          });
        }
      } catch (_) {}
    }

    try {
      final doctorClient = DualDatabaseConfig.instance.doctorClient;
      await doctorClient.from('citas').insert(payload);
      return true;
    } catch (e) {
      debugPrint('Error en bloquearHorarioDesdeClinica: $e');
      return false;
    }
  }

  /// Confirma, rechaza o cancela una cita, actualizando el estado en ambas bases
  Future<bool> actualizarEstadoCita({
    required String idCita,
    required String idDoctor,
    required String nuevoEstado, // 'confirmada' | 'rechazada' | 'cancelada'
    String? notasMedicas,
  }) async {
    final updateData = <String, dynamic>{
      'estado': nuevoEstado,
      if (notasMedicas != null) 'notas_medicas': notasMedicas,
    };

    bool exitoCentral = false;
    bool exitoDoctor = false;

    // 1. Actualizar en Base Central
    try {
      final centralClient = DualDatabaseConfig.instance.patientClient;
      await centralClient.from('citas').update(updateData).eq('id', idCita);
      exitoCentral = true;
    } catch (e) {
      debugPrint('Error actualizando estado en Base Central: $e');
    }

    // 2. Actualizar en Base del Doctor
    try {
      await DualDatabaseConfig.instance.consultarYConectarTenantDoctor(idDoctor);
      final doctorClient = DualDatabaseConfig.instance.doctorClient;
      await doctorClient.from('citas').update(updateData).eq('id', idCita);
      exitoDoctor = true;
    } catch (e) {
      debugPrint('Error actualizando estado en Base del Doctor: $e');
    }

    return exitoCentral || exitoDoctor;
  }

  /// Consulta las citas del doctor en la Base Central para calcular disponibilidad
  Future<List<Map<String, dynamic>>> obtenerCitasDoctorParaRango({
    required String idDoctor,
    required DateTime fechaDesde,
    required DateTime fechaHasta,
  }) async {
    try {
      final centralClient = DualDatabaseConfig.instance.patientClient;
      final List<dynamic> rows = await centralClient
          .from('citas')
          .select('id, fecha_hora, duracion_minutos, estado, modalidad_atencion')
          .eq('id_doctor', idDoctor)
          .gte('fecha_hora', fechaDesde.toUtc().toIso8601String())
          .lte('fecha_hora', fechaHasta.toUtc().toIso8601String())
          .neq('estado', 'cancelada');

      return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    } catch (e) {
      debugPrint('Error consultando citas en Base Central: $e');
      return [];
    }
  }

  /// Calcula los cupos disponibles de un día para la modalidad "Orden de Llegada".
  /// No promete ni calcula turno estimado previo a la llegada física.
  DayQuotaInfo calcularCuposDia({
    required DateTime fecha,
    required int limitePacientesDia,
    required List<Map<String, dynamic>> citasExistentes,
  }) {
    final inicioDia = DateTime(fecha.year, fecha.month, fecha.day, 0, 0, 0);
    final finDia = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);

    final citasDelDia = citasExistentes.where((c) {
      final fechaCita = DateTime.tryParse(c['fecha_hora']?.toString() ?? '')?.toLocal();
      if (fechaCita == null) return false;
      return fechaCita.isAfter(inicioDia.subtract(const Duration(seconds: 1))) &&
          fechaCita.isBefore(finDia.add(const Duration(seconds: 1)));
    }).length;

    final cuposLibres = (limitePacientesDia - citasDelDia).clamp(0, limitePacientesDia);

    return DayQuotaInfo(
      fecha: fecha,
      limiteTotal: limitePacientesDia,
      citasAgendadas: citasDelDia,
      cuposDisponibles: cuposLibres,
      estaAgotado: cuposLibres <= 0,
    );
  }

  /// Calcula los bloques horarios disponibles considerando duraciones variables
  /// (ej. 45 o 60 min) y evitando cualquier solapamiento de intervalos.
  List<TimeSlotInfo> calcularBloquesHorarios({
    required DateTime fecha,
    required String horaInicioStr, // Ej: "08:00"
    required String horaFinStr,    // Ej: "13:00"
    required int duracionBaseMinutos,
    required List<Map<String, dynamic>> citasExistentes,
  }) {
    final slots = <TimeSlotInfo>[];

    final partesInicio = horaInicioStr.split(':');
    final partesFin = horaFinStr.split(':');

    final horaInicio = int.tryParse(partesInicio[0]) ?? 8;
    final minInicio = partesInicio.length > 1 ? (int.tryParse(partesInicio[1]) ?? 0) : 0;
    final horaFin = int.tryParse(partesFin[0]) ?? 13;
    final minFin = partesFin.length > 1 ? (int.tryParse(partesFin[1]) ?? 0) : 0;

    var cursor = DateTime(fecha.year, fecha.month, fecha.day, horaInicio, minInicio);
    final limiteHora = DateTime(fecha.year, fecha.month, fecha.day, horaFin, minFin);

    // Mapear intervalos ocupados por citas existentes [inicio, fin]
    final rangosOcupados = <_TimeRange>[];
    for (final c in citasExistentes) {
      final citaInicio = DateTime.tryParse(c['fecha_hora']?.toString() ?? '')?.toLocal();
      if (citaInicio == null) continue;
      final duracion = (c['duracion_minutos'] as int?) ?? duracionBaseMinutos;
      final citaFin = citaInicio.add(Duration(minutes: duracion));
      rangosOcupados.add(_TimeRange(citaInicio, citaFin));
    }

    while (cursor.add(Duration(minutes: duracionBaseMinutos)).isBefore(limiteHora.add(const Duration(minutes: 1)))) {
      final slotInicio = cursor;
      final slotFin = cursor.add(Duration(minutes: duracionBaseMinutos));

      // Comprobación de solapamiento estricto de intervalos:
      // Un bloque choca si slotInicio < citaFin Y slotFin > citaInicio
      final solapa = rangosOcupados.any(
        (r) => slotInicio.isBefore(r.fin) && slotFin.isAfter(r.inicio),
      );

      final horaTexto =
          '${cursor.hour.toString().padLeft(2, '0')}:${cursor.minute.toString().padLeft(2, '0')}';

      slots.add(
        TimeSlotInfo(
          horaTexto: horaTexto,
          fechaHoraCompleta: slotInicio,
          estaOcupado: solapa,
          duracionMinutos: duracionBaseMinutos,
          motivoBloqueo: solapa ? 'Horario reservado' : null,
        ),
      );

      cursor = cursor.add(Duration(minutes: duracionBaseMinutos));
    }

    return slots;
  }
}

class _TimeRange {
  final DateTime inicio;
  final DateTime fin;
  const _TimeRange(this.inicio, this.fin);
}
