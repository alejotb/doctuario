import 'package:flutter/material.dart';

import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';
import '/components/change_password_dialog.dart';
import '/components/mfa_setup_dialog.dart';
import '/doctors/components/doctor_gemini_config_dialog.dart';
import '/doctors/components/doctor_logo_config_dialog.dart';
import '/doctors/components/doctor_payment_config_dialog.dart';
import '/doctors/components/doctor_solo_mode_dialog.dart';
import '/doctors/components/doctor_studies_config_dialog.dart';
import '/doctors/components/doctor_support_dialog.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import '/main.dart';
import '/services/admin_tenant_service.dart';
import '/services/gemini_ai_service.dart';
import '/services/i18n_service.dart';
import '/services/mfa_security_service.dart';
import '/services/secretary_management_service.dart';
import '../dialogs/notification_preferences_dialog.dart';
import 'family_linking_modal.dart';
import 'my_account_model.dart';

export 'my_account_model.dart';

/// Pantalla adaptativa del perfil del usuario (Doctor, Secretaria o Paciente).
class MyAccountWidget extends StatefulWidget {
  const MyAccountWidget({super.key});
  static String routeName = 'MyAccount';
  static String routePath = '/myAccount';

  @override
  State<MyAccountWidget> createState() => _MyAccountWidgetState();
}

class _MyAccountWidgetState extends State<MyAccountWidget> {
  late MyAccountModel _model;
  UsuariosRow? _usuario;
  DoctoresRow? _doctorData;
  MfaAccountStatus _mfaStatus = MfaAccountStatus.empty;
  int _conteoPendientesAdmin = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => MyAccountModel());
    _cargarDatos();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final uid = SupaFlow.client.auth.currentUser?.id ?? currentUserUid;
    await GeminiAiService.instance.init();
    if (uid.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final userRows = await UsuariosTable().querySingleRow(queryFn: (q) => q.eq('id', uid));
      final user = userRows.isNotEmpty ? userRows.first : null;
      DoctoresRow? doc;
      int pendientes = 0;
      final role = (user?.rol ?? '').trim().toLowerCase();
      if (role == 'admin' || role == 'administrador') {
        pendientes = await AdminTenantService.instance.obtenerConteoPendientes();
      }

      if (role == 'doctor') {
        final docRows = await DoctoresTable().querySingleRow(queryFn: (q) => q.eq('id', uid));
        if (docRows.isNotEmpty) doc = docRows.first;
      }

      final mfa = await MfaSecurityService.instance.getStatus();

      if (mounted) {
        setState(() {
          _usuario = user;
          _doctorData = doc;
          _mfaStatus = mfa;
          _conteoPendientesAdmin = pendientes;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando perfil: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmarCerrarSesion() async {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Text(isEs ? 'Cerrar sesión' : 'Sign out', style: theme.titleMd),
        content: Text(
          isEs ? '¿Estás seguro de que deseas salir de tu cuenta?' : 'Are you sure you want to log out?',
          style: theme.bodyMd.copyWith(color: theme.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isEs ? 'Cancelar' : 'Cancel', style: theme.labelLg.copyWith(color: theme.secondaryText)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isEs ? 'Cerrar sesión' : 'Sign out', style: theme.labelLg.copyWith(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar == true && mounted) {
      AppStateNotifier.instance.updateNotifyOnAuthChange(true);
      await authManager.signOut();
      AppStateNotifier.instance.clearRedirectLocation();
      if (mounted) context.goNamed(Login1Widget.routeName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEs = context.isEs;
    final theme = FlutterFlowTheme.of(context);
    final nombre = _usuario?.nombre ?? (currentUserDisplayName.isNotEmpty ? currentUserDisplayName : (isEs ? 'Usuario' : 'User'));
    final email = _usuario?.email ?? currentUserEmail;
    final cedula = (_usuario?.cedula ?? '').trim();
    final esMenorSinCi = _usuario?.esMenorSinCedula == true;
    final ciudad = (_usuario?.ciudadOrigen ?? '').trim();
    final telefono = (_usuario?.telefono ?? '').trim();
    final fotoUrl = (_usuario?.fotoUrl ?? '').trim();
    final rol = (_usuario?.rol ?? '').trim().toLowerCase();
    final isDoctor = rol == 'doctor';
    final isSec = rol == 'secretaria';
    final especialidad = (_doctorData?.especialidad ?? '').trim();
    final colegiatura = (_doctorData?.nroColegiatura ?? '').trim();
    final isDoctorVerified = (_doctorData?.estaAprobado == true) ||
        (_doctorData?.estadoVerificacion?.toLowerCase() == 'aprobado');

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: _isLoading
          ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(theme.primary)))
          : SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth >= 900;
                  final padH = isDesktop ? 24.0 : 16.0;
                  final padV = isDesktop ? 32.0 : 20.0;

                  final headerCard = _buildProfileHeaderCard(
                    theme: theme,
                    isEs: isEs,
                    nombre: nombre,
                    email: email,
                    cedula: cedula,
                    esMenorSinCedula: esMenorSinCi,
                    ciudad: ciudad,
                    telefono: telefono,
                    fotoUrl: fotoUrl,
                    isDoctor: isDoctor,
                    isSec: isSec,
                    isDoctorVerified: isDoctorVerified,
                    especialidad: especialidad.isNotEmpty ? especialidad : null,
                    colegiatura: colegiatura.isNotEmpty ? colegiatura : null,
                    isDesktop: isDesktop,
                  );

                  final editBtn = _buildActionBtn(
                    theme: theme,
                    isOutline: true,
                    label: isEs ? 'Editar perfil y datos básicos' : 'Edit profile & details',
                    icon: Icons.edit_outlined,
                    color: theme.primary,
                    onTap: () async {
                      await context.pushNamed(
                        CreateProfileWidget.routeName,
                        queryParameters: {'rol': isDoctor ? 'Doctor' : (_usuario?.rol ?? 'Paciente'), 'esEdicion': 'true'},
                      );
                      _cargarDatos();
                    },
                  );

                  final logoutBtn = _buildActionBtn(
                    theme: theme,
                    isOutline: false,
                    label: isEs ? 'Cerrar sesión' : 'Sign out',
                    icon: Icons.logout_rounded,
                    color: theme.error,
                    onTap: _confirmarCerrarSesion,
                  );

                  final isAdmin = AdminTenantService.instance.esUsuarioAdmin(rol, email);

                  final settingsCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isAdmin) ...[
                        _buildSectionHeader(theme, isEs ? 'Administración del sistema' : 'System administration'),
                        const SizedBox(height: 8.0),
                        _buildAdminCard(theme, isEs),
                        const SizedBox(height: 22.0),
                      ],
                      if (isDoctor) ...[
                        _buildSectionHeader(theme, isEs ? 'Identidad médica, IA y consultorio' : 'Medical identity, AI & clinic'),
                        const SizedBox(height: 8.0),
                        _buildProfessionalCard(theme, isEs),
                        const SizedBox(height: 22.0),
                      ] else ...[
                        _buildSectionHeader(theme, isEs ? 'Grupo familiar y expedientes' : 'Family group & records'),
                        const SizedBox(height: 8.0),
                        Container(
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            borderRadius: BorderRadius.circular(12.0),
                            border: Border.all(color: theme.borderColor),
                          ),
                          child: _buildTile(
                            theme: theme,
                            icon: Icons.family_restroom_rounded,
                            iconBg: theme.secondaryContainer,
                            iconFg: theme.onSecondaryContainer,
                            title: isEs ? 'Grupo familiar y vincular expediente' : 'Family group & link records',
                            subtitle: isEs
                                ? 'Administra hijos, padres o dependientes bajo tu cuenta'
                                : 'Manage children, parents, or dependents under your account',
                            onTap: () => FamilyLinkingModal.show(
                              context,
                              idUsuario: _usuario?.id ?? currentUserUid,
                              nombreUsuario: nombre,
                              cedulaUsuario: _usuario?.cedula,
                              telefonoUsuario: telefono,
                              emailUsuario: email,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22.0),
                      ],
                      _buildSectionHeader(theme, isEs ? 'Seguridad y preferencias' : 'Security & preferences'),
                      const SizedBox(height: 8.0),
                      _buildPreferencesCard(theme, isEs),
                    ],
                  );

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1200),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isEs ? 'Mi cuenta' : 'My account',
                                        style: isDesktop ? theme.displayLg : theme.displayLgMobile,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        isDoctor
                                            ? (isEs
                                                ? 'Perfil profesional, identidad médica, asistente IA y seguridad.'
                                                : 'Professional profile, medical identity, AI assistant, and security.')
                                            : (isEs
                                                ? 'Administra tus datos personales, grupo familiar y ajustes de la cuenta.'
                                                : 'Manage your personal details, family group, and account settings.'),
                                        style: theme.bodyMd.copyWith(color: theme.secondaryText),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: isEs ? 'Actualizar' : 'Refresh',
                                  icon: Icon(Icons.refresh_rounded, color: theme.secondaryText),
                                  onPressed: _cargarDatos,
                                ),
                              ],
                            ),
                            const SizedBox(height: 24.0),
                            if (isDesktop)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Column(
                                      children: [
                                        headerCard,
                                        const SizedBox(height: 14.0),
                                        editBtn,
                                        const SizedBox(height: 10.0),
                                        logoutBtn,
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 24.0),
                                  Expanded(flex: 8, child: settingsCol),
                                ],
                              )
                            else ...[
                              headerCard,
                              const SizedBox(height: 14.0),
                              editBtn,
                              const SizedBox(height: 22.0),
                              settingsCol,
                              const SizedBox(height: 22.0),
                              logoutBtn,
                              const SizedBox(height: 28.0),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _buildProfileHeaderCard({
    required FlutterFlowTheme theme,
    required bool isEs,
    required String nombre,
    required String email,
    required String cedula,
    required bool esMenorSinCedula,
    required String ciudad,
    required String telefono,
    required String fotoUrl,
    required bool isDoctor,
    required bool isSec,
    required bool isDoctorVerified,
    String? especialidad,
    String? colegiatura,
    required bool isDesktop,
  }) {
    final avatar = Stack(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(9999.0),
          onTap: () async {
            await context.pushNamed(ProfileImageWidget.routeName);
            _cargarDatos();
          },
          child: Container(
            width: isDesktop ? 84.0 : 68.0,
            height: isDesktop ? 84.0 : 68.0,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: theme.borderColor, width: 1.5),
              color: theme.primaryContainer,
            ),
            child: fotoUrl.isNotEmpty
                ? Image.network(
                    fotoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(Icons.person_outline_rounded, size: 38.0, color: theme.onPrimaryContainer),
                  )
                : Icon(Icons.person_outline_rounded, size: 38.0, color: theme.onPrimaryContainer),
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.all(5.0),
            decoration: BoxDecoration(
              color: theme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: theme.cardSurface, width: 2.0),
            ),
            child: Icon(Icons.camera_alt_outlined, color: theme.onPrimary, size: 12.0),
          ),
        ),
      ],
    );

    final roleLabel = isDoctor
        ? (isEs ? 'Médico' : 'Doctor')
        : (isSec ? (isEs ? 'Secretaria' : 'Secretary') : (isEs ? 'Paciente' : 'Patient'));

    Widget metaRow(IconData icon, String text, {bool isWarning = false}) {
      return Padding(
        padding: const EdgeInsets.only(top: 4.0),
        child: Row(
          mainAxisAlignment: isDesktop ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Icon(icon, size: 13.5, color: isWarning ? theme.warning : theme.secondaryText),
            const SizedBox(width: 5.0),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.bodySm.copyWith(
                  color: isWarning ? theme.warning : theme.secondaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final cedulaTexto = cedula.isNotEmpty
        ? '${isEs ? "C.I." : "ID"}: $cedula'
        : (esMenorSinCedula
            ? (isEs ? 'Menor de edad sin C.I.' : 'Minor without ID')
            : (isEs ? 'C.I.: Pendiente por registrar' : 'ID: Pending'));
    final emailTexto = email.isNotEmpty
        ? email
        : (isEs ? 'Correo: Pendiente por registrar' : 'Email: Pending');
    final ciudadTexto = ciudad.isNotEmpty
        ? ciudad
        : (isEs ? 'Ciudad: Pendiente por registrar' : 'City: Pending');

    final details = [
      Wrap(
        alignment: isDesktop ? WrapAlignment.center : WrapAlignment.start,
        spacing: 6,
        runSpacing: 6,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: isSec ? theme.primaryContainer : theme.secondaryContainer,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              roleLabel,
              style: theme.labelSm.copyWith(
                fontSize: 11,
                color: isSec ? theme.onPrimaryContainer : theme.onSecondaryContainer,
              ),
            ),
          ),
          if (isDoctor && isDoctorVerified)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: theme.successContainer,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                isEs ? 'Verificado' : 'Verified',
                style: theme.labelSm.copyWith(fontSize: 11, color: theme.onSuccessContainer),
              ),
            ),
          if (_mfaStatus.isEnabled)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: theme.successContainer,
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 11, color: theme.onSuccessContainer),
                  const SizedBox(width: 3),
                  Text(
                    '2FA',
                    style: theme.labelSm.copyWith(fontSize: 10.5, color: theme.onSuccessContainer),
                  ),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 8.0),
      Text(
        nombre,
        style: theme.headlineMd.copyWith(fontSize: 18),
        textAlign: isDesktop ? TextAlign.center : TextAlign.start,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      if (isDoctor && (especialidad != null || colegiatura != null)) ...[
        const SizedBox(height: 3.0),
        Text(
          [
            if (especialidad != null) especialidad,
            if (colegiatura != null) 'CM $colegiatura',
          ].join(' · '),
          style: theme.labelMd.copyWith(
            color: theme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          textAlign: isDesktop ? TextAlign.center : TextAlign.start,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
      const SizedBox(height: 6.0),
      metaRow(Icons.badge_outlined, cedulaTexto, isWarning: cedula.isEmpty && !esMenorSinCedula),
      metaRow(Icons.email_outlined, emailTexto, isWarning: email.isEmpty),
      metaRow(Icons.location_on_outlined, ciudadTexto, isWarning: ciudad.isEmpty),
      if (telefono.isNotEmpty) metaRow(Icons.phone_outlined, telefono),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: isDesktop
          ? Column(crossAxisAlignment: CrossAxisAlignment.center, children: [avatar, const SizedBox(height: 14.0), ...details])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                avatar,
                const SizedBox(width: 16.0),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: details)),
              ],
            ),
    );
  }

  Widget _buildActionBtn({
    required FlutterFlowTheme theme,
    required bool isOutline,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 42.0,
      child: isOutline
          ? OutlinedButton.icon(
              onPressed: onTap,
              icon: Icon(icon, color: color, size: 17.0),
              label: Text(label, style: theme.labelLg.copyWith(color: color)),
              style: OutlinedButton.styleFrom(
                backgroundColor: theme.cardSurface,
                side: BorderSide(color: theme.borderColor),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
              ),
            )
          : TextButton.icon(
              onPressed: onTap,
              icon: Icon(icon, color: theme.onErrorContainer, size: 18.0),
              label: Text(label, style: theme.labelLg.copyWith(color: theme.onErrorContainer)),
              style: TextButton.styleFrom(
                backgroundColor: theme.errorContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.0),
                  side: BorderSide(color: theme.error.withValues(alpha: 0.25)),
                ),
              ),
            ),
    );
  }

  Widget _buildAdminCard(FlutterFlowTheme theme, bool isEs) {
    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        children: [
          _buildTile(
            theme: theme,
            icon: Icons.dashboard_customize_outlined,
            iconBg: theme.primaryContainer,
            iconFg: theme.onPrimaryContainer,
            title: isEs ? 'Panel y control de cuentas' : 'Accounts dashboard',
            subtitle: isEs ? 'Estadísticas, usuarios, suspender y roles' : 'Metrics, users, roles & control',
            onTap: () => context.goNamed(AdminAccountsDashboardWidget.routeName),
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.admin_panel_settings_outlined,
            iconBg: theme.secondaryContainer,
            iconFg: theme.onSecondaryContainer,
            title: isEs ? 'Aprobación de consultorios' : 'Clinics & tenants approval',
            subtitle: _conteoPendientesAdmin > 0
                ? (isEs ? '$_conteoPendientesAdmin doctores por activar' : '$_conteoPendientesAdmin pending')
                : (isEs ? 'Todos los consultorios activados' : 'All clinics active'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_conteoPendientesAdmin > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                    decoration: BoxDecoration(
                      color: theme.error,
                      borderRadius: BorderRadius.circular(9999.0),
                    ),
                    child: Text(
                      '$_conteoPendientesAdmin',
                      style: theme.labelSm.copyWith(color: Colors.white),
                    ),
                  ),
                const SizedBox(width: 6.0),
                Icon(Icons.chevron_right_rounded, size: 18.0, color: theme.secondaryText),
              ],
            ),
            onTap: () => context.goNamed(AdminDoctorTenantsWidget.routeName),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalCard(FlutterFlowTheme theme, bool isEs) {
    final uid = SupaFlow.client.auth.currentUser?.id ?? currentUserUid;
    final hasGemini = GeminiAiService.instance.hasKey;
    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        children: [
          _buildTile(
            theme: theme,
            icon: Icons.auto_awesome_outlined,
            iconBg: theme.primaryContainer,
            iconFg: theme.onPrimaryContainer,
            title: GeminiAiService.instance.activeModelDisplay,
            subtitle: hasGemini
                ? (isEs ? 'Clave activa · Modelo más reciente automático' : 'Key active · Auto-latest model')
                : (isEs ? 'Configura tu clave para el asistente IA' : 'Configure key for AI assistant'),
            onTap: () async {
              await DoctorGeminiConfigDialog.show(context);
              setState(() {});
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.badge_outlined,
            iconBg: theme.infoContainer,
            iconFg: theme.onInfoContainer,
            title: isEs ? 'Membrete y logotipo médico' : 'Medical letterhead / logo',
            subtitle: isEs ? 'Personaliza encabezados para récipes e informes' : 'Customize headers for reports',
            onTap: () {
              if (uid.isNotEmpty) DoctorLogoConfigDialog.show(context, idDoctor: uid);
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.biotech_outlined,
            iconBg: theme.successContainer,
            iconFg: theme.onSuccessContainer,
            title: isEs ? 'Estudios y procedimientos en consulta' : 'In-office studies & procedures',
            subtitle: isEs ? 'Configura qué estudios realizas y el tiempo que suman' : 'Configure procedures & additional time',
            onTap: () {
              if (uid.isNotEmpty) DoctorStudiesConfigDialog.show(context, idDoctor: uid);
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.account_balance_wallet_outlined,
            iconBg: theme.secondaryContainer,
            iconFg: theme.onSecondaryContainer,
            title: isEs ? 'Datos de pago (Pago Móvil / Transferencia / Zelle)' : 'Clinic payment methods',
            subtitle: isEs ? 'Opcional: cuentas para que el paciente adjunte comprobante' : 'Optional: payment details for patient receipts',
            onTap: () {
              if (uid.isNotEmpty) DoctorPaymentConfigDialog.show(context, idDoctor: uid);
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: (_doctorData?.visibleEnCatalogo ?? true) ? Icons.public_outlined : Icons.visibility_off_outlined,
            iconBg: theme.surfaceVariant,
            iconFg: theme.primaryText,
            title: isEs ? 'Modo Doctor Solo y enlace privado' : 'Solo Doctor Mode & private link',
            subtitle: (_doctorData?.visibleEnCatalogo ?? true)
                ? (isEs ? 'Visible en el catálogo público · Toca para configurar' : 'Visible in public catalog · Tap to configure')
                : (isEs ? 'Modo Solo activo (oculto del catálogo)' : 'Solo Mode active (hidden from catalog)'),
            onTap: () async {
              if (uid.isEmpty) return;
              await DoctorSoloModeDialog.show(
                context,
                idDoctor: uid,
                initialVisible: _doctorData?.visibleEnCatalogo ?? true,
                doctorUsuario: _usuario,
                doctorInfo: _doctorData,
              );
              _cargarDatos();
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.support_agent_rounded,
            iconBg: theme.secondaryContainer,
            iconFg: theme.onSecondaryContainer,
            title: isEs ? 'Soporte técnico y reportes' : 'Technical support & bug reports',
            subtitle: isEs ? 'Envía un ticket o reporte al administrador' : 'Send a support ticket to admin',
            onTap: () {
              if (uid.isEmpty) return;
              DoctorSupportDialog.show(
                context,
                idDoctor: uid,
                doctorNombre: _usuario?.nombre ?? (isEs ? 'Doctor/a' : 'Doctor'),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _mostrarDialogoSolicitarSecretaria(bool isEs) async {
    final uid = SupaFlow.client.auth.currentUser?.id ?? '';
    if (uid.isEmpty) return;
    final emailCtrl = TextEditingController();
    bool enviando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final theme = FlutterFlowTheme.of(ctx);
          return AlertDialog(
            backgroundColor: theme.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.0),
              side: BorderSide(color: theme.borderColor),
            ),
            title: Text(
              isEs ? 'Vincularme como secretaria' : 'Link as a secretary',
              style: theme.titleMd,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEs
                      ? 'Ingresa el correo del médico con quien trabajas. El médico recibirá tu solicitud y, al aceptarla, se habilitará tu panel de Recepción.'
                      : 'Enter the email of the doctor you work with. Once the doctor approves your request, your Reception dashboard will be enabled.',
                  style: theme.bodySm,
                ),
                const SizedBox(height: 14.0),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: theme.bodyMd,
                  decoration: InputDecoration(
                    labelText: isEs ? 'Correo del médico' : 'Doctor email',
                    hintText: isEs ? 'doctor@ejemplo.com' : 'doctor@example.com',
                    filled: true,
                    fillColor: theme.primaryBackground,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.0)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: enviando ? null : () => Navigator.of(ctx).pop(),
                child: Text(isEs ? 'Cancelar' : 'Cancel', style: theme.labelLg.copyWith(color: theme.secondaryText)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.secondary,
                  foregroundColor: theme.onSecondary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                ),
                onPressed: enviando
                    ? null
                    : () async {
                        final emailDoc = emailCtrl.text.trim();
                        if (emailDoc.isEmpty) return;
                        setDialogState(() => enviando = true);
                        try {
                          await SecretaryManagementService().vincularSecretariaConDoctorPorEmail(
                            idSecretaria: uid,
                            emailDoctor: emailDoc,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: theme.secondary,
                                content: Text(
                                  isEs
                                      ? 'Solicitud enviada. Cuando el médico la acepte tendrás acceso al panel de secretaria.'
                                      : 'Request sent. Once the doctor accepts, you will have access to the secretary panel.',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          setDialogState(() => enviando = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: theme.error,
                                content: Text(e.toString().replaceFirst('Exception: ', '')),
                              ),
                            );
                          }
                        }
                      },
                child: enviando
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: theme.onSecondary),
                      )
                    : Text(isEs ? 'Enviar solicitud' : 'Send request', style: theme.labelLg.copyWith(color: theme.onSecondary)),
              ),
            ],
          );
        },
      ),
    );
    emailCtrl.dispose();
  }

  Widget _buildPreferencesCard(FlutterFlowTheme theme, bool isEs) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rolActual = (_usuario?.rol ?? '').trim().toLowerCase();
    final puedeSolicitarSecretaria = rolActual != 'doctor' && rolActual != 'admin' && rolActual != 'administrador';
    return Container(
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.borderColor, width: 1.0),
      ),
      child: Column(
        children: [
          if (puedeSolicitarSecretaria) ...[
            _buildTile(
              theme: theme,
              icon: Icons.support_agent_rounded,
              iconBg: theme.secondaryContainer,
              iconFg: theme.onSecondaryContainer,
              title: isEs ? 'Trabajar como secretaria de un médico' : 'Work as a doctor\'s secretary',
              subtitle: isEs
                  ? 'Envía solicitud a uno o más doctores para gestionar su agenda'
                  : 'Send a request to one or more doctors to manage their schedule',
              onTap: () => _mostrarDialogoSolicitarSecretaria(isEs),
            ),
            Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          ],
          _buildTile(
            theme: theme,
            icon: Icons.lock_outline_rounded,
            iconBg: theme.primaryContainer,
            iconFg: theme.onPrimaryContainer,
            title: isEs ? 'Cambiar contraseña' : 'Change password',
            subtitle: isEs ? 'Actualizar contraseña de acceso' : 'Update account password',
            onTap: () => ChangePasswordDialog.show(context),
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: _mfaStatus.isEnabled ? Icons.verified_user_rounded : Icons.security_outlined,
            iconBg: _mfaStatus.isEnabled ? theme.successContainer : theme.surfaceVariant,
            iconFg: _mfaStatus.isEnabled ? theme.onSuccessContainer : theme.primaryText,
            title: isEs ? 'Verificación en dos pasos (2FA)' : 'Two-factor authentication (2FA)',
            subtitle: _mfaStatus.isEnabled
                ? (isEs
                    ? 'Protección activa con app autenticadora (TOTP)'
                    : 'Active protection with authenticator app (TOTP)')
                : (isEs
                    ? 'Añade un código temporal de 6 dígitos al iniciar sesión'
                    : 'Add a 6-digit temporary code when signing in'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _mfaStatus.isEnabled ? theme.successContainer : theme.surfaceVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _mfaStatus.isEnabled
                        ? (isEs ? 'Activo' : 'Active')
                        : (isEs ? 'Desactivado' : 'Off'),
                    style: theme.labelSm.copyWith(
                      fontSize: 11,
                      color: _mfaStatus.isEnabled ? theme.onSuccessContainer : theme.secondaryText,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 18.0, color: theme.secondaryText),
              ],
            ),
            onTap: () async {
              final changed = await MfaSetupDialog.show(
                context,
                initialStatus: _mfaStatus,
              );
              if (changed == true && mounted) {
                await _cargarDatos();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: _mfaStatus.isEnabled ? theme.success : theme.secondary,
                      content: Text(
                        _mfaStatus.isEnabled
                            ? (isEs
                                ? 'Verificación en dos pasos (2FA) activada correctamente.'
                                : 'Two-factor authentication enabled.')
                            : (isEs
                                ? 'Verificación en dos pasos (2FA) desactivada.'
                                : 'Two-factor authentication disabled.'),
                      ),
                    ),
                  );
                }
              }
            },
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.notifications_outlined,
            iconBg: theme.warningContainer,
            iconFg: theme.onWarningContainer,
            title: isEs ? 'Preferencias de notificaciones' : 'Notification preferences',
            subtitle: isEs ? 'Configurar qué alertas recibir' : 'Configure alert preferences',
            onTap: () => NotificationPreferencesDialog.show(context, isDoctor: rolActual == 'doctor'),
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          _buildTile(
            theme: theme,
            icon: Icons.language_rounded,
            iconBg: theme.successContainer,
            iconFg: theme.onSuccessContainer,
            title: isEs ? 'Idioma del sistema' : 'System language',
            subtitle: isEs ? 'Español' : 'English',
            trailing: OutlinedButton(
              onPressed: () async {
                await I18nService.instance.setLanguage(isEs ? 'en' : 'es');
                setState(() {});
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                isEs ? 'Cambiar a EN' : 'Switch to ES',
                style: theme.labelMd.copyWith(color: theme.primary),
              ),
            ),
          ),
          Divider(height: 1.0, indent: 64.0, color: theme.borderColor),
          ListTile(
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: theme.surfaceVariant,
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: theme.primaryText,
                size: 20.0,
              ),
            ),
            title: Text(isEs ? 'Modo oscuro' : 'Dark mode', style: theme.labelLg),
            subtitle: Text(
              isDark ? (isEs ? 'Activado' : 'Enabled') : (isEs ? 'Desactivado' : 'Disabled'),
              style: theme.bodySm,
            ),
            trailing: Switch.adaptive(
              value: isDark,
              activeTrackColor: theme.primary,
              onChanged: (val) {
                MyApp.of(context).setThemeMode(val ? ThemeMode.dark : ThemeMode.light);
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(FlutterFlowTheme theme, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 2.0),
      child: Text(title, style: theme.titleMd),
    );
  }

  Widget _buildTile({
    required FlutterFlowTheme theme,
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(8.0),
        ),
        child: Icon(icon, color: iconFg, size: 20.0),
      ),
      title: Text(title, style: theme.labelLg),
      subtitle: subtitle != null ? Text(subtitle, style: theme.bodySm) : null,
      trailing: trailing ?? Icon(Icons.chevron_right_rounded, size: 18.0, color: theme.secondaryText),
    );
  }
}
