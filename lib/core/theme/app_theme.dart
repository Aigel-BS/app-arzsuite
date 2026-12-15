import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'cl_tokens.dart';

export 'cl_tokens.dart';

/// Sistema de Diseño Centro Libanés · HOOD · v1.0.0
/// Implementación centralizada basada en `tokens.json`.
class AppTheme {
  // ── Colores de compatibilidad con vistas existentes (mapeados a tokens) ──
  static const Color primaryColor = Color(0xFF6E5E00); // sys.color.light.primary
  static const Color primaryDark = Color(0xFF534600);  // sys.color.light.accent
  static const Color secondaryColor = Color(0xFF645E50); // sys.color.light.secondary
  static const Color accentGold = Color(0xFF968120);   // sys.color.light.brand (PMS 872 C)
  static const Color vibrantGold = Color(0xFFE0C563);  // sys.color.dark.primary

  // Alert Colors (roles del sistema)
  static const Color successColor = Color(0xFF066D40);
  static const Color warningColor = Color(0xFF855300);
  static const Color dangerColor = Color(0xFFB4271F);

  // Neutral Colors (adaptados a las paletas cálidas / cedro del sistema)
  static const Color neutral900 = Color(0xFF1D1B16); // onSurface light
  static const Color neutral800 = Color(0xFF193128); // surfaceContainerLow dark
  static const Color neutral700 = Color(0xFF2B483D); // surfaceContainerHighest dark
  static const Color neutral600 = Color(0xFF4C4639); // onSurfaceVariant light
  static const Color neutral500 = Color(0xFF645E50); // secondary light
  static const Color neutral400 = Color(0xFF7D7768); // outline light
  static const Color neutral300 = Color(0xFFE0D9C9); // outlineVariant light
  static const Color neutral200 = Color(0xFFE5E2DB); // surfaceContainerHighest light
  static const Color neutral100 = Color(0xFFF1EEE6); // surfaceContainer light / onSurface dark
  static const Color neutral50 = Color(0xFFF4F0E9);  // surface light
  static const Color surfaceColor = Color(0xFFFFFFFF); // surfaceContainerLow light

  // Border Radiuses (sys.shape)
  static const double borderRadiusSmall = ClTokens.radiusSmall; // 8.0
  static const double borderRadiusMedium = ClTokens.radiusMedium; // 12.0
  static const double borderRadiusGlobal = ClTokens.radiusLargeIncreased; // 20.0
  static const double borderRadiusLarge = ClTokens.radiusExtraLarge; // 28.0

  // Paddings and Margins (sys.space)
  static const double spacingSmall = ClTokens.space3;  // 8.0
  static const double spacingMedium = ClTokens.space5; // 16.0
  static const double spacingLarge = ClTokens.space6;  // 20.0 (marginCompact)

  // Responsive Breakpoints
  static const double breakpointMobile = 576.0;
  static const double breakpointTablet = 768.0;
  static const double breakpointDesktop = 992.0;
  static const double breakpointLargeDesktop = 1200.0;

  // Max Container Widths
  static const double containerMaxWidthTablet = 720.0;
  static const double containerMaxWidthDesktop = 960.0;
  static const double containerMaxWidthLargeDesktop = 1140.0;

  // ---------------------------------------------------------------------------
  // Escala tipográfica Inter (11 roles de M3 + 4 en ClTypography)
  // ---------------------------------------------------------------------------
  static TextTheme _buildTextTheme(Color onSurface, Color onSurfaceVariant) {
    return TextTheme(
      displaySmall: GoogleFonts.inter(
        fontSize: 34,
        height: 38 / 34,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.85,
        color: onSurface,
      ),
      headlineLarge: GoogleFonts.inter(
        fontSize: 30,
        height: 36 / 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.66,
        color: onSurface,
      ),
      headlineMedium: GoogleFonts.inter(
        fontSize: 26,
        height: 32 / 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: onSurface,
      ),
      headlineSmall: GoogleFonts.inter(
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.33,
        color: onSurface,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 20,
        height: 26 / 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: onSurface,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: onSurface,
      ),
      titleSmall: GoogleFonts.inter(
        fontSize: 16,
        height: 22 / 16,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: onSurface,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: onSurface,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: onSurfaceVariant,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 13,
        height: 18 / 13,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: onSurfaceVariant,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 16,
        height: 20 / 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: onSurface,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 14,
        height: 18 / 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: onSurface,
      ),
      labelSmall: GoogleFonts.inter(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: onSurfaceVariant,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Light Theme (Champaña intenso)
  // ---------------------------------------------------------------------------
  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: Color(0xFF6E5E00),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFEEE2C4),
      onPrimaryContainer: Color(0xFF534600),
      secondary: Color(0xFF645E50),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFE9E2D1),
      onSecondaryContainer: Color(0xFF201B0E),
      error: Color(0xFFB4271F),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFFE9E5),
      onErrorContainer: Color(0xFF93000B),
      surface: Color(0xFFF4F0E9),
      onSurface: Color(0xFF1D1B16),
      onSurfaceVariant: Color(0xFF4C4639),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFFFFFFF),
      surfaceContainer: Color(0xFFF1EEE6),
      surfaceContainerHigh: Color(0xFFEBE8E0),
      surfaceContainerHighest: Color(0xFFE5E2DB),
      outline: Color(0xFF7D7768),
      outlineVariant: Color(0xFFE0D9C9),
      inverseSurface: Color(0xFF33302B),
      onInverseSurface: Color(0xFFF4F0E9),
      inversePrimary: Color(0xFFE0C563),
    );

    final textTheme = _buildTextTheme(colorScheme.onSurface, colorScheme.onSurfaceVariant);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      extensions: [
        ClColors.light,
        ClTypography.fromColor(colorScheme.onSurface, ClColors.light.accent),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ClTokens.space5,
          vertical: ClTokens.space5,
        ),
        labelStyle: textTheme.labelMedium?.copyWith(color: colorScheme.onSurfaceVariant),
        hintStyle: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
        errorMaxLines: 4,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.surfaceContainerHigh,
          disabledForegroundColor: colorScheme.onSurface.withValues(alpha: 0.38),
          minimumSize: const Size.fromHeight(ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.buttonPaddingX),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.surfaceContainerHigh,
          disabledForegroundColor: colorScheme.onSurface.withValues(alpha: 0.38),
          minimumSize: const Size(0, ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: ClTokens.buttonPaddingX,
            vertical: 14,
          ),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          minimumSize: const Size(0, ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.buttonPaddingX),
          side: BorderSide(color: colorScheme.primary, width: ClTokens.buttonOutlineWidth),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ClColors.light.accent,
          minimumSize: const Size(0, ClTokens.buttonHeightCompact),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.space5),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.primary,
        labelStyle: textTheme.labelMedium!,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(color: colorScheme.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: ClTokens.space5, vertical: 8),
        shape: const StadiumBorder(),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(ClTokens.radiusExtraLarge)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: NoTransitionsBuilder(),
          TargetPlatform.iOS: NoTransitionsBuilder(),
          TargetPlatform.linux: NoTransitionsBuilder(),
          TargetPlatform.macOS: NoTransitionsBuilder(),
          TargetPlatform.windows: NoTransitionsBuilder(),
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Dark Theme (Noche de cedro)
  // ---------------------------------------------------------------------------
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: Color(0xFFE0C563),
      onPrimary: Color(0xFF1D1B16),
      primaryContainer: Color(0xFF534600),
      onPrimaryContainer: Color(0xFFEEE2C4),
      secondary: Color(0xFFBEC9C1),
      onSecondary: Color(0xFF1B352C),
      secondaryContainer: Color(0xFF2F4C42),
      onSecondaryContainer: Color(0xFFDAE5DD),
      error: Color(0xFFFFB4A5),
      onError: Color(0xFF690000),
      errorContainer: Color(0xFF93000B),
      onErrorContainer: Color(0xFFFFDAD3),
      surface: Color(0xFF121E1A),
      onSurface: Color(0xFFF1EEE6),
      onSurfaceVariant: Color(0xFFBEC9C1),
      surfaceContainerLowest: Color(0xFF0D1512),
      surfaceContainerLow: Color(0xFF193128),
      surfaceContainer: Color(0xFF1B352C),
      surfaceContainerHigh: Color(0xFF223F35),
      surfaceContainerHighest: Color(0xFF2B483D),
      outline: Color(0xFF89938C),
      outlineVariant: Color(0xFF2F4C42),
      inverseSurface: Color(0xFFF1EEE6),
      onInverseSurface: Color(0xFF33302B),
      inversePrimary: Color(0xFF6E5E00),
    );

    final textTheme = _buildTextTheme(colorScheme.onSurface, colorScheme.onSurfaceVariant);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      extensions: [
        ClColors.dark,
        ClTypography.fromColor(colorScheme.onSurface, ClColors.dark.accent),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ClTokens.space5,
          vertical: ClTokens.space5,
        ),
        labelStyle: textTheme.labelMedium?.copyWith(color: colorScheme.onSurfaceVariant),
        hintStyle: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
        errorMaxLines: 4,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.outline, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.surfaceContainerHigh,
          disabledForegroundColor: colorScheme.onSurface.withValues(alpha: 0.38),
          minimumSize: const Size.fromHeight(ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.buttonPaddingX),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.surfaceContainerHigh,
          disabledForegroundColor: colorScheme.onSurface.withValues(alpha: 0.38),
          minimumSize: const Size(0, ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(
            horizontal: ClTokens.buttonPaddingX,
            vertical: 14,
          ),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          minimumSize: const Size(0, ClTokens.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.buttonPaddingX),
          side: BorderSide(color: colorScheme.primary, width: ClTokens.buttonOutlineWidth),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ClColors.dark.accent,
          minimumSize: const Size(0, ClTokens.buttonHeightCompact),
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.space5),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.07), width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.primary,
        labelStyle: textTheme.labelMedium!,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(color: colorScheme.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: ClTokens.space5, vertical: 8),
        shape: const StadiumBorder(),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(ClTokens.radiusExtraLarge)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: NoTransitionsBuilder(),
          TargetPlatform.iOS: NoTransitionsBuilder(),
          TargetPlatform.linux: NoTransitionsBuilder(),
          TargetPlatform.macOS: NoTransitionsBuilder(),
          TargetPlatform.windows: NoTransitionsBuilder(),
        },
      ),
    );
  }
}

/// A clean builder that strips away sliding and fading effects for immediate SPA-like navigation.
class NoTransitionsBuilder extends PageTransitionsBuilder {
  const NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
