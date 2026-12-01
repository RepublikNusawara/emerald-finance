import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/constants/locale_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import 'data/profile_controller.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ctrl = ProfileController.instance;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final profile = ctrl.profile;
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
            if (profile == null)
              AsyncStateView(
                loading: ctrl.isLoading || ctrl.error == null,
                error: ctrl.error,
                onRetry: ctrl.load,
              )
            else ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    UserAvatar(
                      imageUrl: profile.avatarUrl,
                      initials: profile.initials,
                    ),
                    AppSpacing.gapMd,
                    Text(
                      profile.fullName.isEmpty ? 'Add your name' : profile.fullName,
                      style: context.text.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    AppSpacing.gapXs,
                    Text(
                      profile.email ?? '',
                      style: context.text.bodyMedium
                          ?.copyWith(color: p.textSecondary),
                    ),
                    AppSpacing.gapLg,
                    OutlinedButton.icon(
                      onPressed: () => context.push(AppRoutes.editProfile),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit profile'),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXl,
              MenuGroup(
                title: 'Details',
                children: [
                  MenuTile(
                    icon: Icons.public_rounded,
                    title: 'Country',
                    subtitle: _countryLabel(profile.country),
                  ),
                  MenuTile(
                    icon: Icons.currency_exchange_rounded,
                    title: 'Preferred currency',
                    subtitle: _currencyLabel(profile.currency),
                    color: AppColors.blue500,
                  ),
                  MenuTile(
                    icon: Icons.language_rounded,
                    title: 'Language',
                    subtitle: LocaleData.language(profile.language).name,
                    color: AppColors.violet500,
                  ),
                  MenuTile(
                    icon: Icons.event_available_outlined,
                    title: 'Member since',
                    subtitle: DateLabels.short(profile.createdAt),
                    color: AppColors.amber500,
                  ),
                  MenuTile(
                    icon: Icons.verified_user_outlined,
                    title: 'Sign-in method',
                    subtitle: _providerLabel(AuthController.instance.provider),
                    color: p.textSecondary,
                  ),
                ],
              ),
            ],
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
                MenuTile(
                  icon: Icons.settings_outlined,
                  title: 'Account settings',
                  color: p.textSecondary,
                  onTap: () => context.push(AppRoutes.settings),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static String _countryLabel(String? code) {
    final c = LocaleData.country(code);
    return c == null ? 'Not set' : '${c.flag}  ${c.name}';
  }

  static String _currencyLabel(String code) {
    final c = LocaleData.currency(code);
    return c == null ? code : '${c.code} · ${c.name}';
  }

  static String _providerLabel(String provider) => switch (provider) {
        'google' => 'Google',
        'apple' => 'Apple',
        _ => 'Email & password',
      };
}
