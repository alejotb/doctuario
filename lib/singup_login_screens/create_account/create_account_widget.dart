import 'dart:async';
import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/my_account/create_profile/create_profile_location_modals.dart';
import '/services/doctor_patient_sync_service.dart';
import '/services/google_auth_service.dart';
import '/services/i18n_service.dart';
import '/services/identifier_auth_service.dart';
import '/legal/privacy_policy_widget.dart';
import '/legal/terms_of_service_widget.dart';
import '../components/auth_benefits_carousel.dart';
import '/index.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'create_account_model.dart';
export 'create_account_model.dart';

class CreateAccountWidget extends StatefulWidget {
  const CreateAccountWidget({super.key, this.rol});
  final String? rol;

  static String routeName = 'CreateAccount';
  static String routePath = '/createAccount';

  @override
  State<CreateAccountWidget> createState() => _CreateAccountWidgetState();
}

class _CreateAccountWidgetState extends State<CreateAccountWidget> {
  late CreateAccountModel _model;
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _cedulaCtrl = TextEditingController();
  final TextEditingController _telefonoCtrl = TextEditingController();
  bool _esMenorSinCedula = false;
  String? _estadoOrigen;
  String? _ciudadActual;
  String? _ciudadOrigenCompleta;
  bool _isGoogleLoading = false;
  bool _isLoading = false;
  bool _acceptedHealthConsent = false;
  late String _selectedRol;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => CreateAccountModel());
    _model.emailTextController ??= TextEditingController();
    _model.emailFocusNode ??= FocusNode();
    _model.phoneNumberTextController ??= TextEditingController();
    _model.phoneNumberFocusNode ??= FocusNode();
    _model.passwordTextController ??= TextEditingController();
    _model.passwordFocusNode ??= FocusNode();
    _model.confirmPasswordTextController ??= TextEditingController();
    _model.confirmPasswordFocusNode ??= FocusNode();
    final initial = (widget.rol ?? '').toLowerCase().trim();
    _selectedRol = initial == 'doctor' ? 'Doctor' : (initial == 'secretaria' ? 'Secretaria' : 'Paciente');
    _authSub = SupaFlow.client.auth.onAuthStateChange.listen((data) {
      if (_isLoading) return;
      if ((data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.userUpdated) && mounted && SupaFlow.client.auth.currentUser != null) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          context.goNamed('Home');
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (SupaFlow.client.auth.currentUser != null && loggedIn) {
        context.goNamed('Home');
      } else {
        safeSetState(() {});
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _cedulaCtrl.dispose();
    _telefonoCtrl.dispose();
    _model.dispose();
    super.dispose();
  }

  void _mostrarErrorCuentaExistente(String email) {
    if (!mounted) return;
    final i18n = I18nService.instance;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: FlutterFlowTheme.of(context).error,
        duration: const Duration(seconds: 6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.0)),
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.white, size: 22.0),
            const SizedBox(width: 10.0),
            Expanded(
              child: Text(
                i18n.isSpanish
                    ? 'Esta cuenta ($email) ya existe en la base de datos. Por favor inicia sesión.'
                    : 'This account ($email) already exists in database. Please log in.',
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: i18n.isSpanish ? 'INICIAR SESIÓN' : 'LOG IN',
          textColor: Colors.white,
          onPressed: () => context.goNamed(Login1Widget.routeName),
        ),
      ),
    );
  }

  bool _validarConsentimientoSalud() {
    if (_acceptedHealthConsent) return true;
    final isEs = I18nService.instance.isSpanish;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: FlutterFlowTheme.of(context).error,
        content: Text(
          isEs
              ? 'Debes aceptar el consentimiento de tratamiento de datos de salud y la Política de Privacidad para continuar.'
              : 'You must accept the sensitive health data consent and Privacy Policy to continue.',
        ),
      ),
    );
    return false;
  }

  void _showFormError(String msg) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: FlutterFlowTheme.of(context).error,
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  Future<void> _crearCuenta() async {
    final i18n = I18nService.instance;
    if (!_validarConsentimientoSalud()) return;
    final fullName = _model.phoneNumberTextController.text.trim();
    if (fullName.isEmpty) {
      _showFormError(i18n.isSpanish ? 'Por favor ingresa tu nombre completo.' : 'Please enter your full name.');
      return;
    }

    final isPatientRole = _selectedRol == 'Paciente';
    final esMenorSinCi = isPatientRole && _esMenorSinCedula;
    final rawCedula = _cedulaCtrl.text.trim();
    if (!esMenorSinCi && !IdentifierAuthService.isValidCedula(rawCedula)) {
      _showFormError(
        i18n.isSpanish
            ? 'La cédula de identidad es obligatoria (ej. V-20123456). Solo los menores de edad sin cédula pueden omitirla.'
            : 'National ID is required (e.g. V-20123456). Only minors without an ID may skip it.',
      );
      return;
    }
    final cedulaNorm = esMenorSinCi ? '' : IdentifierAuthService.normalizeCedula(rawCedula);

    final telefonoText = _telefonoCtrl.text.trim();
    if (!IdentifierAuthService.isValidPhone(telefonoText)) {
      _showFormError(
        i18n.isSpanish
            ? 'Ingresa un número de teléfono válido (ej. 0414-1234567 o +58 414 1234567).'
            : 'Please enter a valid phone number.',
      );
      return;
    }

    if (_ciudadOrigenCompleta == null || _ciudadOrigenCompleta!.trim().isEmpty) {
      _showFormError(
        i18n.isSpanish
            ? 'Por favor selecciona tu Estado y Ciudad de residencia.'
            : 'Please select your State and City.',
      );
      return;
    }

    final password = _model.passwordTextController.text;
    final confirmPassword = _model.confirmPasswordTextController.text;
    final hasValidFormat = password.length >= 8 &&
        password.contains(RegExp(r'[A-Z]')) &&
        password.contains(RegExp(r'[a-z]')) &&
        password.contains(RegExp(r'[0-9]')) &&
        password.contains(RegExp(r'[!@#\$&*~%^()_\-+=\[\]{}|;:,.<>?/\\`"]'));

    if (!hasValidFormat) {
      _showFormError(
        i18n.isSpanish
            ? 'La contraseña debe tener al menos 8 caracteres, mayúscula, minúscula, número y símbolo.'
            : 'Password must have at least 8 characters, upper, lower, number, and special character.',
      );
      return;
    }

    if (password != confirmPassword) {
      _showFormError(i18n.isSpanish ? '¡Las contraseñas no coinciden!' : "Passwords don't match!");
      return;
    }

    final emailText = _model.emailTextController.text.trim();
    if (emailText.isEmpty || !emailText.contains('@')) {
      _showFormError(i18n.isSpanish ? 'Por favor ingresa un correo válido.' : 'Please enter a valid email.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      // 1. Verificación previa en la base de datos (tabla usuarios)
      try {
        final existing = await SupaFlow.client.from('usuarios').select('id, email, rol').ilike('email', emailText).maybeSingle();
        if (existing != null) {
          _mostrarErrorCuentaExistente(emailText);
          return;
        }
      } catch (_) {}

      final isDoctorRole = _selectedRol == 'Doctor';
      final isSecretaryRole = _selectedRol == 'Secretaria';
      final rolNormalizado = isDoctorRole ? 'doctor' : (isSecretaryRole ? 'secretaria' : 'paciente');
      final redirectUrl = (kIsWeb && Uri.base.origin.isNotEmpty && !Uri.base.origin.contains('localhost')) ? '${Uri.base.origin}/' : 'https://doctuario.com/';

      if (!mounted) return;
      final user = await authManager.createAccountWithEmail(
        context,
        emailText,
        password,
        data: {
          'rol': rolNormalizado,
          'nombre': fullName,
          'full_name': fullName,
          if (cedulaNorm.isNotEmpty) 'cedula': cedulaNorm,
          'es_menor_sin_cedula': esMenorSinCi,
          'telefono': telefonoText,
          'ciudad_origen': _ciudadOrigenCompleta,
          'consentimiento_salud_aceptado': true,
          'consentimiento_salud_fecha': DateTime.now().toUtc().toIso8601String(),
        },
        emailRedirectTo: redirectUrl,
      );
      if (user == null) return;

      // 2. Supabase devuelve identities vacías cuando el usuario ya existe en Auth
      final identities = SupaFlow.client.auth.currentUser?.identities;
      if (identities != null && identities.isEmpty) {
        try {
          await SupaFlow.client.auth.signOut();
        } catch (_) {}
        _mostrarErrorCuentaExistente(emailText);
        return;
      }

      final rawUid = user.uid;
      final String userId = (rawUid != null && rawUid.isNotEmpty)
          ? rawUid
          : (currentUserUid.isNotEmpty ? currentUserUid : (SupaFlow.client.auth.currentUser?.id ?? ''));

      if (userId.isNotEmpty) {
        final userPayload = <String, dynamic>{
          'rol': rolNormalizado,
          'nombre': fullName,
          if (cedulaNorm.isNotEmpty) 'cedula': cedulaNorm,
          'es_menor_sin_cedula': esMenorSinCi,
          'telefono': telefonoText,
          'ciudad_origen': _ciudadOrigenCompleta,
        };
        try {
          await SupaFlow.client.from('usuarios').update(userPayload).eq('id', userId);
        } catch (_) {
          try {
            await UsuariosTable().upsert({
              'id': userId,
              'email': emailText,
              ...userPayload,
              'created_at': supaSerialize<DateTime>(getCurrentTimestamp),
            });
          } catch (_) {}
        }
        if (isDoctorRole) {
          await DualDatabaseConfig.instance.persistActiveViewMode('doctor');
          try {
            await SupaFlow.client.from('doctores').upsert({'id': userId, 'esta_aprobado': false, 'estado_verificacion': 'pendiente', 'created_at': supaSerialize<DateTime>(getCurrentTimestamp)});
          } catch (_) {}
          try {
            await DoctorPatientSyncService().asegurarDoctorEnBaseClinica(
              idDoctor: userId,
              nombre: fullName,
              email: emailText,
              telefono: telefonoText,
            );
          } catch (_) {}
        } else {
          await DualDatabaseConfig.instance.persistActiveViewMode('paciente');
          if (!isSecretaryRole) {
            try {
              await PacientesTable().upsert({
                'id': userId,
                'id_usuario': userId,
                'nombre': fullName,
                if (cedulaNorm.isNotEmpty) 'cedula': cedulaNorm,
                'es_menor_sin_cedula': esMenorSinCi,
                'telefono': telefonoText,
                'email': emailText,
                'ciudad_origen': _ciudadOrigenCompleta,
                'created_at': supaSerialize<DateTime>(getCurrentTimestamp),
              });
            } catch (_) {}
          }
        }
      }

      if (!mounted) return;
      final currentAuthUser = SupaFlow.client.auth.currentUser;
      final isConfirmed = currentAuthUser?.emailConfirmedAt != null;

      if (!isConfirmed) {
        context.goNamedAuth(EmailConfirmationPendingWidget.routeName, mounted, queryParameters: {
          'email': serializeParam(emailText, ParamType.String),
          'rol': serializeParam(rolNormalizado, ParamType.String),
          'idDoctor': serializeParam(userId, ParamType.String),
        }.withoutNulls);
        return;
      }

      if (isDoctorRole) {
        context.goNamedAuth(CreateProfileWidget.routeName, mounted, queryParameters: {'rol': serializeParam('Doctor', ParamType.String)}.withoutNulls);
      } else {
        context.pushNamedAuth(CreateProfileWidget.routeName, mounted, queryParameters: {'rol': serializeParam(rolNormalizado, ParamType.String)}.withoutNulls);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildReqItem(String label, bool satisfied) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: satisfied ? theme.successContainer : theme.surfaceVariant,
        borderRadius: BorderRadius.circular(9999.0),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
          satisfied ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 12.0,
          color: satisfied ? theme.onSuccessContainer : theme.secondaryText,
        ),
        const SizedBox(width: 4.0),
        Text(
          label,
          style: theme.labelSm.copyWith(
            fontSize: 11.0,
            color: satisfied ? theme.onSuccessContainer : theme.secondaryText,
          ),
        ),
      ]),
    );
  }

  Future<void> _crearCuentaConGoogle() async {
    if (!_validarConsentimientoSalud()) return;
    setState(() => _isGoogleLoading = true);
    final isDoc = _selectedRol == 'Doctor';
    final isSec = _selectedRol == 'Secretaria';
    final roleToSend = isDoc ? 'doctor' : (isSec ? 'secretaria' : 'paciente');
    await DualDatabaseConfig.instance.persistActiveViewMode(isDoc ? 'doctor' : 'paciente');
    if (!mounted) return;
    final ok = await GoogleAuthService.instance.initiateGoogleOAuth(context: context, defaultRole: roleToSend);
    if (!mounted) return;
    setState(() => _isGoogleLoading = false);
    if (ok && SupaFlow.client.auth.currentUser != null) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.goNamed('Home');
      }
    }
  }

  InputDecoration _fieldDeco(
    BuildContext context, {
    required String label,
    required IconData icon,
    Widget? suffix,
    Color? customBorderColor,
    String? helperText,
    Color? helperColor,
  }) {
    final theme = FlutterFlowTheme.of(context);
    final borderSide = BorderSide(color: customBorderColor ?? theme.borderColor, width: customBorderColor != null ? 1.5 : 1.0);
    final focusedSide = BorderSide(color: customBorderColor ?? theme.primary, width: 1.5);
    return InputDecoration(
      labelText: label,
      labelStyle: theme.bodyMd.copyWith(color: customBorderColor ?? theme.secondaryText),
      prefixIcon: Icon(icon, color: customBorderColor ?? theme.secondaryText, size: 19.0),
      suffixIcon: suffix,
      helperText: helperText,
      helperStyle: helperColor != null ? theme.labelSm.copyWith(color: helperColor) : null,
      enabledBorder: OutlineInputBorder(borderSide: borderSide, borderRadius: BorderRadius.circular(8.0)),
      focusedBorder: OutlineInputBorder(borderSide: focusedSide, borderRadius: BorderRadius.circular(8.0)),
      filled: true,
      fillColor: theme.primaryBackground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final i18n = I18nService.instance;
    final isEs = context.isEs;
    final isDoc = _selectedRol == 'Doctor';
    final isSec = _selectedRol == 'Secretaria';
    final isDesktop = MediaQuery.of(context).size.width >= 900.0;
    final themeColor = isDoc ? theme.secondary : theme.primary;
    final roleIcon = isDoc
        ? Icons.medical_services_outlined
        : (isSec ? Icons.support_agent_rounded : Icons.person_outline_rounded);
    final titleText = isDoc
        ? (isEs ? 'Registro de Médico / Especialista' : 'Doctor Registration')
        : (isSec
            ? (isEs ? 'Registro de Secretaria' : 'Secretary Registration')
            : (isEs ? 'Crear Cuenta en Doctuario' : 'Create Account'));
    final subtitleText = isDoc
        ? (isEs ? 'Crea tu cuenta profesional para gestionar tu consultorio y agenda.' : 'Create your clinical account.')
        : (isSec
            ? (isEs ? 'Crea tu cuenta para vincularte con los consultorios de tus médicos.' : 'Create your reception account.')
            : (isEs ? 'Regístrate para agendar consultas y acceder a tus estudios clínicos.' : 'Sign up for appointments and exams.'));

    final passText = _model.passwordTextController.text;
    final confirmText = _model.confirmPasswordTextController.text;
    final hasConfirmInput = confirmText.isNotEmpty;
    final passwordsMatch = hasConfirmInput && passText == confirmText;
    final confirmBorderColor = !hasConfirmInput ? null : (passwordsMatch ? theme.success : theme.error);
    final confirmHelper = !hasConfirmInput
        ? null
        : (passwordsMatch
            ? (isEs ? 'Las contraseñas coinciden' : 'Passwords match')
            : (isEs ? 'Las contraseñas no coinciden' : 'Passwords do not match'));

    Widget formCard = Container(
      padding: EdgeInsets.all(isDesktop ? 28.0 : 20.0),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Selector limpio de tipo de cuenta (mantiene flujo especializado de Doctuario)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: theme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                ('Paciente', isEs ? 'Paciente' : 'Patient'),
                ('Doctor', isEs ? 'Médico' : 'Doctor'),
                ('Secretaria', isEs ? 'Secretaria' : 'Secretary'),
              ].map((item) {
                final active = _selectedRol == item.$1;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _selectedRol = item.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? theme.cardSurface : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: active ? Border.all(color: theme.borderColor) : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        item.$2,
                        style: theme.labelMd.copyWith(
                          color: active ? theme.primaryText : theme.secondaryText,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18.0),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDoc ? theme.secondaryContainer : theme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  roleIcon,
                  color: isDoc ? theme.onSecondaryContainer : theme.onPrimaryContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(child: Text(titleText, style: theme.headlineMd)),
            ],
          ),
          const SizedBox(height: 6.0),
          Text(subtitleText, style: theme.bodyMd.copyWith(color: theme.secondaryText)),
          if (isDoc) ...[
            const SizedBox(height: 10.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: theme.secondaryContainer,
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Row(children: [
                Icon(Icons.verified_user_outlined, size: 16.0, color: theme.onSecondaryContainer),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Registro reservado para profesionales. Se requerirá verificación médica.'
                        : 'Reserved for medical professionals. Verification required.',
                    style: theme.labelSm.copyWith(color: theme.onSecondaryContainer),
                  ),
                ),
              ]),
            ),
          ] else if (isSec) ...[
            const SizedBox(height: 10.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: theme.primaryContainer,
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Row(children: [
                Icon(Icons.support_agent_rounded, size: 16.0, color: theme.onPrimaryContainer),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    isEs
                        ? 'Podrás vincularte a los consultorios de tus doctores una vez registrado.'
                        : 'You can link to doctor offices once registered.',
                    style: theme.labelSm.copyWith(color: theme.onPrimaryContainer),
                  ),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 18.0),
          TextFormField(
            controller: _model.phoneNumberTextController,
            focusNode: _model.phoneNumberFocusNode,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _fieldDeco(context, label: isEs ? 'Nombre completo *' : 'Full name *', icon: Icons.person_outline),
            style: theme.bodyMd,
            validator: _model.phoneNumberTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 12.0),

          // Cédula de identidad (obligatoria salvo menor de edad sin C.I.)
          TextFormField(
            controller: _cedulaCtrl,
            enabled: !(!isDoc && !isSec && _esMenorSinCedula),
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            decoration: _fieldDeco(
              context,
              label: isEs
                  ? (!isDoc && !isSec && _esMenorSinCedula ? 'Cédula (Omitida — Menor sin C.I.)' : 'Cédula de identidad *')
                  : (!isDoc && !isSec && _esMenorSinCedula ? 'ID (Skipped — Minor)' : 'National ID *'),
              icon: Icons.badge_outlined,
              helperText: isEs ? 'Ej: V-20123456 · Podrás usarla para iniciar sesión' : 'Ex: V-20123456 · Can be used to sign in',
            ),
            style: theme.bodyMd.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          if (!isDoc && !isSec) ...[
            const SizedBox(height: 4.0),
            InkWell(
              onTap: () => setState(() {
                _esMenorSinCedula = !_esMenorSinCedula;
                if (_esMenorSinCedula) _cedulaCtrl.clear();
              }),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: _esMenorSinCedula,
                        activeColor: theme.primary,
                        onChanged: (v) => setState(() {
                          _esMenorSinCedula = v ?? false;
                          if (_esMenorSinCedula) _cedulaCtrl.clear();
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isEs ? 'Es un niño / menor de edad sin cédula' : 'Minor / child without national ID',
                        style: theme.bodySm.copyWith(color: theme.secondaryText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12.0),

          // Teléfono / WhatsApp obligatorio
          TextFormField(
            controller: _telefonoCtrl,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: _fieldDeco(
              context,
              label: isEs ? 'Teléfono / WhatsApp *' : 'Phone / WhatsApp *',
              icon: Icons.phone_outlined,
              helperText: isEs ? 'Ej: 0414-1234567 · También sirve para iniciar sesión' : 'Ex: +58 414-1234567 · Can be used to sign in',
            ),
            style: theme.bodyMd.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 12.0),

          // Estado y Ciudad obligatorios
          CreateProfileLocationSelector(
            estadoOrigen: _estadoOrigen,
            ciudadActual: _ciudadActual,
            ciudadOrigenCompleta: _ciudadOrigenCompleta,
            onEstadoSelected: (est) => setState(() {
              _estadoOrigen = est;
              _ciudadActual = null;
              _ciudadOrigenCompleta = null;
            }),
            onCiudadSelected: (ciu, formatted) => setState(() {
              _ciudadActual = ciu;
              _ciudadOrigenCompleta = formatted;
            }),
          ),
          const SizedBox(height: 12.0),

          TextFormField(
            controller: _model.emailTextController,
            focusNode: _model.emailFocusNode,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => FocusScope.of(context).requestFocus(_model.passwordFocusNode),
            decoration: _fieldDeco(
              context,
              label: isEs ? 'Correo electrónico *' : 'Email address *',
              icon: Icons.email_outlined,
            ),
            style: theme.bodyMd,
            validator: _model.emailTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 14.0),
          TextFormField(
            controller: _model.passwordTextController,
            focusNode: _model.passwordFocusNode,
            obscureText: !_model.passwordVisibility,
            textInputAction: TextInputAction.next,
            onChanged: (_) => safeSetState(() {}),
            onFieldSubmitted: (_) => FocusScope.of(context).requestFocus(_model.confirmPasswordFocusNode),
            decoration: _fieldDeco(
              context,
              label: i18n.tr('password_label', defaultText: 'Contraseña'),
              icon: Icons.lock_outline,
              suffix: InkWell(
                onTap: () => safeSetState(() => _model.passwordVisibility = !_model.passwordVisibility),
                child: Icon(
                  _model.passwordVisibility ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: theme.secondaryText,
                  size: 19.0,
                ),
              ),
            ),
            style: theme.bodyMd,
            validator: _model.passwordTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 8.0),
          Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            children: [
              _buildReqItem(isEs ? '8+ cars' : '8+ chars', _model.passwordTextController.text.length >= 8),
              _buildReqItem(isEs ? 'Mayús' : 'Upper', _model.passwordTextController.text.contains(RegExp(r'[A-Z]'))),
              _buildReqItem(isEs ? 'Minús' : 'Lower', _model.passwordTextController.text.contains(RegExp(r'[a-z]'))),
              _buildReqItem(isEs ? 'Número' : 'Number', _model.passwordTextController.text.contains(RegExp(r'[0-9]'))),
              _buildReqItem(
                isEs ? 'Símbolo' : 'Symbol',
                _model.passwordTextController.text.contains(RegExp(r'[!@#\$&*~%^()_\-+=\[\]{}|;:,.<>?/\\`"]')),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          TextFormField(
            controller: _model.confirmPasswordTextController,
            focusNode: _model.confirmPasswordFocusNode,
            obscureText: !_model.confirmPasswordVisibility,
            textInputAction: TextInputAction.done,
            onChanged: (_) => safeSetState(() {}),
            onFieldSubmitted: (_) async => _crearCuenta(),
            decoration: _fieldDeco(
              context,
              label: i18n.tr('confirm_password_label', defaultText: 'Confirmar Contraseña'),
              icon: Icons.lock_outline,
              customBorderColor: confirmBorderColor,
              helperText: confirmHelper,
              helperColor: confirmBorderColor,
              suffix: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasConfirmInput)
                    Icon(
                      passwordsMatch ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      color: confirmBorderColor,
                      size: 18.0,
                    ),
                  const SizedBox(width: 4.0),
                  InkWell(
                    onTap: () => safeSetState(() => _model.confirmPasswordVisibility = !_model.confirmPasswordVisibility),
                    child: Icon(
                      _model.confirmPasswordVisibility ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: theme.secondaryText,
                      size: 19.0,
                    ),
                  ),
                  const SizedBox(width: 8.0),
                ],
              ),
            ),
            style: theme.bodyMd,
            validator: _model.confirmPasswordTextControllerValidator.asValidator(context),
          ),
          const SizedBox(height: 14.0),

          // Consentimiento informado de datos sensibles de salud e IA anonimizada (Fase 5)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0),
            decoration: BoxDecoration(
              color: theme.primaryBackground,
              borderRadius: BorderRadius.circular(10.0),
              border: Border.all(
                color: _acceptedHealthConsent ? theme.success : theme.borderColor,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24.0,
                  height: 24.0,
                  child: Checkbox(
                    value: _acceptedHealthConsent,
                    activeColor: theme.success,
                    onChanged: (v) => setState(() => _acceptedHealthConsent = v ?? false),
                  ),
                ),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        isEs
                            ? 'Autorizo el tratamiento confidencial de mis datos sensibles de salud (incluyendo apoyo documental opcional con IA anonimizada por mi médico tratante) y acepto los '
                            : 'I explicitly consent to the confidential processing of my sensitive health data (including optional anonymized AI drafting assistance by my physician) and agree to the ',
                        style: theme.bodySm.copyWith(fontSize: 11.5, height: 1.4),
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
                      Text('.', style: theme.bodySm.copyWith(fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18.0),

          SizedBox(
            height: 44.0,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _crearCuenta,
              style: ElevatedButton.styleFrom(
                backgroundColor: themeColor,
                foregroundColor: isDoc ? theme.onSecondary : theme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 20.0,
                      height: 20.0,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: isDoc ? theme.onSecondary : theme.onPrimary,
                      ),
                    )
                  : Text(
                      i18n.tr('create_account_title', defaultText: 'Crear Cuenta'),
                      style: theme.labelLg.copyWith(color: isDoc ? theme.onSecondary : theme.onPrimary),
                    ),
            ),
          ),
          const SizedBox(height: 16.0),
          Row(
            children: [
              Expanded(child: Divider(color: theme.borderColor, thickness: 1.0)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                child: Text(isEs ? 'o regístrate con' : 'or sign up with', style: theme.labelSm),
              ),
              Expanded(child: Divider(color: theme.borderColor, thickness: 1.0)),
            ],
          ),
          const SizedBox(height: 14.0),
          GoogleAuthService.instance.buildGoogleButton(
            context: context,
            label: isEs ? 'Registrarse con Google' : 'Sign up with Google',
            isLoading: _isGoogleLoading,
            onPressed: _crearCuentaConGoogle,
          ),
          const SizedBox(height: 18.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                context.tr('already_have_account', defaultText: '¿Ya tienes cuenta? '),
                style: theme.bodySm,
              ),
              InkWell(
                onTap: () => context.goNamed(Login1Widget.routeName),
                child: Text(
                  context.tr('login_button', defaultText: 'Iniciar Sesión'),
                  style: theme.labelMd.copyWith(
                    color: theme.primary,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          Center(
            child: TextButton.icon(
              onPressed: () {
                AppStateNotifier.instance.clearRedirectLocation();
                context.goNamed(HomeWidget.routeName);
              },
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

    Widget imagePlaceholderSide = AuthBenefitsCarousel(role: _selectedRol);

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
                  constraints: const BoxConstraints(maxWidth: 1050),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () {
                            AppStateNotifier.instance.clearRedirectLocation();
                            context.goNamed(HomeWidget.routeName);
                          },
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
                          onPressed: () {
                            AppStateNotifier.instance.clearRedirectLocation();
                            context.goNamed(HomeWidget.routeName);
                          },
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
                vertical: isDesktop ? 28.0 : 18.0,
              ),
              child: isDesktop
                  ? ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1050.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(flex: 6, child: formCard),
                          const SizedBox(width: 28.0),
                          Expanded(flex: 5, child: imagePlaceholderSide),
                        ],
                      ),
                    )
                  : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460.0), child: formCard),
            ),
          ),
        ),
      ),
    );
  }
}
