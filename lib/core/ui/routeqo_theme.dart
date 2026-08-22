import 'package:flutter/material.dart';

import '../widgets/app_toast.dart';
import 'app_tokens.dart';

/// Brand colors shared with the routeqo commerce portal.
abstract final class RouteqoColors {
  static const Color ink = Color(0xFF101828);
  static const Color blue = Color(0xFF2457D6);
  static const Color lime = Color(0xFFB8F36B);
  static const Color softBlue = Color(0xFFEAF0FF);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color softPaper = Color(0xFFF8FAFC);
  static const Color muted = Color(0xFF667085);
  static const Color borderSoft = Color(0xFFE4E7EC);
  static const Color borderMedium = Color(0xFFD0D5DD);
  static const Color layerHover = Color(0xFFEEF2F6);

  static const Color darkSurface = Color(0xFF172033);
  static const Color darkSurfaceSecondary = Color(0xFF1D2940);
  static const Color darkLayerHover = Color(0xFF263550);
  static const Color darkPrimaryContainer = Color(0xFF1D3472);
  static const Color darkMuted = Color(0xFFB8C1D1);
  static const Color darkBorderSoft = Color(0xFF2A3852);
  static const Color darkBorderMedium = Color(0xFF40506B);
}

abstract final class RouteqoTheme {
  static final ColorScheme lightColorScheme =
      ColorScheme.fromSeed(
        seedColor: RouteqoColors.blue,
        brightness: Brightness.light,
      ).copyWith(
        primary: RouteqoColors.blue,
        onPrimary: RouteqoColors.paper,
        primaryContainer: RouteqoColors.softBlue,
        onPrimaryContainer: RouteqoColors.ink,
        secondary: RouteqoColors.muted,
        onSecondary: RouteqoColors.paper,
        secondaryContainer: RouteqoColors.layerHover,
        onSecondaryContainer: RouteqoColors.ink,
        // Material's tertiary role carries routeqo's lime success/accent color.
        tertiary: RouteqoColors.lime,
        onTertiary: RouteqoColors.ink,
        tertiaryContainer: RouteqoColors.lime,
        onTertiaryContainer: RouteqoColors.ink,
        error: const Color(0xFFBA1A1A),
        onError: RouteqoColors.paper,
        errorContainer: const Color(0xFFFFDAD6),
        onErrorContainer: const Color(0xFF410002),
        surface: RouteqoColors.paper,
        onSurface: RouteqoColors.ink,
        surfaceDim: RouteqoColors.borderSoft,
        surfaceBright: RouteqoColors.paper,
        surfaceContainerLowest: RouteqoColors.paper,
        surfaceContainerLow: RouteqoColors.softPaper,
        surfaceContainer: RouteqoColors.softPaper,
        surfaceContainerHigh: RouteqoColors.layerHover,
        surfaceContainerHighest: RouteqoColors.layerHover,
        onSurfaceVariant: RouteqoColors.muted,
        outline: RouteqoColors.borderMedium,
        outlineVariant: RouteqoColors.borderSoft,
        shadow: RouteqoColors.ink,
        scrim: Colors.black,
        inverseSurface: RouteqoColors.ink,
        onInverseSurface: RouteqoColors.paper,
        inversePrimary: RouteqoColors.lime,
        surfaceTint: RouteqoColors.blue,
      );

  static final ColorScheme darkColorScheme =
      ColorScheme.fromSeed(
        seedColor: RouteqoColors.blue,
        brightness: Brightness.dark,
      ).copyWith(
        primary: RouteqoColors.blue,
        onPrimary: RouteqoColors.paper,
        primaryContainer: RouteqoColors.darkPrimaryContainer,
        onPrimaryContainer: RouteqoColors.softBlue,
        secondary: RouteqoColors.darkMuted,
        onSecondary: RouteqoColors.ink,
        secondaryContainer: RouteqoColors.darkLayerHover,
        onSecondaryContainer: RouteqoColors.paper,
        tertiary: RouteqoColors.lime,
        onTertiary: RouteqoColors.ink,
        tertiaryContainer: RouteqoColors.lime,
        onTertiaryContainer: RouteqoColors.ink,
        error: const Color(0xFFFFB4AB),
        onError: const Color(0xFF690005),
        errorContainer: const Color(0xFF4F1111),
        onErrorContainer: const Color(0xFFFFDAD6),
        surface: RouteqoColors.darkSurface,
        onSurface: RouteqoColors.paper,
        surfaceDim: RouteqoColors.ink,
        surfaceBright: RouteqoColors.darkLayerHover,
        surfaceContainerLowest: RouteqoColors.ink,
        surfaceContainerLow: RouteqoColors.darkSurface,
        surfaceContainer: RouteqoColors.darkSurface,
        surfaceContainerHigh: RouteqoColors.darkSurfaceSecondary,
        surfaceContainerHighest: RouteqoColors.darkLayerHover,
        onSurfaceVariant: RouteqoColors.darkMuted,
        outline: RouteqoColors.darkBorderMedium,
        outlineVariant: RouteqoColors.darkBorderSoft,
        shadow: Colors.black,
        scrim: Colors.black,
        inverseSurface: RouteqoColors.paper,
        onInverseSurface: RouteqoColors.ink,
        inversePrimary: RouteqoColors.blue,
        surfaceTint: RouteqoColors.blue,
      );

  static ThemeData light() => _build(
    colorScheme: lightColorScheme,
    backgroundColor: RouteqoColors.softPaper,
  );

  static ThemeData dark() =>
      _build(colorScheme: darkColorScheme, backgroundColor: RouteqoColors.ink);

  static ThemeData _build({
    required ColorScheme colorScheme,
    required Color backgroundColor,
  }) {
    final textTheme = _buildTextTheme(colorScheme);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.medium),
      borderSide: BorderSide(color: colorScheme.outlineVariant),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.medium),
      borderSide: BorderSide(color: colorScheme.primary, width: 1.2),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      canvasColor: colorScheme.surface,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHigh,
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: focusedBorder,
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: focusedBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
          ),
          side: BorderSide(color: colorScheme.outline),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.small),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: const StadiumBorder(),
        backgroundColor: colorScheme.surfaceContainerHigh,
        selectedColor: colorScheme.primaryContainer,
        secondarySelectedColor: colorScheme.primaryContainer,
        labelStyle: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => textTheme.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: RouteqoColors.ink,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: RouteqoColors.blue,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.small),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => textTheme.labelLarge?.copyWith(
            color: states.contains(WidgetState.selected)
                ? RouteqoColors.paper
                : const Color(0xFFD0D7E4),
            fontWeight: FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? RouteqoColors.paper
                : const Color(0xFFD0D7E4),
          ),
        ),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: RouteqoColors.lime,
        textColor: RouteqoColors.ink,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return RouteqoColors.blue;
          return colorScheme.surfaceContainerHighest;
        }),
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) return RouteqoColors.lime;
          return colorScheme.onSurfaceVariant;
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: colorScheme.primaryContainer,
        circularTrackColor: colorScheme.primaryContainer,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 3,
        modalElevation: 4,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.large),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: AppToastTheme.build(
        colorScheme: colorScheme,
        textTheme: textTheme,
      ),
    );
  }

  static TextTheme _buildTextTheme(ColorScheme colorScheme) {
    final base = colorScheme.brightness == Brightness.dark
        ? Typography.material2021(platform: TargetPlatform.android).white
        : Typography.material2021(platform: TargetPlatform.android).black;

    return base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: 44,
        height: 1.08,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 30,
        height: 1.12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 26,
        height: 1.15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 22,
        height: 1.18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 17,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: colorScheme.onSurface,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.35,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: colorScheme.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}
