import 'package:flutter/foundation.dart';
import '../backend/supabase/supabase.dart';
import 'appointment_sync_service.dart';
import 'citas_service.dart';
import 'doctor_studies_service.dart';

class NextSlotResult {
  final DateTime fechaHora;
  final int turnoNumero;

  const NextSlotResult({
    required this.fechaHora,
    required this.turnoNumero,
  });
}

/// Servicio centralizado para:
/// - Orden dinámico de llegada (`orden_llegada`, `hora_llegada`) compartido entre médico y secretaria.
/// - Recálculo en cascada de horarios al agregar estudios o extender consultas (anclado a la fecha y sede exacta).
/// - Barrido seguro de citas pasadas no confirmadas/no atendidas hacia estado `'ausente'` sin tocar borradores.
class QueueScheduleService {
  QueueScheduleService._();
  static final QueueScheduleService instance = QueueScheduleService._();

  /// Obtiene la hora de inicio configurada en `horarios_disponibilidad` para ese día (fallback 08:00 AM).
  Future<DateTime> _obtenerInicioJornada({
    required String idDoctor,
    required DateTime fecha,
    String? idSede,
  }) async {
    int hour = 8;
    int minute = 0;

    try {
      final client = DualDatabaseConfig.instance.doctorClient;
      var query = client
          .from('horarios_disponibilidad')
          .select('hora_inicio')
          .eq('id_doctor', idDoctor)
          .eq('dia_semana', fecha.weekday)
          .eq('activo', true);
      if (idSede != null && idSede.isNotEmpty) {
        query = query.eq('id_sede', idSede);
      }
      final rows = await query.order('hora_inicio', ascending: true).limit(1);
      if ((rows as List).isNotEmpty) {
        final raw = rows.first['hora_inicio']?.toString() ?? '';
        final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(raw);
        if (match != null) {
          hour = int.tryParse(match.group(1)!) ?? 8;
          minute = int.tryParse(match.group(2)!) ?? 0;
        }
      }
    } catch (_) {}

    return DateTime(fecha.year, fecha.month, fecha.day, hour, minute);
  }

  /// Ordena las citas del día priorizando el orden real de llegada:
  /// 1) En consulta (`en_consulta`)
  /// 2) En sala de espera (`en_espera` / `llegadaConfirmada == true`) ordenadas por `orden_llegada` / `hora_llegada`
  /// 3) Citados aún sin llegar (`confirmada`, `por_confirmar`, `solicitada`) por hora estimada/programada
  /// 4) Finalizadas (`completada` / `atendida`) y Ausentes (`ausente` / `no_asistio`) al final
  static List<CitasRow> ordenarCitasPorLlegadaYTurno(List<CitasRow> citas) {
    int bucket(CitasRow c) {
      final st = CitaEstadoHelper.normalizar(c.estado);
      if (st == 'en_consulta') return 0;
      if (st == 'en_espera' || (c.llegadaConfirmada == true && !CitaEstadoHelper.esInactiva(st))) {
        return 1;
      }
      if (CitaEstadoHelper.esFinalizada(st)) return 3;
      if (CitaEstadoHelper.esAusente(st) || CitaEstadoHelper.esCanceladaORechazada(st)) return 4;
      return 2; // confirmada, por_confirmar, solicitada
    }

    final list = List<CitasRow>.from(citas);
    list.sort((a, b) {
      final ba = bucket(a);
      final bb = bucket(b);
      if (ba != bb) return ba.compareTo(bb);

      // Dentro de sala de espera: respetar estrictamente el orden en que fueron llegando
      if (ba == 1) {
        final oa = a.ordenLlegada ?? a.posicionCola ?? 9999;
        final ob = b.ordenLlegada ?? b.posicionCola ?? 9999;
        if (oa != ob) return oa.compareTo(ob);
        final ha = a.horaLlegada ?? a.fechaHoraEstimadaActual ?? a.fechaHora ?? DateTime(2100);
        final hb = b.horaLlegada ?? b.fechaHoraEstimadaActual ?? b.fechaHora ?? DateTime(2100);
        return ha.compareTo(hb);
      }

      // Para los demás: hora estimada / hora programada / turno
      final da = a.fechaHoraEstimadaActual ?? a.fechaHora ?? DateTime(2100);
      final db = b.fechaHoraEstimadaActual ?? b.fechaHora ?? DateTime(2100);
      final cmp = da.compareTo(db);
      if (cmp != 0) return cmp;
      return (a.turnoNumero ?? 9999).compareTo(b.turnoNumero ?? 9999);
    });
    return list;
  }

  /// Selecciona la siguiente cita activa en espera (primero por orden de llegada, luego confirmadas).
  static CitasRow? obtenerSiguientePacienteEnCola(List<CitasRow> citas, {String? excluirCitaId}) {
    final ordenadas = ordenarCitasPorLlegadaYTurno(citas).where((c) {
      if (excluirCitaId != null && c.id == excluirCitaId) return false;
      final st = CitaEstadoHelper.normalizar(c.estado);
      return !CitaEstadoHelper.esInactiva(st);
    }).toList();
    if (ordenadas.isEmpty) return null;
    return ordenadas.first;
  }

  /// Confirma la llegada física de un paciente y le asigna el siguiente puesto de llegada del día.
  Future<int?> confirmarLlegadaOrdenada(CitasRow cita) async {
    final idDoctor = cita.idDoctor ?? '';
    if (idDoctor.isEmpty) return null;

    final fechaRef = (cita.fechaHora ?? DateTime.now()).toLocal();
    final iniDia = DateTime(fechaRef.year, fechaRef.month, fechaRef.day, 0, 0, 0);
    final finDia = DateTime(fechaRef.year, fechaRef.month, fechaRef.day, 23, 59, 59);
    final ahoraUtc = DateTime.now().toUtc();

    int nextOrder = cita.ordenLlegada ?? 0;
    if (nextOrder <= 0) {
      try {
        final delDia = await CitasTable().queryRows(
          queryFn: (q) => q
              .eq('id_doctor', idDoctor)
              .gte('fecha_hora', iniDia.toUtc().toIso8601String())
              .lte('fecha_hora', finDia.toUtc().toIso8601String())
              .eq('llegada_confirmada', true),
        );
        int maxOrder = 0;
        for (final c in delDia) {
          final ord = c.ordenLlegada ?? c.posicionCola ?? 0;
          if (ord > maxOrder) maxOrder = ord;
        }
        nextOrder = (maxOrder > 0 ? maxOrder : delDia.length) + 1;
      } catch (_) {
        nextOrder = 1;
      }
    }

    final updateData = <String, dynamic>{
      'llegada_confirmada': true,
      'hora_llegada': ahoraUtc.toIso8601String(),
      'posicion_cola': nextOrder,
      'orden_llegada': nextOrder,
      'estado': 'en_espera',
    };

    try {
      await CitasTable().update(
        data: updateData,
        matchingRows: (q) => q.eq('id', cita.id),
      );
    } catch (_) {
      // Fallback si la columna orden_llegada aún no existe
      final fallback = Map<String, dynamic>.from(updateData)..remove('orden_llegada');
      await CitasTable().update(
        data: fallback,
        matchingRows: (q) => q.eq('id', cita.id),
      );
    }

    await AppointmentSyncService.instance.actualizarEstadoCita(
      idCita: cita.id,
      idDoctor: idDoctor,
      nuevoEstado: 'en_espera',
    );

    return nextOrder;
  }

  /// Marca como `'ausente'` las citas de días anteriores que nunca se confirmaron ni se atendieron.
  /// Nunca modifica citas completadas ni citas con borrador activo (`es_borrador == true` o `en_consulta`).
  Future<int> marcarCitasPasadasComoAusentes(String idDoctor) async {
    if (idDoctor.isEmpty) return 0;
    try {
      final now = DateTime.now();
      final inicioDeHoy = DateTime(now.year, now.month, now.day);
      final client = DualDatabaseConfig.instance.doctorClient;
      final res = await client
          .from('citas')
          .select('id, estado, es_borrador')
          .eq('id_doctor', idDoctor)
          .lt('fecha_hora', inicioDeHoy.toUtc().toIso8601String())
          .inFilter('estado', ['por_confirmar', 'solicitada', 'confirmada', 'pendiente', 'en_espera']);

      final list = (res as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      int count = 0;
      for (final row in list) {
        if (row['es_borrador'] == true) continue;
        final idCita = row['id']?.toString() ?? '';
        if (idCita.isEmpty) continue;
        await client.from('citas').update({'estado': 'ausente'}).eq('id', idCita);
        count++;
      }
      return count;
    } catch (e) {
      debugPrint('Nota marcando citas pasadas como ausentes: $e');
      return 0;
    }
  }

  /// Cálculo puro y determinista del siguiente turno y hora estimada a partir
  /// de las citas existentes del día (útil tanto en producción como en pruebas unitarias).
  static NextSlotResult calcularSiguienteTurnoEnMemoria({
    required DateTime inicioJornada,
    required List<Map<String, dynamic>> citasDelDia,
  }) {
    final lista = citasDelDia
        .map((e) => Map<String, dynamic>.from(e))
        .where((m) {
      final est = (m['estado']?.toString() ?? '').toLowerCase().trim();
      return est != 'cancelada' &&
          est != 'rechazada' &&
          est != 'ausente' &&
          est != 'no_asistio' &&
          est != 'por_confirmar' &&
          est != 'solicitada';
    }).toList();

    lista.sort((a, b) {
      final da = DateTime.tryParse(
              (a['fecha_hora_estimada_actual'] ?? a['fecha_hora'] ?? '').toString()) ??
          inicioJornada;
      final db = DateTime.tryParse(
              (b['fecha_hora_estimada_actual'] ?? b['fecha_hora'] ?? '').toString()) ??
          inicioJornada;
      return da.compareTo(db);
    });

    DateTime cursor = inicioJornada;
    for (final m in lista) {
      final start = DateTime.tryParse(
              (m['fecha_hora_estimada_actual'] ?? m['fecha_hora'] ?? '').toString())
          ?.toLocal();
      final dur = (m['duracion_minutos'] as num?)?.toInt() ?? 30;
      if (start != null) {
        final effectiveStart = start.isAfter(cursor) ? start : cursor;
        final end = effectiveStart.add(Duration(minutes: dur));
        if (end.isAfter(cursor)) {
          cursor = end;
        }
      } else {
        cursor = cursor.add(Duration(minutes: dur));
      }
    }

    return NextSlotResult(
      fechaHora: cursor,
      turnoNumero: lista.length + 1,
    );
  }

  /// Calcula la siguiente hora disponible y el siguiente número de turno para un día dado.
  Future<NextSlotResult> calcularSiguienteHoraDisponible({
    required String idDoctor,
    required DateTime fecha,
    String? idSede,
  }) async {
    final inicioJornada = await _obtenerInicioJornada(
      idDoctor: idDoctor,
      fecha: fecha,
      idSede: idSede,
    );

    final iniDia = DateTime(fecha.year, fecha.month, fecha.day, 0, 0, 0);
    final finDia = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);

    try {
      final client = DualDatabaseConfig.instance.doctorClient;
      var query = client
          .from('citas')
          .select('id, fecha_hora, fecha_hora_estimada_actual, duracion_minutos, estado')
          .eq('id_doctor', idDoctor)
          .gte('fecha_hora', iniDia.toUtc().toIso8601String())
          .lte('fecha_hora', finDia.toUtc().toIso8601String())
          .neq('estado', 'cancelada');
      if (idSede != null && idSede.isNotEmpty) {
        query = query.eq('id_sede', idSede);
      }
      final res = await query;

      final lista = (res as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      return calcularSiguienteTurnoEnMemoria(
        inicioJornada: inicioJornada,
        citasDelDia: lista,
      );
    } catch (e) {
      debugPrint('Error calculando siguiente hora disponible: $e');
      return NextSlotResult(
        fechaHora: inicioJornada,
        turnoNumero: 1,
      );
    }
  }

  /// Recalcula en cascada `fecha_hora_estimada_actual` de las citas activas posteriores del día
  /// cuando una cita cambia su duración (ej. al agregar estudios dentro o fuera de la consulta).
  Future<int> recalcularColaDelDia({
    required String idDoctor,
    required DateTime fecha,
    String? idSede,
    String? anchorCitaId,
    bool notificarPacientes = false,
    String? motivoAjuste,
  }) async {
    int desplazadas = 0;
    try {
      final inicioJornada = await _obtenerInicioJornada(
        idDoctor: idDoctor,
        fecha: fecha,
        idSede: idSede,
      );
      final iniDia = DateTime(fecha.year, fecha.month, fecha.day, 0, 0, 0);
      final finDia = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);
      final client = DualDatabaseConfig.instance.doctorClient;

      var query = client
          .from('citas')
          .select('id, id_paciente, fecha_hora, fecha_hora_estimada_actual, duracion_minutos, estado, modalidad_atencion, turno_numero, orden_llegada, hora_llegada')
          .eq('id_doctor', idDoctor)
          .gte('fecha_hora', iniDia.toUtc().toIso8601String())
          .lte('fecha_hora', finDia.toUtc().toIso8601String())
          .neq('estado', 'cancelada');

      if (idSede != null && idSede.isNotEmpty) {
        query = query.eq('id_sede', idSede);
      }

      final res = await query;

      final lista = (res as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((m) {
        final est = CitaEstadoHelper.normalizar(m['estado']?.toString());
        if (m['id']?.toString() == anchorCitaId) return true;
        return !CitaEstadoHelper.esInactiva(est) &&
            est != 'por_confirmar' &&
            est != 'solicitada';
      }).toList();

      lista.sort((a, b) {
        final da = DateTime.tryParse((a['fecha_hora_estimada_actual'] ?? a['fecha_hora'] ?? '').toString()) ?? inicioJornada;
        final db = DateTime.tryParse((b['fecha_hora_estimada_actual'] ?? b['fecha_hora'] ?? '').toString()) ?? inicioJornada;
        final cmp = da.compareTo(db);
        if (cmp != 0) return cmp;
        final ta = (a['turno_numero'] as num?)?.toInt() ?? 9999;
        final tb = (b['turno_numero'] as num?)?.toInt() ?? 9999;
        return ta.compareTo(tb);
      });

      DateTime cursor = inicioJornada;
      bool passedAnchor = anchorCitaId == null;

      for (final m in lista) {
        final idCita = m['id'].toString();
        final dur = (m['duracion_minutos'] as num?)?.toInt() ?? 30;
        final origStart = DateTime.tryParse((m['fecha_hora'] ?? '').toString())?.toLocal();
        final prevEst = DateTime.tryParse((m['fecha_hora_estimada_actual'] ?? m['fecha_hora'] ?? '').toString())?.toLocal();
        final mod = (m['modalidad_atencion']?.toString() ?? '').toLowerCase();

        if (!passedAnchor) {
          final startActual = prevEst ?? origStart ?? cursor;
          final endActual = startActual.add(Duration(minutes: dur));
          if (endActual.isAfter(cursor)) cursor = endActual;
          if (idCita == anchorCitaId) {
            passedAnchor = true;
          }
          continue;
        }

        final DateTime estimatedStart;
        if (mod == 'orden_llegada' || origStart == null || origStart.isBefore(cursor)) {
          estimatedStart = cursor;
        } else {
          estimatedStart = origStart;
        }

        final retrasoMin = origStart != null
            ? estimatedStart.difference(origStart).inMinutes.clamp(0, 600)
            : 0;

        final cambioMin = prevEst != null
            ? estimatedStart.difference(prevEst).inMinutes.abs()
            : 1;

        if (cambioMin > 0) {
          await client.from('citas').update({
            'fecha_hora_estimada_actual': estimatedStart.toUtc().toIso8601String(),
            'minutos_retraso_acumulados': retrasoMin,
          }).eq('id', idCita);

          desplazadas++;

          final idPaciente = m['id_paciente']?.toString();
          if (notificarPacientes && idPaciente != null && idPaciente.isNotEmpty && retrasoMin > 0) {
            final hh = estimatedStart.hour.toString().padLeft(2, '0');
            final mm = estimatedStart.minute.toString().padLeft(2, '0');
            try {
              await NotificacionesCitasTable().insert({
                'id_usuario': idPaciente,
                'id_cita': idCita,
                'tipo': 'retraso_procedimiento',
                'titulo': '⏱️ Ajuste de Horario de Consulta',
                'mensaje':
                    '${motivoAjuste ?? "Se agregaron estudios en una consulta previa"}. Su nueva hora estimada es: $hh:$mm.',
                'minutos_retraso': retrasoMin,
                'leido': false,
              });
            } catch (_) {}
          }
        }

        cursor = estimatedStart.add(Duration(minutes: dur));
      }
    } catch (e) {
      debugPrint('Error recalculando cola del día: $e');
    }
    return desplazadas;
  }

  /// Sincroniza los estudios seleccionados de una cita, recalcula `duracion_minutos`
  /// (duración base del médico + suma de estudios) y desplaza en cascada las citas posteriores del mismo día/sede.
  Future<({int nuevaDuracion, int citasDesplazadas})> sincronizarEstudiosYDuracionCita({
    required String idDoctor,
    required CitasRow cita,
    required List<String> titulosEstudiosSeleccionados,
    List<DoctorEstudioConfig>? catalogoDoctor,
    bool notificarPacientes = true,
  }) async {
    final catalogo = catalogoDoctor ??
        await DoctorStudiesService.instance.obtenerEstudiosActivos(idDoctor);

    // Determinar duración base de la consulta (sin estudios previos aplicados)
    int duracionBase = 30;
    try {
      final docRows = await DoctoresTable().queryRows(
        queryFn: (q) => q.eq('id', idDoctor).limit(1),
      );
      if (docRows.isNotEmpty && (docRows.first.duracionCitaMinutos ?? 0) >= 10) {
        duracionBase = docRows.first.duracionCitaMinutos!;
      }
    } catch (_) {}

    int minutosEstudios = 0;
    for (final tit in titulosEstudiosSeleccionados) {
      final norm = tit.trim().toLowerCase();
      final match = catalogo.where((c) => c.titulo.trim().toLowerCase() == norm).toList();
      if (match.isNotEmpty) {
        minutosEstudios += match.first.duracionMinutos;
      } else {
        minutosEstudios += 15; // Duración por defecto para estudio personalizado
      }
    }

    final nuevaDuracion = (duracionBase + minutosEstudios).clamp(10, 240);

    try {
      await CitasTable().update(
        data: {
          'duracion_minutos': nuevaDuracion,
          'estudios_aplicados_json': titulosEstudiosSeleccionados,
        },
        matchingRows: (q) => q.eq('id', cita.id),
      );
    } catch (_) {
      await CitasTable().update(
        data: {'duracion_minutos': nuevaDuracion},
        matchingRows: (q) => q.eq('id', cita.id),
      );
    }

    final fechaCita = (cita.fechaHora ?? DateTime.now()).toLocal();
    final desplazadas = await recalcularColaDelDia(
      idDoctor: idDoctor,
      fecha: fechaCita,
      idSede: cita.idSede,
      anchorCitaId: cita.id,
      notificarPacientes: notificarPacientes && minutosEstudios > 0,
      motivoAjuste: titulosEstudiosSeleccionados.isNotEmpty
          ? 'Estudios en consulta (${titulosEstudiosSeleccionados.join(', ')})'
          : null,
    );

    return (nuevaDuracion: nuevaDuracion, citasDesplazadas: desplazadas);
  }
}
