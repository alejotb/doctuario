import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';

/// Helper central para normalizar la máquina de estados de `citas.estado`.
/// Estandariza `'completada'` como estado canónico manteniendo retrocompatibilidad con `'atendida'`.
class CitaEstadoHelper {
  CitaEstadoHelper._();

  static const String estadoCanonicoFinalizado = 'completada';
  static const List<String> estadosFinalizados = ['completada', 'atendida'];

  static String normalizar(String? estado) =>
      (estado ?? '').toLowerCase().trim();

  static bool esFinalizada(String? estado) {
    final st = normalizar(estado);
    return st == 'completada' || st == 'atendida';
  }

  static bool esCanceladaORechazada(String? estado) {
    final st = normalizar(estado);
    return st == 'cancelada' || st == 'rechazada';
  }

  static bool esAusente(String? estado) {
    final st = normalizar(estado);
    return st == 'ausente' || st == 'no_asistio';
  }

  static bool esInactiva(String? estado) {
    final st = normalizar(estado);
    return esFinalizada(st) || esCanceladaORechazada(st) || esAusente(st);
  }
}

class AppointmentItem {
  final String id;
  final String doctorId;
  final String doctorName;
  final String? doctorPhoto;
  final String consultationType;
  final DateTime dateTime;
  final String formattedDate;
  final String formattedTime;
  final String? doctorPhone;
  final String? location;
  final String status;

  AppointmentItem({
    required this.id,
    required this.doctorId,
    required this.doctorName,
    this.doctorPhoto,
    required this.consultationType,
    required this.dateTime,
    required this.formattedDate,
    required this.formattedTime,
    this.doctorPhone,
    this.location,
    required this.status,
  });
}

class CitasService {
  static final CitasService instance = CitasService._internal();
  CitasService._internal();

  Future<({List<String> ids, Map<String, String> dependentLabels})>
      _resolverIdsGrupoFamiliar(String uid) async {
    final ids = <String>[uid];
    final labels = <String, String>{};
    try {
      final rows = await SupaFlow.client
          .from('pacientes')
          .select('id, nombre, parentesco')
          .or('id_usuario.eq.$uid,id_usuario_representante.eq.$uid');
      for (final r in rows) {
        final idStr = r['id']?.toString();
        if (idStr == null || idStr.isEmpty) continue;
        if (!ids.contains(idStr)) ids.add(idStr);
        if (idStr != uid) {
          final nom = r['nombre']?.toString().trim() ?? 'Familiar';
          final par = r['parentesco']?.toString().trim() ?? '';
          labels[idStr] = par.isNotEmpty ? '$nom ($par)' : nom;
        }
      }
    } catch (_) {}
    return (ids: ids, dependentLabels: labels);
  }

  /// Obtiene la próxima cita activa del paciente actual (incluyendo dependientes familiares)
  Future<AppointmentItem?> getUpcomingAppointment({bool isSpanish = true}) async {
    try {
      final currentId = currentUserUid.isNotEmpty
          ? currentUserUid
          : (SupaFlow.client.auth.currentUser?.id ?? '');

      if (currentId.isEmpty) {
        return null;
      }

      final grupo = await _resolverIdsGrupoFamiliar(currentId);

      // 1. Buscar únicamente citas activas desde el día de hoy hacia adelante
      final now = DateTime.now();
      final inicioDeHoyUtc = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
      final List<dynamic> citasRecords = await SupaFlow.client
          .from('citas')
          .select('*')
          .inFilter('id_paciente', grupo.ids)
          .gte('fecha_hora', inicioDeHoyUtc)
          .not('estado', 'in', '("cancelada","atendida","completada","no_asistio","ausente","rechazada")')
          .order('fecha_hora', ascending: true)
          .limit(1);

      if (citasRecords.isEmpty) {
        return null;
      }

      final citaMap = Map<String, dynamic>.from(citasRecords.first);
      final famLabel = grupo.dependentLabels[citaMap['id_paciente']?.toString() ?? ''];
      if (famLabel != null) {
        citaMap['_familiar_label'] = famLabel;
      }
      return await _mapAppointmentItem(
        citaMap,
        isSpanish: isSpanish,
      );
    } catch (e) {
      debugPrint('Error en CitasService.getUpcomingAppointment: $e');
      return null;
    }
  }

  /// Obtiene todas las citas del paciente y sus familiares dependientes
  Future<List<AppointmentItem>> getMyAppointments({bool isSpanish = true}) async {
    try {
      final currentId = currentUserUid.isNotEmpty
          ? currentUserUid
          : (SupaFlow.client.auth.currentUser?.id ?? '');
      if (currentId.isEmpty) return [];

      final grupo = await _resolverIdsGrupoFamiliar(currentId);

      final List<dynamic> rows = await SupaFlow.client
          .from('citas')
          .select('*')
          .inFilter('id_paciente', grupo.ids)
          .order('fecha_hora', ascending: false);

      final now = DateTime.now();
      final inicioDeHoy = DateTime(now.year, now.month, now.day);
      final List<AppointmentItem> items = [];

      for (final raw in rows) {
        final citaData = Map<String, dynamic>.from(raw as Map);
        final famLabel = grupo.dependentLabels[citaData['id_paciente']?.toString() ?? ''];
        if (famLabel != null) {
          citaData['_familiar_label'] = famLabel;
        }
        DateTime dt = now;
        if (citaData['fecha_hora'] != null) {
          dt = DateTime.tryParse(citaData['fecha_hora'].toString())?.toLocal() ?? now;
        }
        final estadoActual = (citaData['estado']?.toString() ?? '').toLowerCase().trim();
        final esBorrador = citaData['es_borrador'] == true;
        if (!esBorrador &&
            dt.isBefore(inicioDeHoy) &&
            (estadoActual == 'solicitada' ||
                estadoActual == 'por_confirmar' ||
                estadoActual == 'pendiente' ||
                estadoActual == 'confirmada' ||
                estadoActual == 'en_espera' ||
                estadoActual.isEmpty)) {
          citaData['estado'] = 'ausente';
          try {
            await SupaFlow.client
                .from('citas')
                .update({'estado': 'ausente'})
                .eq('id', citaData['id'].toString());
          } catch (_) {}
        }
        final item = await _mapAppointmentItem(citaData, isSpanish: isSpanish);
        items.add(item);
      }
      return items;
    } catch (e) {
      debugPrint('Error en CitasService.getMyAppointments: $e');
      return [];
    }
  }

  Future<AppointmentItem> _mapAppointmentItem(
    Map<String, dynamic> citaData, {
    bool isSpanish = true,
  }) async {
    final doctorId = citaData['id_doctor']?.toString() ?? '';

    Map<String, dynamic>? doctorData;
    Map<String, dynamic>? userData;

    if (doctorId.isNotEmpty) {
      try {
        final List<dynamic> docRes = await SupaFlow.client
            .from('doctores')
            .select('*')
            .eq('id', doctorId)
            .limit(1);
        if (docRes.isNotEmpty) {
          doctorData = Map<String, dynamic>.from(docRes.first);
        }

        final List<dynamic> userRes = await SupaFlow.client
            .from('usuarios')
            .select('*')
            .eq('id', doctorId)
            .limit(1);
        if (userRes.isNotEmpty) {
          userData = Map<String, dynamic>.from(userRes.first);
        }
      } catch (e) {
        debugPrint('Error obteniendo doctor de la cita: $e');
      }
    }

    final rawName = userData?['nombre']?.toString() ?? 'Especialista';
    final doctorName = rawName.startsWith('Dr.') || rawName.startsWith('Dra.')
        ? rawName
        : 'Dr. $rawName';

    final specialty = doctorData?['especialidad']?.toString() ?? 'Medicina General';
    final motivo = citaData['motivo']?.toString();
    final baseConsultationType = (motivo != null && motivo.isNotEmpty)
        ? motivo
        : (isSpanish ? 'Consulta de $specialty' : '$specialty Consultation');
    final familiarLabel = citaData['_familiar_label']?.toString();
    final consultationType = (familiarLabel != null && familiarLabel.isNotEmpty)
        ? '$baseConsultationType • ${isSpanish ? "Para" : "For"}: $familiarLabel'
        : baseConsultationType;

    final photo = userData?['foto_url']?.toString() ??
        'https://images.unsplash.com/photo-1622253692010-333f2da6031d?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&w=600';

    final phone = userData?['telefono']?.toString() ?? '';
    final location = userData?['ciudad_origen']?.toString() ?? 'Consultorio Principal';
    final status = citaData['estado']?.toString() ?? 'programada';

    DateTime dt = DateTime.now();
    if (citaData['fecha_hora'] != null) {
      try {
        dt = DateTime.parse(citaData['fecha_hora'].toString()).toLocal();
      } catch (_) {}
    }

    final dayName = _getDayName(dt.weekday, isSpanish);
    final monthName = _getMonthName(dt.month, isSpanish);
    final formattedDate = isSpanish
        ? '$dayName - ${dt.day} de $monthName'
        : '$dayName - $monthName ${dt.day}';

    final startTimeStr = DateFormat('hh:mm a').format(dt);
    final endDt = dt.add(Duration(minutes: (citaData['duracion_minutos'] as int?) ?? 45));
    final endTimeStr = DateFormat('hh:mm a').format(endDt);
    final formattedTime = '$startTimeStr - $endTimeStr';

    return AppointmentItem(
      id: citaData['id']?.toString() ?? '',
      doctorId: doctorId,
      doctorName: doctorName,
      doctorPhoto: photo,
      consultationType: consultationType,
      dateTime: dt,
      formattedDate: formattedDate,
      formattedTime: formattedTime,
      doctorPhone: phone,
      location: location,
      status: status,
    );
  }

  static String _getDayName(int weekday, bool isSpanish) {
    if (isSpanish) {
      switch (weekday) {
        case DateTime.monday: return 'Lunes';
        case DateTime.tuesday: return 'Martes';
        case DateTime.wednesday: return 'Miércoles';
        case DateTime.thursday: return 'Jueves';
        case DateTime.friday: return 'Viernes';
        case DateTime.saturday: return 'Sábado';
        case DateTime.sunday: return 'Domingo';
        default: return '';
      }
    } else {
      switch (weekday) {
        case DateTime.monday: return 'Monday';
        case DateTime.tuesday: return 'Tuesday';
        case DateTime.wednesday: return 'Wednesday';
        case DateTime.thursday: return 'Thursday';
        case DateTime.friday: return 'Friday';
        case DateTime.saturday: return 'Saturday';
        case DateTime.sunday: return 'Sunday';
        default: return '';
      }
    }
  }

  static String _getMonthName(int month, bool isSpanish) {
    if (isSpanish) {
      switch (month) {
        case 1: return 'Enero';
        case 2: return 'Febrero';
        case 3: return 'Marzo';
        case 4: return 'Abril';
        case 5: return 'Mayo';
        case 6: return 'Junio';
        case 7: return 'Julio';
        case 8: return 'Agosto';
        case 9: return 'Septiembre';
        case 10: return 'Octubre';
        case 11: return 'Noviembre';
        case 12: return 'Diciembre';
        default: return '';
      }
    } else {
      switch (month) {
        case 1: return 'January';
        case 2: return 'February';
        case 3: return 'March';
        case 4: return 'April';
        case 5: return 'May';
        case 6: return 'June';
        case 7: return 'July';
        case 8: return 'August';
        case 9: return 'September';
        case 10: return 'October';
        case 11: return 'November';
        case 12: return 'December';
        default: return '';
      }
    }
  }
}
