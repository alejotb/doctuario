import 'package:flutter/material.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/auth/supabase_auth/supabase_user_provider.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';

enum LoginIdentifierType { email, phone, cedula }

/// Servicio para validación de identidad (cédula, teléfono, correo) e inicio de sesión
/// multi-identificador seguro contra la Edge Function `login-identifier`.
class IdentifierAuthService {
  IdentifierAuthService._();
  static final IdentifierAuthService instance = IdentifierAuthService._();

  /// Extrae solo dígitos de cualquier cadena.
  static String extractDigits(String raw) =>
      raw.replaceAll(RegExp(r'[^0-9]'), '');

  /// Normaliza una cédula venezolana (ej. "v 20.123.456" -> "V-20123456", "20123456" -> "V-20123456").
  static String normalizeCedula(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    final digits = extractDigits(trimmed);
    if (digits.isEmpty) return '';
    String prefix = 'V';
    if (trimmed.startsWith('E')) {
      prefix = 'E';
    } else if (trimmed.startsWith('P')) {
      prefix = 'P';
    } else if (trimmed.startsWith('J')) {
      prefix = 'J';
    }
    return '$prefix-$digits';
  }

  /// Valida formato mínimo de cédula (entre 5 y 12 dígitos).
  static bool isValidCedula(String raw) {
    final digits = extractDigits(raw);
    return digits.length >= 5 && digits.length <= 12;
  }

  /// Normaliza teléfono a dígitos comparables (ej. "+58 414-1234567" o "04141234567" -> "4141234567").
  static String normalizePhoneDigits(String raw) {
    var digits = extractDigits(raw);
    if (digits.length > 10 && digits.startsWith('58')) {
      digits = digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits;
  }

  /// Valida que un número telefónico tenga al menos 10 dígitos locales/internacionales.
  static bool isValidPhone(String raw) {
    final norm = normalizePhoneDigits(raw);
    return norm.length >= 10 && norm.length <= 15;
  }

  /// Detecta si el texto ingresado en el login corresponde a correo, teléfono o cédula.
  static LoginIdentifierType detectIdentifierType(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('@')) return LoginIdentifierType.email;
    final digits = extractDigits(trimmed);
    final startsPhone = trimmed.startsWith('+') ||
        trimmed.startsWith('04') ||
        trimmed.startsWith('02') ||
        (digits.length >= 10 && !RegExp(r'^[VvEeJjPp]').hasMatch(trimmed));
    if (startsPhone && digits.length >= 10) {
      return LoginIdentifierType.phone;
    }
    return LoginIdentifierType.cedula;
  }

  /// Inicia sesión usando Correo, Cédula o Teléfono + Contraseña.
  /// - Si es correo electrónico: usa el flujo nativo `authManager.signInWithEmail`.
  /// - Si es cédula o teléfono: invoca la Edge Function `login-identifier` que valida
  ///   credenciales en el servidor sin exponer correos electrónicos al navegador.
  Future<BaseAuthUser?> signInWithIdentifier({
    required BuildContext context,
    required String rawIdentifier,
    required String password,
  }) async {
    final isEs = I18nService.instance.isSpanish;
    final identifier = rawIdentifier.trim();

    if (identifier.isEmpty || password.isEmpty) {
      _showError(
        context,
        isEs
            ? 'Ingresa tu correo, cédula o teléfono y tu contraseña.'
            : 'Please enter your email, ID, or phone and your password.',
      );
      return null;
    }

    // 1. Camino nativo directo por correo electrónico
    if (identifier.contains('@')) {
      return authManager.signInWithEmail(context, identifier, password);
    }

    // 2. Camino seguro por Cédula o Teléfono a través de la Edge Function
    try {
      final resp = await SupaFlow.client.functions.invoke(
        'login-identifier',
        body: {
          'identifier': identifier,
          'password': password,
        },
      );

      final data = resp.data;
      if (resp.status == 200 && data is Map && data['refresh_token'] != null) {
        final refreshToken = data['refresh_token'].toString();
        final authResp = await SupaFlow.client.auth.setSession(refreshToken);
        final user = authResp.user ?? SupaFlow.client.auth.currentUser;
        if (user == null) {
          if (context.mounted) {
            _showError(
              context,
              isEs
                  ? 'No se pudo establecer la sesión. Intenta nuevamente.'
                  : 'Could not establish session. Please try again.',
            );
          }
          return null;
        }
        final appUser = MediConnectHealthcareAppSupabaseUser(user);
        currentUser = appUser;
        AppStateNotifier.instance.update(appUser);
        return appUser;
      }

      String errMsg = isEs
          ? 'Credenciales inválidas. Verifica tus datos e intenta de nuevo.'
          : 'Invalid credentials. Please check your details and try again.';
      if (data is Map && data['error'] != null && data['error'].toString().isNotEmpty) {
        errMsg = data['error'].toString();
      }
      if (context.mounted) _showError(context, errMsg);
      return null;
    } on FunctionException catch (e) {
      String msg = isEs
          ? 'Credenciales inválidas. Verifica tu cédula, teléfono o contraseña.'
          : 'Invalid credentials. Please verify your ID, phone, or password.';
      final details = e.details;
      if (details is Map && details['error'] != null) {
        msg = details['error'].toString();
      } else if (e.status == 404) {
        msg = isEs
            ? 'El acceso por cédula/teléfono requiere activar la función "login-identifier" en Supabase. Mientras tanto, ingresa con tu correo electrónico.'
            : 'ID/phone login requires deploying the "login-identifier" function in Supabase. Please sign in with your email.';
      }
      if (context.mounted) _showError(context, msg);
      return null;
    } catch (e) {
      if (context.mounted) {
        _showError(
          context,
          isEs
              ? 'No se pudo conectar para validar tus credenciales. Intenta con tu correo electrónico.'
              : 'Could not validate credentials. Please try with your email.',
        );
      }
      return null;
    }
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFE11D48),
        behavior: SnackBarBehavior.floating,
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}
