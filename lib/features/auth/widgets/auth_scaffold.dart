import 'package:flutter/material.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';

/// Shared layout for all auth screens: brand header + card.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: showBack ? AppBar() : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xl,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: [
            ResponsiveCenter(
              maxWidth: 460,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!showBack) ...[
                    const _BrandMark(),
                    AppSpacing.gapXl,
                  ],
                  Text(title, style: context.text.headlineMedium),
                  AppSpacing.gapXs,
                  Text(
                    subtitle,
                    style: context.text.bodyMedium
                        ?.copyWith(color: p.textSecondary),
                  ),
                  AppSpacing.gapXl,
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: child,
                  ),
                  if (footer != null) ...[AppSpacing.gapXl, footer!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdAll,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.emerald400, AppColors.emerald700],
            ),
            boxShadow: AppShadows.raised(AppColors.emerald600.faded(0.35)),
          ),
          child: const Icon(
            Icons.account_balance_wallet_rounded,
            color: AppColors.white,
          ),
        ),
        AppSpacing.gapMd,
        Text(AppInfo.name, style: context.text.titleLarge),
      ],
    );
  }
}

/// "text  [link]" row used under auth forms.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.text,
    required this.action,
    required this.onTap,
  });

  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(text, style: context.text.bodyMedium),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}

/// Centered success panel (email sent, account created…).
class AuthSuccessView extends StatelessWidget {
  const AuthSuccessView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        IconBadge(icon: icon, color: p.income, size: 72, circle: true),
        AppSpacing.gapLg,
        Text(title,
            textAlign: TextAlign.center, style: context.text.titleLarge),
        AppSpacing.gapSm,
        Text(
          message,
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
        ),
        if (actions.isNotEmpty) ...[
          AppSpacing.gapXl,
          for (final a in actions) ...[a, AppSpacing.gapSm],
        ],
      ],
    );
  }
}
