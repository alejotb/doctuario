import 'package:flutter/foundation.dart';
import '../backend/supabase/supabase.dart';

/// Toma individual de signos vitales con marca de hora exacta y nota/medicamento administrado.
class VitalSignReading {
  final String id;
  final String idPaciente;
  final String idDoctor;
  final String? idCita;
  final DateTime fechaRegistro;
  final String? pa;
  final String? fc;
  final String? fr;
  final String? temp;
  final String? spo2;
  final String? peso;
  final String? talla;
  final String? imc;
  final String? glucemia;
  final String? medicamentoONota;

  const VitalSignReading({
    required this.id,
    required this.idPaciente,
    required this.idDoctor,
    this.idCita,
    required this.fechaRegistro,
    this.pa,
    this.fc,
    this.fr,
    this.temp,
    this.spo2,
    this.peso,
    this.talla,
    this.imc,
    this.glucemia,
    this.medicamentoONota,
  });

  bool get hasAnyVital =>
      (pa?.trim().isNotEmpty ?? false) ||
      (fc?.trim().isNotEmpty ?? false) ||
      (fr?.trim().isNotEmpty ?? false) ||
      (temp?.trim().isNotEmpty ?? false) ||
      (spo2?.trim().isNotEmpty ?? false) ||
      (glucemia?.trim().isNotEmpty ?? false) ||
      (peso?.trim().isNotEmpty ?? false) ||
      (talla?.trim().isNotEmpty ?? false);

  factory VitalSignReading.fromRow(SignosVitalesRegistroRow r) => VitalSignReading(
        id: r.id,
        idPaciente: r.idPaciente,
        idDoctor: r.idDoctor,
        idCita: r.idCita,
        fechaRegistro: r.fechaRegistro.toLocal(),
        pa: r.pa,
        fc: r.fc,
        fr: r.fr,
        temp: r.temp,
        spo2: r.spo2,
        peso: r.peso,
        talla: r.talla,
        imc: r.imc,
        glucemia: r.glucemia,
        medicamentoONota: r.medicamentoONota,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'id_paciente': idPaciente,
        'id_doctor': idDoctor,
        if (idCita != null) 'id_cita': idCita,
        'fecha_registro': fechaRegistro.toUtc().toIso8601String(),
        if (pa != null && pa!.trim().isNotEmpty) 'pa': pa!.trim(),
        if (fc != null && fc!.trim().isNotEmpty) 'fc': fc!.trim(),
        if (fr != null && fr!.trim().isNotEmpty) 'fr': fr!.trim(),
        if (temp != null && temp!.trim().isNotEmpty) 'temp': temp!.trim(),
        if (spo2 != null && spo2!.trim().isNotEmpty) 'spo2': spo2!.trim(),
        if (peso != null && peso!.trim().isNotEmpty) 'peso': peso!.trim(),
        if (talla != null && talla!.trim().isNotEmpty) 'talla': talla!.trim(),
        if (imc != null && imc!.trim().isNotEmpty) 'imc': imc!.trim(),
        if (glucemia != null && glucemia!.trim().isNotEmpty) 'glucemia': glucemia!.trim(),
        if (medicamentoONota != null && medicamentoONota!.trim().isNotEmpty)
          'medicamento_o_nota': medicamentoONota!.trim(),
      };

  factory VitalSignReading.fromMap(Map<String, dynamic> m, {String fallbackPac = '', String fallbackDoc = '', String? fallbackCita}) {
    final rawDate = m['fecha_registro'] ?? m['updated_at'] ?? m['created_at'];
    final parsed = rawDate != null ? DateTime.tryParse(rawDate.toString())?.toLocal() : null;
    return VitalSignReading(
      id: m['id']?.toString() ?? 'local_${parsed?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch}',
      idPaciente: m['id_paciente']?.toString() ?? fallbackPac,
      idDoctor: m['id_doctor']?.toString() ?? fallbackDoc,
      idCita: m['id_cita']?.toString() ?? fallbackCita,
      fechaRegistro: parsed ?? DateTime.now(),
      pa: m['pa']?.toString(),
      fc: m['fc']?.toString(),
      fr: m['fr']?.toString(),
      temp: m['temp']?.toString(),
      spo2: m['spo2']?.toString(),
      peso: m['peso']?.toString(),
      talla: m['talla']?.toString(),
      imc: m['imc']?.toString(),
      glucemia: m['glucemia']?.toString(),
      medicamentoONota: m['medicamento_o_nota']?.toString(),
    );
  }
}

/// Servicio para seguimiento horario de signos vitales (múltiples tomas dentro de una
/// consulta para evaluar respuesta a medicamentos / estabilización del paciente).
class SignosVitalesService {
  SignosVitalesService._();
  static final SignosVitalesService instance = SignosVitalesService._();

  /// Registra una toma horaria de signos vitales y actualiza el último snapshot de la cita.
  Future<VitalSignReading?> registrarToma({
    required String idPaciente,
    required String idDoctor,
    String? idCita,
    DateTime? fechaRegistro,
    String? pa,
    String? fc,
    String? fr,
    String? temp,
    String? spo2,
    String? peso,
    String? talla,
    String? imc,
    String? glucemia,
    String? medicamentoONota,
  }) async {
    final ts = (fechaRegistro ?? DateTime.now()).toUtc();
    final uid = SupaFlow.client.auth.currentUser?.id;

    final insertData = <String, dynamic>{
      'id_paciente': idPaciente,
      'id_doctor': idDoctor,
      if (idCita != null && idCita.isNotEmpty) 'id_cita': idCita,
      if (uid != null && uid.isNotEmpty) 'registrado_por': uid,
      'fecha_registro': ts.toIso8601String(),
      if (pa != null && pa.trim().isNotEmpty) 'pa': pa.trim(),
      if (fc != null && fc.trim().isNotEmpty) 'fc': fc.trim(),
      if (fr != null && fr.trim().isNotEmpty) 'fr': fr.trim(),
      if (temp != null && temp.trim().isNotEmpty) 'temp': temp.trim(),
      if (spo2 != null && spo2.trim().isNotEmpty) 'spo2': spo2.trim(),
      if (peso != null && peso.trim().isNotEmpty) 'peso': peso.trim(),
      if (talla != null && talla.trim().isNotEmpty) 'talla': talla.trim(),
      if (imc != null && imc.trim().isNotEmpty) 'imc': imc.trim(),
      if (glucemia != null && glucemia.trim().isNotEmpty) 'glucemia': glucemia.trim(),
      if (medicamentoONota != null && medicamentoONota.trim().isNotEmpty)
        'medicamento_o_nota': medicamentoONota.trim(),
    };

    VitalSignReading? created;
    try {
      final row = await SignosVitalesRegistroTable().insert(insertData);
      created = VitalSignReading.fromRow(row);
    } catch (e) {
      debugPrint('Nota insertando en signos_vitales_registro (usando fallback JSON en cita): $e');
      created = VitalSignReading.fromMap(
        insertData,
        fallbackPac: idPaciente,
        fallbackDoc: idDoctor,
        fallbackCita: idCita,
      );
    }

    // Espejo del snapshot más reciente + arreglo horario dentro de citas.signos_vitales
    if (idCita != null && idCita.isNotEmpty) {
      try {
        final citaRows = await CitasTable().queryRows(
          queryFn: (q) => q.eq('id', idCita).limit(1),
        );
        final existing = citaRows.isNotEmpty && citaRows.first.signosVitales is Map
            ? Map<String, dynamic>.from(citaRows.first.signosVitales as Map)
            : <String, dynamic>{};

        final rawHist = existing['historial_horario'];
        final List<dynamic> historial = rawHist is List ? List<dynamic>.from(rawHist) : [];
        historial.add(created.toJson());

        final merged = <String, dynamic>{
          ...existing,
          if (pa != null && pa.trim().isNotEmpty) 'pa': pa.trim(),
          if (fc != null && fc.trim().isNotEmpty) 'fc': fc.trim(),
          if (fr != null && fr.trim().isNotEmpty) 'fr': fr.trim(),
          if (temp != null && temp.trim().isNotEmpty) 'temp': temp.trim(),
          if (spo2 != null && spo2.trim().isNotEmpty) 'spo2': spo2.trim(),
          if (peso != null && peso.trim().isNotEmpty) 'peso': peso.trim(),
          if (talla != null && talla.trim().isNotEmpty) 'talla': talla.trim(),
          if (imc != null && imc.trim().isNotEmpty) 'imc': imc.trim(),
          if (glucemia != null && glucemia.trim().isNotEmpty) 'glucemia': glucemia.trim(),
          'updated_at': ts.toIso8601String(),
          'historial_horario': historial,
        };

        await CitasTable().update(
          data: {'signos_vitales': merged},
          matchingRows: (q) => q.eq('id', idCita),
        );
      } catch (e) {
        debugPrint('Nota actualizando snapshot en citas.signos_vitales: $e');
      }
    }

    return created;
  }

  /// Obtiene todas las tomas horarias registradas para una consulta específica (orden cronológico ascendente).
  Future<List<VitalSignReading>> obtenerTomasPorCita({
    required String idCita,
    dynamic fallbackCitaSignosJson,
    String idPaciente = '',
    String idDoctor = '',
  }) async {
    final List<VitalSignReading> list = [];
    try {
      final rows = await SignosVitalesRegistroTable().queryRows(
        queryFn: (q) => q.eq('id_cita', idCita).order('fecha_registro', ascending: true),
      );
      list.addAll(rows.map(VitalSignReading.fromRow));
    } catch (_) {}

    if (list.isEmpty && fallbackCitaSignosJson is Map) {
      final rawHist = fallbackCitaSignosJson['historial_horario'];
      if (rawHist is List) {
        for (final item in rawHist) {
          if (item is Map) {
            list.add(VitalSignReading.fromMap(
              Map<String, dynamic>.from(item),
              fallbackPac: idPaciente,
              fallbackDoc: idDoctor,
              fallbackCita: idCita,
            ));
          }
        }
      }
    }

    list.sort((a, b) => a.fechaRegistro.compareTo(b.fechaRegistro));
    return list;
  }

  /// Obtiene todo el histórico horario de un paciente (más reciente primero) para consulta y seguimiento.
  Future<List<VitalSignReading>> obtenerTomasPorPaciente({
    required String idPaciente,
    int limit = 60,
  }) async {
    try {
      final rows = await SignosVitalesRegistroTable().queryRows(
        queryFn: (q) => q
            .eq('id_paciente', idPaciente)
            .order('fecha_registro', ascending: false)
            .limit(limit),
      );
      return rows.map(VitalSignReading.fromRow).toList();
    } catch (_) {
      return [];
    }
  }

  /// Calcula diferencias clínicas legibles entre dos tomas consecutivas (para evaluar estabilización).
  static List<String> compararEvolucion(VitalSignReading anterior, VitalSignReading actual) {
    final deltas = <String>[];

    double? parseNum(String? raw) {
      if (raw == null || raw.trim().isEmpty) return null;
      final clean = raw.replaceAll(',', '.');
      final m = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(clean);
      return m != null ? double.tryParse(m.group(0)!) : null;
    }

    if ((anterior.pa?.trim().isNotEmpty ?? false) &&
        (actual.pa?.trim().isNotEmpty ?? false) &&
        anterior.pa!.trim() != actual.pa!.trim()) {
      deltas.add('PA: ${anterior.pa!.trim()} → ${actual.pa!.trim()}');
    }

    void addNumericDelta(String label, String? prev, String? curr, String unit) {
      final a = parseNum(prev);
      final b = parseNum(curr);
      if (a == null || b == null) return;
      final diff = b - a;
      if (diff.abs() < 0.05) return;
      final sign = diff > 0 ? '+' : '';
      final diffStr = diff == diff.roundToDouble() ? diff.toInt().toString() : diff.toStringAsFixed(1);
      deltas.add('$label: ${curr!.trim()} ($sign$diffStr$unit)');
    }

    addNumericDelta('FC', anterior.fc, actual.fc, ' lpm');
    addNumericDelta('SpO₂', anterior.spo2, actual.spo2, '%');
    addNumericDelta('Temp', anterior.temp, actual.temp, '°C');
    addNumericDelta('FR', anterior.fr, actual.fr, ' rpm');
    addNumericDelta('Gluc', anterior.glucemia, actual.glucemia, ' mg/dL');

    return deltas;
  }
}
