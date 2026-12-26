import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import '/backend/supabase/supabase.dart';

/// Modelo de enlace compartido seguro para un examen médico.
class SharedExamLink {
  final String id;
  final String idExamen;
  final String idPaciente;
  final String creadoPor;
  final String token;
  final bool hasPin;
  final int maxAperturas;
  final int aperturasActuales;
  final int intentosPinFallidos;
  final DateTime expiraEn;
  final bool revocado;
  final DateTime? revocadoEn;
  final String? etiquetaDestinatario;
  final DateTime createdAt;

  const SharedExamLink({
    required this.id,
    required this.idExamen,
    required this.idPaciente,
    required this.creadoPor,
    required this.token,
    required this.hasPin,
    required this.maxAperturas,
    required this.aperturasActuales,
    required this.intentosPinFallidos,
    required this.expiraEn,
    required this.revocado,
    this.revocadoEn,
    this.etiquetaDestinatario,
    required this.createdAt,
  });

  factory SharedExamLink.fromMap(Map<String, dynamic> map) {
    final pinHash = map['pin_hash']?.toString();
    return SharedExamLink(
      id: map['id']?.toString() ?? '',
      idExamen: map['id_examen']?.toString() ?? '',
      idPaciente: map['id_paciente']?.toString() ?? '',
      creadoPor: map['creado_por']?.toString() ?? '',
      token: map['token']?.toString() ?? '',
      hasPin: pinHash != null && pinHash.isNotEmpty,
      maxAperturas: (map['max_aperturas'] as num?)?.toInt() ?? 3,
      aperturasActuales: (map['aperturas_actuales'] as num?)?.toInt() ?? 0,
      intentosPinFallidos: (map['intentos_pin_fallidos'] as num?)?.toInt() ?? 0,
      expiraEn: DateTime.tryParse(map['expira_en']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      revocado: map['revocado'] == true,
      revocadoEn: map['revocado_en'] != null
          ? DateTime.tryParse(map['revocado_en'].toString())
          : null,
      etiquetaDestinatario: map['etiqueta_destinatario']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  String get estadoCalculado {
    if (revocado) return 'revocado';
    if (DateTime.now().toUtc().isAfter(expiraEn.toUtc())) return 'expirado';
    if (intentosPinFallidos >= 5) return 'bloqueado_pin';
    if (aperturasActuales >= maxAperturas) return 'agotado';
    return 'activo';
  }

  bool get estaActivo => estadoCalculado == 'activo';

  String buildShareUrl({String? customOrigin}) {
    String origin = customOrigin ?? 'https://doctuario.com';
    if (customOrigin == null && kIsWeb) {
      final base = Uri.base.origin;
      if (base.isNotEmpty && base.startsWith('http')) {
        origin = base;
      }
    }
    return '$origin/examen-compartido?token=$token';
  }
}

/// Evento de bitácora de auditoría para un enlace compartido.
class SharedExamAuditEvent {
  final String id;
  final String idEnlace;
  final String evento;
  final String? ipHash;
  final String? userAgent;
  final String? detalle;
  final DateTime createdAt;

  const SharedExamAuditEvent({
    required this.id,
    required this.idEnlace,
    required this.evento,
    this.ipHash,
    this.userAgent,
    this.detalle,
    required this.createdAt,
  });

  factory SharedExamAuditEvent.fromMap(Map<String, dynamic> map) {
    return SharedExamAuditEvent(
      id: map['id']?.toString() ?? '',
      idEnlace: map['id_enlace']?.toString() ?? '',
      evento: map['evento']?.toString() ?? '',
      ipHash: map['ip_hash']?.toString(),
      userAgent: map['user_agent']?.toString(),
      detalle: map['detalle']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Resultado de inspeccionar o desbloquear un enlace público de examen.
class SharedExamAccessResult {
  final String status; // active, unlocked, revoked, expired, exhausted, pin_locked, invalid_pin, pin_required, not_found, error
  final bool requiresPin;
  final String tituloExamen;
  final String tipoExamen;
  final String? formato;
  final String? fechaEstudio;
  final DateTime? expiraEn;
  final int aperturasActuales;
  final int maxAperturas;
  final String? etiquetaDestinatario;
  final String? signedUrl;
  final String? hallazgos;
  final int? intentosRestantes;
  final String? errorMessage;

  const SharedExamAccessResult({
    required this.status,
    required this.requiresPin,
    required this.tituloExamen,
    required this.tipoExamen,
    this.formato,
    this.fechaEstudio,
    this.expiraEn,
    this.aperturasActuales = 0,
    this.maxAperturas = 0,
    this.etiquetaDestinatario,
    this.signedUrl,
    this.hallazgos,
    this.intentosRestantes,
    this.errorMessage,
  });

  factory SharedExamAccessResult.fromMap(Map<String, dynamic> map) {
    return SharedExamAccessResult(
      status: map['status']?.toString() ?? 'error',
      requiresPin: map['requires_pin'] == true,
      tituloExamen: map['titulo_examen']?.toString() ?? 'Estudio clínico',
      tipoExamen: map['tipo_examen']?.toString() ?? 'General',
      formato: map['formato']?.toString(),
      fechaEstudio: map['fecha_estudio']?.toString(),
      expiraEn: map['expira_en'] != null
          ? DateTime.tryParse(map['expira_en'].toString())
          : null,
      aperturasActuales: (map['aperturas_actuales'] as num?)?.toInt() ?? 0,
      maxAperturas: (map['max_aperturas'] as num?)?.toInt() ?? 0,
      etiquetaDestinatario: map['etiqueta_destinatario']?.toString(),
      signedUrl: map['signed_url']?.toString(),
      hallazgos: map['hallazgos']?.toString(),
      intentosRestantes: (map['intentos_restantes'] as num?)?.toInt(),
      errorMessage: map['error']?.toString(),
    );
  }
}

/// Servicio para crear, auditar, revocar y desbloquear enlaces seguros a exámenes médicos
/// con PIN opcional (SHA-256 salted), límite de aperturas y expiración controlada.
class SharedExamLinkService {
  SharedExamLinkService._();
  static final SharedExamLinkService instance = SharedExamLinkService._();

  static const String _chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Genera un token criptográficamente seguro de 36 caracteres URL-safe.
  static String generateSecureToken({int length = 36}) {
    final rng = Random.secure();
    return List.generate(length, (_) => _chars[rng.nextInt(_chars.length)])
        .join();
  }

  /// Genera un PIN numérico aleatorio de 4 a 6 dígitos usando Random.secure().
  static String generateRandomPin({int digits = 4}) {
    final rng = Random.secure();
    final safeLen = digits.clamp(4, 6);
    return List.generate(safeLen, (_) => rng.nextInt(10).toString()).join();
  }

  /// Calcula SHA-256 hex de `salt:pin` (compatible con la Edge Function `access-shared-exam`).
  static String hashPin(String salt, String pin) {
    final bytes = utf8.encode('$salt:${pin.trim()}');
    return sha256.convert(bytes).toString();
  }

  /// Crea un enlace compartido seguro con vigencia, límite de aperturas y PIN opcional.
  Future<SharedExamLink> crearEnlaceSeguro({
    required String idExamen,
    required String idPaciente,
    required int duracionHoras,
    required int maxAperturas,
    String? pinOpcional,
    String? etiquetaDestinatario,
  }) async {
    final uid = SupaFlow.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) {
      throw Exception('Debes iniciar sesión para compartir un examen.');
    }

    final cleanPin = (pinOpcional ?? '').trim();
    if (cleanPin.isNotEmpty &&
        !RegExp(r'^[0-9]{4,6}$').hasMatch(cleanPin)) {
      throw Exception('El PIN debe contener entre 4 y 6 dígitos numéricos.');
    }

    final token = generateSecureToken();
    final pinSalt = cleanPin.isNotEmpty ? generateSecureToken(length: 16) : null;
    final pinHash =
        (cleanPin.isNotEmpty && pinSalt != null) ? hashPin(pinSalt, cleanPin) : null;
    final expiraEn =
        DateTime.now().toUtc().add(Duration(hours: duracionHoras.clamp(1, 24 * 30)));

    final inserted = await SupaFlow.client
        .from('examenes_enlaces_compartidos')
        .insert({
          'id_examen': idExamen,
          'id_paciente': idPaciente,
          'creado_por': uid,
          'token': token,
          'pin_hash': pinHash,
          'pin_salt': pinSalt,
          'max_aperturas': maxAperturas.clamp(1, 50),
          'expira_en': expiraEn.toIso8601String(),
          if (etiquetaDestinatario != null && etiquetaDestinatario.trim().isNotEmpty)
            'etiqueta_destinatario': etiquetaDestinatario.trim(),
        })
        .select()
        .single();

    final link = SharedExamLink.fromMap(Map<String, dynamic>.from(inserted));

    try {
      await SupaFlow.client.from('examenes_enlaces_auditoria').insert({
        'id_enlace': link.id,
        'id_examen': idExamen,
        'evento': 'creado',
        'detalle':
            'Límite: ${link.maxAperturas} aperturas · Vigencia: ${duracionHoras}h${link.hasPin ? " · Protegido con PIN" : ""}',
      });
    } catch (e) {
      debugPrint('Nota insertando auditoría de creación: $e');
    }

    return link;
  }

  /// Lista todos los enlaces creados para un examen médico.
  Future<List<SharedExamLink>> listarEnlacesDeExamen(String idExamen) async {
    final rows = await SupaFlow.client
        .from('examenes_enlaces_compartidos')
        .select()
        .eq('id_examen', idExamen)
        .order('created_at', ascending: false);

    return (rows as List)
        .map((r) => SharedExamLink.fromMap(Map<String, dynamic>.from(r)))
        .toList();
  }

  /// Obtiene la bitácora de auditoría de un enlace específico.
  Future<List<SharedExamAuditEvent>> listarAuditoriaDeEnlace(
      String idEnlace) async {
    final rows = await SupaFlow.client
        .from('examenes_enlaces_auditoria')
        .select()
        .eq('id_enlace', idEnlace)
        .order('created_at', ascending: false)
        .limit(50);

    return (rows as List)
        .map((r) => SharedExamAuditEvent.fromMap(Map<String, dynamic>.from(r)))
        .toList();
  }

  /// Revoca instantáneamente un enlace compartido y registra el evento en auditoría.
  Future<void> revocarEnlace({
    required String idEnlace,
    required String idExamen,
  }) async {
    final uid = SupaFlow.client.auth.currentUser?.id;
    await SupaFlow.client.from('examenes_enlaces_compartidos').update({
      'revocado': true,
      'revocado_en': DateTime.now().toUtc().toIso8601String(),
      if (uid != null) 'revocado_por': uid,
    }).eq('id', idEnlace);

    try {
      await SupaFlow.client.from('examenes_enlaces_auditoria').insert({
        'id_enlace': idEnlace,
        'id_examen': idExamen,
        'evento': 'revocado_manual',
        'detalle': 'Revocado instantáneamente por el usuario',
      });
    } catch (e) {
      debugPrint('Nota insertando auditoría de revocación: $e');
    }
  }

  /// Inspecciona el estado de un enlace público sin consumir una apertura.
  Future<SharedExamAccessResult> inspeccionarEnlacePublico(String token) async {
    return _invokeAccessFunction(action: 'inspect', token: token);
  }

  /// Desbloquea un enlace público (validando PIN si aplica) y devuelve la Signed URL efímera.
  Future<SharedExamAccessResult> desbloquearEnlacePublico({
    required String token,
    String? pin,
  }) async {
    return _invokeAccessFunction(action: 'unlock', token: token, pin: pin);
  }

  Future<SharedExamAccessResult> _invokeAccessFunction({
    required String action,
    required String token,
    String? pin,
  }) async {
    try {
      final resp = await SupaFlow.client.functions.invoke(
        'access-shared-exam',
        body: {
          'action': action,
          'token': token,
          if (pin != null && pin.trim().isNotEmpty) 'pin': pin.trim(),
        },
      );
      if (resp.data is Map) {
        return SharedExamAccessResult.fromMap(
          Map<String, dynamic>.from(resp.data as Map),
        );
      }
      return const SharedExamAccessResult(
        status: 'error',
        requiresPin: false,
        tituloExamen: 'Estudio clínico',
        tipoExamen: 'General',
        errorMessage: 'Respuesta inesperada del servidor.',
      );
    } on FunctionException catch (e) {
      if (e.details is Map) {
        return SharedExamAccessResult.fromMap(
          Map<String, dynamic>.from(e.details as Map),
        );
      }
      return SharedExamAccessResult(
        status: e.status == 404 ? 'not_found' : 'error',
        requiresPin: false,
        tituloExamen: 'Estudio clínico',
        tipoExamen: 'General',
        errorMessage: e.status == 404
            ? 'Este enlace no existe o la función de acceso aún no está activada.'
            : 'No se pudo verificar el enlace seguro.',
      );
    } catch (e) {
      return SharedExamAccessResult(
        status: 'error',
        requiresPin: false,
        tituloExamen: 'Estudio clínico',
        tipoExamen: 'General',
        errorMessage: 'Error de conexión al verificar el enlace: $e',
      );
    }
  }
}
