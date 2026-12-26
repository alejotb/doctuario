import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/mfa_security_service.dart';

/// Modal bloqueante de desafío 2FA (TOTP) durante el inicio de sesión.
/// Si el usuario cancela, cierra la sesión AAL1 para evitar eludir el segundo factor.
class MfaVerifyDialog extends StatefulWidget {
  const MfaVerifyDialog({super.key});

  /// Retorna `true` si el segundo factor fue verificado correctamente (AAL2).
  /// Retorna `false` si el usuario canceló y se cerró la sesión.
  static Future<bool> requireVerification(BuildContext context) async {
    if (!MfaSecurityService.instance.needsMfaChallengeSync()) {
      final status = await MfaSecurityService.instance.getStatus();
      if (!status.needsVerification) return true;
    }
    if (!context.mounted) return false;

    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const MfaVerifyDialog(),
    );

    if (verified == true) return true;
    await authManager.signOut();
    return false;
  }

  @override
  State<MfaVerifyDialog> createState() => _MfaVerifyDialogState();
}

class _MfaVerifyDialogState extends State<MfaVerifyDialog> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _verifying = false;
  String? _errorMsg;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verificar() async {
    setState(() {
      _verifying = true;
      _errorMsg = null;
    });
    try {
      await MfaSecurityService.instance.verifyLoginChallenge(
        code: _codeCtrl.text,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _verifying = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMsg = I18nService.instance.isSpanish
              ? 'Código inválido o vencido. Revisa tu app autenticadora.'
              : 'Invalid or expired code. Check your authenticator app.';
          _verifying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;

    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: theme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.lock_clock_outlined,
                        color: theme.onPrimaryContainer, size: 26),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isEs ? 'Verificación en dos pasos' : 'Two-step verification',
                  textAlign: TextAlign.center,
                  style: theme.headlineMd,
                ),
                const SizedBox(height: 6),
                Text(
                  isEs
                      ? 'Ingresa el código temporal de 6 dígitos generado por tu app autenticadora.'
                      : 'Enter the 6-digit temporary code from your authenticator app.',
                  textAlign: TextAlign.center,
                  style: theme.bodySm.copyWith(color: theme.secondaryText),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _codeCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onSubmitted: (_) => _verificar(),
                  style: theme.headlineMd.copyWith(
                    letterSpacing: 8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '000000',
                    hintStyle: theme.headlineMd.copyWith(
                      letterSpacing: 8,
                      color: theme.secondaryText.withValues(alpha: 0.4),
                    ),
                    filled: true,
                    fillColor: theme.primaryBackground,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: theme.primary, width: 1.5),
                    ),
                  ),
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorMsg!,
                      textAlign: TextAlign.center,
                      style: theme.bodySm.copyWith(color: theme.onErrorContainer),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _verifying ? null : _verificar,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primary,
                    foregroundColor: theme.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: _verifying
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.onPrimary,
                          ),
                        )
                      : Text(
                          isEs ? 'Verificar e ingresar' : 'Verify & sign in',
                          style: theme.labelLg.copyWith(color: theme.onPrimary),
                        ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _verifying ? null : () => Navigator.of(context).pop(false),
                  child: Text(
                    isEs ? 'Cancelar y cerrar sesión' : 'Cancel & sign out',
                    style: theme.labelMd.copyWith(color: theme.secondaryText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
