import 'package:material_ui/material_ui.dart';
import '../models/card_model.dart';

class AppColors {
  static const bg = Color(0xFF070B14);
  static const surface = Color(0xFF111827);
  static const surfaceElevated = Color(0xFF1E293B);
  static const border = Color(0xFF334155);
  static const borderBright = Color(0xFF64748B);

  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFCBD5E1);
  static const textMuted = Color(0xFF94A3B8);

  static const gold = Color(0xFFFACC15);
  static const goldDark = Color(0xFFCA8A04);
  static const green = Color(0xFF22C55E);
  static const greenBg = Color(0xFF052E16);
  static const red = Color(0xFFEF4444);
  static const redBg = Color(0xFF450A0A);
  static const cyan = Color(0xFF38BDF8);
  static const cyanBg = Color(0xFF082F49);
  static const amber = Color(0xFFF59E0B);

  // On-white card face suit colors
  static Color suitOnCard(Suit suit, {required bool fourColor}) {
    if (!fourColor) {
      return suit.isRedClassic
          ? const Color(0xFFDC2626)
          : const Color(0xFF09090B);
    }
    switch (suit) {
      case Suit.spades:
        return const Color(0xFF09090B); // Jet Black
      case Suit.hearts:
        return const Color(0xFFDC2626); // Vivid Crimson
      case Suit.clubs:
        return const Color(0xFF047857); // Deep Emerald
      case Suit.diamonds:
        return const Color(0xFF1D4ED8); // Royal Blue
    }
  }

  // On-dark badge suit colors (guaranteed WCAG AAA contrast on obsidian bg)
  static Color suitOnDark(Suit suit, {required bool fourColor}) {
    if (!fourColor) {
      return suit.isRedClassic
          ? const Color(0xFFF87171)
          : const Color(0xFFFFFFFF);
    }
    switch (suit) {
      case Suit.spades:
        return const Color(0xFFFFFFFF); // Pure White
      case Suit.hearts:
        return const Color(0xFFF87171); // Bright Coral Red
      case Suit.clubs:
        return const Color(0xFF34D399); // Bright Emerald
      case Suit.diamonds:
        return const Color(0xFF60A5FA); // Bright Sky Blue
    }
  }
}

class AppTheme {
  static ThemeData build() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.gold,
        onPrimary: Colors.black,
        secondary: AppColors.cyan,
        onSecondary: Colors.black,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.red,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
          color: AppColors.textPrimary,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
