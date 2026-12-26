import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/i18n_service.dart';
import 'forgot_password_model.dart';
export 'forgot_password_model.dart';

class ForgotPasswordWidget extends StatefulWidget {
  const ForgotPasswordWidget({super.key});

  static String routeName = 'ForgotPassword';
  static String routePath = '/forgotPassword';

  @override
  State<ForgotPasswordWidget> createState() => _ForgotPasswordWidgetState();
}

class _ForgotPasswordWidgetState extends State<ForgotPasswordWidget> {
  late ForgotPasswordModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ForgotPasswordModel());

    _model.emailAddressTextController ??= TextEditingController();
    _model.emailAddressFocusNode ??= FocusNode();

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i18n = I18nService.instance;
    final theme = FlutterFlowTheme.of(context);

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: theme.primaryBackground,
        body: SafeArea(
          top: true,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 32.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460.0),
                child: Container(
                  padding: const EdgeInsets.all(28.0),
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => context.safePop(),
                          icon: Icon(Icons.arrow_back_rounded, size: 18.0, color: theme.secondaryText),
                          label: Text(
                            i18n.isSpanish ? 'Volver' : 'Back',
                            style: theme.labelMd.copyWith(color: theme.secondaryText),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12.0),
                      Center(
                        child: Container(
                          width: 56.0,
                          height: 56.0,
                          decoration: BoxDecoration(
                            color: theme.primaryContainer,
                            borderRadius: BorderRadius.circular(14.0),
                          ),
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10.0),
                              child: Image.asset(
                                'assets/images/doctuario_logo.png',
                                width: 40.0,
                                height: 40.0,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.medical_services_outlined,
                                  size: 28.0,
                                  color: theme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16.0),
                      Text(
                        i18n.tr('forgot_password', defaultText: '¿Olvidaste tu contraseña?'),
                        textAlign: TextAlign.center,
                        style: theme.headlineLg,
                      ),
                      const SizedBox(height: 8.0),
                      Text(
                        i18n.isSpanish
                            ? 'Te enviaremos un correo seguro desde Doctuario con un enlace para restablecer tu contraseña. Ingresa el correo asociado a tu cuenta.'
                            : 'We will send you a secure email from Doctuario with a link to reset your password. Enter the email associated with your account.',
                        textAlign: TextAlign.center,
                        style: theme.bodyMd.copyWith(color: theme.secondaryText, height: 1.5),
                      ),
                      const SizedBox(height: 24.0),
                      TextFormField(
                        controller: _model.emailAddressTextController,
                        focusNode: _model.emailAddressFocusNode,
                        autofillHints: const [AutofillHints.email],
                        keyboardType: TextInputType.emailAddress,
                        style: theme.bodyMd,
                        decoration: InputDecoration(
                          labelText: i18n.tr('email_label', defaultText: 'Correo electrónico'),
                          labelStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
                          prefixIcon: Icon(Icons.email_outlined, color: theme.secondaryText, size: 19.0),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: theme.borderColor),
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: theme.primary, width: 1.5),
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          filled: true,
                          fillColor: theme.primaryBackground,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
                        ),
                        validator: _model.emailAddressTextControllerValidator.asValidator(context),
                      ),
                      const SizedBox(height: 20.0),
                      SizedBox(
                        height: 44.0,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.primary,
                            foregroundColor: theme.onPrimary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                          ),
                          onPressed: () async {
                            if (_model.emailAddressTextController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    i18n.isSpanish
                                        ? 'Por favor, ingresa tu correo electrónico'
                                        : 'Please enter your email address',
                                  ),
                                ),
                              );
                              return;
                            }

                            final redirectUrl = kIsWeb
                                ? '${Uri.base.origin}/'
                                : 'doctuario://reset-password';

                            await authManager.resetPassword(
                              email: _model.emailAddressTextController.text.trim(),
                              context: context,
                              redirectTo: redirectUrl,
                            );

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: theme.success,
                                  content: Text(
                                    i18n.isSpanish
                                        ? 'Enlace de restablecimiento enviado a tu correo.'
                                        : 'Password reset link sent to your email.',
                                  ),
                                ),
                              );
                              context.safePop();
                            }
                          },
                          child: Text(
                            i18n.isSpanish ? 'Enviar enlace de recuperación' : 'Send reset link',
                            style: theme.labelLg.copyWith(color: theme.onPrimary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
