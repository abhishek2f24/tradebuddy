import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  // ── Color tokens ──────────────────────────────────────────────────────────
  static const Color primary      = Color(0xFF00C896);
  static const Color primaryDark  = Color(0xFF009E78);
  static const Color background   = Color(0xFF080A11);
  static const Color surface      = Color(0xFF0E1520);
  static const Color surfaceVariant  = Color(0xFF162235);
  static const Color surfaceElevated = Color(0xFF1C2B42);
  static const Color profit       = Color(0xFF00C896);
  static const Color loss         = Color(0xFFFF4757);
  static const Color textPrimary  = Color(0xFFECF0FF);
  static const Color textSecondary = Color(0xFF4E617A);
  static const Color textTertiary  = Color(0xFF2E3A52);
  static const Color border       = Color(0xFF1B2C44);
  static const Color amber        = Color(0xFFF5A623);

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: background,

    colorScheme: const ColorScheme.dark(
      primary: primary,
      secondary: primaryDark,
      surface: surface,
      error: loss,
      onPrimary: Colors.black,
      onSurface: textPrimary,
    ),

    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarBrightness: Brightness.dark,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: surface,
      ),
      titleTextStyle: TextStyle(
        color: textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: primary.withValues(alpha: 0.13),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.zero,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: loss),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: loss, width: 1.5),
      ),
      labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
      hintStyle: TextStyle(color: textSecondary.withValues(alpha: 0.55), fontSize: 14),
      errorStyle: const TextStyle(color: loss, fontSize: 11),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.black,
        minimumSize: const Size(double.infinity, 52),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          letterSpacing: 0.2,
        ),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primary,
        minimumSize: const Size(double.infinity, 52),
        side: const BorderSide(color: primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
      foregroundColor: Colors.black,
      elevation: 0,
      shape: CircleBorder(),
    ),

    sliderTheme: SliderThemeData(
      activeTrackColor: primary,
      inactiveTrackColor: surfaceVariant,
      thumbColor: primary,
      overlayColor: primary.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    ),

    dividerTheme: const DividerThemeData(
      color: border,
      thickness: 1,
      space: 0,
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: surfaceElevated,
      contentTextStyle: const TextStyle(color: textPrimary, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: surfaceVariant,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: surfaceVariant,
      selectedColor: primary.withValues(alpha: 0.14),
      side: const BorderSide(color: Colors.transparent),
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(fontSize: 13),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    textTheme: const TextTheme(
      displayLarge:  TextStyle(color: textPrimary, fontWeight: FontWeight.w800, fontSize: 40, letterSpacing: -1.5),
      headlineLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 28, letterSpacing: -0.5),
      headlineMedium:TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 22, letterSpacing: -0.3),
      titleLarge:    TextStyle(color: textPrimary, fontWeight: FontWeight.w700, fontSize: 18, letterSpacing: -0.2),
      titleMedium:   TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
      bodyLarge:     TextStyle(color: textPrimary, fontSize: 15, height: 1.55),
      bodyMedium:    TextStyle(color: textSecondary, fontSize: 14, height: 1.5),
      bodySmall:     TextStyle(color: textSecondary, fontSize: 12, height: 1.4),
      labelLarge:    TextStyle(color: textPrimary, fontSize: 13, fontWeight: FontWeight.w500),
      labelMedium:   TextStyle(color: textSecondary, fontSize: 12),
      labelSmall:    TextStyle(color: textSecondary, fontSize: 11, letterSpacing: 0.4),
    ),
  );
}

// Design-system spacing & radius constants
class Ds {
  static const double xs   = 4;
  static const double sm   = 8;
  static const double md   = 16;
  static const double lg   = 24;
  static const double xl   = 32;
  static const double xxl  = 48;
  static const double page = 20;

  static const double rSm   = 8;
  static const double rMd   = 12;
  static const double rLg   = 16;
  static const double rXl   = 24;
  static const double rFull = 999;
}
