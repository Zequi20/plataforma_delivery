import 'package:flutter/material.dart';

abstract final class AppColors {
  // Shared ecosystem palette. Keep semantic names here so feature widgets do
  // not need to know the concrete colour values used by the brand.
  static const Color primary = Color(0xFF1769E0);
  static const Color primaryDark = Color(0xFF0B3B91);
  static const Color primaryLight = Color(0xFFE8F1FF);
  static const Color background = Color(0xFFF4F8FF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF1F5FB);
  static const Color textPrimary = Color(0xFF0D1B2A);
  static const Color textSecondary = Color(0xFF5E6B7A);
  static const Color border = Color(0xFFD9E2F0);
  static const Color success = Color(0xFF1B8A5A);
  static const Color warning = Color(0xFFC77A00);
  static const Color error = Color(0xFFC62828);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color secondary = Color(0xFF316A97);
  static const Color secondaryContainer = Color(0xFFCFE5FF);
  static const Color onSecondaryContainer = Color(0xFF001D32);
  static const Color tertiary = Color(0xFF006B5B);
  static const Color tertiaryContainer = Color(0xFF77F8DC);
  static const Color onTertiaryContainer = Color(0xFF00201A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF410002);

  // Legacy aliases kept for existing feature code and older integrations.
  static const Color franceBlue = primary;
  static const Color franceBlueDark = Color(0xFF9CCAFF);
  static const Color franceBlueContainer = primaryLight;
  static const Color onFranceBlueContainer = Color(0xFF06275F);
  static const Color franceBlueContainerDark = Color(0xFF123E8C);
  static const Color onFranceBlueContainerDark = primaryLight;

  static const Color darkBackground = Color(0xFF0B1220);
  static const Color darkSurface = Color(0xFF121C2D);
  static const Color darkSurfaceSecondary = Color(0xFF1A2940);
  static const Color darkTextPrimary = Color(0xFFF5F8FF);
  static const Color darkTextSecondary = Color(0xFFB7C4D8);
  static const Color darkBorder = Color(0xFF2C3C55);
  static const Color darkSecondary = Color(0xFF9CCAFF);
  static const Color darkOnPrimary = Color(0xFF003258);
  static const Color darkOnSecondary = Color(0xFF003352);
  static const Color darkSecondaryContainer = Color(0xFF164A70);
  static const Color darkOnSecondaryContainer = Color(0xFFCFE5FF);
  static const Color darkTertiary = Color(0xFF56DBC2);
  static const Color darkOnTertiary = Color(0xFF00382F);
  static const Color darkTertiaryContainer = Color(0xFF005143);
  static const Color darkOnTertiaryContainer = Color(0xFF77F8DC);
}

abstract final class AppInsets {
  static const EdgeInsets listPage = EdgeInsets.fromLTRB(20, 12, 20, 32);
  static const EdgeInsets bottomBarSafeArea = EdgeInsets.fromLTRB(
    20,
    8,
    20,
    16,
  );
  static const EdgeInsets bottomBarContent = EdgeInsets.fromLTRB(
    16,
    12,
    16,
    12,
  );

  static const EdgeInsets card = EdgeInsets.all(16);
  static const EdgeInsets cardCompact = EdgeInsets.all(16);

  static const EdgeInsets messageHorizontal = EdgeInsets.symmetric(
    horizontal: 20,
  );

  static const EdgeInsets pillCompact = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 4,
  );
  static const EdgeInsets pillDefault = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  );
}

abstract final class AppRadii {
  static const double small = 10;
  static const double medium = 16;
  static const double large = 24;

  static const double card = medium;
  static const double bottomBar = large;
  static const double pill = 999;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}
