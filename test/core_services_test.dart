import 'package:flutter_test/flutter_test.dart';
import 'package:medi_connect_healthcare_app/backend/supabase/supabase.dart';
import 'package:medi_connect_healthcare_app/services/ai_clinical_summary_service.dart';
import 'package:medi_connect_healthcare_app/services/citas_service.dart';
import 'package:medi_connect_healthcare_app/services/doctor_print_template_service.dart';
import 'package:medi_connect_healthcare_app/services/doctors_service.dart';
import 'package:medi_connect_healthcare_app/services/gemini_ai_service.dart';
import 'package:medi_connect_healthcare_app/services/i18n_service.dart';
import 'package:medi_connect_healthcare_app/services/identifier_auth_service.dart';
import 'package:medi_connect_healthcare_app/services/medical_specialties_service.dart';
import 'package:medi_connect_healthcare_app/services/mfa_security_service.dart';
import 'package:medi_connect_healthcare_app/services/patient_account_linking_service.dart';
import 'package:medi_connect_healthcare_app/services/queue_schedule_service.dart';
import 'package:medi_connect_healthcare_app/services/shared_exam_link_service.dart';
import 'package:medi_connect_healthcare_app/services/signos_vitales_service.dart';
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

  group('Phase 6 Security: IdentifierAuthService, MfaSecurityService & SharedExamLinkService', () {
    test('normalizes Venezuelan cedulas and detects login identifier types accurately', () {
      expect(IdentifierAuthService.normalizeCedula('v 20.123.456'), 'V-20123456');
      expect(IdentifierAuthService.normalizeCedula('20123456'), 'V-20123456');
      expect(IdentifierAuthService.normalizeCedula('e-81234567'), 'E-81234567');
      expect(IdentifierAuthService.isValidCedula('V-20.123.456'), isTrue);
      expect(IdentifierAuthService.isValidCedula('123'), isFalse);

      expect(IdentifierAuthService.normalizePhoneDigits('+58 416-772-3234'), '4167723234');
      expect(IdentifierAuthService.normalizePhoneDigits('04167723234'), '4167723234');
      expect(IdentifierAuthService.isValidPhone('+584167723234'), isTrue);
      expect(IdentifierAuthService.isValidPhone('0414123'), isFalse);

      expect(
        IdentifierAuthService.detectIdentifierType('doc@doctuario.com'),
        LoginIdentifierType.email,
      );
      expect(
        IdentifierAuthService.detectIdentifierType('+58 414-1234567'),
        LoginIdentifierType.phone,
      );
      expect(
        IdentifierAuthService.detectIdentifierType('V-20123456'),
        LoginIdentifierType.cedula,
      );
    });

    test('formats TOTP secret key in readable 4-character blocks', () {
      expect(
        MfaSecurityService.formatSecretForDisplay('jbswy3dpehpk3pxp'),
        'JBSW Y3DP EHPK 3PXP',
      );
    });

    test('generates secure tokens, PINs, deterministic salted SHA-256 hashes, and evaluates link lifecycle states', () {
      final t1 = SharedExamLinkService.generateSecureToken();
      final t2 = SharedExamLinkService.generateSecureToken();
      expect(t1.length, 36);
      expect(t1, isNot(equals(t2)));

      final pin = SharedExamLinkService.generateRandomPin(digits: 4);
      expect(RegExp(r'^[0-9]{4}$').hasMatch(pin), isTrue);

      final h1 = SharedExamLinkService.hashPin('salt123', '4829');
      final h2 = SharedExamLinkService.hashPin('salt123', '4829');
      final h3 = SharedExamLinkService.hashPin('salt123', '0000');
      expect(h1, equals(h2));
      expect(h1.length, 64);
      expect(h1, isNot(equals(h3)));

      final future = DateTime.now().toUtc().add(const Duration(hours: 24));
      final past = DateTime.now().toUtc().subtract(const Duration(hours: 1));

      final active = SharedExamLink(
        id: '1', idExamen: 'e1', idPaciente: 'p1', creadoPor: 'u1',
        token: 'tok123', hasPin: true, maxAperturas: 3, aperturasActuales: 1,
        intentosPinFallidos: 0, expiraEn: future, revocado: false, createdAt: past,
      );
      expect(active.estadoCalculado, 'activo');
      expect(active.estaActivo, isTrue);
      expect(active.buildShareUrl(customOrigin: 'https://doctuario.com'),
          'https://doctuario.com/examen-compartido?token=tok123');

      final revoked = SharedExamLink(
        id: '2', idExamen: 'e1', idPaciente: 'p1', creadoPor: 'u1',
        token: 'tok', hasPin: false, maxAperturas: 3, aperturasActuales: 0,
        intentosPinFallidos: 0, expiraEn: future, revocado: true, createdAt: past,
      );
      expect(revoked.estadoCalculado, 'revocado');

      final expired = SharedExamLink(
        id: '3', idExamen: 'e1', idPaciente: 'p1', creadoPor: 'u1',
        token: 'tok', hasPin: false, maxAperturas: 3, aperturasActuales: 0,
        intentosPinFallidos: 0, expiraEn: past, revocado: false, createdAt: past,
      );
      expect(expired.estadoCalculado, 'expirado');

      final exhausted = SharedExamLink(
        id: '4', idExamen: 'e1', idPaciente: 'p1', creadoPor: 'u1',
        token: 'tok', hasPin: false, maxAperturas: 3, aperturasActuales: 3,
        intentosPinFallidos: 0, expiraEn: future, revocado: false, createdAt: past,
      );
      expect(exhausted.estadoCalculado, 'agotado');

      final pinLocked = SharedExamLink(
        id: '5', idExamen: 'e1', idPaciente: 'p1', creadoPor: 'u1',
        token: 'tok', hasPin: true, maxAperturas: 3, aperturasActuales: 0,
        intentosPinFallidos: 5, expiraEn: future, revocado: false, createdAt: past,
      );
      expect(pinLocked.estadoCalculado, 'bloqueado_pin');
    });

    test('translates auth keys and medical specialty names cleanly to English', () async {
      await I18nService.instance.setLanguage('en');
      expect(I18nService.instance.tr('create_account_button'), 'Create Account');
      expect(I18nService.instance.tr('login_button'), 'Log In');
      expect(MedicalSpecialtiesService.localizeSpecialtyName('Cardiología', false), 'Cardiology');
      expect(MedicalSpecialtiesService.localizeSpecialtyName('Pediatría · Medicina Interna', false), 'Pediatrics · Internal Medicine');
      expect(MedicalSpecialtiesService.localizeSpecialtyName('Cardiología', true), 'Cardiología');
      await I18nService.instance.setLanguage('es');
      expect(I18nService.instance.tr('create_account_button'), 'Crear cuenta');
    });
  });

  group('Phase 7 Clinical Docs, Hourly Vitals, Queue Arrival & Dates', () {
    test('formats reposo durations and calculates return dates for días, semanas, and meses', () {
      expect(DoctorDocumentTypes.formatReposoDuration('1', 'días'), '1 día');
      expect(DoctorDocumentTypes.formatReposoDuration('5', 'días'), '5 días');
      expect(DoctorDocumentTypes.formatReposoDuration('2', 'semanas'), '2 semanas');
      expect(DoctorDocumentTypes.formatReposoDuration('6', 'meses'), '6 meses');
      expect(DoctorDocumentTypes.formatReposoDuration('1', 'meses', isEs: false), '1 month');
      expect(DoctorDocumentTypes.formatReposoDuration('3', 'semanas', isEs: false), '3 weeks');

      final start = DateTime(2026, 3, 10);
      expect(DoctorDocumentTypes.calculateReturnDate(start, '5', 'días'), DateTime(2026, 3, 15));
      expect(DoctorDocumentTypes.calculateReturnDate(start, '2', 'semanas'), DateTime(2026, 3, 24));
      expect(DoctorDocumentTypes.calculateReturnDate(start, '6', 'meses'), DateTime(2026, 9, 10));
      expect(DoctorDocumentTypes.calculateReturnDate(start, '0', 'días'), isNull);
    });

    test('separates all 6 document templates cleanly and round-trips custom block order & visibility', () {
      expect(DoctorDocumentTypes.all.length, 6);
      expect(DoctorDocumentTypes.all, containsAll([
        DoctorDocumentTypes.receta,
        DoctorDocumentTypes.informe,
        DoctorDocumentTypes.reposo,
        DoctorDocumentTypes.constancia,
        DoctorDocumentTypes.orden,
        DoctorDocumentTypes.interconsulta,
      ]));

      // Constancia hides optional diagnosis by default and has no reposo duration block
      final constanciaDef = DoctorDocumentTemplate.defaults(DoctorDocumentTypes.constancia);
      expect(constanciaDef.bloquesVisibles['diagnostico'], isFalse);
      expect(constanciaDef.bloquesVisibles.containsKey('periodo_reposo'), isFalse);

      // Informe Médico supports custom block visibility, reordering, and toggle between blocks & free text
      final informe = DoctorDocumentTemplate.defaults(DoctorDocumentTypes.informe);
      informe.usarTextoLibre = true;
      informe.esMediaHoja = false;
      informe.mostrarSello = false;
      informe.bloquesVisibles['antecedentes'] = false;
      informe.ordenBloques = ['diagnostico', 'plan', 'motivo', 'examen_fisico', 'estudios', 'antecedentes', 'observaciones'];
      informe.piePersonalizado = 'Válido para trámite de seguro médico';

      final restored = DoctorDocumentTemplate.fromJson(
        DoctorDocumentTypes.informe,
        informe.toJson(),
      );
      expect(restored.usarTextoLibre, isTrue);
      expect(restored.mostrarSello, isFalse);
      expect(restored.bloquesVisibles['antecedentes'], isFalse);
      expect(restored.bloquesVisibles['diagnostico'], isTrue);
      expect(restored.ordenBloques.first, 'diagnostico');
      expect(restored.ordenBloques[1], 'plan');
      expect(restored.piePersonalizado, 'Válido para trámite de seguro médico');
    });

    test('computes hourly vital signs clinical evolution deltas between readings', () {
      final toma1 = VitalSignReading(
        id: 'v1',
        idPaciente: 'p1',
        idDoctor: 'd1',
        idCita: 'c1',
        fechaRegistro: DateTime(2026, 12, 26, 9, 0),
        pa: '160/100',
        fc: '108',
        spo2: '93',
        temp: '38.8',
        fr: '24',
        glucemia: '210',
        medicamentoONota: 'Captopril 25mg SL + Antipirético',
      );
      final toma2 = VitalSignReading(
        id: 'v2',
        idPaciente: 'p1',
        idDoctor: 'd1',
        idCita: 'c1',
        fechaRegistro: DateTime(2026, 12, 26, 10, 0),
        pa: '130/85',
        fc: '84',
        spo2: '98',
        temp: '37.2',
        fr: '18',
        glucemia: '165',
        medicamentoONota: 'Paciente estabilizado',
      );

      final deltas = SignosVitalesService.compararEvolucion(toma1, toma2);
      expect(deltas, contains('PA: 160/100 → 130/85'));
      expect(deltas, contains('FC: 84 (-24 lpm)'));
      expect(deltas, contains('SpO₂: 98 (+5%)'));
      expect(deltas, contains('Temp: 37.2 (-1.6°C)'));
      expect(deltas, contains('FR: 18 (-6 rpm)'));
      expect(deltas, contains('Gluc: 165 (-45 mg/dL)'));
    });

    test('sorts day appointments strictly by active consultation, arrival order, scheduled, and completed/absent', () {
      final citas = [
        CitasRow({
          'id': 'c_ausente',
          'estado': 'ausente',
          'fecha_hora': DateTime(2026, 12, 26, 8, 0).toIso8601String(),
        }),
        CitasRow({
          'id': 'c_confirmada_temprano',
          'estado': 'confirmada',
          'llegada_confirmada': false,
          'fecha_hora': DateTime(2026, 12, 26, 8, 30).toIso8601String(),
        }),
        CitasRow({
          'id': 'c_llego_2do',
          'estado': 'en_espera',
          'llegada_confirmada': true,
          'orden_llegada': 2,
          'fecha_hora': DateTime(2026, 12, 26, 9, 0).toIso8601String(),
        }),
        CitasRow({
          'id': 'c_llego_1ro',
          'estado': 'en_espera',
          'llegada_confirmada': true,
          'orden_llegada': 1,
          'fecha_hora': DateTime(2026, 12, 26, 10, 30).toIso8601String(),
        }),
        CitasRow({
          'id': 'c_en_consulta',
          'estado': 'en_consulta',
          'llegada_confirmada': true,
          'orden_llegada': 1,
          'fecha_hora': DateTime(2026, 12, 26, 8, 15).toIso8601String(),
        }),
        CitasRow({
          'id': 'c_completada',
          'estado': 'completada',
          'fecha_hora': DateTime(2026, 12, 26, 7, 30).toIso8601String(),
        }),
      ];

      final ordered = QueueScheduleService.ordenarCitasPorLlegadaYTurno(citas);
      expect(
        ordered.map((c) => c.id).toList(),
        [
          'c_en_consulta',
          'c_llego_1ro',
          'c_llego_2do',
          'c_confirmada_temprano',
          'c_completada',
          'c_ausente',
        ],
      );

      final next = QueueScheduleService.obtenerSiguientePacienteEnCola(
        citas,
        excluirCitaId: 'c_en_consulta',
      );
      expect(next?.id, 'c_llego_1ro');

      expect(CitaEstadoHelper.esAusente('ausente'), isTrue);
      expect(CitaEstadoHelper.esAusente('no_asistio'), isTrue);
      expect(CitaEstadoHelper.esInactiva('ausente'), isTrue);
    });

    test('preserves each consultation effective date without overwriting past dates', () {
      final created = DateTime.utc(2026, 12, 26, 15, 0);
      final fechaConsulta = DateTime.utc(2026, 11, 10, 14, 0);
      final fechaFinalizacion = DateTime.utc(2026, 11, 10, 14, 45);

      final finalized = HistoriasClinicasRow({
        'id': 'h1',
        'created_at': created.toIso8601String(),
        'fecha_consulta': fechaConsulta.toIso8601String(),
        'fecha_finalizacion': fechaFinalizacion.toIso8601String(),
      });
      expect(finalized.fechaEfectiva.toUtc(), fechaFinalizacion);

      final draftOnly = HistoriasClinicasRow({
        'id': 'h2',
        'created_at': created.toIso8601String(),
        'fecha_consulta': fechaConsulta.toIso8601String(),
      });
      expect(draftOnly.fechaEfectiva.toUtc(), fechaConsulta);

      final legacy = HistoriasClinicasRow({
        'id': 'h3',
        'created_at': created.toIso8601String(),
      });
      expect(legacy.fechaEfectiva.toUtc(), created);
    });

    test('extracts saved document blocks seamlessly from both List<Map> and bloques_map formats', () {
      final listSaved = {
        'tipo': 'informe',
        'modo': 'bloques',
        'bloques': [
          {'key': 'motivo', 'titulo': 'Motivo', 'contenido': 'Dolor torácico'},
          {'key': 'diagnostico', 'titulo': 'Diagnóstico', 'contenido': 'Angina estable'},
          {'key': 'observaciones', 'titulo': 'Observaciones', 'contenido': '   '},
        ],
      };
      final extractedFromList = DoctorDocumentTypes.extractSavedDocBlocks(listSaved);
      expect(extractedFromList['motivo'], 'Dolor torácico');
      expect(extractedFromList['diagnostico'], 'Angina estable');
      expect(extractedFromList.containsKey('observaciones'), isFalse);

      final mapSaved = {
        'tipo': 'receta',
        'bloques_map': {
          'medicamentos': 'Atorvastatina 20mg VO noche',
          'duracion': '3 meses',
        },
      };
      final extractedFromMap = DoctorDocumentTypes.extractSavedDocBlocks(mapSaved);
      expect(extractedFromMap['medicamentos'], 'Atorvastatina 20mg VO noche');
      expect(extractedFromMap['duracion'], '3 meses');
      expect(DoctorDocumentTypes.extractSavedDocBlocks(null), isEmpty);
    });

    test('distinguishes canonical ausente and legacy no_asistio from cancelled or completed appointments', () {
      expect(CitaEstadoHelper.esAusente('AUSENTE'), isTrue);
      expect(CitaEstadoHelper.esAusente('no_asistio'), isTrue);
      expect(CitaEstadoHelper.esCanceladaORechazada('ausente'), isFalse);
      expect(CitaEstadoHelper.esFinalizada('ausente'), isFalse);
      expect(CitaEstadoHelper.esInactiva('ausente'), isTrue);
    });
  });
}
