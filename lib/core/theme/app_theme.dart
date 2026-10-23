import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  // ── Stripe color tokens ───────────────────────────────────────────────────
  static const Color primary         = Color(0xFF533AFD); // Deep Violet
  static const Color primaryDark     = Color(0xFF3D28E0); // Deeper Violet
  static const Color washedViolet    = Color(0xFFB9B9F9);
  static const Color softViolet      = Color(0xFF8087FF);
  static const Color background      = Color(0xFFFFFFFF); // Platinum White
  static const Color surface         = Color(0xFFF8FAFD); // Porcelain White
  static const Color surfaceVariant  = Color(0xFFE5EDF5); // Powder Blue
  static const Color surfaceElevated = Color(0xFFEEF4FB);
  static const Color border          = Color(0xFFD8D6DF); // Stone Gray
  static const Color profit          = Color(0xFF81B81A); // Accent Green
  static const Color loss            = Color(0xFFFF6118); // Vibrant Orange
  static const Color textPrimary     = Color(0xFF061B31); // Midnight Ink
  static const Color textSecondary   = Color(0xFF50617A); // Slate Blue
  static const Color textTertiary    = Color(0xFF64748D); // Ghost Gray
  static const Color amber           = Color(0xFFF5A623);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: background,

    colorScheme: const ColorScheme.light(
      primary: primary,
      secondary: primaryDark,
      surface: surface,
      error: loss,
      onPrimary: Colors.white,
      onSurface: textPrimary,
    ),

    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      titleTextStyle: TextStyle(
        color: textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: primary.withValues(alpha: 0.10),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: on ? FontWeight.w600 : FontWeight.w400,
          color: on ? primary : textSecondary,
          letterSpacing: 0.2,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return IconThemeData(color: on ? primary : textSecondary, size: 22);
      }),
    ),

    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rLg)),
      margin: EdgeInsets.zero,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ds.rSm),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ds.rSm),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ds.rSm),
        borderSide: const BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ds.rSm),
        borderSide: const BorderSide(color: loss),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Ds.rSm),
        borderSide: const BorderSide(color: loss, width: 1.5),
      ),
      labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
      hintStyle: TextStyle(color: textTertiary.withValues(alpha: 0.70), fontSize: 14),
      errorStyle: const TextStyle(color: loss, fontSize: 11),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rSm)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0.1,
        ),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        minimumSize: const Size(double.infinity, 52),
        side: const BorderSide(color: primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rSm)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: CircleBorder(),
    ),

    sliderTheme: SliderThemeData(
      activeTrackColor: primary,
      inactiveTrackColor: surfaceVariant,
      thumbColor: primary,
      overlayColor: primary.withValues(alpha: 0.10),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    ),

    dividerTheme: const DividerThemeData(
      color: border,
      thickness: 1,
      space: 0,
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: textPrimary,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rMd)),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: background,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rXl)),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: background,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: surfaceVariant,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: surfaceVariant,
      selectedColor: primary.withValues(alpha: 0.10),
      side: BorderSide(color: border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ds.rSm)),
      labelStyle: const TextStyle(fontSize: 13, color: textPrimary),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    textTheme: const TextTheme(
      displayLarge:  TextStyle(color: textPrimary, fontWeight: FontWeight.w300, fontSize: 40, letterSpacing: -1.5),
      headlineLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w300, fontSize: 28, letterSpacing: -0.5),
      headlineMedium:TextStyle(color: textPrimary, fontWeight: FontWeight.w400, fontSize: 22, letterSpacing: -0.3),
      titleLarge:    TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 18, letterSpacing: -0.2),
      titleMedium:   TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
      bodyLarge:     TextStyle(color: textPrimary, fontSize: 15, height: 1.55),
      bodyMedium:    TextStyle(color: textSecondary, fontSize: 14, height: 1.5),
      bodySmall:     TextStyle(color: textSecondary, fontSize: 12, height: 1.4),
      labelLarge:    TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w500),
      labelMedium:   TextStyle(color: textSecondary, fontSize: 12),
      labelSmall:    TextStyle(color: textTertiary, fontSize: 11, letterSpacing: 0.4),
    ),
  );
}

// Design-system spacing, radius, and shadow constants
class Ds {
  static const double xs   = 4;
  static const double sm   = 8;
  static const double md   = 16;
  static const double lg   = 24;
  static const double xl   = 32;
  static const double xxl  = 48;
  static const double page = 20;

  static const double rSm   = 4;
  static const double rMd   = 6;
  static const double rLg   = 8;
  static const double rXl   = 12;
  static const double rFull = 999;

  static const List<BoxShadow> shadowSm = [
    BoxShadow(color: Color(0x0F171717), blurRadius: 6, offset: Offset(0, 3)),
  ];
  static const List<BoxShadow> shadowMd = [
    BoxShadow(color: Color(0x14171717), blurRadius: 35, offset: Offset(0, 15)),
  ];
  static const List<BoxShadow> shadowLg = [
    BoxShadow(color: Color(0x1F32325D), blurRadius: 32, offset: Offset(0, 16)),
  ];
  static const List<BoxShadow> shadowXl = [
    BoxShadow(color: Color(0x33000000), blurRadius: 32, spreadRadius: 8),
  ];
}
