import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Semantic colors that adapt to light / dark mode.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.income,
    required this.expense,
    required this.warning,
    required this.info,
    required this.heroStart,
    required this.heroEnd,
    required this.shadow,
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color income;
  final Color expense;
  final Color warning;
  final Color info;
  final Color heroStart;
  final Color heroEnd;
  final Color shadow;

  static const AppPalette light = AppPalette(
    background: AppColors.gray50,
    surface: AppColors.white,
    surfaceMuted: AppColors.gray100,
    border: AppColors.gray200,
    textPrimary: AppColors.navy900,
    textSecondary: AppColors.gray500,
    textTertiary: AppColors.gray400,
    income: AppColors.emerald600,
    expense: AppColors.red500,
    warning: AppColors.amber500,
    info: AppColors.blue500,
    heroStart: AppColors.navy900,
    heroEnd: AppColors.emerald800,
    shadow: Color(0x140B1426),
  );

  static const AppPalette dark = AppPalette(
    background: AppColors.navy950,
    surface: AppColors.navy800,
    surfaceMuted: AppColors.navy700,
    border: AppColors.navy600,
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: AppColors.gray400,
    textTertiary: AppColors.gray500,
    income: AppColors.emerald400,
    expense: AppColors.red400,
    warning: AppColors.amber500,
    info: AppColors.blue500,
    heroStart: AppColors.navy700,
    heroEnd: AppColors.emerald900,
    shadow: Color(0x66000000),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? income,
    Color? expense,
    Color? warning,
    Color? info,
    Color? heroStart,
    Color? heroEnd,
    Color? shadow,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      border: l(border, other.border),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textTertiary: l(textTertiary, other.textTertiary),
      income: l(income, other.income),
      expense: l(expense, other.expense),
      warning: l(warning, other.warning),
      info: l(info, other.info),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      shadow: l(shadow, other.shadow),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
}
