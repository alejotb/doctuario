import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';
import 'ai_clinical_summary_service.dart';

/// Servicio centralizado de Inteligencia Artificial médica con Google Gemini (Auto-actualizable).
///
/// Implementa la arquitectura Bring Your Own Key (BYOK) y descubrimiento dinámico de modelos:
/// 1. Consulta `GET /v1beta/models` (cacheado por sesión) para seleccionar automáticamente
///    la versión más reciente y activa de Google Gemini disponible para la clave del médico.
/// 2. Hace cascada automática ante errores 404/429/503 hacia el siguiente modelo disponible.
/// 3. Garantiza aislamiento de datos y cuota gratuita independiente por doctor.
class GeminiAiService {
  GeminiAiService._();

  static GeminiAiService? _instance;
  static GeminiAiService get instance => _instance ??= GeminiAiService._();

  /// Lista de respaldo priorizada (modelos activos más recientes primero; sin 2.0/2.5/3.7/4-argon retirados)
  static const List<String> fallbackModels = [
    'gemini-4-neon',
    'gemini-4-hydrogen',
    'gemini-4-carbon',
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
  ];

  /// Alias retrocompatible
  static List<String> get candidateModels => fallbackModels;

  /// Nombre del modelo activo actualmente (o el prioritario por defecto)
  static String get modelName => instance.activeModel;

  static const String _apiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const String _kPrefsKeyPrefix = 'prontudoc_gemini_api_key_';

  String? _cachedKey;
  bool _isInitialized = false;
  List<String>? _discoveredModels;
  String? _discoveredForKey;
  DateTime? _discoveredAt;
  String? _lastActiveModel;

  /// Modelo real más reciente detectado/usado en esta sesión.
  String get activeModel => _lastActiveModel ?? fallbackModels.first;

  /// Etiqueta legible para mostrar en la interfaz de usuario.
  String get activeModelDisplay => _lastActiveModel != null
      ? 'Google Gemini ($_lastActiveModel)'
      : 'Google Gemini IA (Auto-actualizable)';

  /// Obtiene el identificador del doctor activo
  String get _currentDoctorId {
    final uid = SupaFlow.client.auth.currentUser?.id ?? currentUserUid;
    return uid.isNotEmpty ? uid : 'default_doctor';
  }

  /// Clave de almacenamiento en SharedPreferences para el doctor actual
  String get _storageKey => '$_kPrefsKeyPrefix$_currentDoctorId';

  /// Ofuscación ligera para evitar almacenamiento de claves en texto plano en disco
  String _obfuscate(String plain) => base64Encode(utf8.encode(plain));
  String _deobfuscate(String encoded) {
    try {
      return utf8.decode(base64Decode(encoded));
    } catch (_) {
      return encoded; // Fallback compatible si la clave previa estaba en texto plano
    }
  }

  /// Inicializa el servicio cargando la clave del doctor activo de forma segura
  Future<void> init() async {
    if (_isInitialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_storageKey);
      if (stored != null && stored.trim().isNotEmpty) {
        _cachedKey = _deobfuscate(stored.trim());
      } else {
        const envKey = String.fromEnvironment('GEMINI_API_KEY');
        if (envKey.isNotEmpty) {
          _cachedKey = envKey;
        }
      }
      _isInitialized = true;
    } catch (e) {
      debugPrint('Error inicializando GeminiAiService: $e');
    }
  }

  /// Retorna si el doctor tiene una clave configurada
  bool get hasKey => _cachedKey != null && _cachedKey!.trim().isNotEmpty;
  bool get isConfigured => hasKey;

  /// Retorna la clave actual en memoria
  String? get currentKey => _cachedKey;

  /// Guarda una nueva clave de API para el doctor actual con ofuscación local
  Future<void> saveApiKey(String key) async {
    final cleaned = key.trim();
    final prefs = await SharedPreferences.getInstance();
    _discoveredModels = null;
    _discoveredForKey = null;
    _discoveredAt = null;
    _lastActiveModel = null;
    if (cleaned.isEmpty) {
      await prefs.remove(_storageKey);
      _cachedKey = null;
    } else {
      await prefs.setString(_storageKey, _obfuscate(cleaned));
      _cachedKey = cleaned;
    }
    _isInitialized = true;
  }

  /// Elimina la clave de API configurada
  Future<void> removeApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    _cachedKey = null;
    _discoveredModels = null;
    _discoveredForKey = null;
    _discoveredAt = null;
    _lastActiveModel = null;
  }

  static bool _esModeloTextoValido(String id) {
    final lower = id.toLowerCase();
    if (!lower.startsWith('gemini-')) return false;
    const excluidos = [
      '-tts',
      '-image',
      'imagen',
      'embedding',
      'transcribe',
      'nano-banana',
      'veo',
      'aqa',
      'audio',
      'live',
      'robotics',
      'computer-use',
      'deep-research',
      '-vision',
      'gemini-1.',
      'gemini-2.0',
      'gemini-2.5',
      'gemini-3.7',
      'gemini-4-argon',
    ];
    for (final term in excluidos) {
      if (lower.contains(term)) return false;
    }
    return true;
  }

  /// Puntaje de prioridad para ordenar dinámicamente del modelo más reciente y óptimo al respaldo.
  static int _puntuarModelo(String id) {
    final lower = id.toLowerCase();
    int score = 0;

    // 1. Versión mayor y menor (ej: gemini-5 -> 50000, gemini-4 -> 40000, gemini-3.8 -> 38000)
    final verMatch = RegExp(r'^gemini-(\d+)(?:\.(\d+))?').firstMatch(lower);
    if (verMatch != null) {
      final major = int.tryParse(verMatch.group(1) ?? '0') ?? 0;
      final minor = int.tryParse(verMatch.group(2) ?? '0') ?? 0;
      score += major * 10000 + minor * 1000;
    }

    // 2. Familia / tier dentro de la misma generación
    if (lower.contains('neon')) {
      score += 500;
    } else if (lower.contains('hydrogen')) {
      score += 450;
    } else if (lower.contains('carbon')) {
      score += 400;
    } else if (lower.contains('flash') && !lower.contains('lite')) {
      score += 350;
    } else if (lower.contains('flash-lite') || lower.contains('lite')) {
      score += 250;
    } else if (lower.contains('pro')) {
      score += 200;
    }

    // 3. Preferir alias estables sobre snapshots fechados o experimentales de la misma versión
    if (lower.contains('-exp') || lower.contains('experimental')) {
      score -= 80;
    }
    if (lower.contains('-preview')) {
      score -= 30;
    }
    if (RegExp(r'-\d{3,}$').hasMatch(lower) || RegExp(r'-\d{2}-\d{2}$').hasMatch(lower)) {
      score -= 20;
    }

    return score;
  }

  /// Consulta dinámicamente `GET /v1beta/models` para descubrir los modelos activos más nuevos
  /// disponibles para esta clave, cacheado en memoria durante la sesión (hasta 6 horas).
  Future<List<String>> _obtenerModelosDisponibles(
    String key, {
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _discoveredModels != null &&
        _discoveredForKey == key &&
        _discoveredAt != null &&
        now.difference(_discoveredAt!).inHours < 6) {
      return _discoveredModels!;
    }

    final discovered = <String>[];
    try {
      final url = Uri.parse('$_apiBaseUrl?pageSize=100');
      final res = await http.get(
        url,
        headers: {'x-goog-api-key': key},
      );
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final rawModels = decoded['models'];
        if (rawModels is List) {
          for (final item in rawModels) {
            if (item is! Map) continue;
            final methods = item['supportedGenerationMethods'];
            if (methods is! List || !methods.contains('generateContent')) {
              continue;
            }
            final rawName = item['name']?.toString() ?? '';
            final id = rawName.startsWith('models/')
                ? rawName.substring('models/'.length)
                : rawName;
            if (id.isNotEmpty && _esModeloTextoValido(id)) {
              discovered.add(id);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Nota auto-descubriendo modelos Gemini: $e');
    }

    discovered.sort((a, b) => _puntuarModelo(b).compareTo(_puntuarModelo(a)));

    // Combinar descubiertos + respaldos conocidos sin duplicados
    final merged = <String>[];
    final seen = <String>{};
    for (final m in [...discovered, ...fallbackModels]) {
      if (seen.add(m)) {
        merged.add(m);
      }
    }

    _discoveredModels = merged;
    _discoveredForKey = key;
    _discoveredAt = now;
    return merged;
  }

  /// Ejecuta una petición POST segura pasando la API Key en el encabezado HTTP
  /// ('x-goog-api-key') y descendiendo automáticamente al siguiente modelo si hay 404/429/503.
  Future<http.Response> _postWithFallback(
    String key,
    Map<String, dynamic> payload, {
    bool forceRefreshModels = false,
  }) async {
    final models = await _obtenerModelosDisponibles(
      key,
      forceRefresh: forceRefreshModels,
    );
    final candidates = models.take(8).toList();
    http.Response? lastResponse;
    Object? lastError;

    for (final model in candidates) {
      final url = Uri.parse('$_apiBaseUrl/$model:generateContent');
      try {
        final res = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': key,
          },
          body: jsonEncode(payload),
        );
        if (res.statusCode == 200) {
          _lastActiveModel = model;
          return res;
        }
        // Error de autenticación / permiso: no tiene sentido probar otros modelos
        if (res.statusCode == 401 || res.statusCode == 403) {
          return res;
        }
        // Cascada automática en 404 (modelo retirado/inexistente), 429 (cuota), 503 (saturado)
        if (res.statusCode == 404 || res.statusCode == 429 || res.statusCode == 503) {
          debugPrint('GeminiAiService: Modelo $model respondió ${res.statusCode}, probando siguiente...');
          lastResponse = res;
          continue;
        }
        return res;
      } catch (e) {
        lastError = e;
      }
    }

    if (lastResponse != null) return lastResponse;
    throw Exception('No se pudo conectar con ningún modelo de Gemini: $lastError');
  }

  /// Valida una clave detectando automáticamente el modelo más reciente disponible
  Future<Map<String, dynamic>> validateApiKey(String testKey) async {
    final key = testKey.trim();
    if (key.isEmpty) {
      return {'valid': false, 'message': 'La clave de API no puede estar vacía.'};
    }

    final payload = {
      'contents': [
        {
          'parts': [
            {'text': 'Ping de verificación para Doctuario. Responde únicamente "OK".'}
          ]
        }
      ],
      'generationConfig': {
        'maxOutputTokens': 10,
        'temperature': 0.0,
      }
    };

    try {
      final res = await _postWithFallback(
        key,
        payload,
        forceRefreshModels: true,
      );

      if (res.statusCode == 200) {
        final modeloUsado = _lastActiveModel ?? fallbackModels.first;
        return {
          'valid': true,
          'model': modeloUsado,
          'message': 'Conexión exitosa usando $modeloUsado (auto-actualizable).',
        };
      }

      final errorBody = jsonDecode(res.body);
      final errorMsg = errorBody['error']?['message'] ?? 'Error de autenticación (${res.statusCode})';
      return {
        'valid': false,
        'message': 'Google rechazó la clave: $errorMsg',
      };
    } catch (e) {
      return {
        'valid': false,
        'message': 'Error de conexión a la red: $e',
      };
    }
  }

  /// Envía un texto clínico desestructurado a Gemini para extraer
  /// una ficha de paciente con esquema estructurado JSON.
  Future<Map<String, dynamic>> extractPatientFromText(String documentText) async {
    if (!hasKey) {
      throw Exception(
        'No se ha configurado la clave de Google Gemini en el perfil del doctor.',
      );
    }

    final key = _cachedKey!;

    const systemPrompt = '''
Eres un asistente médico experto de Doctuario. Analiza el siguiente documento clínico o ficha médica y extrae los datos del paciente en formato JSON estricto.
Esquema de campos requerido:
{
  "nombre": "Nombre completo del paciente o null si no existe",
  "cedula": "Cédula, DNI o número de identificación o null",
  "telefono": "Teléfono de contacto o null",
  "email": "Correo electrónico o null",
  "fecha_nacimiento": "YYYY-MM-DD o null si no se conoce",
  "sexo": "M o F o null",
  "tipo_sangre": "Ejemplo O+, A+ o null",
  "antecedentes": "Antecedentes médicos relevantes, alergias, cirugías o null",
  "diagnostico_inicial": "Motivo de consulta o diagnóstico registrado o null"
}
Si un dato no está en el documento, usa null. Devuelve ÚNICAMENTE el JSON sin bloques markdown ni explicaciones adicionales.
''';

    final safeText = documentText.length > 8000
        ? documentText.substring(0, 8000)
        : documentText;

    final payload = {
      'contents': [
        {
          'parts': [
            {'text': '$systemPrompt\n\nDocumento clínico a procesar:\n$safeText'}
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.1,
        'maxOutputTokens': 1024,
      }
    };

    final res = await _postWithFallback(key, payload);

    if (res.statusCode != 200) {
      final body = jsonDecode(res.body);
      final msg = body['error']?['message'] ?? 'Código de error ${res.statusCode}';
      throw Exception('Fallo en Google Gemini: $msg');
    }

    final data = jsonDecode(res.body);
    final textResponse =
        data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '{}';

    try {
      final parsed = jsonDecode(textResponse);
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }
      return {};
    } catch (e) {
      debugPrint('Error parseando JSON devuelto por Gemini: $e');
      return {};
    }
  }

  /// Método general para ejecutar cualquier prompt con el modelo Gemini más reciente disponible
  /// (usado en resúmenes de historias clínicas, recetas o sugerencias médicas).
  Future<String> executePrompt({
    required String prompt,
    double temperature = 0.2,
    int? maxTokens = 600,
  }) async {
    if (!hasKey) {
      throw Exception('Debes configurar tu Gemini API Key en el Perfil.');
    }

    // Proteger contra prompts excesivamente largos que quemen cuota
    final safePrompt = prompt.length > 8000 ? prompt.substring(0, 8000) : prompt;

    final key = _cachedKey!;
    final payload = {
      'contents': [
        {
          'parts': [
            {'text': safePrompt}
          ]
        }
      ],
      'generationConfig': {
        'temperature': temperature,
        'maxOutputTokens': maxTokens ?? 600,
      }
    };

    final res = await _postWithFallback(key, payload);

    if (res.statusCode != 200) {
      final body = jsonDecode(res.body);
      final msg = body['error']?['message'] ?? 'Error ${res.statusCode}';
      throw Exception('Error llamando a Google Gemini: $msg');
    }

    final data = jsonDecode(res.body);
    final text =
        data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '';
    return text.toString().trim();
  }

  /// Helper expuesto para pruebas unitarias de filtrado de modelos Gemini.
  @visibleForTesting
  static bool esModeloTextoValido(String id) => _esModeloTextoValido(id);

  /// Helper expuesto para pruebas unitarias de ranking de modelos Gemini.
  @visibleForTesting
  static int puntuarModelo(String id) => _puntuarModelo(id);

  /// Genera un resumen clínico estructurado a partir del motivo, examen y diagnóstico
  /// anonimizando automáticamente cualquier identificador personal antes de enviar a IA.
  Future<String?> generateClinicalSummary({
    required String sintomas,
    required String diagnostico,
    String? examen,
    String? patientName,
    String? patientCedula,
    String? patientPhone,
    String? patientEmail,
  }) async {
    if (!hasKey) return null;
    final safeSintomas = AiClinicalSummaryService.anonymizeClinicalText(
      sintomas,
      patientName: patientName,
      patientCedula: patientCedula,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
    );
    final safeDiag = AiClinicalSummaryService.anonymizeClinicalText(
      diagnostico,
      patientName: patientName,
      patientCedula: patientCedula,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
    );
    final safeExamen = examen == null
        ? 'Sin observaciones adicionales'
        : AiClinicalSummaryService.anonymizeClinicalText(
            examen,
            patientName: patientName,
            patientCedula: patientCedula,
            patientPhone: patientPhone,
            patientEmail: patientEmail,
          );

    final prompt = '''
Eres un asistente médico redactando una nota clínica para el doctor en Doctuario.
Datos anonimizados de la consulta:
- Motivo / Síntomas: $safeSintomas
- Diagnóstico: $safeDiag
- Examen / Paraclínicos: $safeExamen

Redacta un resumen clínico objetivo, profesional y conciso en un párrafo para la ficha médica o receta. Sin introducciones ni saludos, ni datos personales identificables.
''';
    try {
      return await executePrompt(prompt: prompt, temperature: 0.2, maxTokens: 400);
    } catch (e) {
      debugPrint('Error generando resumen clínico: $e');
      return null;
    }
  }

  /// Sugiere una pauta de prescripción médica con fármacos y duración
  /// anonimizando previamente los textos clínicos.
  Future<Map<String, String>?> suggestPrescription({
    required String diagnostico,
    required String sintomas,
    String? patientName,
    String? patientCedula,
    String? patientPhone,
    String? patientEmail,
  }) async {
    if (!hasKey) return null;
    final safeDiag = AiClinicalSummaryService.anonymizeClinicalText(
      diagnostico,
      patientName: patientName,
      patientCedula: patientCedula,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
    );
    final safeSintomas = AiClinicalSummaryService.anonymizeClinicalText(
      sintomas,
      patientName: patientName,
      patientCedula: patientCedula,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
    );
    final prompt = '''
Eres un asistente médico. Con base en:
- Diagnóstico: $safeDiag
- Síntomas: $safeSintomas

Sugiere una pauta de tratamiento estándar habitual. Devuelve ÚNICAMENTE un JSON estricto con:
{
  "medicamentos": "Fármaco, dosis y frecuencia",
  "duracion": "Tiempo sugerido (ej: 7 días)",
  "indicaciones": "Pautas adicionales de cuidado"
}
''';
    try {
      final text = await executePrompt(prompt: prompt, temperature: 0.1, maxTokens: 350);
      final clean = text.replaceAll('```json', '').replaceAll('```', '').trim();
      final decoded = jsonDecode(clean);
      if (decoded is Map) {
        return {
          'medicamentos': decoded['medicamentos']?.toString() ?? '',
          'duracion': decoded['duracion']?.toString() ?? '',
          'indicaciones': decoded['indicaciones']?.toString() ?? '',
        };
      }
    } catch (e) {
      debugPrint('Error sugiriendo prescripción con Gemini: $e');
    }
    return null;
  }

  /// Resume en 2 líneas clave el historial de consultas previas de un paciente
  /// eliminando cualquier identificador personal antes de consultar la IA.
  Future<String?> summarizePatientHistory(
    List<HistoriasClinicasRow> historias, {
    String? patientName,
    String? patientCedula,
    String? patientPhone,
    String? patientEmail,
  }) async {
    if (!hasKey || historias.isEmpty) return null;
    final buffer = StringBuffer();
    for (final h in historias.take(4)) {
      buffer.writeln('- Consulta: Dx: ${h.diagnostico ?? 'N/A'}, Síntomas: ${h.sintomas ?? 'N/A'}, Tto: ${h.tratamiento ?? 'N/A'}');
    }
    final safeHistory = AiClinicalSummaryService.anonymizeClinicalText(
      buffer.toString(),
      patientName: patientName,
      patientCedula: patientCedula,
      patientPhone: patientPhone,
      patientEmail: patientEmail,
    );
    final prompt = '''
Eres un asistente médico clínico. A partir del historial anonimizado de consultas previas de este paciente:
$safeHistory

Genera un resumen evolutivo clave (máximo 2 a 3 líneas) sintetizando antecedentes relevantes y evolución del tratamiento. Sé conciso y directo.
''';
    try {
      return await executePrompt(prompt: prompt, temperature: 0.2, maxTokens: 250);
    } catch (e) {
      debugPrint('Error resumiendo historial clínico: $e');
      return null;
    }
  }
}
