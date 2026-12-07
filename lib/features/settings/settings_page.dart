import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/constants/app_info.dart';
import '../../core/constants/locale_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/security/app_lock.dart';
import '../../core/security/pin_screens.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/theme_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../profile/data/profile.dart';
import '../profile/data/profile_controller.dart';
import '../../core/i18n/locale_controller.dart';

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
      title: context.s.logOutQ,
      message: context.s.logOutMsg,
      confirmLabel: context.s.logOut,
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
    final s = context.s;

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
          title: s.settings,
          children: [
            // Account
            MenuGroup(
              title: s.account,
              children: [
                MenuTile(
                  icon: Icons.person_outline_rounded,
                  title: s.editProfile,
                  subtitle: s.editProfileSub,
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
                MenuTile(
                  icon: Icons.lock_outline_rounded,
                  title: s.changePassword,
                  onTap: () => context.push(AppRoutes.changePassword),
                ),
                ListenableBuilder(
                  listenable: AppLock.instance,
                  builder: (context, _) => MenuTile(
                    icon: Icons.pin_outlined,
                    title: s.appPin,
                    subtitle: AppLock.instance.enabled ? s.appPinOn : s.appPinOff,
                    onTap: () => PinSettingsPage.open(context),
                  ),
                ),
              ],
            ),
            AppSpacing.gapXl,

            // Appearance
            Padding(
              padding:
                  const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
              child: Text(s.appearance.toUpperCase(),
                  style: context.text.labelSmall),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.theme, style: context.text.titleSmall),
                  AppSpacing.gapMd,
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeController.instance,
                    builder: (context, mode, _) => SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: const Icon(Icons.brightness_auto_outlined),
                            label: Text(s.themeSystem),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: const Icon(Icons.light_mode_outlined),
                            label: Text(s.themeLight),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: const Icon(Icons.dark_mode_outlined),
                            label: Text(s.themeDark),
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
              title: s.preferences,
              children: [
                MenuTile(
                  icon: Icons.currency_exchange_rounded,
                  title: s.defaultCurrency,
                  subtitle: profile?.currency ?? '—',
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
                MenuTile(
                  icon: Icons.language_rounded,
                  title: s.language,
                  subtitle: LocaleData.language(profile?.language).name,
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
              ],
            ),
            AppSpacing.gapXl,

            // Notifications
            MenuGroup(
              title: s.notifications,
              children: [
                prefSwitch(NotificationPref.budgetAlerts,
                    Icons.donut_small_outlined, s.budgetAlerts,
                    s.budgetAlertsSub),
                prefSwitch(NotificationPref.groupActivity,
                    Icons.groups_outlined, s.groupActivity,
                    s.groupActivitySub),
                prefSwitch(NotificationPref.paymentReminders,
                    Icons.alarm_rounded, s.paymentReminders,
                    s.paymentRemindersSub),
                prefSwitch(NotificationPref.productUpdates,
                    Icons.campaign_outlined, s.productUpdates,
                    s.productUpdatesSub),
              ],
            ),
            AppSpacing.gapSm,
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xs),
              child: Text(
                s.prefsNote,
                style: context.text.bodySmall,
              ),
            ),
            AppSpacing.gapXl,

            // Session
            MenuGroup(
              title: s.session,
              children: [
                MenuTile(
                  icon: Icons.logout_rounded,
                  title: _signingOut ? s.loggingOut : s.logOut,
                  color: p.textSecondary,
                  onTap: _signingOut ? null : _logout,
                ),
                MenuTile(
                  icon: Icons.delete_outline_rounded,
                  title: s.deleteAccount,
                  subtitle: s.deleteAccountSub,
                  color: p.expense,
                  onTap: _deleteAccount,
                ),
              ],
            ),
            AppSpacing.gapXl,

            // About
            MenuGroup(
              title: s.about,
              children: [
                MenuTile(
                  icon: Icons.info_outline_rounded,
                  leading: const BrandLogo(size: 40),
                  title: '${AppInfo.name} ${AppInfo.byline}',
                  subtitle: '${AppInfo.tagline}  ·  ${s.appVersion}',
                ),
                MenuTile(
                  icon: Icons.cloud_outlined,
                  title: s.backend,
                  subtitle: SupabaseService.isReady
                      ? s.supabaseConnected
                      : s.supabaseNotConfigured,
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
    final s = context.s;
    final ok = _text.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: Text(s.deleteAccountQ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.deleteAccountMsg),
          AppSpacing.gapLg,
          Text(s.typeDeleteToConfirm, style: context.text.labelMedium),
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
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: ok ? () => Navigator.of(context).pop(true) : null,
          style: TextButton.styleFrom(foregroundColor: p.expense),
          child: Text(s.delete),
        ),
      ],
    );
  }
}
