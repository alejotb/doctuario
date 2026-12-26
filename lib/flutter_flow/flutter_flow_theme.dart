// ignore_for_file: overridden_fields, annotate_overrides

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:shared_preferences/shared_preferences.dart';

const kThemeModeKey = '__theme_mode__';

SharedPreferences? _prefs;

abstract class FlutterFlowTheme {
  static Future initialize() async =>
      _prefs = await SharedPreferences.getInstance();

  static ThemeMode get themeMode {
    final darkMode = _prefs?.getBool(kThemeModeKey);
    return darkMode == null
        ? ThemeMode.system
        : darkMode
            ? ThemeMode.dark
            : ThemeMode.light;
  }

  static void saveThemeMode(ThemeMode mode) => mode == ThemeMode.system
      ? _prefs?.remove(kThemeModeKey)
      : _prefs?.setBool(kThemeModeKey, mode == ThemeMode.dark);

  static FlutterFlowTheme of(BuildContext context) {
    // Suscribe todas las vistas a cambios de idioma (ES/EN) automáticamente.
    Localizations.maybeLocaleOf(context);
    return Theme.of(context).brightness == Brightness.dark
        ? DarkModeTheme()
        : LightModeTheme();
  }

  @Deprecated('Use primary instead')
  Color get primaryColor => primary;
  @Deprecated('Use secondary instead')
  Color get secondaryColor => secondary;
  @Deprecated('Use tertiary instead')
  Color get tertiaryColor => tertiary;

  late Color primary;
  late Color secondary;
  late Color tertiary;
  late Color alternate;
  late Color primaryText;
  late Color secondaryText;
  late Color primaryBackground;
  late Color secondaryBackground;
  late Color accent1;
  late Color accent2;
  late Color accent3;
  late Color accent4;
  late Color success;
  late Color warning;
  late Color error;
  late Color info;

  bool get isDark => this is DarkModeTheme;

  // Stitch Surface & Outline hierarchy
  Color get cardSurface => isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
  Color get surfaceVariant => isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
  Color get surfaceTint => surfaceVariant;
  Color get borderColor => isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get outlineStrong => isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);

  // Stitch Primary & Secondary containers / on-colors
  Color get onPrimary => isDark ? const Color(0xFF001D32) : const Color(0xFFFFFFFF);
  Color get primaryHover => isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7);
  Color get primaryContainer => isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE7F2FF);
  Color get onPrimaryContainer => isDark ? const Color(0xFFE0F2FE) : const Color(0xFF003352);

  Color get onSecondary => isDark ? const Color(0xFF00201D) : const Color(0xFFFFFFFF);
  Color get secondaryContainer => isDark ? const Color(0xFF115E59) : const Color(0xFFD8F5F1);
  Color get onSecondaryContainer => isDark ? const Color(0xFFCCFBF1) : const Color(0xFF003733);

  // Stitch Semantic Containers (dark-mode high contrast aware — sin tonos marrones)
  Color get successContainer => isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5);
  Color get onSuccessContainer => isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46);
  Color get infoContainer => isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE7F2FF);
  Color get onInfoContainer => isDark ? const Color(0xFFBAE6FD) : const Color(0xFF004B74);
  Color get warningContainer => isDark ? const Color(0xFF232C4A) : const Color(0xFFFFFBEB);
  Color get onWarningContainer => isDark ? const Color(0xFFC7D2FE) : const Color(0xFF92400E);
  Color get errorContainer => isDark ? const Color(0xFF4C0519) : const Color(0xFFFFF1F2);
  Color get onErrorContainer => isDark ? const Color(0xFFFECDD3) : const Color(0xFF9F1239);

  // Stitch Direct Text Style Tokens (Plus Jakarta Sans + Inter)
  TextStyle get displayLg => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 36.0,
        height: 44.0 / 36.0,
        letterSpacing: -0.7,
        fontWeight: FontWeight.w700,
      );
  TextStyle get displayLgMobile => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 26.0,
        height: 32.0 / 26.0,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w700,
      );
  TextStyle get headlineLg => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 24.0,
        height: 32.0 / 24.0,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w700,
      );
  TextStyle get headlineMd => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 20.0,
        height: 28.0 / 20.0,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w600,
      );
  TextStyle get titleMd => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 16.0,
        height: 24.0 / 16.0,
        letterSpacing: -0.1,
        fontWeight: FontWeight.w600,
      );
  TextStyle get bodyLg => GoogleFonts.inter(
        color: primaryText,
        fontSize: 16.0,
        height: 24.0 / 16.0,
        fontWeight: FontWeight.w400,
      );
  TextStyle get bodyMd => GoogleFonts.inter(
        color: primaryText,
        fontSize: 14.0,
        height: 20.0 / 14.0,
        fontWeight: FontWeight.w400,
      );
  TextStyle get bodySm => GoogleFonts.inter(
        color: secondaryText,
        fontSize: 13.0,
        height: 18.0 / 13.0,
        fontWeight: FontWeight.w400,
      );
  TextStyle get labelLg => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 14.0,
        height: 20.0 / 14.0,
        fontWeight: FontWeight.w600,
      );
  TextStyle get labelMd => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 12.0,
        height: 16.0 / 12.0,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w600,
      );
  TextStyle get labelSm => GoogleFonts.plusJakartaSans(
        color: secondaryText,
        fontSize: 12.0,
        height: 14.0 / 12.0,
        letterSpacing: 0.2,
        fontWeight: FontWeight.w600,
      );
  TextStyle get metricLg => GoogleFonts.plusJakartaSans(
        color: primaryText,
        fontSize: 24.0,
        height: 30.0 / 24.0,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  FFDesignTokens get designToken => FFDesignTokens(this);

  @Deprecated('Use displaySmallFamily instead')
  String get title1Family => displaySmallFamily;
  @Deprecated('Use displaySmall instead')
  TextStyle get title1 => typography.displaySmall;
  @Deprecated('Use headlineMediumFamily instead')
  String get title2Family => typography.headlineMediumFamily;
  @Deprecated('Use headlineMedium instead')
  TextStyle get title2 => typography.headlineMedium;
  @Deprecated('Use headlineSmallFamily instead')
  String get title3Family => typography.headlineSmallFamily;
  @Deprecated('Use headlineSmall instead')
  TextStyle get title3 => typography.headlineSmall;
  @Deprecated('Use titleMediumFamily instead')
  String get subtitle1Family => typography.titleMediumFamily;
  @Deprecated('Use titleMedium instead')
  TextStyle get subtitle1 => typography.titleMedium;
  @Deprecated('Use titleSmallFamily instead')
  String get subtitle2Family => typography.titleSmallFamily;
  @Deprecated('Use titleSmall instead')
  TextStyle get subtitle2 => typography.titleSmall;
  @Deprecated('Use bodyMediumFamily instead')
  String get bodyText1Family => typography.bodyMediumFamily;
  @Deprecated('Use bodyMedium instead')
  TextStyle get bodyText1 => typography.bodyMedium;
  @Deprecated('Use bodySmallFamily instead')
  String get bodyText2Family => typography.bodySmallFamily;
  @Deprecated('Use bodySmall instead')
  TextStyle get bodyText2 => typography.bodySmall;

  String get displayLargeFamily => typography.displayLargeFamily;
  bool get displayLargeIsCustom => typography.displayLargeIsCustom;
  TextStyle get displayLarge => typography.displayLarge;
  String get displayMediumFamily => typography.displayMediumFamily;
  bool get displayMediumIsCustom => typography.displayMediumIsCustom;
  TextStyle get displayMedium => typography.displayMedium;
  String get displaySmallFamily => typography.displaySmallFamily;
  bool get displaySmallIsCustom => typography.displaySmallIsCustom;
  TextStyle get displaySmall => typography.displaySmall;
  String get headlineLargeFamily => typography.headlineLargeFamily;
  bool get headlineLargeIsCustom => typography.headlineLargeIsCustom;
  TextStyle get headlineLarge => typography.headlineLarge;
  String get headlineMediumFamily => typography.headlineMediumFamily;
  bool get headlineMediumIsCustom => typography.headlineMediumIsCustom;
  TextStyle get headlineMedium => typography.headlineMedium;
  String get headlineSmallFamily => typography.headlineSmallFamily;
  bool get headlineSmallIsCustom => typography.headlineSmallIsCustom;
  TextStyle get headlineSmall => typography.headlineSmall;
  String get titleLargeFamily => typography.titleLargeFamily;
  bool get titleLargeIsCustom => typography.titleLargeIsCustom;
  TextStyle get titleLarge => typography.titleLarge;
  String get titleMediumFamily => typography.titleMediumFamily;
  bool get titleMediumIsCustom => typography.titleMediumIsCustom;
  TextStyle get titleMedium => typography.titleMedium;
  String get titleSmallFamily => typography.titleSmallFamily;
  bool get titleSmallIsCustom => typography.titleSmallIsCustom;
  TextStyle get titleSmall => typography.titleSmall;
  String get labelLargeFamily => typography.labelLargeFamily;
  bool get labelLargeIsCustom => typography.labelLargeIsCustom;
  TextStyle get labelLarge => typography.labelLarge;
  String get labelMediumFamily => typography.labelMediumFamily;
  bool get labelMediumIsCustom => typography.labelMediumIsCustom;
  TextStyle get labelMedium => typography.labelMedium;
  String get labelSmallFamily => typography.labelSmallFamily;
  bool get labelSmallIsCustom => typography.labelSmallIsCustom;
  TextStyle get labelSmall => typography.labelSmall;
  String get bodyLargeFamily => typography.bodyLargeFamily;
  bool get bodyLargeIsCustom => typography.bodyLargeIsCustom;
  TextStyle get bodyLarge => typography.bodyLarge;
  String get bodyMediumFamily => typography.bodyMediumFamily;
  bool get bodyMediumIsCustom => typography.bodyMediumIsCustom;
  TextStyle get bodyMedium => typography.bodyMedium;
  String get bodySmallFamily => typography.bodySmallFamily;
  bool get bodySmallIsCustom => typography.bodySmallIsCustom;
  TextStyle get bodySmall => typography.bodySmall;

  Typography get typography => ThemeTypography(this);
}

class LightModeTheme extends FlutterFlowTheme {
  @Deprecated('Use primary instead')
  Color get primaryColor => primary;
  @Deprecated('Use secondary instead')
  Color get secondaryColor => secondary;
  @Deprecated('Use tertiary instead')
  Color get tertiaryColor => tertiary;

  late Color primary = const Color(0xFF0369A1);
  late Color secondary = const Color(0xFF0F766E);
  late Color tertiary = const Color(0xFFD97706);
  late Color alternate = const Color(0xFFE2E8F0);
  late Color primaryText = const Color(0xFF0F172A);
  late Color secondaryText = const Color(0xFF475569);
  late Color primaryBackground = const Color(0xFFF8FAFC);
  late Color secondaryBackground = const Color(0xFFFFFFFF);
  late Color accent1 = const Color(0xFFE7F2FF);
  late Color accent2 = const Color(0xFFD8F5F1);
  late Color accent3 = const Color(0xFFFFFBEB);
  late Color accent4 = const Color(0xFFF1F5F9);
  late Color success = const Color(0xFF059669);
  late Color warning = const Color(0xFFD97706);
  late Color error = const Color(0xFFE11D48);
  late Color info = const Color(0xFF0284C7);
}

abstract class Typography {
  String get displayLargeFamily;
  bool get displayLargeIsCustom;
  TextStyle get displayLarge;
  String get displayMediumFamily;
  bool get displayMediumIsCustom;
  TextStyle get displayMedium;
  String get displaySmallFamily;
  bool get displaySmallIsCustom;
  TextStyle get displaySmall;
  String get headlineLargeFamily;
  bool get headlineLargeIsCustom;
  TextStyle get headlineLarge;
  String get headlineMediumFamily;
  bool get headlineMediumIsCustom;
  TextStyle get headlineMedium;
  String get headlineSmallFamily;
  bool get headlineSmallIsCustom;
  TextStyle get headlineSmall;
  String get titleLargeFamily;
  bool get titleLargeIsCustom;
  TextStyle get titleLarge;
  String get titleMediumFamily;
  bool get titleMediumIsCustom;
  TextStyle get titleMedium;
  String get titleSmallFamily;
  bool get titleSmallIsCustom;
  TextStyle get titleSmall;
  String get labelLargeFamily;
  bool get labelLargeIsCustom;
  TextStyle get labelLarge;
  String get labelMediumFamily;
  bool get labelMediumIsCustom;
  TextStyle get labelMedium;
  String get labelSmallFamily;
  bool get labelSmallIsCustom;
  TextStyle get labelSmall;
  String get bodyLargeFamily;
  bool get bodyLargeIsCustom;
  TextStyle get bodyLarge;
  String get bodyMediumFamily;
  bool get bodyMediumIsCustom;
  TextStyle get bodyMedium;
  String get bodySmallFamily;
  bool get bodySmallIsCustom;
  TextStyle get bodySmall;
}

class ThemeTypography extends Typography {
  ThemeTypography(this.theme);

  final FlutterFlowTheme theme;

  String get displayLargeFamily => 'Plus Jakarta Sans';
  bool get displayLargeIsCustom => false;
  TextStyle get displayLarge => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w700,
        fontSize: 36.0,
        letterSpacing: -0.7,
        height: 44.0 / 36.0,
      );
  String get displayMediumFamily => 'Plus Jakarta Sans';
  bool get displayMediumIsCustom => false;
  TextStyle get displayMedium => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w700,
        fontSize: 30.0,
        letterSpacing: -0.5,
      );
  String get displaySmallFamily => 'Plus Jakarta Sans';
  bool get displaySmallIsCustom => false;
  TextStyle get displaySmall => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w700,
        fontSize: 26.0,
        letterSpacing: -0.4,
      );
  String get headlineLargeFamily => 'Plus Jakarta Sans';
  bool get headlineLargeIsCustom => false;
  TextStyle get headlineLarge => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w700,
        fontSize: 24.0,
        letterSpacing: -0.3,
      );
  String get headlineMediumFamily => 'Plus Jakarta Sans';
  bool get headlineMediumIsCustom => false;
  TextStyle get headlineMedium => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 20.0,
        letterSpacing: -0.2,
      );
  String get headlineSmallFamily => 'Plus Jakarta Sans';
  bool get headlineSmallIsCustom => false;
  TextStyle get headlineSmall => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 18.0,
        letterSpacing: -0.15,
      );
  String get titleLargeFamily => 'Plus Jakarta Sans';
  bool get titleLargeIsCustom => false;
  TextStyle get titleLarge => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 18.0,
        letterSpacing: -0.1,
      );
  String get titleMediumFamily => 'Plus Jakarta Sans';
  bool get titleMediumIsCustom => false;
  TextStyle get titleMedium => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 16.0,
        letterSpacing: -0.1,
      );
  String get titleSmallFamily => 'Plus Jakarta Sans';
  bool get titleSmallIsCustom => false;
  TextStyle get titleSmall => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 14.0,
      );
  String get labelLargeFamily => 'Plus Jakarta Sans';
  bool get labelLargeIsCustom => false;
  TextStyle get labelLarge => GoogleFonts.plusJakartaSans(
        color: theme.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 14.0,
      );
  String get labelMediumFamily => 'Plus Jakarta Sans';
  bool get labelMediumIsCustom => false;
  TextStyle get labelMedium => GoogleFonts.plusJakartaSans(
        color: theme.secondaryText,
        fontWeight: FontWeight.w600,
        fontSize: 12.0,
        letterSpacing: 0.1,
      );
  String get labelSmallFamily => 'Plus Jakarta Sans';
  bool get labelSmallIsCustom => false;
  TextStyle get labelSmall => GoogleFonts.plusJakartaSans(
        color: theme.secondaryText,
        fontWeight: FontWeight.w600,
        fontSize: 12.0,
        letterSpacing: 0.2,
      );
  String get bodyLargeFamily => 'Inter';
  bool get bodyLargeIsCustom => false;
  TextStyle get bodyLarge => GoogleFonts.inter(
        color: theme.primaryText,
        fontWeight: FontWeight.w400,
        fontSize: 16.0,
      );
  String get bodyMediumFamily => 'Inter';
  bool get bodyMediumIsCustom => false;
  TextStyle get bodyMedium => GoogleFonts.inter(
        color: theme.primaryText,
        fontWeight: FontWeight.w400,
        fontSize: 14.0,
      );
  String get bodySmallFamily => 'Inter';
  bool get bodySmallIsCustom => false;
  TextStyle get bodySmall => GoogleFonts.inter(
        color: theme.secondaryText,
        fontWeight: FontWeight.w400,
        fontSize: 13.0,
      );
}

class DarkModeTheme extends FlutterFlowTheme {
  @Deprecated('Use primary instead')
  Color get primaryColor => primary;
  @Deprecated('Use secondary instead')
  Color get secondaryColor => secondary;
  @Deprecated('Use tertiary instead')
  Color get tertiaryColor => tertiary;

  late Color primary = const Color(0xFF38BDF8);
  late Color secondary = const Color(0xFF2DD4BF);
  late Color tertiary = const Color(0xFF818CF8);
  late Color alternate = const Color(0xFF334155);
  late Color primaryText = const Color(0xFFF8FAFC);
  late Color secondaryText = const Color(0xFF9FACBF);
  late Color primaryBackground = const Color(0xFF0F172A);
  late Color secondaryBackground = const Color(0xFF1E293B);
  late Color accent1 = const Color(0xFF0C4A6E);
  late Color accent2 = const Color(0xFF115E59);
  late Color accent3 = const Color(0xFF232C4A);
  late Color accent4 = const Color(0xFF334155);
  late Color success = const Color(0xFF10B981);
  late Color warning = const Color(0xFF818CF8);
  late Color error = const Color(0xFFFB7185);
  late Color info = const Color(0xFF38BDF8);
}

class FFDesignTokens {
  const FFDesignTokens(this.theme);
  final FlutterFlowTheme theme;
  FFSpacing get spacing => const FFSpacing();
  FFRadius get radius => const FFRadius();
  FFShadows get shadow => FFShadows(theme);
}

class FFSpacing {
  const FFSpacing();
  double get xs => 4.0;
  double get sm => 8.0;
  double get md => 16.0;
  double get lg => 24.0;
  double get xl => 32.0;
  double get section => 40.0;
}

class FFRadius {
  const FFRadius();
  double get sm => 6.0;
  double get base => 8.0;
  double get md => 12.0;
  double get lg => 16.0;
  double get xl => 20.0;
  double get full => 9999.0;
}

class FFShadows {
  const FFShadows(this.theme);
  final FlutterFlowTheme theme;
  // Stitch flat aesthetic: ultra-subtle optional elevation only for overlays/modals
  BoxShadow get sm => BoxShadow(
      blurRadius: 2.0,
      color: Colors.black.withValues(alpha: theme.isDark ? 0.16 : 0.04),
      offset: const Offset(0.0, 1.0),
      spreadRadius: 0.0);
  BoxShadow get md => BoxShadow(
      blurRadius: 8.0,
      color: Colors.black.withValues(alpha: theme.isDark ? 0.24 : 0.06),
      offset: const Offset(0.0, 2.0),
      spreadRadius: 0.0);
  BoxShadow get lg => BoxShadow(
      blurRadius: 16.0,
      color: Colors.black.withValues(alpha: theme.isDark ? 0.32 : 0.08),
      offset: const Offset(0.0, 6.0),
      spreadRadius: 0.0);
  BoxShadow get xl => BoxShadow(
      blurRadius: 24.0,
      color: Colors.black.withValues(alpha: theme.isDark ? 0.40 : 0.12),
      offset: const Offset(0.0, 12.0),
      spreadRadius: 0.0);
}

extension TextStyleHelper on TextStyle {
  TextStyle override({
    TextStyle? font,
    String? fontFamily,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    FontStyle? fontStyle,
    bool useGoogleFonts = false,
    TextDecoration? decoration,
    double? lineHeight,
    List<Shadow>? shadows,
    String? package,
  }) {
    if (useGoogleFonts && fontFamily != null && fontFamily.isNotEmpty) {
      font = GoogleFonts.getFont(fontFamily,
          fontWeight: fontWeight ?? this.fontWeight,
          fontStyle: fontStyle ?? this.fontStyle);
    }

    return font != null
        ? font.copyWith(
            color: color ?? this.color,
            fontSize: fontSize ?? this.fontSize,
            letterSpacing: letterSpacing ?? this.letterSpacing,
            fontWeight: fontWeight ?? this.fontWeight,
            fontStyle: fontStyle ?? this.fontStyle,
            decoration: decoration,
            height: lineHeight,
            shadows: shadows,
          )
        : copyWith(
            fontFamily: fontFamily,
            package: package,
            color: color,
            fontSize: fontSize,
            letterSpacing: letterSpacing,
            fontWeight: fontWeight,
            fontStyle: fontStyle,
            decoration: decoration,
            height: lineHeight,
            shadows: shadows,
          );
  }
}
