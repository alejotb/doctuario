import 'package:flutter/foundation.dart';
import '/backend/supabase/supabase.dart';

/// Estado actual de la Autenticación de Doble Factor (2FA / TOTP) del usuario.
class MfaAccountStatus {
  final bool isEnabled;
  final bool needsVerification;
  final String? verifiedFactorId;
  final String? friendlyName;
  final AuthenticatorAssuranceLevels? currentLevel;
  final AuthenticatorAssuranceLevels? nextLevel;

  const MfaAccountStatus({
    required this.isEnabled,
    required this.needsVerification,
    this.verifiedFactorId,
    this.friendlyName,
    this.currentLevel,
    this.nextLevel,
  });

  static const MfaAccountStatus empty = MfaAccountStatus(
    isEnabled: false,
    needsVerification: false,
  );
}

/// Servicio central para gestionar 2FA (TOTP con Google Authenticator, Authy, 1Password, etc.)
/// directamente sobre Supabase Auth MFA nativo.
class MfaSecurityService {
  MfaSecurityService._();
  static final MfaSecurityService instance = MfaSecurityService._();

  GoTrueClient get _auth => SupaFlow.client.auth;

  /// Verifica sincrónicamente si la sesión actual requiere superar el desafío 2FA (aal1 -> aal2).
  bool needsMfaChallengeSync() {
    try {
      if (_auth.currentSession == null) return false;
      final aal = _auth.mfa.getAuthenticatorAssuranceLevel();
      return aal.currentLevel == AuthenticatorAssuranceLevels.aal1 &&
          aal.nextLevel == AuthenticatorAssuranceLevels.aal2;
    } catch (e) {
      debugPrint('MfaSecurityService.needsMfaChallengeSync error: $e');
      return false;
    }
  }

  /// Consulta el estado real de los factores TOTP verificados y el nivel AAL del usuario.
  Future<MfaAccountStatus> getStatus() async {
    try {
      if (_auth.currentSession == null) return MfaAccountStatus.empty;
      final factorsResp = await _auth.mfa.listFactors();
      final aal = _auth.mfa.getAuthenticatorAssuranceLevel();
      final verifiedTotp = factorsResp.totp;
      final hasVerified = verifiedTotp.isNotEmpty;
      final needsVerify =
          aal.currentLevel == AuthenticatorAssuranceLevels.aal1 &&
              (aal.nextLevel == AuthenticatorAssuranceLevels.aal2 || hasVerified);

      return MfaAccountStatus(
        isEnabled: hasVerified,
        needsVerification: needsVerify,
        verifiedFactorId: hasVerified ? verifiedTotp.first.id : null,
        friendlyName: hasVerified ? verifiedTotp.first.friendlyName : null,
        currentLevel: aal.currentLevel,
        nextLevel: aal.nextLevel,
      );
    } catch (e) {
      debugPrint('MfaSecurityService.getStatus error: $e');
      return MfaAccountStatus.empty;
    }
  }

  /// Inicia el enrolamiento de un nuevo factor TOTP.
  /// Limpia factores previos no verificados para evitar colisiones de nombre en GoTrue.
  Future<AuthMFAEnrollResponse> startTotpEnrollment({
    String issuer = 'Doctuario',
    String friendlyName = 'Doctuario 2FA',
  }) async {
    try {
      final factorsResp = await _auth.mfa.listFactors();
      for (final f in factorsResp.all) {
        if (f.status == FactorStatus.unverified) {
          try {
            await _auth.mfa.unenroll(f.id);
          } catch (_) {}
        }
      }
    } catch (_) {}

    return _auth.mfa.enroll(
      factorType: FactorType.totp,
      issuer: issuer,
      friendlyName: friendlyName,
    );
  }

  /// Confirma la activación del factor TOTP validando el código de 6 dígitos generado por la app.
  Future<void> verifyEnrollment({
    required String factorId,
    required String code,
  }) async {
    final cleanCode = code.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanCode.length != 6) {
      throw const AuthException('Ingresa el código de 6 dígitos de tu app autenticadora.');
    }
    await _auth.mfa.challengeAndVerify(
      factorId: factorId,
      code: cleanCode,
    );
  }

  /// Verifica el código TOTP de 6 dígitos durante el inicio de sesión y promueve la sesión a AAL2.
  Future<void> verifyLoginChallenge({required String code}) async {
    final cleanCode = code.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanCode.length != 6) {
      throw const AuthException('El código de verificación debe tener 6 dígitos.');
    }
    final factorsResp = await _auth.mfa.listFactors();
    if (factorsResp.totp.isEmpty) {
      return;
    }
    final factorId = factorsResp.totp.first.id;
    await _auth.mfa.challengeAndVerify(
      factorId: factorId,
      code: cleanCode,
    );
  }

  /// Desactiva el factor TOTP verificado.
  /// Supabase exige nivel AAL2 para desactivar un factor verificado, por lo que
  /// primero verificamos el código actual de 6 dígitos antes de ejecutar unenroll().
  Future<void> disableTotp({
    required String factorId,
    required String verificationCode,
  }) async {
    final cleanCode = verificationCode.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanCode.length != 6) {
      throw const AuthException('Ingresa tu código actual de 6 dígitos para confirmar.');
    }
    await _auth.mfa.challengeAndVerify(
      factorId: factorId,
      code: cleanCode,
    );
    await _auth.mfa.unenroll(factorId);
  }

  /// Formatea la clave secreta Base32 en grupos de 4 caracteres para facilitar escritura manual.
  static String formatSecretForDisplay(String rawSecret) {
    final clean = rawSecret.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final buf = StringBuffer();
    for (int i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(clean[i]);
    }
    return buf.toString();
  }
}
