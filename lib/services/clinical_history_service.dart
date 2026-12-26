import 'package:flutter/foundation.dart';
import '../backend/supabase/supabase.dart';

class ClinicalHistoryService {
  static final ClinicalHistoryService _instance =
      ClinicalHistoryService._internal();
  factory ClinicalHistoryService() => _instance;
  ClinicalHistoryService._internal();

  /// Obtiene la historia clínica asociada a una cita específica (sin mezclar con otras citas).
  Future<HistoriasClinicasRow?> obtenerHistoriaPorCita(String idCita) async {
    if (idCita.trim().isEmpty) return null;
    try {
      final rows = await HistoriasClinicasTable().queryRows(
        queryFn: (q) => q
            .eq('id_cita', idCita)
            .order('created_at', ascending: false)
            .limit(1),
      );
      return rows.isNotEmpty ? rows.first : null;
    } catch (e) {
      debugPrint('Error buscando historia por cita: $e');
      return null;
    }
  }

  /// Guarda o actualiza (upsert por id_cita) una historia clínica preservando la fecha exacta
  /// de esa consulta sin alterar jamás las fechas de consultas anteriores.
  Future<HistoriasClinicasRow> guardarHistoriaClinica({
    required String idPaciente,
    required String idDoctor,
    String? idCita,
    String? idPlantilla,
    required String motivoConsulta,
    required String sintomas,
    String? examenFisico,
    required String diagnostico,
    required String tratamiento,
    String? notasPrivadas,
    Map<String, dynamic>? datosAdicionalesJson,
    Map<String, dynamic>? signosVitalesJson,
    DateTime? fechaConsulta,
    DateTime? fechaFinalizacion,
    List<Map<String, dynamic>>? documentosJson,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final fFinal = fechaFinalizacion?.toUtc();
    final fConsulta = (fechaConsulta ?? fFinal ?? nowUtc).toUtc();

    final payload = <String, dynamic>{
      'id_paciente': idPaciente,
      'id_doctor': idDoctor,
      'id_cita': idCita,
      'id_plantilla': idPlantilla,
      'motivo_consulta': motivoConsulta,
      'sintomas': sintomas,
      'examen_fisico': examenFisico,
      'diagnostico': diagnostico,
      'tratamiento': tratamiento,
      'notas_privadas': notasPrivadas,
      'datos_historia_json': datosAdicionalesJson ?? {},
      if (signosVitalesJson != null && signosVitalesJson.isNotEmpty)
        'signos_vitales': signosVitalesJson,
      'fecha_consulta': fConsulta.toIso8601String(),
      if (fFinal != null) 'fecha_finalizacion': fFinal.toIso8601String(),
      if (documentosJson != null) 'documentos_json': documentosJson,
      'es_privado': true,
    };

    // Si la cita ya tiene una historia registrada, actualizar ese único registro en lugar de duplicar
    if (idCita != null && idCita.trim().isNotEmpty) {
      final existente = await obtenerHistoriaPorCita(idCita);
      if (existente != null) {
        final updateData = Map<String, dynamic>.from(payload)
          ..remove('id_paciente')
          ..remove('id_doctor')
          ..remove('id_cita');
        // Preservar fecha_consulta / fecha_finalizacion original si ya existía
        if (existente.fechaConsulta != null) {
          updateData['fecha_consulta'] = existente.fechaConsulta!.toUtc().toIso8601String();
        }
        if (existente.fechaFinalizacion != null) {
          updateData['fecha_finalizacion'] = existente.fechaFinalizacion!.toUtc().toIso8601String();
        }
        if (documentosJson != null) {
          final prevDocs = existente.documentosJson is List
              ? List<dynamic>.from(existente.documentosJson as List)
              : <dynamic>[];
          updateData['documentos_json'] = [...prevDocs, ...documentosJson];
        }
        try {
          final updated = await HistoriasClinicasTable().update(
            data: updateData,
            matchingRows: (q) => q.eq('id', existente.id),
            returnRows: true,
          );
          if (updated.isNotEmpty) return updated.first;
          return existente;
        } catch (e) {
          // Fallback si la columna nueva aún no existe o si superó las 24h (inmutabilidad)
          debugPrint('Nota actualizando historia existente: $e');
          return existente;
        }
      }
    }

    try {
      return await HistoriasClinicasTable().insert(payload);
    } catch (e) {
      // Fallback compatible si la migración de columnas nuevas aún no se ha aplicado
      final legacyPayload = Map<String, dynamic>.from(payload)
        ..remove('fecha_consulta')
        ..remove('fecha_finalizacion')
        ..remove('documentos_json');
      return await HistoriasClinicasTable().insert(legacyPayload);
    }
  }

  /// Anexa un documento emitido (récipe, informe, reposo, constancia, orden, interconsulta)
  /// a la historia clínica de la consulta (por `idHistoria` o por `idCita`) para consultarlo o reimprimirlo luego.
  Future<void> anexarDocumentoAHistoria({
    String? idCita,
    String? idHistoria,
    required Map<String, dynamic> documento,
  }) async {
    final cleanHistoria = idHistoria?.trim() ?? '';
    final cleanCita = idCita?.trim() ?? '';
    if (cleanHistoria.isEmpty && cleanCita.isEmpty) return;
    try {
      HistoriasClinicasRow? existente;
      if (cleanHistoria.isNotEmpty) {
        final rows = await HistoriasClinicasTable().queryRows(
          queryFn: (q) => q.eq('id', cleanHistoria).limit(1),
        );
        if (rows.isNotEmpty) existente = rows.first;
      }
      if (existente == null && cleanCita.isNotEmpty) {
        existente = await obtenerHistoriaPorCita(cleanCita);
      }
      if (existente == null) return;
      final prevDocs = existente.documentosJson is List
          ? List<dynamic>.from(existente.documentosJson as List)
          : <dynamic>[];
      final nextDocs = [
        ...prevDocs,
        {
          ...documento,
          'emitido_en': DateTime.now().toUtc().toIso8601String(),
        },
      ];
      await HistoriasClinicasTable().update(
        data: {'documentos_json': nextDocs},
        matchingRows: (q) => q.eq('id', existente!.id),
      );
    } catch (e) {
      debugPrint('Nota anexando documento a historia: $e');
    }
  }

  /// Obtiene el historial clínico confidencial de un paciente (solo para el doctor)
  Future<List<HistoriasClinicasRow>> obtenerHistorialPaciente({
    required String idPaciente,
    required String idDoctor,
  }) async {
    final rows = await HistoriasClinicasTable().queryRows(
      queryFn: (q) => q
          .eq('id_paciente', idPaciente)
          .eq('id_doctor', idDoctor)
          .order('created_at', ascending: false),
    );
    rows.sort((a, b) => b.fechaEfectiva.compareTo(a.fechaEfectiva));
    return rows;
  }

  /// Obtiene las plantillas predefinidas y personalizadas del doctor
  Future<List<PlantillasHistoriaRow>> obtenerPlantillas(String idDoctor) async {
    return await PlantillasHistoriaTable().queryRows(
      queryFn: (q) => q
          .or('id_doctor.eq.$idDoctor,es_predeterminada.eq.true')
          .order('titulo', ascending: true),
    );
  }

  /// Plantillas por defecto para autocompletar síntomas y examen físico
  static List<Map<String, dynamic>> plantillasPorDefecto() {
    return [
      {
        'titulo': 'Consulta General / Medicina Interna',
        'especialidad': 'Medicina General',
        'motivo': 'Control rutinario / Malestar general',
        'sintomas': 'Cefalea, astenia, sin fiebre cuantificada.',
        'examen_fisico': 'Signos vitales estables. PA: 120/80 mmHg, FC: 72 lpm. Abdomen blando, no doloroso.',
        'diagnostico': 'Evaluación clínica sin signos de alarma.',
        'tratamiento': 'Medidas higiénico-dietéticas, hidratación abundante.',
      },
      {
        'titulo': 'Control Pediátrico / Niño Sano',
        'especialidad': 'Pediatría',
        'motivo': 'Control de crecimiento y desarrollo',
        'sintomas': 'Paciente asintomático, buen apetito y sueño adecuado.',
        'examen_fisico': 'Peso y talla acordes al percentil. Faringe sin exudado, otoscopia bilateral normal.',
        'diagnostico': 'Desarrollo pondoestatural adecuado.',
        'tratamiento': 'Continuar esquema de vacunación y alimentación balanceada.',
      },
      {
        'titulo': 'Evaluación Cardiovascular / Hipertensión',
        'especialidad': 'Cardiología',
        'motivo': 'Chequeo cardiovascular / Control de presión arterial',
        'sintomas': 'Sin disnea de esfuerzo, sin dolor torácico, sin palpitaciones.',
        'examen_fisico': 'Ruidos cardíacos rítmicos sin soplos. Pulsos periféricos presentes y simétricos.',
        'diagnostico': 'Hipertensión arterial controlada.',
        'tratamiento': 'Mantener medicación antihipertensiva, control de sodio en dieta.',
      },
    ];
  }
}
