import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '/auth/supabase_auth/auth_util.dart';
import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import '/main.dart';
import '../my_account/notifications/notifications_modal_widget.dart';
import '../services/i18n_service.dart';
import '../services/notifications_service.dart';
import '../services/patient_location_service.dart';
import 'user_profile_modal.dart';

class NavBarItemDef {
  final IconData icon;
  final String label;
  const NavBarItemDef(this.icon, this.label);
}

/// Barra de navegación adaptativa (Top Bar en escritorio / AppBar + BottomBar en móvil)
/// conectada al tema claro/oscuro de FlutterFlowTheme.
class AppNavigationShell extends StatelessWidget {
  final Widget body;
  final List<NavBarItemDef> navDefs;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final String roleBadge;
  final String? doctorSubtitle;
  final List<Widget>? actions;
  final bool showLocationSelector;
  final String rol;
  final String userNombre;
  final String userGenero;
  final String userFotoUrl;
  final bool disableResizeToAvoidBottomInset;
  final VoidCallback onProfileUpdated;

  const AppNavigationShell({
    super.key,
    required this.body,
    required this.navDefs,
    required this.currentIndex,
    required this.onTap,
    required this.roleBadge,
    this.doctorSubtitle,
    this.actions,
    this.showLocationSelector = false,
    required this.rol,
    required this.userNombre,
    required this.userGenero,
    required this.userFotoUrl,
    this.disableResizeToAvoidBottomInset = false,
    required this.onProfileUpdated,
  });

  String _formatDoctorHeaderTitle(bool isEs) {
    final raw = userNombre.trim();
    if (raw.isEmpty) return 'Doctor';
    final isFemale = userGenero.toLowerCase().startsWith('f') || userGenero.toLowerCase().contains('muj');
    final prefix = isFemale ? (isEs ? 'Dra.' : 'Dr.') : 'Dr.';
    return '$prefix ${raw.replaceAll(RegExp(r'^(dr\.|dra\.|doctor|doctora)\s+', caseSensitive: false), '').trim()}';
  }

  Widget _buildBrandLogo(BuildContext context, {required double size, required double fontSz, String? sub}) {
    final title = context.findAncestorWidgetOfExactType<MyApp>()?.appTitle ?? 'Doctuario';
    final isProntu = title.toLowerCase().contains('prontu');
    final theme = FlutterFlowTheme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(
          isProntu ? 'assets/images/prontudoc_logo.png' : 'assets/images/doctuario_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
      const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(
          isProntu ? 'ProntuDoc' : 'Doctuario',
          style: GoogleFonts.plusJakartaSans(
            fontSize: fontSz,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: theme.primaryText,
          ),
        ),
        if (sub != null && sub.isNotEmpty)
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: fontSz * 0.58,
              fontWeight: FontWeight.w600,
              color: theme.secondaryText,
            ),
          ),
      ]),
    ]);
  }

  Widget _buildRolePill(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final isSec = rol == 'secretaria';
    final bgColor = isSec ? theme.primaryContainer : theme.secondaryContainer;
    final fgColor = isSec ? theme.onPrimaryContainer : theme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        roleBadge,
        style: theme.labelSm.copyWith(color: fgColor, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildThemeToggle(BuildContext context, {double size = 36}) {
    final theme = FlutterFlowTheme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () => MyApp.of(context).setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark),
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: theme.cardSurface,
          shape: BoxShape.circle,
          border: Border.all(color: theme.borderColor),
        ),
        child: Icon(
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          size: size * 0.5,
          color: isDark ? theme.warning : theme.secondaryText,
        ),
      ),
    );
  }

  Widget _buildLanguageSwitcher(BuildContext context, {bool compact = false}) {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    return InkWell(
      onTap: () => I18nService.instance.setLanguage(isEs ? 'en' : 'es'),
      borderRadius: BorderRadius.circular(9999),
      child: Container(
        height: compact ? 32 : 36,
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
        decoration: BoxDecoration(
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: theme.borderColor),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.language_rounded, size: compact ? 14 : 16, color: theme.secondaryText),
          const SizedBox(width: 4),
          Text(
            isEs ? 'ES' : 'EN',
            style: theme.labelMd.copyWith(color: theme.primaryText, fontSize: compact ? 11.5 : 12),
          ),
        ]),
      ),
    );
  }

  Widget _buildNotificationBell(BuildContext context, {double size = 36}) {
    final theme = FlutterFlowTheme.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: NotificationsService.instance.unreadCountNotifier,
      builder: (_, count, __) => Builder(
        builder: (bellCtx) => InkWell(
          onTap: () {
            if ((SupaFlow.client.auth.currentUser?.id ?? '').isEmpty) {
              promptGuestLoginModal(context, I18nService.instance.isSpanish);
              return;
            }
            NotificationsModalWidget.show(bellCtx);
          },
          borderRadius: BorderRadius.circular(9999),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: theme.cardSurface,
              shape: BoxShape.circle,
              border: Border.all(color: theme.borderColor),
            ),
            child: Stack(alignment: Alignment.center, children: [
              Icon(Icons.notifications_outlined, size: size * 0.52, color: theme.secondaryText),
              if (count > 0)
                Positioned(
                  top: size * 0.18,
                  right: size * 0.2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: theme.error,
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.cardSurface, width: 1.5),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationSelector(BuildContext context, {bool isMobile = false, double? desktopMaxWidth}) {
    final theme = FlutterFlowTheme.of(context);
    return ValueListenableBuilder<String>(
      valueListenable: PatientLocationService.instance.currentLocationNotifier,
      builder: (_, location, __) {
        final label = isMobile ? PatientLocationService.instance.currentCityOnly : location;
        return InkWell(
          onTap: () => PatientLocationService.instance.mostrarSelectorUbicacion(context),
          borderRadius: BorderRadius.circular(9999),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12, vertical: isMobile ? 6 : 7),
            decoration: BoxDecoration(
              color: theme.surfaceVariant,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_on_outlined, size: 15, color: theme.primary),
              const SizedBox(width: 5),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isMobile ? 220 : (desktopMaxWidth ?? 220)),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.labelMd.copyWith(color: theme.primaryText),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.edit_outlined, size: 13, color: theme.secondaryText),
            ]),
          ),
        );
      },
    );
  }

  Widget _buildUserAvatar(BuildContext context, {bool showNamePill = false, bool compact = false}) {
    final isEs = I18nService.instance.isSpanish;
    final theme = FlutterFlowTheme.of(context);
    final currentUserId = SupaFlow.client.auth.currentUser?.id ?? '';
    if (currentUserId.isEmpty) {
      return OutlinedButton.icon(
        onPressed: () => context.pushNamed(Login1Widget.routeName),
        icon: Icon(Icons.login_rounded, size: compact ? 15 : 17, color: theme.primary),
        label: Text(
          isEs ? 'Entrar' : 'Sign In',
          style: theme.labelLg.copyWith(
            color: theme.primary,
            fontSize: compact ? 12.5 : 14,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: theme.cardSurface,
          side: BorderSide(color: theme.borderColor),
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: compact ? 6 : 8),
          minimumSize: Size(0, compact ? 32 : 36),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }

    final photo = userFotoUrl.isNotEmpty ? userFotoUrl : currentUserPhoto;
    final initials = userNombre.trim().isNotEmpty
        ? userNombre
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e.isNotEmpty ? e[0].toUpperCase() : '')
            .join()
        : (rol == 'secretaria' ? 'SE' : 'US');

    final double avatarSize = showNamePill ? 24 : (compact ? 32 : 36);
    final avatar = Container(
      width: avatarSize,
      height: avatarSize,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: rol == 'secretaria' ? theme.secondary : theme.primaryContainer,
        border: Border.all(color: theme.borderColor, width: 1),
      ),
      child: photo.isNotEmpty
          ? Image.network(
              photo,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  initials,
                  style: theme.labelSm.copyWith(
                    fontSize: avatarSize * 0.42,
                    color: rol == 'secretaria' ? theme.onSecondary : theme.onPrimaryContainer,
                  ),
                ),
              ),
            )
          : Center(
              child: Text(
                initials,
                style: theme.labelSm.copyWith(
                  fontSize: avatarSize * 0.42,
                  color: rol == 'secretaria' ? theme.onSecondary : theme.onPrimaryContainer,
                ),
              ),
            ),
    );

    final displayName = rol == 'doctor'
        ? _formatDoctorHeaderTitle(isEs)
        : (userNombre.trim().isNotEmpty ? userNombre.trim() : (isEs ? 'Mi cuenta' : 'My account'));

    final isAccountSelected = currentIndex == navDefs.length - 1;

    return Builder(
      builder: (avatarCtx) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          await UserProfileModal.show(avatarCtx, isDoctorView: rol == 'doctor');
          onProfileUpdated();
        },
        child: showNamePill
            ? Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: isAccountSelected ? theme.primaryContainer : theme.cardSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isAccountSelected ? theme.primary.withValues(alpha: 0.35) : theme.borderColor,
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  avatar,
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 136),
                    child: Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.labelMd.copyWith(
                        color: isAccountSelected ? theme.onPrimaryContainer : theme.primaryText,
                      ),
                    ),
                  ),
                ]),
              )
            : avatar,
      ),
    );
  }

  static void promptGuestLoginModal(BuildContext context, bool isEs) {
    final theme = FlutterFlowTheme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        title: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.lock_outline_rounded, color: theme.onPrimaryContainer, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isEs ? 'Acceso Requerido' : 'Sign In Required',
              style: theme.titleMd,
            ),
          ),
        ]),
        content: Text(
          isEs
              ? 'Esta función requiere una cuenta en Doctuario. Inicia sesión o regístrate para gestionar citas y consultar información médica.'
              : 'This feature requires a Doctuario account. Sign in or register to manage appointments and records.',
          style: theme.bodyMd.copyWith(color: theme.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isEs ? 'Explorar' : 'Explore', style: theme.labelLg.copyWith(color: theme.secondaryText)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.primary,
              foregroundColor: theme.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              context.pushNamed(Login1Widget.routeName);
            },
            child: Text(isEs ? 'Iniciar Sesión' : 'Sign In', style: theme.labelLg.copyWith(color: theme.onPrimary)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 900;
    final isCompactDesktop = isDesktop && screenWidth < 1180;
    final theme = FlutterFlowTheme.of(context);
    final desktopItems = (isDesktop && navDefs.length > 1) ? navDefs.sublist(0, navDefs.length - 1) : navDefs;
    final desktopCurIdx = currentIndex < desktopItems.length ? currentIndex : -1;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentIndex != 0) onTap(0);
      },
      child: Scaffold(
        backgroundColor: theme.primaryBackground,
        resizeToAvoidBottomInset: !disableResizeToAvoidBottomInset,
        appBar: isDesktop
            ? PreferredSize(
                preferredSize: const Size.fromHeight(64),
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: theme.cardSurface,
                    border: Border(bottom: BorderSide(color: theme.borderColor, width: 1)),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1320),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: isCompactDesktop ? 16 : 24),
                          child: Row(
                            children: [
                              // Left: Brand + Role Pill + Location Selector
                              InkWell(
                                onTap: () => onTap(0),
                                borderRadius: BorderRadius.circular(8),
                                child: _buildBrandLogo(
                                  context,
                                  size: 36,
                                  fontSz: 20,
                                  sub: doctorSubtitle,
                                ),
                              ),
                              if (roleBadge.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                _buildRolePill(context),
                              ],
                              if (showLocationSelector) ...[
                                Container(
                                  height: 20,
                                  width: 1,
                                  color: theme.borderColor,
                                  margin: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                _buildLocationSelector(
                                  context,
                                  isMobile: false,
                                  desktopMaxWidth: isCompactDesktop ? 150 : 210,
                                ),
                              ],

                              // Center: Navigation tabs
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Center(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List.generate(desktopItems.length, (i) {
                                          final it = desktopItems[i];
                                          final isSelected = i == desktopCurIdx;
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 2),
                                            child: InkWell(
                                              onTap: () => onTap(i),
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: isCompactDesktop ? 10 : 14,
                                                  vertical: 8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? theme.primaryContainer : Colors.transparent,
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                                  Icon(
                                                    it.icon,
                                                    size: 18,
                                                    color: isSelected ? theme.onPrimaryContainer : theme.secondaryText,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    it.label,
                                                    style: theme.labelLg.copyWith(
                                                      fontSize: isCompactDesktop ? 13 : 14,
                                                      color: isSelected ? theme.onPrimaryContainer : theme.secondaryText,
                                                    ),
                                                  ),
                                                ]),
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Right: Utilities & Account
                              if (actions != null) ...actions!,
                              _buildThemeToggle(context),
                              const SizedBox(width: 8),
                              _buildLanguageSwitcher(context),
                              const SizedBox(width: 8),
                              _buildNotificationBell(context),
                              const SizedBox(width: 8),
                              _buildUserAvatar(context, showNamePill: screenWidth >= 1060),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : AppBar(
                backgroundColor: theme.cardSurface,
                elevation: 0,
                toolbarHeight: 56,
                centerTitle: false,
                automaticallyImplyLeading: false,
                titleSpacing: 16,
                shape: Border(bottom: BorderSide(color: theme.borderColor, width: 1)),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => onTap(0),
                      borderRadius: BorderRadius.circular(8),
                      child: _buildBrandLogo(context, size: 30, fontSz: 16, sub: doctorSubtitle),
                    ),
                    if (roleBadge.isNotEmpty && screenWidth >= 390) ...[
                      const SizedBox(width: 8),
                      _buildRolePill(context),
                    ],
                  ],
                ),
                actions: [
                  if (actions != null) ...actions!,
                  Center(child: _buildThemeToggle(context, size: 32)),
                  const SizedBox(width: 6),
                  Center(child: _buildLanguageSwitcher(context, compact: true)),
                  const SizedBox(width: 6),
                  Center(child: _buildNotificationBell(context, size: 32)),
                  const SizedBox(width: 6),
                  Center(child: _buildUserAvatar(context, compact: true)),
                  const SizedBox(width: 12),
                ],
                bottom: showLocationSelector
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(44),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            border: Border(
                              top: BorderSide(color: theme.borderColor.withValues(alpha: 0.5), width: 0.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildLocationSelector(context, isMobile: false, desktopMaxWidth: 500),
                              ),
                            ],
                          ),
                        ),
                      )
                    : null,
              ),
        body: body,
        bottomNavigationBar: isDesktop
            ? null
            : Container(
                decoration: BoxDecoration(
                  color: theme.cardSurface,
                  border: Border(top: BorderSide(color: theme.borderColor, width: 1)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 64,
                    child: Row(
                      children: List.generate(navDefs.length, (i) {
                        final it = navDefs[i];
                        final isSelected = i == currentIndex;
                        return Expanded(
                          child: InkWell(
                            onTap: () => onTap(i),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isSelected ? theme.primaryContainer : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Icon(
                                      it.icon,
                                      size: 21,
                                      color: isSelected ? theme.onPrimaryContainer : theme.secondaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    it.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.labelSm.copyWith(
                                      fontSize: 11,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? theme.primary : theme.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
