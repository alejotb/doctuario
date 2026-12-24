import 'package:flutter_test/flutter_test.dart';
import 'package:medi_connect_healthcare_app/backend/supabase/supabase.dart';
import 'package:medi_connect_healthcare_app/services/ai_clinical_summary_service.dart';
import 'package:medi_connect_healthcare_app/services/citas_service.dart';
import 'package:medi_connect_healthcare_app/services/doctors_service.dart';
import 'package:medi_connect_healthcare_app/services/gemini_ai_service.dart';
import 'package:medi_connect_healthcare_app/services/patient_account_linking_service.dart';
import 'package:medi_connect_healthcare_app/services/queue_schedule_service.dart';
import 'package:medi_connect_healthcare_app/services/symptom_triage_service.dart';
import 'package:medi_connect_healthcare_app/services/venezuela_locations.dart';

void main() {
  group('CitaEstadoHelper', () {
    test('normalizes whitespace and casing', () {
      expect(CitaEstadoHelper.normalizar('  Completada '), 'completada');
      expect(CitaEstadoHelper.normalizar(null), '');
    });

    test('treats both canonical completada and legacy atendida as finished', () {
      expect(CitaEstadoHelper.esFinalizada('completada'), isTrue);
      expect(CitaEstadoHelper.esFinalizada('ATENDIDA'), isTrue);
      expect(CitaEstadoHelper.esFinalizada('confirmada'), isFalse);
      expect(CitaEstadoHelper.esFinalizada('pendiente'), isFalse);
    });

    test('distinguishes cancelled/rejected and inactive states properly', () {
      expect(CitaEstadoHelper.esCanceladaORechazada('cancelada'), isTrue);
      expect(CitaEstadoHelper.esCanceladaORechazada('rechazada'), isTrue);
      expect(CitaEstadoHelper.esCanceladaORechazada('no_asistio'), isFalse);

      expect(CitaEstadoHelper.esInactiva('completada'), isTrue);
      expect(CitaEstadoHelper.esInactiva('atendida'), isTrue);
      expect(CitaEstadoHelper.esInactiva('cancelada'), isTrue);
      expect(CitaEstadoHelper.esInactiva('rechazada'), isTrue);
      expect(CitaEstadoHelper.esInactiva('no_asistio'), isTrue);
      expect(CitaEstadoHelper.esInactiva('confirmada'), isFalse);
      expect(CitaEstadoHelper.esInactiva('en_espera'), isFalse);
    });
  });

  group('SymptomTriageService', () {
    final triage = SymptomTriageService();

    test('flags hospital red-flag symptoms as urgente_hospital', () {
      final res = triage.evaluarSintomas(
        'Paciente presenta fuerte dolor en el pecho y dificultad para respirar',
      );
      expect(res.nivelUrgencia, 'urgente_hospital');
      expect(res.requiereHospital, isTrue);
      expect(res.resumenPreconsulta, contains('ALERTA DE TRIAJE'));
    });

    test('classifies moderate symptoms without hospital redirect', () {
      final res = triage.evaluarSintomas('Fiebre de 38.5 y dolor abdominal desde ayer');
      expect(res.nivelUrgencia, 'moderado');
      expect(res.requiereHospital, isFalse);
    });

    test('classifies routine or mild symptoms as leve', () {
      final res = triage.evaluarSintomas('Control anual de rutina y revisión de exámenes');
      expect(res.nivelUrgencia, 'leve');
      expect(res.requiereHospital, isFalse);
    });
  });

  group('QueueScheduleService.calcularSiguienteTurnoEnMemoria', () {
    final inicio = DateTime(2026, 12, 24, 8, 0);

    test('returns start of shift and turn 1 when day has no active appointments', () {
      final slot = QueueScheduleService.calcularSiguienteTurnoEnMemoria(
        inicioJornada: inicio,
        citasDelDia: const [],
      );
      expect(slot.turnoNumero, 1);
      expect(slot.fechaHora, inicio);
    });

    test('accumulates durations sequentially and ignores cancelled or unconfirmed appointments', () {
      final slot = QueueScheduleService.calcularSiguienteTurnoEnMemoria(
        inicioJornada: inicio,
        citasDelDia: [
          {
            'estado': 'cancelada',
            'fecha_hora': DateTime(2026, 12, 24, 8, 0).toIso8601String(),
            'duracion_minutos': 60,
          },
          {
            'estado': 'por_confirmar',
            'fecha_hora': DateTime(2026, 12, 24, 8, 30).toIso8601String(),
            'duracion_minutos': 45,
          },
          {
            'estado': 'confirmada',
            'fecha_hora': DateTime(2026, 12, 24, 8, 0).toIso8601String(),
            'duracion_minutos': 30,
          },
          {
            'estado': 'en_espera',
            'fecha_hora': DateTime(2026, 12, 24, 8, 30).toIso8601String(),
            'duracion_minutos': 45,
          },
        ],
      );
      expect(slot.turnoNumero, 3);
      expect(slot.fechaHora, DateTime(2026, 12, 24, 9, 15));
    });

    test('respects gaps when a fixed appointment starts later than cursor', () {
      final slot = QueueScheduleService.calcularSiguienteTurnoEnMemoria(
        inicioJornada: inicio,
        citasDelDia: [
          {
            'estado': 'confirmada',
            'fecha_hora': DateTime(2026, 12, 24, 10, 0).toIso8601String(),
            'duracion_minutos': 20,
          },
        ],
      );
      expect(slot.turnoNumero, 2);
      expect(slot.fechaHora, DateTime(2026, 12, 24, 10, 20));
    });
  });

  group('VenezuelaLocations', () {
    test('normalizes Spanish accents and casing consistently', () {
      expect(VenezuelaLocations.normalize('Anzoátegui'), 'anzoategui');
      expect(VenezuelaLocations.normalize('Táchira'), 'tachira');
      expect(VenezuelaLocations.normalize('Mérida'), 'merida');
    });

    test('resolves states and cities accurately with or without accents', () {
      expect(VenezuelaLocations.getEstados(), contains('Distrito Capital'));
      expect(VenezuelaLocations.getCiudadesPorEstado('anzoategui'), contains('Lechería'));
      expect(VenezuelaLocations.getEstadoDeCiudad('Maracaibo'), 'Zulia');
      expect(VenezuelaLocations.getEstadoDeCiudad('Valencia, Carabobo'), 'Carabobo');
      expect(VenezuelaLocations.searchEstados('bolivar'), ['Bolívar']);
    });
  });

  group('PatientAccountLinkingService sanitization & models', () {
    test('strips PostgREST filter injection characters from cedula and phone', () {
      final res = PatientAccountLinkingService.sanitizarYConstruirFiltros(
        cedula: 'V-12345678,id.neq.0,%()',
        telefono: '+58(416)772-3234,_or()',
      );
      expect(res.cedulaValida, isTrue);
      expect(res.tlfValido, isTrue);
      for (final f in res.filters) {
        expect(f, isNot(contains(',')));
        expect(f, isNot(contains('(')));
        expect(f, isNot(contains(')')));
      }
      expect(res.filters, contains('telefono.ilike.%7723234'));
    });

    test('rejects identifiers below minimum length threshold', () {
      final res = PatientAccountLinkingService.sanitizarYConstruirFiltros(
        cedula: '123',
        telefono: '12345',
      );
      expect(res.cedulaValida, isFalse);
      expect(res.tlfValido, isFalse);
      expect(res.filters, isEmpty);
    });

    test('round-trips FamiliarDependiente fromMap / toMap cleanly', () {
      final dep = FamiliarDependiente.fromMap({
        'id': 'pac-1',
        'nombre': 'Sofía Pérez',
        'cedula': 'V-30123456',
        'telefono': '+584167723234',
        'parentesco': 'Hija',
        'es_menor_edad': true,
        'fecha_nacimiento': '2018-05-10',
        'id_usuario_representante': 'rep-1',
        'cuenta_vinculada': false,
      });
      expect(dep.esMenorEdad, isTrue);
      expect(dep.fechaNacimiento, DateTime(2018, 5, 10));
      expect(dep.toMap()['fecha_nacimiento'], '2018-05-10');
    });
  });

  group('AiClinicalSummaryService PII anonymization & dates', () {
    test('strips patient name, cedula, phone, and email before external AI transmission', () {
      const raw =
          'Paciente María González, C.I. V-18.456.789, tel +58 416-772-3234, correo maria.gonzalez@correo.com refiere cefalea tensional desde hace 3 días.';
      final anonymized = AiClinicalSummaryService.anonymizeClinicalText(
        raw,
        patientName: 'María González',
        patientCedula: 'V-18.456.789',
        patientPhone: '+584167723234',
        patientEmail: 'maria.gonzalez@correo.com',
      );

      expect(anonymized, isNot(contains('María')));
      expect(anonymized, isNot(contains('González')));
      expect(anonymized, isNot(contains('18.456.789')));
      expect(anonymized, isNot(contains('772-3234')));
      expect(anonymized, isNot(contains('maria.gonzalez@correo.com')));
      expect(anonymized, contains('cefalea tensional'));
      expect(anonymized, contains('[PACIENTE]'));
      expect(anonymized, contains('[ID_ANONIMIZADO]'));
      expect(anonymized, contains('[TEL_ANONIMIZADO]'));
      expect(anonymized, contains('[EMAIL_ANONIMIZADO]'));
    });

    test('generarResumenClinicoAnonimizado omits patient name and PII', () {
      final paciente = UsuariosRow({
        'id': 'u-1',
        'nombre': 'Carlos Mendoza',
        'cedula': 'V-15222333',
        'telefono': '+584121234567',
        'email': 'carlos@ejemplo.com',
      });
      final historia = HistoriasClinicasRow({
        'id': 'h-1',
        'created_at': DateTime(2026, 12, 20).toIso8601String(),
        'motivo_consulta': 'Control de hipertensión de Carlos Mendoza',
        'sintomas': 'Cefalea leve, llamar a +584121234567 si empeora',
        'diagnostico': 'Hipertensión arterial estadio 1',
        'tratamiento': 'Losartán 50 mg VO diario',
      });

      final summary = AiClinicalSummaryService().generarResumenClinicoAnonimizado(
        paciente: paciente,
        historias: [historia],
      );

      expect(summary, isNot(contains('Carlos')));
      expect(summary, isNot(contains('Mendoza')));
      expect(summary, isNot(contains('4121234567')));
      expect(summary, contains('Hipertensión arterial estadio 1'));
      expect(summary, contains('Losartán 50 mg VO diario'));
    });

    test('calculates exam delivery date priority: explicit > next appointment > +7 days', () {
      final created = DateTime(2026, 12, 10, 9, 0);
      final explicitDate = DateTime(2026, 12, 14, 9, 0);

      final withExplicit = ExamenesMedicosRow({
        'id': 'e-1',
        'created_at': created.toIso8601String(),
        'fecha_entrega': explicitDate.toIso8601String(),
      });
      expect(AiClinicalSummaryService.calcularFechaEntrega(withExplicit), explicitDate);

      final fallbackOnly = ExamenesMedicosRow({
        'id': 'e-2',
        'created_at': created.toIso8601String(),
      });
      expect(
        AiClinicalSummaryService.calcularFechaEntrega(fallbackOnly),
        created.add(const Duration(days: 7)),
      );
    });

    test('formats urgency labels accurately for overdue, today, and future dates', () {
      final now = DateTime.now();
      final overdue = AiClinicalSummaryService.formatearTiempoRevision(
        now.subtract(const Duration(days: 2)),
      );
      expect(overdue['urgencia'], 'vencido');

      final today = AiClinicalSummaryService.formatearTiempoRevision(now);
      expect(today['urgencia'], 'urgente');

      final future = AiClinicalSummaryService.formatearTiempoRevision(
        now.add(const Duration(days: 5)),
      );
      expect(future['urgencia'], 'al_dia');
    });
  });

  group('GeminiAiService model selection & DoctorItem public alias', () {
    test('filters retired/non-text Gemini models and prioritizes newer generations', () {
      expect(GeminiAiService.esModeloTextoValido('gemini-2.0-flash'), isFalse);
      expect(GeminiAiService.esModeloTextoValido('gemini-2.5-pro'), isFalse);
      expect(GeminiAiService.esModeloTextoValido('gemini-3.7-flash'), isFalse);
      expect(GeminiAiService.esModeloTextoValido('gemini-4-argon'), isFalse);
      expect(GeminiAiService.esModeloTextoValido('gemini-3.8-flash-tts'), isFalse);
      expect(GeminiAiService.esModeloTextoValido('gemini-4-neon'), isTrue);
      expect(GeminiAiService.esModeloTextoValido('gemini-5-flash'), isTrue);

      expect(
        GeminiAiService.puntuarModelo('gemini-5-flash'),
        greaterThan(GeminiAiService.puntuarModelo('gemini-4-neon')),
      );
      expect(
        GeminiAiService.puntuarModelo('gemini-4-neon'),
        greaterThan(GeminiAiService.puntuarModelo('gemini-3.8-flash')),
      );
    });

    test('builds public doctor slug without exposing full UUID', () {
      const fullUuid = '550e8400-e29b-41d4-a716-446655440000';
      final slug = DoctorItem.buildPublicAlias(
        cleanName: 'María José Pérez',
        docId: fullUuid,
        isFemale: true,
      );
      expect(slug, 'dra-maria-jose-perez-550e');
      expect(slug, isNot(contains(fullUuid)));
    });
  });
}
