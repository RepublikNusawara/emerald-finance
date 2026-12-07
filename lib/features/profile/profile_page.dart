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
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final ctrl = ProfileController.instance;

    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final profile = ctrl.profile;
        return PageScaffold(
          title: s.profile,
          actions: [
            IconButton(
              tooltip: s.settings,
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
                      profile.fullName.isEmpty ? s.addYourName : profile.fullName,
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
                      label: Text(s.editProfile),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXl,
              MenuGroup(
                title: s.details,
                children: [
                  MenuTile(
                    icon: Icons.public_rounded,
                    title: s.country,
                    subtitle: _countryLabel(profile.country, s),
                  ),
                  MenuTile(
                    icon: Icons.currency_exchange_rounded,
                    title: s.preferredCurrency,
                    subtitle: _currencyLabel(profile.currency, s),
                    color: AppColors.blue500,
                  ),
                  MenuTile(
                    icon: Icons.language_rounded,
                    title: s.language,
                    subtitle: LocaleData.language(profile.language).name,
                    color: AppColors.violet500,
                  ),
                  MenuTile(
                    icon: Icons.event_available_outlined,
                    title: s.memberSince,
                    subtitle: DateLabels.short(profile.createdAt, s),
                    color: AppColors.amber500,
                  ),
                  MenuTile(
                    icon: Icons.verified_user_outlined,
                    title: s.signInMethod,
                    subtitle:
                        _providerLabel(AuthController.instance.provider, s),
                    color: p.textSecondary,
                  ),
                ],
              ),
            ],
            AppSpacing.gapXl,
            MenuGroup(
              title: s.money,
              children: [
                MenuTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: s.accounts,
                  onTap: () => context.push(AppRoutes.accounts),
                ),
                MenuTile(
                  icon: Icons.donut_small_outlined,
                  title: s.budgets,
                  color: AppColors.blue500,
                  onTap: () => context.push(AppRoutes.budgets),
                ),
                MenuTile(
                  icon: Icons.handshake_outlined,
                  title: s.debts,
                  color: AppColors.amber500,
                  onTap: () => context.push(AppRoutes.debts),
                ),
                MenuTile(
                  icon: Icons.event_repeat_rounded,
                  title: s.recurringTransactions,
                  color: AppColors.emerald600,
                  onTap: () => context.push(AppRoutes.recurring),
                ),
                MenuTile(
                  icon: Icons.show_chart_rounded,
                  title: s.portfolio,
                  color: AppColors.blue500,
                  onTap: () => context.push(AppRoutes.portfolio),
                ),
                MenuTile(
                  icon: Icons.savings_outlined,
                  title: s.savingsGoals,
                  color: AppColors.violet500,
                  onTap: () => context.push(AppRoutes.savingsGoals),
                ),
              ],
            ),
            AppSpacing.gapXl,
            MenuGroup(
              title: s.account,
              children: [
                MenuTile(
                  icon: Icons.settings_outlined,
                  title: s.accountSettings,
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

  static String _countryLabel(String? code, S s) {
    final c = LocaleData.country(code);
    return c == null ? s.notSet : '${c.flag}  ${c.localName(s.code)}';
  }

  static String _currencyLabel(String code, S s) {
    final c = LocaleData.currency(code);
    return c == null ? code : '${c.code} · ${c.localName(s.code)}';
  }

  static String _providerLabel(String provider, S s) => switch (provider) {
        'google' => 'Google',
        'apple' => 'Apple',
        _ => s.emailAndPassword,
      };
}
