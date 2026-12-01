import 'package:flutter/material.dart';

/// Raw brand palette. Widgets should prefer semantic colors from
/// [AppPalette] (context.palette) or Theme.of(context).colorScheme.
abstract final class AppColors {
  // Emerald (primary)
  static const Color emerald50 = Color(0xFFECFDF5);
  static const Color emerald100 = Color(0xFFD1FAE5);
  static const Color emerald300 = Color(0xFF6EE7B7);
  static const Color emerald400 = Color(0xFF34D399);
  static const Color emerald500 = Color(0xFF10B981);
  static const Color emerald600 = Color(0xFF059669);
  static const Color emerald700 = Color(0xFF047857);
  static const Color emerald800 = Color(0xFF065F46);
  static const Color emerald900 = Color(0xFF064E3B);

  // Dark Navy (secondary)
  static const Color navy950 = Color(0xFF070D1A);
  static const Color navy900 = Color(0xFF0B1426);
  static const Color navy800 = Color(0xFF111C33);
  static const Color navy700 = Color(0xFF1A2742);
  static const Color navy600 = Color(0xFF243352);
  static const Color navy500 = Color(0xFF3A4A6B);

  // Neutrals
  static const Color white = Color(0xFFFFFFFF);
  static const Color gray50 = Color(0xFFF6F8FA);
  static const Color gray100 = Color(0xFFF0F2F5);
  static const Color gray200 = Color(0xFFE4E7EC);
  static const Color gray300 = Color(0xFFD0D5DD);
  static const Color gray400 = Color(0xFF98A2B3);
  static const Color gray500 = Color(0xFF667085);
  static const Color gray600 = Color(0xFF475467);

  // Brand accent (NUSFIN logo)
  static const Color gold = Color(0xFFE8B84A);

  // Semantic
  static const Color red500 = Color(0xFFEF4444);
  static const Color red400 = Color(0xFFF87171);
  static const Color amber500 = Color(0xFFF59E0B);
  static const Color blue500 = Color(0xFF3B82F6);
  static const Color violet500 = Color(0xFF8B5CF6);
}

extension ColorOpacityX on Color {
  /// Version-safe opacity helper (avoids deprecated withOpacity).
  Color faded(double opacity) => withAlpha((opacity * 255).round());
}
