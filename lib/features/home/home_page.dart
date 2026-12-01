import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../profile/data/profile_controller.dart';
import 'widgets/balance_card.dart';
import 'widgets/quick_access_grid.dart';
import '../../core/i18n/locale_controller.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final s = context.s;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.md,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateLabels.longDay(now, s),
                              style: context.text.labelMedium,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            ListenableBuilder(
                              listenable: ProfileController.instance,
                              builder: (context, _) {
                                final name = ProfileController
                                        .instance.profile?.firstName ??
                                    '';
                                return Text(
                                  name.isEmpty
                                      ? DateLabels.greeting(now, s)
                                      : '${DateLabels.greeting(now, s)}, $name',
                                  style: context.text.headlineSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      _HeaderIcon(
                        icon: Icons.notifications_none_rounded,
                        tooltip: s.notifications,
                        onTap: () => context.push(AppRoutes.notifications),
                      ),
                      AppSpacing.gapSm,
                      _HeaderIcon(
                        icon: Icons.person_outline_rounded,
                        tooltip: s.profile,
                        onTap: () => context.push(AppRoutes.profile),
                      ),
                    ],
                  ),
                  AppSpacing.gapXl,
                  const BalanceCard(),
                  AppSpacing.gapXl,
                  SectionHeader(title: s.manage),
                  const QuickAccessGrid(),
                  AppSpacing.gapXl,
                  SectionHeader(
                    title: s.spendingOverview,
                    actionLabel: s.reports,
                    onAction: () => context.go(AppRoutes.reports),
                  ),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.thisMonth, style: context.text.bodySmall),
                        AppSpacing.gapLg,
                        const ChartPlaceholder(height: 150),
                      ],
                    ),
                  ),
                  AppSpacing.gapXl,
                  SectionHeader(
                    title: s.recentActivity,
                    actionLabel: s.seeAll,
                    onAction: () => context.go(AppRoutes.activity),
                  ),
                  AppCard(
                    child: PlaceholderState(
                      compact: true,
                      icon: Icons.receipt_long_rounded,
                      title: s.noTransactionsYet,
                      message: s.noTransactionsMsg,
                      stage: FeatureStage.transactions,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.surface,
        shape: CircleBorder(side: BorderSide(color: p.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: p.textPrimary, size: 22),
          ),
        ),
      ),
    );
  }
}
