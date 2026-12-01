import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/constants/app_info.dart';
import '../../core/constants/locale_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/theme_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../profile/data/profile.dart';
import '../profile/data/profile_controller.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _ctrl = ProfileController.instance;
  bool _signingOut = false;

  Future<void> _setTheme(ThemeMode mode) async {
    ThemeController.instance.setMode(mode);
    if (_ctrl.profile == null) return;
    try {
      await _ctrl.save({'theme_mode': ThemeController.serialize(mode)});
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  Future<void> _togglePref(String key, bool value) async {
    try {
      await _ctrl.setNotificationPref(key, value);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to access your data.',
      confirmLabel: 'Log out',
    );
    if (!ok) return;
    setState(() => _signingOut = true);
    try {
      await AuthService.signOut(); // router → login
    } catch (e) {
      if (mounted) {
        setState(() => _signingOut = false);
        AppToast.error(context, '$e');
      }
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await AuthService.deleteAccount(); // router → login
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        AppToast.error(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        final profile = _ctrl.profile;
        Widget prefSwitch(String key, IconData icon, String title,
                String subtitle) =>
            MenuTile(
              icon: icon,
              title: title,
              subtitle: subtitle,
              trailing: Switch(
                value: profile?.pref(key) ?? false,
                onChanged:
                    profile == null ? null : (v) => _togglePref(key, v),
              ),
            );

        return PageScaffold(
          title: 'Settings',
          children: [
            // Account
            MenuGroup(
              title: 'Account',
              children: [
                MenuTile(
                  icon: Icons.person_outline_rounded,
                  title: 'Edit profile',
                  subtitle: 'Name, photo, country, currency, language',
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
                MenuTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Change password',
                  onTap: () => context.push(AppRoutes.changePassword),
                ),
              ],
            ),
            AppSpacing.gapXl,

            // Appearance
            Padding(
              padding:
                  const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
              child: Text('APPEARANCE', style: context.text.labelSmall),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Theme', style: context.text.titleSmall),
                  AppSpacing.gapMd,
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.instance,
                    builder: (context, mode, _) => SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {mode},
                        onSelectionChanged: (s) => _setTheme(s.first),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AppSpacing.gapXl,

            // Preferences
            MenuGroup(
              title: 'Preferences',
              children: [
                MenuTile(
                  icon: Icons.currency_exchange_rounded,
                  title: 'Default currency',
                  subtitle: profile?.currency ?? '—',
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
                MenuTile(
                  icon: Icons.language_rounded,
                  title: 'Language',
                  subtitle: LocaleData.language(profile?.language).name,
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
              ],
            ),
            AppSpacing.gapXl,

            // Notifications
            MenuGroup(
              title: 'Notifications',
              children: [
                prefSwitch(NotificationPref.budgetAlerts,
                    Icons.donut_small_outlined, 'Budget alerts',
                    'When you get close to a limit'),
                prefSwitch(NotificationPref.groupActivity,
                    Icons.groups_outlined, 'Group activity',
                    'New shared expenses and settlements'),
                prefSwitch(NotificationPref.paymentReminders,
                    Icons.alarm_rounded, 'Payment reminders',
                    'Debts and bills that are due'),
                prefSwitch(NotificationPref.productUpdates,
                    Icons.campaign_outlined, 'Product updates',
                    'News and tips'),
              ],
            ),
            AppSpacing.gapSm,
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs),
              child: Text(
                'Preferences are saved now; alerts start sending in a later '
                'stage.',
                style: context.text.bodySmall,
              ),
            ),
            AppSpacing.gapXl,

            // Session
            MenuGroup(
              title: 'Session',
              children: [
                MenuTile(
                  icon: Icons.logout_rounded,
                  title: _signingOut ? 'Logging out…' : 'Log out',
                  color: p.textSecondary,
                  onTap: _signingOut ? null : _logout,
                ),
                MenuTile(
                  icon: Icons.delete_outline_rounded,
                  title: 'Delete account',
                  subtitle: 'Permanently remove your account and data',
                  color: p.expense,
                  onTap: _deleteAccount,
                ),
              ],
            ),
            AppSpacing.gapXl,

            // About
            MenuGroup(
              title: 'About',
              children: [
                MenuTile(
                  icon: Icons.info_outline_rounded,
                  title: AppInfo.name,
                  subtitle: AppInfo.version,
                  color: p.textSecondary,
                ),
                MenuTile(
                  icon: Icons.cloud_outlined,
                  title: 'Backend',
                  subtitle: SupabaseService.isReady
                      ? 'Supabase connected'
                      : 'Supabase not configured (UI-only mode)',
                  color: SupabaseService.isReady ? p.income : p.warning,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Requires typing DELETE to confirm.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ok = _text.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: const Text('Delete account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This permanently deletes your profile, photo and all your data. '
            'This cannot be undone.',
          ),
          AppSpacing.gapLg,
          Text('Type DELETE to confirm', style: context.text.labelMedium),
          AppSpacing.gapSm,
          TextField(
            controller: _text,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'DELETE'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: ok ? () => Navigator.of(context).pop(true) : null,
          style: TextButton.styleFrom(foregroundColor: p.expense),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
