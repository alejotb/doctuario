import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '/backend/supabase/supabase.dart';

/// Servicio de utilidades de seguridad y recuperación de acceso para Doctuario.
///
/// La gestión de contraseñas y recuperación de cuentas se delega exclusivamente
/// al sistema nativo de Supabase Auth (sin almacenar contraseñas reversibles
/// ni claves criptográficas maestras en el cliente).
class SecurityVaultService {
  SecurityVaultService._();

  static SecurityVaultService? _instance;
  static SecurityVaultService get instance =>
      _instance ??= SecurityVaultService._();

  /// Envía un enlace seguro de restablecimiento de contraseña mediante Supabase Auth.
  Future<({bool ok, String mensaje})> enviarEnlaceRestablecimiento(
    String email, {
    bool isEs = true,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      return (
        ok: false,
        mensaje: isEs
            ? 'El correo del usuario no es válido.'
            : 'The user email address is not valid.',
      );
    }

    try {
      final redirectUrl = (kIsWeb &&
              Uri.base.origin.isNotEmpty &&
              !Uri.base.origin.contains('localhost'))
          ? '${Uri.base.origin}/login1'
          : 'https://doctuario.com/login1';

      await SupaFlow.client.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: redirectUrl,
      );
      return (
        ok: true,
        mensaje: isEs
            ? 'Enlace de restablecimiento enviado a $cleanEmail.'
            : 'Password reset link sent to $cleanEmail.',
      );
    } catch (e) {
      debugPrint('SecurityVaultService: Error enviando resetPasswordForEmail: $e');
      return (
        ok: false,
        mensaje: isEs
            ? 'No se pudo enviar el enlace de recuperación: $e'
            : 'Could not send password recovery link: $e',
      );
    }
  }

  /// Elimina cualquier respaldo legacy de credenciales en almacenamiento local.
  Future<void> limpiarRespaldosLegacy() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith('admin_vault_doctor_'))
          .toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (e) {
      debugPrint('SecurityVaultService: Error limpiando respaldos legacy: $e');
    }
  }

  /// Evalúa la fortaleza y entropía de una contraseña dada.
  Map<String, dynamic> evaluarFortalezaContrasena(String password) {
    final clean = password.trim();
    if (clean.isEmpty) {
      return {'puntuacion': 0, 'etiqueta': 'Vacía', 'esSegura': false};
    }

    int score = 0;
    if (clean.length >= 8) score += 1;
    if (clean.length >= 12) score += 1;
    if (RegExp(r'[a-z]').hasMatch(clean)) score += 1;
    if (RegExp(r'[A-Z]').hasMatch(clean)) score += 1;
    if (RegExp(r'[0-9]').hasMatch(clean)) score += 1;
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(clean)) score += 1;

    String etiqueta;
    bool esSegura = false;
    if (score <= 2) {
      etiqueta = 'Débil';
    } else if (score <= 4) {
      etiqueta = 'Aceptable';
      esSegura = clean.length >= 8;
    } else {
      etiqueta = 'Fuerte';
      esSegura = true;
    }

    return {
      'puntuacion': score,
      'etiqueta': etiqueta,
      'esSegura': esSegura,
    };
  }
}
