import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../backend/supabase/supabase.dart';

/// Tipos de documentos médicos completamente diferenciados.
class DoctorDocumentTypes {
  static const String receta = 'receta';
  static const String informe = 'informe';
  static const String reposo = 'reposo';
  static const String constancia = 'constancia';
  static const String orden = 'orden';
  static const String interconsulta = 'interconsulta';

  static const List<String> all = [
    receta,
    informe,
    reposo,
    constancia,
    orden,
    interconsulta,
  ];

  static String title(String tipo, {bool isEs = true}) {
    switch (tipo) {
      case informe:
        return isEs ? 'INFORME MÉDICO' : 'MEDICAL REPORT';
      case reposo:
        return isEs ? 'REPOSO MÉDICO' : 'MEDICAL LEAVE CERTIFICATE';
      case constancia:
        return isEs ? 'CONSTANCIA MÉDICA DE ASISTENCIA' : 'MEDICAL ATTENDANCE CERTIFICATE';
      case orden:
        return isEs ? 'ORDEN DE ESTUDIOS Y EXÁMENES' : 'DIAGNOSTIC & LAB ORDER';
      case interconsulta:
        return isEs ? 'REFERENCIA / INTERCONSULTA' : 'SPECIALIST REFERRAL';
      case receta:
      default:
        return isEs ? 'RÉCIPE / PRESCRIPCIÓN MÉDICA' : 'MEDICAL PRESCRIPTION';
    }
  }

  static String shortLabel(String tipo, {bool isEs = true}) {
    switch (tipo) {
      case informe:
        return isEs ? 'Informe Médico' : 'Medical Report';
      case reposo:
        return isEs ? 'Reposo Médico' : 'Sick Leave';
      case constancia:
        return isEs ? 'Constancia' : 'Attendance Cert.';
      case orden:
        return isEs ? 'Orden de Estudios' : 'Lab Order';
      case interconsulta:
        return isEs ? 'Interconsulta' : 'Referral';
      case receta:
      default:
        return isEs ? 'Récipe / Receta' : 'Prescription';
    }
  }

  /// Unidades flexibles para el período de reposo médico.
  static const List<String> unidadesReposo = ['días', 'semanas', 'meses'];

  static String formatReposoDuration(String cantidadRaw, String unidad, {bool isEs = true}) {
    final cant = int.tryParse(cantidadRaw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final u = unidad.toLowerCase().trim();
    if (cant <= 0) return cantidadRaw.trim();
    if (isEs) {
      if (u.startsWith('mes')) return cant == 1 ? '1 mes' : '$cant meses';
      if (u.startsWith('sem')) return cant == 1 ? '1 semana' : '$cant semanas';
      return cant == 1 ? '1 día' : '$cant días';
    } else {
      if (u.startsWith('mes')) return cant == 1 ? '1 month' : '$cant months';
      if (u.startsWith('sem')) return cant == 1 ? '1 week' : '$cant weeks';
      return cant == 1 ? '1 day' : '$cant days';
    }
  }

  static DateTime? calculateReturnDate(DateTime start, String cantidadRaw, String unidad) {
    final cant = int.tryParse(cantidadRaw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (cant <= 0) return null;
    final u = unidad.toLowerCase().trim();
    if (u.startsWith('mes')) {
      return DateTime(start.year, start.month + cant, start.day);
    }
    if (u.startsWith('sem')) {
      return start.add(Duration(days: cant * 7));
    }
    return start.add(Duration(days: cant));
  }

  /// Extrae un mapa uniforme `key -> contenido` desde un documento guardado en `documentos_json`,
  /// soportando tanto `bloques_map` (Map) como `bloques` (List<Map> o Map).
  static Map<String, String> extractSavedDocBlocks(Map<String, dynamic>? doc) {
    if (doc == null) return const {};
    final out = <String, String>{};
    final rawMap = doc['bloques_map'];
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        final val = v?.toString().trim() ?? '';
        if (val.isNotEmpty) out[k.toString()] = val;
      });
    }
    final rawBloques = doc['bloques'];
    if (rawBloques is Map) {
      rawBloques.forEach((k, v) {
        final val = v?.toString().trim() ?? '';
        if (val.isNotEmpty) out.putIfAbsent(k.toString(), () => val);
      });
    } else if (rawBloques is List) {
      for (final item in rawBloques) {
        if (item is Map) {
          final key = item['key']?.toString().trim() ?? '';
          final cont = item['contenido']?.toString().trim() ?? '';
          if (key.isNotEmpty && cont.isNotEmpty) {
            out.putIfAbsent(key, () => cont);
          }
        }
      }
    }
    return out;
  }
}

/// Definición de un bloque personalizable dentro de una plantilla de documento.
class PrintBlockDef {
  final String key;
  final String labelEs;
  final String labelEn;

  const PrintBlockDef(this.key, this.labelEs, this.labelEn);
}

/// Plantilla configurable por tipo de documento que el médico puede personalizar y guardar.
class DoctorDocumentTemplate {
  final String tipoDocumento;
  bool usarTextoLibre;
  bool esMediaHoja;
  bool mostrarLogo;
  bool mostrarColegiatura;
  bool mostrarClinica;
  bool mostrarDatosPaciente;
  bool mostrarFechaValidez;
  bool mostrarFirma;
  bool mostrarSello;
  Map<String, bool> bloquesVisibles;
  List<String> ordenBloques;
  String? piePersonalizado;

  DoctorDocumentTemplate({
    required this.tipoDocumento,
    this.usarTextoLibre = false,
    this.esMediaHoja = false,
    this.mostrarLogo = true,
    this.mostrarColegiatura = true,
    this.mostrarClinica = true,
    this.mostrarDatosPaciente = true,
    this.mostrarFechaValidez = true,
    this.mostrarFirma = true,
    this.mostrarSello = true,
    required this.bloquesVisibles,
    required this.ordenBloques,
    this.piePersonalizado,
  });

  static List<PrintBlockDef> blockCatalogFor(String tipo) {
    switch (tipo) {
      case DoctorDocumentTypes.informe:
        return const [
          PrintBlockDef('motivo', 'Motivo de consulta', 'Chief complaint'),
          PrintBlockDef('antecedentes', 'Antecedentes relevantes', 'Relevant history'),
          PrintBlockDef('examen_fisico', 'Examen físico y signos vitales', 'Physical exam & vitals'),
          PrintBlockDef('estudios', 'Estudios paraclínicos / resultados', 'Diagnostic results'),
          PrintBlockDef('diagnostico', 'Diagnóstico clínico', 'Clinical diagnosis'),
          PrintBlockDef('plan', 'Plan terapéutico y conducta', 'Treatment plan'),
          PrintBlockDef('observaciones', 'Pronóstico y observaciones legales / seguro', 'Prognosis & insurance notes'),
        ];
      case DoctorDocumentTypes.reposo:
        return const [
          PrintBlockDef('periodo_reposo', 'Período de reposo y fechas', 'Leave duration & dates'),
          PrintBlockDef('diagnostico', 'Diagnóstico / Motivo clínico', 'Diagnosis / Clinical reason'),
          PrintBlockDef('indicaciones', 'Recomendaciones durante el reposo', 'Recommendations during leave'),
        ];
      case DoctorDocumentTypes.constancia:
        return const [
          PrintBlockDef('destinatario', 'Dirigido a', 'Addressed to'),
          PrintBlockDef('asistencia', 'Constancia de asistencia y motivo', 'Attendance statement & reason'),
          PrintBlockDef('diagnostico', 'Diagnóstico (opcional)', 'Diagnosis (optional)'),
          PrintBlockDef('observaciones', 'Observaciones adicionales', 'Additional remarks'),
        ];
      case DoctorDocumentTypes.orden:
        return const [
          PrintBlockDef('estudios', 'Estudios y exámenes solicitados', 'Requested studies & labs'),
          PrintBlockDef('diagnostico', 'Sospecha / Diagnóstico clínico', 'Suspected / Clinical diagnosis'),
          PrintBlockDef('indicaciones', 'Preparación e indicaciones', 'Preparation & instructions'),
        ];
      case DoctorDocumentTypes.interconsulta:
        return const [
          PrintBlockDef('destinatario', 'Especialidad / Médico destino', 'Target specialty / physician'),
          PrintBlockDef('motivo', 'Motivo de referencia', 'Reason for referral'),
          PrintBlockDef('diagnostico', 'Impresión diagnóstica', 'Diagnostic impression'),
          PrintBlockDef('resumen', 'Resumen clínico y tratamiento actual', 'Clinical summary & current meds'),
        ];
      case DoctorDocumentTypes.receta:
      default:
        return const [
          PrintBlockDef('diagnostico', 'Diagnóstico (opcional)', 'Diagnosis (optional)'),
          PrintBlockDef('medicamentos', 'Medicamentos y posología', 'Medications & dosage'),
          PrintBlockDef('duracion', 'Duración del tratamiento', 'Treatment duration'),
          PrintBlockDef('indicaciones', 'Indicaciones generales y pautas', 'General instructions'),
        ];
    }
  }

  factory DoctorDocumentTemplate.defaults(String tipo) {
    final catalog = blockCatalogFor(tipo);
    final visibles = <String, bool>{
      for (final b in catalog)
        b.key: !(tipo == DoctorDocumentTypes.constancia && b.key == 'diagnostico'),
    };
    return DoctorDocumentTemplate(
      tipoDocumento: tipo,
      usarTextoLibre: false,
      esMediaHoja: tipo == DoctorDocumentTypes.receta,
      bloquesVisibles: visibles,
      ordenBloques: catalog.map((e) => e.key).toList(),
    );
  }

  DoctorDocumentTemplate clone() => DoctorDocumentTemplate(
        tipoDocumento: tipoDocumento,
        usarTextoLibre: usarTextoLibre,
        esMediaHoja: esMediaHoja,
        mostrarLogo: mostrarLogo,
        mostrarColegiatura: mostrarColegiatura,
        mostrarClinica: mostrarClinica,
        mostrarDatosPaciente: mostrarDatosPaciente,
        mostrarFechaValidez: mostrarFechaValidez,
        mostrarFirma: mostrarFirma,
        mostrarSello: mostrarSello,
        bloquesVisibles: Map<String, bool>.from(bloquesVisibles),
        ordenBloques: List<String>.from(ordenBloques),
        piePersonalizado: piePersonalizado,
      );

  Map<String, dynamic> toJson() => {
        'tipo_documento': tipoDocumento,
        'usar_texto_libre': usarTextoLibre,
        'es_media_hoja': esMediaHoja,
        'mostrar_logo': mostrarLogo,
        'mostrar_colegiatura': mostrarColegiatura,
        'mostrar_clinica': mostrarClinica,
        'mostrar_datos_paciente': mostrarDatosPaciente,
        'mostrar_fecha_validez': mostrarFechaValidez,
        'mostrar_firma': mostrarFirma,
        'mostrar_sello': mostrarSello,
        'bloques_visibles': bloquesVisibles,
        'orden_bloques': ordenBloques,
        if (piePersonalizado != null) 'pie_personalizado': piePersonalizado,
      };

  factory DoctorDocumentTemplate.fromJson(String tipo, Map<String, dynamic> json) {
    final def = DoctorDocumentTemplate.defaults(tipo);
    final rawVis = json['bloques_visibles'];
    if (rawVis is Map) {
      rawVis.forEach((k, v) {
        if (def.bloquesVisibles.containsKey(k.toString())) {
          def.bloquesVisibles[k.toString()] = v == true;
        }
      });
    }
    final rawOrd = json['orden_bloques'];
    if (rawOrd is List && rawOrd.isNotEmpty) {
      final validKeys = def.bloquesVisibles.keys.toSet();
      final ordered = <String>[];
      for (final k in rawOrd) {
        final s = k.toString();
        if (validKeys.contains(s) && !ordered.contains(s)) ordered.add(s);
      }
      for (final k in def.ordenBloques) {
        if (!ordered.contains(k)) ordered.add(k);
      }
      def.ordenBloques = ordered;
    }
    def.usarTextoLibre = json['usar_texto_libre'] == true;
    def.esMediaHoja = json['es_media_hoja'] == true;
    if (json['mostrar_logo'] is bool) def.mostrarLogo = json['mostrar_logo'];
    if (json['mostrar_colegiatura'] is bool) def.mostrarColegiatura = json['mostrar_colegiatura'];
    if (json['mostrar_clinica'] is bool) def.mostrarClinica = json['mostrar_clinica'];
    if (json['mostrar_datos_paciente'] is bool) def.mostrarDatosPaciente = json['mostrar_datos_paciente'];
    if (json['mostrar_fecha_validez'] is bool) def.mostrarFechaValidez = json['mostrar_fecha_validez'];
    if (json['mostrar_firma'] is bool) def.mostrarFirma = json['mostrar_firma'];
    if (json['mostrar_sello'] is bool) def.mostrarSello = json['mostrar_sello'];
    if (json['pie_personalizado'] is String) def.piePersonalizado = json['pie_personalizado'];
    return def;
  }
}

/// Identidad visual completa del médico (logos, firma digital, sello, membrete).
class DoctorBrandingProfile {
  final String? logoUrl;
  final List<Map<String, dynamic>> logos;
  final String? firmaUrl;
  final String? selloUrl;
  final String? encabezadoPersonalizado;
  final String? piePersonalizado;
  final String? telefonoConsultorio;
  final String? direccionConsultorio;
  final String? numeroConsultorio;

  const DoctorBrandingProfile({
    this.logoUrl,
    this.logos = const [],
    this.firmaUrl,
    this.selloUrl,
    this.encabezadoPersonalizado,
    this.piePersonalizado,
    this.telefonoConsultorio,
    this.direccionConsultorio,
    this.numeroConsultorio,
  });

  static const DoctorBrandingProfile empty = DoctorBrandingProfile();
}

/// Servicio centralizado para gestionar identidad gráfica (logos, firma, sello)
/// y plantillas de impresión personalizables por tipo de documento médico.
class DoctorPrintTemplateService {
  DoctorPrintTemplateService._();
  static final DoctorPrintTemplateService instance = DoctorPrintTemplateService._();

  final Map<String, Map<String, DoctorDocumentTemplate>> _templateCache = {};
  final Map<String, DoctorBrandingProfile> _brandingCache = {};

  String _templatesPrefKey(String idDoctor) => 'doctuario_print_templates_$idDoctor';
  String _brandingPrefKey(String idDoctor) => 'doctuario_branding_$idDoctor';

  Future<DoctorDocumentTemplate> getTemplate(String idDoctor, String tipoDocumento) async {
    final tipo = DoctorDocumentTypes.all.contains(tipoDocumento)
        ? tipoDocumento
        : DoctorDocumentTypes.receta;
    if (_templateCache[idDoctor]?[tipo] != null) {
      return _templateCache[idDoctor]![tipo]!.clone();
    }

    final map = await loadAllTemplates(idDoctor);
    return (map[tipo] ?? DoctorDocumentTemplate.defaults(tipo)).clone();
  }

  Future<Map<String, DoctorDocumentTemplate>> loadAllTemplates(String idDoctor) async {
    final result = <String, DoctorDocumentTemplate>{
      for (final t in DoctorDocumentTypes.all) t: DoctorDocumentTemplate.defaults(t),
    };
    if (idDoctor.isEmpty) return result;

    // 1. Leer caché local rápido
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_templatesPrefKey(idDoctor));
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (v is Map && DoctorDocumentTypes.all.contains(k.toString())) {
              result[k.toString()] = DoctorDocumentTemplate.fromJson(
                k.toString(),
                Map<String, dynamic>.from(v),
              );
            }
          });
        }
      }
    } catch (_) {}

    // 2. Sincronizar desde Supabase (doctores.plantillas_impresion)
    try {
      final rows = await DoctoresTable().queryRows(
        queryFn: (q) => q.eq('id', idDoctor).limit(1),
      );
      if (rows.isNotEmpty) {
        final remote = rows.first.plantillasImpresion;
        if (remote is Map && remote.isNotEmpty) {
          remote.forEach((k, v) {
            if (v is Map && DoctorDocumentTypes.all.contains(k.toString())) {
              result[k.toString()] = DoctorDocumentTemplate.fromJson(
                k.toString(),
                Map<String, dynamic>.from(v),
              );
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Nota cargando plantillas de impresión remotas: $e');
    }

    _templateCache[idDoctor] = result;
    return result;
  }

  Future<void> saveTemplate(String idDoctor, DoctorDocumentTemplate template) async {
    if (idDoctor.isEmpty) return;
    final all = await loadAllTemplates(idDoctor);
    all[template.tipoDocumento] = template.clone();
    _templateCache[idDoctor] = all;

    final serialized = <String, dynamic>{
      for (final e in all.entries) e.key: e.value.toJson(),
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_templatesPrefKey(idDoctor), jsonEncode(serialized));
    } catch (_) {}

    try {
      await DoctoresTable().update(
        data: {'plantillas_impresion': serialized},
        matchingRows: (q) => q.eq('id', idDoctor),
      );
    } catch (e) {
      debugPrint('Error guardando plantilla en Supabase: $e');
    }
  }

  Future<DoctorBrandingProfile> loadBranding(String idDoctor, {bool forceRefresh = false}) async {
    if (!forceRefresh && _brandingCache.containsKey(idDoctor)) {
      return _brandingCache[idDoctor]!;
    }
    if (idDoctor.isEmpty) return DoctorBrandingProfile.empty;

    String? logoUrl;
    String? firmaUrl;
    String? selloUrl;
    List<Map<String, dynamic>> logos = [];
    Map<String, dynamic> membrete = {};

    // 1. Local cache fallback
    try {
      final prefs = await SharedPreferences.getInstance();
      final localLogos = prefs.getString('prontudoc_doctor_logos_$idDoctor');
      if (localLogos != null && localLogos.isNotEmpty) {
        final list = jsonDecode(localLogos);
        if (list is List) {
          logos = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
      final localBranding = prefs.getString(_brandingPrefKey(idDoctor));
      if (localBranding != null && localBranding.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(localBranding) as Map);
        logoUrl = m['logo_url']?.toString();
        firmaUrl = m['firma_url']?.toString();
        selloUrl = m['sello_url']?.toString();
        if (m['membrete_config'] is Map) {
          membrete = Map<String, dynamic>.from(m['membrete_config'] as Map);
        }
      }
    } catch (_) {}

    // 2. Remote Supabase source of truth
    try {
      final rows = await DoctoresTable().queryRows(
        queryFn: (q) => q.eq('id', idDoctor).limit(1),
      );
      if (rows.isNotEmpty) {
        final d = rows.first;
        if (d.logoUrl != null && d.logoUrl!.trim().isNotEmpty) {
          logoUrl = d.logoUrl!.trim();
        }
        if (d.firmaUrl != null && d.firmaUrl!.trim().isNotEmpty) {
          firmaUrl = d.firmaUrl!.trim();
        }
        if (d.selloUrl != null && d.selloUrl!.trim().isNotEmpty) {
          selloUrl = d.selloUrl!.trim();
        }
        if (d.logosJson is List && (d.logosJson as List).isNotEmpty) {
          logos = (d.logosJson as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (d.membreteConfig is Map) {
          membrete = Map<String, dynamic>.from(d.membreteConfig as Map);
        }
      }
    } catch (e) {
      debugPrint('Nota cargando branding del médico: $e');
    }

    if ((logoUrl == null || logoUrl.isEmpty) && logos.isNotEmpty) {
      final active = logos.where((l) => l['isActive'] == true).toList();
      logoUrl = (active.isNotEmpty ? active.first['url'] : logos.first['url'])?.toString();
    }
    if (logoUrl != null && logoUrl.isNotEmpty && !logos.any((l) => l['url']?.toString() == logoUrl)) {
      logos.insert(0, {'url': logoUrl, 'uso': 'Recetas e Informes Médicos', 'isActive': true});
    }

    final profile = DoctorBrandingProfile(
      logoUrl: logoUrl,
      logos: logos,
      firmaUrl: firmaUrl,
      selloUrl: selloUrl,
      encabezadoPersonalizado: membrete['encabezado']?.toString(),
      piePersonalizado: membrete['pie']?.toString(),
      telefonoConsultorio: membrete['telefono_consultorio']?.toString(),
      direccionConsultorio: membrete['direccion_consultorio']?.toString(),
      numeroConsultorio: membrete['numero_consultorio']?.toString(),
    );
    _brandingCache[idDoctor] = profile;
    return profile;
  }

  Future<void> saveBranding(
    String idDoctor, {
    String? logoUrl,
    List<Map<String, dynamic>>? logos,
    String? firmaUrl,
    bool clearFirma = false,
    String? selloUrl,
    bool clearSello = false,
    Map<String, dynamic>? membreteConfig,
  }) async {
    if (idDoctor.isEmpty) return;
    final current = await loadBranding(idDoctor);
    final nextLogo = logoUrl ?? current.logoUrl;
    final nextLogos = logos ?? current.logos;
    final nextFirma = clearFirma ? null : (firmaUrl ?? current.firmaUrl);
    final nextSello = clearSello ? null : (selloUrl ?? current.selloUrl);
    final nextMembrete = membreteConfig ??
        {
          if (current.encabezadoPersonalizado != null) 'encabezado': current.encabezadoPersonalizado,
          if (current.piePersonalizado != null) 'pie': current.piePersonalizado,
          if (current.telefonoConsultorio != null) 'telefono_consultorio': current.telefonoConsultorio,
          if (current.direccionConsultorio != null) 'direccion_consultorio': current.direccionConsultorio,
          if (current.numeroConsultorio != null) 'numero_consultorio': current.numeroConsultorio,
        };

    final payload = <String, dynamic>{
      'logo_url': nextLogo,
      'logos_json': nextLogos,
      'firma_url': nextFirma,
      'sello_url': nextSello,
      'membrete_config': nextMembrete,
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_brandingPrefKey(idDoctor), jsonEncode(payload));
      await prefs.setString('prontudoc_doctor_logos_$idDoctor', jsonEncode(nextLogos));
    } catch (_) {}

    try {
      await DoctoresTable().update(
        data: payload,
        matchingRows: (q) => q.eq('id', idDoctor),
      );
    } catch (e) {
      debugPrint('Error sincronizando identidad médica en Supabase: $e');
    }

    _brandingCache.remove(idDoctor);
  }

  void invalidateCache(String idDoctor) {
    _templateCache.remove(idDoctor);
    _brandingCache.remove(idDoctor);
  }
}
