import 'package:flutter/material.dart';

import '../../core/constants/app_info.dart';
import '../../core/constants/feature_stages.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/theme_controller.dart';
import '../../shared/widgets/widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const pending = StageBadge(stage: FeatureStage.preferences, compact: true);

    return PageScaffold(
      title: 'Settings',
      children: [
        // Appearance — functional (UI only, no financial logic).
        Text('APPEARANCE', style: context.text.labelSmall),
        AppSpacing.gapSm,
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
                    onSelectionChanged: (s) =>
                        ThemeController.instance.setMode(s.first),
                  ),
                ),
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        const MenuGroup(
          title: 'Preferences',
          children: [
            MenuTile(
              icon: Icons.currency_exchange_rounded,
              title: 'Default currency',
              trailing: pending,
            ),
            MenuTile(
              icon: Icons.language_rounded,
              title: 'Language',
              trailing: pending,
            ),
            MenuTile(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              trailing: pending,
            ),
          ],
        ),
        AppSpacing.gapXl,
        const MenuGroup(
          title: 'Security',
          children: [
            MenuTile(
              icon: Icons.lock_outline_rounded,
              title: 'App lock & biometrics',
              trailing: StageBadge(stage: FeatureStage.auth, compact: true),
            ),
            MenuTile(
              icon: Icons.shield_outlined,
              title: 'Privacy',
              trailing: StageBadge(stage: FeatureStage.auth, compact: true),
            ),
          ],
        ),
        AppSpacing.gapXl,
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
  }
}
