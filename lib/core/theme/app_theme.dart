import 'package:flutter/material.dart';

/// Identidade visual do SAT Cashback: verde profundo com acentos menta e âmbar.
class AppColors {
  const AppColors._();

  static const primary = Color(0xFF1C7E53);
  static const primaryDark = Color(0xFF0E4A32);
  static const sidebar = Color(0xFF0B3325);
  static const sidebarAccent = Color(0xFF6EE7B7);
  static const background = Color(0xFFF2F6F4);
  static const surface = Colors.white;
  static const border = Color(0xFFDCE5E0);
  static const muted = Color(0xFF60706A);
  static const text = Color(0xFF16241E);

  static const success = Color(0xFF047857);
  static const warning = Color(0xFFB45309);
  static const danger = Color(0xFFDC2626);
  static const info = Color(0xFF0369A1);

  /// Séries dos gráficos.
  static const chartSales = primary;
  static const chartSecondary = Color(0xFF2BA58A);
  static const chartGenerated = Color(0xFFE59A12);
  static const chartRedeemed = Color(0xFF2483B8);

  static const heroGradient = LinearGradient(
    colors: [Color(0xFF145C3D), Color(0xFF1F8A5B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.surface,
      error: AppColors.danger,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: AppColors.background);
    final radius = BorderRadius.circular(10);
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1, thickness: 1),
      cardTheme: CardTheme(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: const BorderSide(color: AppColors.primary, width: 1.6)),
        labelStyle: const TextStyle(color: AppColors.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 44),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          foregroundColor: AppColors.primaryDark,
          side: const BorderSide(color: AppColors.border),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 40))),
      dataTableTheme: const DataTableThemeData(
        headingTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted),
        dataTextStyle: TextStyle(fontSize: 13.5, color: AppColors.text),
        headingRowColor: WidgetStatePropertyAll(Color(0xFFF5F9F7)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primary.withOpacity(0.14),
        labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dialogTheme: DialogTheme(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    );
  }
}
