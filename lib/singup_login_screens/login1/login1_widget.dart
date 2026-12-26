import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';
import '/components/mfa_verify_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/services/google_auth_service.dart';
import '/services/i18n_service.dart';
import '/services/identifier_auth_service.dart';
import '/legal/privacy_policy_widget.dart';
import '/legal/terms_of_service_widget.dart';
import '/index.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login1_model.dart';
export 'login1_model.dart';

class Login1Widget extends StatefulWidget {
  const Login1Widget({super.key});

  static String routeName = 'Login1';
  static String routePath = '/login1';

  @override
  State<Login1Widget> createState() => _Login1WidgetState();
}

class _Login1WidgetState extends State<Login1Widget> {
  late Login1Model _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isGoogleLoading = false;
  bool _isSigningIn = false;
  bool _mfaCheckInProgress = false;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => Login1Model());
    _model.emailAddressTextController ??= TextEditingController();
    _model.emailAddressFocusNode ??= FocusNode();
    _model.passwordTextController ??= TextEditingController();
    _model.passwordFocusNode ??= FocusNode();
    _authSub = SupaFlow.client.auth.onAuthStateChange.listen((data) {
      if ((data.event == AuthChangeEvent.signedIn ||
              data.event == AuthChangeEvent.userUpdated) &&
          mounted &&
          SupaFlow.client.auth.currentUser != null &&
          !_mfaCheckInProgress &&
          !_isSigningIn) {
        _redireccionarUsuarioAutenticado();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kIsWeb && Uri.base.queryParameters['error_code'] == 'otp_expired') {
        final isEs = I18nService.instance.isSpanish;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: FlutterFlowTheme.of(context).error,
            duration: const Duration(seconds: 8),
            content: Text(
              isEs
                  ? 'El enlace de confirmación ha caducado o ya fue utilizado. Si tu cuenta ya fue confirmada, por favor inicia sesión.'
                  : 'The confirmation link has expired or was already used. If already confirmed, please log in.',
            ),
          ),
        );
      }
      if (SupaFlow.client.auth.currentUser != null && loggedIn) {
        _redireccionarUsuarioAutenticado();
      } else {
        safeSetState(() {});
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _model.dispose();
    super.dispose();
  }

  Future<void> _iniciarSesion() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);
    try {
      GoRouter.of(context).prepareAuthEvent();
      final user = await IdentifierAuthService.instance.signInWithIdentifier(
        context: context,
        rawIdentifier: _model.emailAddressTextController.text.trim(),
        password: _model.passwordTextController.text,
      );
      if (user == null || !mounted) return;
      await _redireccionarUsuarioAutenticado();
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  Future<void> _redireccionarUsuarioAutenticado() async {
    if (_mfaCheckInProgress || !mounted) return;
    _mfaCheckInProgress = true;
    try {
      final mfaOk = await MfaVerifyDialog.requireVerification(context);
      if (!mfaOk || !mounted) return;
    } finally {
      _mfaCheckInProgress = false;
    }

    final currentUser = SupaFlow.client.auth.currentUser;
    if (currentUser == null || !mounted) return;
    final meta = currentUser.userMetadata ?? const <String, dynamic>{};
    String userRole = await DualDatabaseConfig.instance.resolveUserRole(currentUser);
    final resolvedEmail = currentUser.email ??
        (_model.emailAddressTextController.text.contains('@')
            ? _model.emailAddressTextController.text.trim()
            : '');
    try {
      final existing = await UsuariosTable().querySingleRow(queryFn: (q) => q.eq('id', currentUser.id));
      if (existing.isEmpty) {
        await UsuariosTable().upsert({
          'id': currentUser.id,
          if (resolvedEmail.isNotEmpty) 'email': resolvedEmail,
          'rol': userRole,
          'created_at': supaSerialize<DateTime>(getCurrentTimestamp),
        });
      } else {
        final r = (existing.first.rol ?? userRole).toLowerCase().trim();
        userRole = (r == 'admin' || r == 'administrador') ? 'administrador' : r;
      }
    } catch (e) {
      debugPrint('Error verificando sincronización en BD: $e');
    }

    if (!mounted) return;
    final uid = currentUser.id;
    if (userRole == 'doctor') {
      await DualDatabaseConfig.instance.persistActiveViewMode('doctor');
      bool perfilCompleto = false;
      bool setupCompleto = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        final uRows = await UsuariosTable().querySingleRow(queryFn: (q) => q.eq('id', uid));
        final dRows = await DoctoresTable().querySingleRow(queryFn: (q) => q.eq('id', uid));
        final sedes = await DoctorSedesTable().queryRows(queryFn: (q) => q.eq('id_doctor', uid).limit(1));
        final tieneCiudad = (uRows.isNotEmpty && (uRows.first.ciudadOrigen?.trim().isNotEmpty ?? false)) || (meta['ciudad_origen']?.toString().trim().isNotEmpty ?? false);
        final tieneEspecialidad = (dRows.isNotEmpty && (dRows.first.especialidad?.trim().isNotEmpty ?? false)) || (meta['especialidad']?.toString().trim().isNotEmpty ?? false);
        setupCompleto = (prefs.getBool('prontudoc_setup_completo_$uid') ?? false) || meta['setup_completo'] == true || sedes.isNotEmpty;
        perfilCompleto = setupCompleto || (prefs.getBool('prontudoc_perfil_completo_$uid') ?? false) || meta['perfil_completo'] == true || (tieneCiudad && tieneEspecialidad);
      } catch (_) {}
      if (!mounted) return;
      final targetRoute = !perfilCompleto ? CreateProfileWidget.routeName : (setupCompleto ? DoctorAgendaPanelWidget.routeName : DoctorSetupWidget.routeName);
      final params = !perfilCompleto
          ? {'rol': serializeParam('Doctor', ParamType.String)}.withoutNulls
          : {'idDoctor': serializeParam(uid, ParamType.String)}.withoutNulls;
      context.goNamedAuth(targetRoute, mounted, queryParameters: params);
    } else if (userRole == 'administrador' || userRole == 'admin') {
      await DualDatabaseConfig.instance.persistActiveViewMode('administrador');
      if (!mounted) return;
      context.goNamedAuth(AdminAccountsDashboardWidget.routeName, mounted);
    } else if (userRole == 'secretaria') {
      await DualDatabaseConfig.instance.persistActiveViewMode('secretaria');
      if (!mounted) return;
      context.goNamedAuth(SecretaryDashboardWidget.routeName, mounted, queryParameters: {'idSecretaria': serializeParam(uid, ParamType.String)}.withoutNulls);
    } else {
      await DualDatabaseConfig.instance.persistActiveViewMode('paciente');
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.goNamedAuth(HomeWidget.routeName, mounted);
      }
    }
  }

  Future<void> _iniciarConGoogle() async {
    setState(() => _isGoogleLoading = true);
    final ok = await GoogleAuthService.instance.initiateGoogleOAuth(context: context);
    if (!mounted) return;
    setState(() => _isGoogleLoading = false);
    if (ok && SupaFlow.client.auth.currentUser != null) {
      await _redireccionarUsuarioAutenticado();
    }
  }

  Widget _buildValuePropPanel(FlutterFlowTheme theme, bool isEs) {
    final bullets = isEs
        ? [
            (Icons.calendar_month_outlined, 'Agenda para ti o un familiar', 'Reserva citas presenciales en segundos y administra todo tu grupo familiar.'),
            (Icons.biotech_outlined, 'Exámenes siempre disponibles', 'Accede a resultados clínicos, informes PDF y órdenes médicas de forma segura.'),
            (Icons.verified_user_outlined, 'Historial clínico protegido', 'Privacidad de grado clínico y conexión directa con tus especialistas.'),
          ]
        : [
            (Icons.calendar_month_outlined, 'Book for yourself or family', 'Schedule consultations in seconds and manage your family group.'),
            (Icons.biotech_outlined, 'Exams always available', 'Access clinical results, PDF reports, and medical orders securely.'),
            (Icons.verified_user_outlined, 'Protected clinical history', 'Clinical-grade privacy and direct connection with your specialists.'),
          ];

    return Container(
      padding: const EdgeInsets.all(32.0),
      decoration: BoxDecoration(
        color: theme.primaryContainer.withValues(alpha: theme.isDark ? 0.35 : 0.65),
        border: Border(right: BorderSide(color: theme.borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: theme.cardSurface,
              borderRadius: BorderRadius.circular(9999),
              border: Border.all(color: theme.borderColor),
            ),
            child: Text(
              isEs ? 'Plataforma Médica Integral' : 'Integral Healthcare Platform',
              style: theme.labelSm.copyWith(color: theme.primary),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isEs ? 'Tu salud y la de tu familia, en un solo lugar.' : 'Your health and your family\'s, in one place.',
            style: theme.headlineLg.copyWith(fontSize: 26, height: 1.25),
          ),
          const SizedBox(height: 10),
          Text(
            isEs
                ? 'Conecta con especialistas verificados, recibe recordatorios y guarda tus estudios médicos con total confidencialidad.'
                : 'Connect with verified specialists, receive reminders, and keep your medical studies safely stored.',
            style: theme.bodyMd.copyWith(color: theme.secondaryText, height: 1.5),
          ),
          const SizedBox(height: 26),
          ...bullets.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: theme.cardSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.borderColor),
                      ),
                      child: Icon(b.$1, size: 18, color: theme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.$2, style: theme.labelLg),
                          const SizedBox(height: 2),
                          Text(b.$3, style: theme.bodySm),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  void _goHome(BuildContext context) {
    AppStateNotifier.instance.clearRedirectLocation();
    context.goNamed(HomeWidget.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 860.0;

    final formContent = Padding(
      padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented switcher Login / Create Account
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: theme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: theme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.borderColor),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      context.tr('login_button', defaultText: 'Iniciar sesión'),
                      style: theme.labelLg.copyWith(color: theme.primaryText),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => context.goNamed(CreateAccountWidget.routeName),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Center(
                        child: Text(
                          context.tr('create_account_button', defaultText: 'Crear cuenta'),
                          style: theme.labelLg.copyWith(color: theme.secondaryText),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22.0),

          Text(
            context.tr('welcome_back', defaultText: 'Bienvenido de nuevo'),
            style: theme.headlineLg,
          ),
          const SizedBox(height: 4.0),
          Text(
            context.tr('login_subtitle', defaultText: 'Ingresa tus credenciales para acceder a Doctuario'),
            style: theme.bodyMd.copyWith(color: theme.secondaryText),
          ),
          const SizedBox(height: 20.0),

          // Correo electrónico, Cédula o Teléfono
          TextFormField(
            controller: _model.emailAddressTextController,
            focusNode: _model.emailAddressFocusNode,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => FocusScope.of(context).requestFocus(_model.passwordFocusNode),
            style: theme.bodyMd,
            decoration: InputDecoration(
              labelText: isEs ? 'Correo, Cédula o Teléfono' : 'Email, ID, or Phone',
              hintText: isEs ? 'correo@ejemplo.com · V-12345678 · 0414-1234567' : 'email@example.com · V-12345678 · +58 414...',
              hintStyle: theme.bodySm.copyWith(color: theme.secondaryText.withValues(alpha: 0.7)),
              labelStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
              prefixIcon: Icon(Icons.person_outline_rounded, color: theme.secondaryText, size: 19.0),
              filled: true,
              fillColor: theme.primaryBackground,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.borderColor),
                borderRadius: BorderRadius.circular(8.0),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.primary, width: 1.5),
                borderRadius: BorderRadius.circular(8.0),
              ),
              errorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.error),
                borderRadius: BorderRadius.circular(8.0),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.error, width: 1.5),
                borderRadius: BorderRadius.circular(8.0),
              ),
            ),
            validator: _model.emailAddressTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 14.0),

          // Contraseña
          TextFormField(
            controller: _model.passwordTextController,
            focusNode: _model.passwordFocusNode,
            autofillHints: const [AutofillHints.password],
            obscureText: !_model.passwordVisibility,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _iniciarSesion(),
            style: theme.bodyMd,
            decoration: InputDecoration(
              labelText: context.tr('password_label', defaultText: 'Contraseña'),
              labelStyle: theme.bodyMd.copyWith(color: theme.secondaryText),
              prefixIcon: Icon(Icons.lock_outline, color: theme.secondaryText, size: 19.0),
              suffixIcon: InkWell(
                onTap: () => safeSetState(() => _model.passwordVisibility = !_model.passwordVisibility),
                focusNode: FocusNode(skipTraversal: true),
                child: Icon(
                  _model.passwordVisibility ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: theme.secondaryText,
                  size: 19.0,
                ),
              ),
              filled: true,
              fillColor: theme.primaryBackground,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.borderColor),
                borderRadius: BorderRadius.circular(8.0),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.primary, width: 1.5),
                borderRadius: BorderRadius.circular(8.0),
              ),
              errorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.error),
                borderRadius: BorderRadius.circular(8.0),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderSide: BorderSide(color: theme.error, width: 1.5),
                borderRadius: BorderRadius.circular(8.0),
              ),
            ),
            validator: _model.passwordTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 10.0),

          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () => context.pushNamed(ForgotPasswordWidget.routeName),
              child: Text(
                context.tr('forgot_password', defaultText: '¿Olvidaste tu contraseña?'),
                style: theme.labelMd.copyWith(color: theme.primary),
              ),
            ),
          ),
          const SizedBox(height: 18.0),

          SizedBox(
            height: 44.0,
            child: ElevatedButton(
              onPressed: _isSigningIn ? null : _iniciarSesion,
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: theme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
              ),
              child: _isSigningIn
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.onPrimary,
                      ),
                    )
                  : Text(
                      context.tr('login_button', defaultText: 'Iniciar Sesión'),
                      style: theme.labelLg.copyWith(color: theme.onPrimary),
                    ),
            ),
          ),
          const SizedBox(height: 16.0),

          Row(
            children: [
              Expanded(child: Divider(color: theme.borderColor, thickness: 1.0)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Text(
                  isEs ? 'o continúa con' : 'or continue with',
                  style: theme.labelSm,
                ),
              ),
              Expanded(child: Divider(color: theme.borderColor, thickness: 1.0)),
            ],
          ),
          const SizedBox(height: 14.0),

          GoogleAuthService.instance.buildGoogleButton(
            context: context,
            label: isEs ? 'Continuar con Google' : 'Continue with Google',
            isLoading: _isGoogleLoading,
            onPressed: _iniciarConGoogle,
          ),
          const SizedBox(height: 18.0),

          // Accesos directos por rol (conservando el flujo especializado de Doctuario)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.primaryBackground,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderColor),
            ),
            child: Column(
              children: [
                Text(
                  isEs ? '¿Eres profesional de la salud o asistente?' : 'Are you a healthcare professional or assistant?',
                  style: theme.labelSm,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    InkWell(
                      onTap: () => context.goNamed(
                        CreateAccountWidget.routeName,
                        queryParameters: {'rol': serializeParam('Doctor', ParamType.String)}.withoutNulls,
                      ),
                      child: Text(
                        isEs ? 'Registro de Médico' : 'Doctor Sign Up',
                        style: theme.labelMd.copyWith(
                          color: theme.secondary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    Text('·', style: theme.labelMd.copyWith(color: theme.secondaryText)),
                    InkWell(
                      onTap: () => context.goNamed(
                        CreateAccountWidget.routeName,
                        queryParameters: {'rol': serializeParam('Secretaria', ParamType.String)}.withoutNulls,
                      ),
                      child: Text(
                        isEs ? 'Registro de Secretaria' : 'Secretary Sign Up',
                        style: theme.labelMd.copyWith(
                          color: theme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14.0),

          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  isEs ? 'Al ingresar, aceptas los ' : 'By signing in, you agree to the ',
                  style: theme.bodySm.copyWith(fontSize: 11.5),
                ),
                InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TermsOfServiceWidget())),
                  child: Text(
                    isEs ? 'Términos' : 'Terms',
                    style: theme.labelSm.copyWith(fontSize: 11.5, color: theme.primary, decoration: TextDecoration.underline),
                  ),
                ),
                Text(isEs ? ' y la ' : ' and ', style: theme.bodySm.copyWith(fontSize: 11.5)),
                InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPolicyWidget())),
                  child: Text(
                    isEs ? 'Política de Privacidad' : 'Privacy Policy',
                    style: theme.labelSm.copyWith(fontSize: 11.5, color: theme.primary, decoration: TextDecoration.underline),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10.0),
          Center(
            child: TextButton.icon(
              onPressed: () => _goHome(context),
              icon: Icon(Icons.arrow_back_rounded, size: 16, color: theme.primary),
              label: Text(
                isEs ? 'Volver a la página de inicio' : 'Back to home page',
                style: theme.labelMd.copyWith(color: theme.primary),
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: theme.primaryBackground,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardSurface,
              border: Border(bottom: BorderSide(color: theme.borderColor)),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => _goHome(context),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.asset('assets/images/doctuario_logo.png', width: 32, height: 32, fit: BoxFit.cover),
                                ),
                                const SizedBox(width: 10),
                                Text('Doctuario', style: theme.headlineMd),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: () => _goHome(context),
                          icon: Icon(Icons.home_outlined, size: 16, color: theme.primary),
                          label: Text(
                            isEs ? (isDesktop ? 'Volver al inicio' : 'Inicio') : (isDesktop ? 'Back to Home' : 'Home'),
                            style: theme.labelMd.copyWith(color: theme.primary),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: theme.primary.withValues(alpha: 0.4)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: const Size(0, 34),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => I18nService.instance.setLanguage(isEs ? 'en' : 'es'),
                          borderRadius: BorderRadius.circular(9999),
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.language_rounded, size: 15, color: theme.secondaryText),
                              const SizedBox(width: 4),
                              Text(isEs ? 'ES' : 'EN', style: theme.labelMd.copyWith(color: theme.primaryText)),
                            ]),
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
        body: SafeArea(
          top: false,
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24.0 : 16.0,
                vertical: isDesktop ? 32.0 : 20.0,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isDesktop ? 960.0 : 460.0),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(color: theme.borderColor),
                  ),
                  child: isDesktop
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 5, child: _buildValuePropPanel(theme, isEs)),
                              Expanded(flex: 7, child: formContent),
                            ],
                          ),
                        )
                      : formContent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
