import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PageScaffold(
      title: 'Profile',
      actions: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => context.push(AppRoutes.settings),
        ),
      ],
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.emerald400, AppColors.navy800],
                  ),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  size: 44,
                  color: AppColors.white,
                ),
              ),
              AppSpacing.gapMd,
              Text('Guest', style: context.text.titleLarge),
              AppSpacing.gapXs,
              Text(
                'Sign in to sync your data across devices.',
                textAlign: TextAlign.center,
                style:
                    context.text.bodyMedium?.copyWith(color: p.textSecondary),
              ),
              AppSpacing.gapLg,
              const StageBadge(
                stage: FeatureStage.auth,
                label: 'Sign in',
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        MenuGroup(
          title: 'Money',
          children: [
            MenuTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Accounts',
              onTap: () => context.push(AppRoutes.accounts),
            ),
            MenuTile(
              icon: Icons.donut_small_outlined,
              title: 'Budgets',
              color: AppColors.blue500,
              onTap: () => context.push(AppRoutes.budgets),
            ),
            MenuTile(
              icon: Icons.handshake_outlined,
              title: 'Debts',
              color: AppColors.amber500,
              onTap: () => context.push(AppRoutes.debts),
            ),
            MenuTile(
              icon: Icons.savings_outlined,
              title: 'Savings goals',
              color: AppColors.violet500,
              onTap: () => context.push(AppRoutes.savingsGoals),
            ),
          ],
        ),
        AppSpacing.gapXl,
        MenuGroup(
          title: 'Account',
          children: [
            const MenuTile(
              icon: Icons.edit_outlined,
              title: 'Edit profile',
              trailing: StageBadge(stage: FeatureStage.auth, compact: true),
            ),
            MenuTile(
              icon: Icons.settings_outlined,
              title: 'Settings',
              color: p.textSecondary,
              onTap: () => context.push(AppRoutes.settings),
            ),
          ],
        ),
      ],
    );
  }
}
