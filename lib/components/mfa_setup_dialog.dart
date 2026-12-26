import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/i18n_service.dart';
import '/services/mfa_security_service.dart';
import 'svg_qr_viewer_stub.dart' if (dart.library.html) 'svg_qr_viewer_web.dart';

/// Diálogo interactivo para activar o desactivar la Verificación en Dos Pasos (2FA / TOTP)
/// usando Supabase Auth MFA y apps autenticadoras (Google Authenticator, Authy, 1Password, etc.).
class MfaSetupDialog extends StatefulWidget {
  final MfaAccountStatus initialStatus;

  const MfaSetupDialog({
    super.key,
    required this.initialStatus,
  });

  static Future<bool?> show(
    BuildContext context, {
    required MfaAccountStatus initialStatus,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => MfaSetupDialog(initialStatus: initialStatus),
    );
  }

  @override
  State<MfaSetupDialog> createState() => _MfaSetupDialogState();
}

class _MfaSetupDialogState extends State<MfaSetupDialog> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _loading = false;
  bool _submitting = false;
  String? _errorMsg;
  AuthMFAEnrollResponse? _enrollData;

  @override
  void initState() {
    super.initState();
    if (!widget.initialStatus.isEnabled) {
      _iniciarEnrolamiento();
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _iniciarEnrolamiento() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final resp = await MfaSecurityService.instance.startTotpEnrollment();
      if (mounted) {
        setState(() {
          _enrollData = resp;
          _loading = false;
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'No se pudo iniciar la configuración 2FA: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _confirmarActivacion() async {
    final factorId = _enrollData?.id;
    if (factorId == null || factorId.isEmpty) return;
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    try {
      await MfaSecurityService.instance.verifyEnrollment(
        factorId: factorId,
        code: _codeCtrl.text,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Código incorrecto o expirado. Verifica tu app autenticadora.';
          _submitting = false;
        });
      }
    }
  }

  Future<void> _confirmarDesactivacion() async {
    final factorId = widget.initialStatus.verifiedFactorId;
    if (factorId == null || factorId.isEmpty) return;
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    try {
      await MfaSecurityService.instance.disableTotp(
        factorId: factorId,
        verificationCode: _codeCtrl.text,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _submitting = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Código incorrecto. Ingresa el código actual de 6 dígitos para desactivar 2FA.';
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isEs = context.isEs;
    final isEnabled = widget.initialStatus.isEnabled;

    return Dialog(
      backgroundColor: theme.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isEnabled ? theme.successContainer : theme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isEnabled ? Icons.verified_user_rounded : Icons.security_rounded,
                      color: isEnabled ? theme.onSuccessContainer : theme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEnabled
                              ? (isEs ? '2FA Activado' : '2FA Enabled')
                              : (isEs ? 'Activar verificación en 2 pasos' : 'Enable Two-Factor Auth'),
                          style: theme.titleMd,
                        ),
                        Text(
                          isEs
                              ? 'Protección adicional con app autenticadora'
                              : 'Extra protection with authenticator app',
                          style: theme.bodySm.copyWith(color: theme.secondaryText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: theme.borderColor),
              const SizedBox(height: 16),

              if (isEnabled) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.successContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, color: theme.onSuccessContainer, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isEs
                              ? 'Tu cuenta está protegida con verificación en dos pasos (TOTP). Cada inicio de sesión solicitará un código temporal de 6 dígitos.'
                              : 'Your account is protected with TOTP two-factor authentication.',
                          style: theme.bodySm.copyWith(color: theme.onSuccessContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEs
                      ? 'Para desactivar el 2FA, ingresa el código actual de 6 dígitos de tu app autenticadora:'
                      : 'To disable 2FA, enter the current 6-digit code from your authenticator app:',
                  style: theme.bodySm.copyWith(color: theme.secondaryText),
                ),
                const SizedBox(height: 10),
                _buildCodeInput(theme, isEs, onSubmitted: (_) => _confirmarDesactivacion()),
              ] else if (_loading) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else if (_enrollData != null) ...[
                Text(
                  isEs
                      ? '1. Escanea este código QR con Google Authenticator, Authy, Microsoft Authenticator o 1Password:'
                      : '1. Scan this QR code with Google Authenticator, Authy, Microsoft Authenticator, or 1Password:',
                  style: theme.bodySm.copyWith(color: theme.primaryText),
                ),
                const SizedBox(height: 14),
                Center(
                  child: buildSvgQrCode(
                    svgDataUri: _enrollData!.totp.qrCode,
                    size: 196,
                  ),
                ),
                const SizedBox(height: 14),
                if (_enrollData!.totp.secret.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: theme.surfaceVariant.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEs ? 'Clave manual (si no puedes escanear):' : 'Manual setup key:',
                                style: theme.labelSm.copyWith(color: theme.secondaryText),
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                MfaSecurityService.formatSecretForDisplay(
                                  _enrollData!.totp.secret,
                                ),
                                style: theme.labelLg.copyWith(
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isEs ? 'Copiar clave' : 'Copy key',
                          icon: Icon(Icons.copy_rounded, size: 18, color: theme.primary),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _enrollData!.totp.secret),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(isEs ? 'Clave secreta copiada.' : 'Secret key copied.'),
                                  backgroundColor: theme.secondary,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  isEs
                      ? '2. Ingresa el código de 6 dígitos que aparece en tu app para confirmar:'
                      : '2. Enter the 6-digit code shown in your app to confirm:',
                  style: theme.bodySm.copyWith(color: theme.primaryText),
                ),
                const SizedBox(height: 10),
                _buildCodeInput(theme, isEs, onSubmitted: (_) => _confirmarActivacion()),
              ],

              if (_errorMsg != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.error.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _errorMsg!,
                    style: theme.bodySm.copyWith(color: theme.onErrorContainer),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
                    child: Text(isEs ? 'Cancelar' : 'Cancel', style: theme.labelLg),
                  ),
                  const SizedBox(width: 8),
                  if (isEnabled)
                    ElevatedButton(
                      onPressed: _submitting ? null : _confirmarDesactivacion,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.error,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(isEs ? 'Desactivar 2FA' : 'Disable 2FA'),
                    )
                  else
                    ElevatedButton(
                      onPressed: (_submitting || _enrollData == null)
                          ? null
                          : _confirmarActivacion,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primary,
                        foregroundColor: theme.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _submitting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: theme.onPrimary),
                            )
                          : Text(isEs ? 'Confirmar y activar' : 'Confirm & enable'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCodeInput(
    FlutterFlowTheme theme,
    bool isEs, {
    required ValueChanged<String> onSubmitted,
  }) {
    return TextField(
      controller: _codeCtrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      maxLength: 6,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onSubmitted: onSubmitted,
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
    );
  }
}
