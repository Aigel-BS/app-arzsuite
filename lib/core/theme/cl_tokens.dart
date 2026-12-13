import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Extensión de colores del Sistema de Diseño Centro Libanés · HOOD · v1.0.0
/// Generada a partir de `tokens.json` (`sys.color.light` y `sys.color.dark`).
@immutable
class ClColors extends ThemeExtension<ClColors> {
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  final Color accent;
  final Color accentContainer;

  final Color backdropTop;
  final Color backdropBottom;

  final Color navContainer;
  final Color navOnContainer;
  final Color navActive;

  final Color brand;

  const ClColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.accent,
    required this.accentContainer,
    required this.backdropTop,
    required this.backdropBottom,
    required this.navContainer,
    required this.navOnContainer,
    required this.navActive,
    required this.brand,
  });

  static const ClColors light = ClColors(
    success: Color(0xFF066D40),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFDFF3E5),
    onSuccessContainer: Color(0xFF00522E),
    warning: Color(0xFF855300),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFCEBDC),
    onWarningContainer: Color(0xFF653E00),
    info: Color(0xFF266291),
    onInfo: Color(0xFFFFFFFF),
    infoContainer: Color(0xFFE3EFFF),
    onInfoContainer: Color(0xFF004A75),
    accent: Color(0xFF534600),
    accentContainer: Color(0xFFF5EDDB),
    backdropTop: Color(0xFFD8BE84),
    backdropBottom: Color(0xFFF5F0E7),
    navContainer: Color(0xFF1D1B16),
    navOnContainer: Color(0xFFCDC6B6),
    navActive: Color(0xFFE0C563),
    brand: Color(0xFF968120),
  );

  static const ClColors dark = ClColors(
    success: Color(0xFF81D8A4),
    onSuccess: Color(0xFF00391E),
    successContainer: Color(0xFF00522E),
    onSuccessContainer: Color(0xFFCAEAD5),
    warning: Color(0xFFFFB961),
    onWarning: Color(0xFF462A00),
    warningContainer: Color(0xFF653E00),
    onWarningContainer: Color(0xFFF7DEC6),
    info: Color(0xFF9ACBFF),
    onInfo: Color(0xFF003352),
    infoContainer: Color(0xFF004A75),
    onInfoContainer: Color(0xFFCFE4FF),
    accent: Color(0xFFEEE2C4),
    accentContainer: Color(0xFF31432F),
    backdropTop: Color(0xFF132820),
    backdropBottom: Color(0xFF0B1813),
    navContainer: Color(0xFF0D1512),
    navOnContainer: Color(0xFFBEC9C1),
    navActive: Color(0xFFE0C563),
    brand: Color(0xFF968120),
  );

  @override
  ClColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? accent,
    Color? accentContainer,
    Color? backdropTop,
    Color? backdropBottom,
    Color? navContainer,
    Color? navOnContainer,
    Color? navActive,
    Color? brand,
  }) {
    return ClColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      accent: accent ?? this.accent,
      accentContainer: accentContainer ?? this.accentContainer,
      backdropTop: backdropTop ?? this.backdropTop,
      backdropBottom: backdropBottom ?? this.backdropBottom,
      navContainer: navContainer ?? this.navContainer,
      navOnContainer: navOnContainer ?? this.navOnContainer,
      navActive: navActive ?? this.navActive,
      brand: brand ?? this.brand,
    );
  }

  @override
  ClColors lerp(ThemeExtension<ClColors>? other, double t) {
    if (other is! ClColors) return this;
    return ClColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t)!,
      backdropTop: Color.lerp(backdropTop, other.backdropTop, t)!,
      backdropBottom: Color.lerp(backdropBottom, other.backdropBottom, t)!,
      navContainer: Color.lerp(navContainer, other.navContainer, t)!,
      navOnContainer: Color.lerp(navOnContainer, other.navOnContainer, t)!,
      navActive: Color.lerp(navActive, other.navActive, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
    );
  }
}

/// Extensión tipográfica con los 4 roles propios de la app (`eyebrow`, `fieldText`, `dataLarge`, `dataMedium`).
@immutable
class ClTypography extends ThemeExtension<ClTypography> {
  final TextStyle eyebrow;
  final TextStyle fieldText;
  final TextStyle dataLarge;
  final TextStyle dataMedium;

  const ClTypography({
    required this.eyebrow,
    required this.fieldText,
    required this.dataLarge,
    required this.dataMedium,
  });

  factory ClTypography.fromColor(Color onSurface, Color accent) {
    return ClTypography(
      eyebrow: GoogleFonts.inter(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
        color: accent,
      ),
      fieldText: GoogleFonts.inter(
        fontSize: 18,
        height: 24 / 18,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: onSurface,
      ),
      dataLarge: GoogleFonts.inter(
        fontSize: 26,
        height: 32 / 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.26,
        color: onSurface,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      dataMedium: GoogleFonts.inter(
        fontSize: 20,
        height: 26 / 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: onSurface,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  ClTypography copyWith({
    TextStyle? eyebrow,
    TextStyle? fieldText,
    TextStyle? dataLarge,
    TextStyle? dataMedium,
  }) {
    return ClTypography(
      eyebrow: eyebrow ?? this.eyebrow,
      fieldText: fieldText ?? this.fieldText,
      dataLarge: dataLarge ?? this.dataLarge,
      dataMedium: dataMedium ?? this.dataMedium,
    );
  }

  @override
  ClTypography lerp(ThemeExtension<ClTypography>? other, double t) {
    if (other is! ClTypography) return this;
    return ClTypography(
      eyebrow: TextStyle.lerp(eyebrow, other.eyebrow, t)!,
      fieldText: TextStyle.lerp(fieldText, other.fieldText, t)!,
      dataLarge: TextStyle.lerp(dataLarge, other.dataLarge, t)!,
      dataMedium: TextStyle.lerp(dataMedium, other.dataMedium, t)!,
    );
  }
}

/// Dimensiones, espacios, formas y duraciones de `tokens.json`.
class ClTokens {
  // sys.space
  static const double space0 = 0;
  static const double space1 = 2;
  static const double space2 = 4;
  static const double space3 = 8;
  static const double space4 = 12;
  static const double space5 = 16;
  static const double space6 = 20;
  static const double space7 = 24;
  static const double space8 = 32;
  static const double space9 = 40;
  static const double space10 = 48;
  static const double space11 = 64;

  // sys.shape
  static const double radiusNone = 0;
  static const double radiusSmall = 8;
  static const double radiusMedium = 12;
  static const double radiusLarge = 16;
  static const double radiusLargeIncreased = 20;
  static const double radiusExtraLarge = 28;
  static const double radiusFull = 9999;

  // sys.layout
  static const double marginCompact = 20;
  static const double gutter = 12;
  static const int columnsCompact = 4;
  static const double minTouchTarget = 48;
  static const double bottomBarClearance = 112;
  static const double maxReadingWidth = 640;

  // comp medidas
  static const double buttonHeight = 52;
  static const double buttonHeightCompact = 44;
  static const double buttonPaddingX = 24;
  static const double buttonOutlineWidth = 1.5;

  static const double iconButtonSize = 44;
  static const double iconButtonTouchTarget = 48;

  static const double textFieldHeight = 56;
  static const double codeCellHeight = 60;

  static const double topAppBarHeight = 56;
  static const double topAppBarMainHeight = 64;

  static const double navBarHeight = 68;
  static const double navBarMargin = 16;
  static const double navIndicatorWidth = 52;
  static const double navIndicatorHeight = 32;

  static const double heroHeight = 494;
  static const double heroDetailHeight = 420;
  static const double heroUnderTopBar = 100;
  static const double heroFadeLength = 100;
  static const double heroOverlapNext = 24;

  static const double listItemMinHeight = 64;
  static const double listItemIconBox = 40;

  // Sombras (sys.elevation)
  static List<BoxShadow> elevationLevel1(bool isDark) => isDark
      ? [
          const BoxShadow(
            color: Color(0x40000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ]
      : [
          const BoxShadow(
            color: Color(0x0F1E1B16),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
          const BoxShadow(
            color: Color(0x0D1E1B16),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ];

  static List<BoxShadow> elevationLevel2(bool isDark) => isDark
      ? []
      : [
          const BoxShadow(
            color: Color(0x1F1E1B16),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ];

  static List<BoxShadow> elevationLevel3(bool isDark) => [
        BoxShadow(
          color: Color(isDark ? 0x73000000 : 0x40000000),
          blurRadius: 30,
          offset: const Offset(0, 10),
        ),
      ];
}

extension ClThemeContext on BuildContext {
  ClColors get clColors => Theme.of(this).extension<ClColors>() ?? ClColors.light;
  ClTypography get clType =>
      Theme.of(this).extension<ClTypography>() ??
      ClTypography.fromColor(
        Theme.of(this).colorScheme.onSurface,
        (Theme.of(this).extension<ClColors>() ?? ClColors.light).accent,
      );
}
