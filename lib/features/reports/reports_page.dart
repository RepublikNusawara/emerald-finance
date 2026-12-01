import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/i18n/locale_controller.dart';

enum ReportPeriod { week, month, year }

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportPeriod _period = ReportPeriod.month;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return PageScaffold(
      title: s.reports,
      largeTitle: true,
      children: [
        SegmentedButton<ReportPeriod>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: ReportPeriod.week, label: Text(s.week)),
            ButtonSegment(value: ReportPeriod.month, label: Text(s.month)),
            ButtonSegment(value: ReportPeriod.year, label: Text(s.year)),
          ],
          selected: {_period},
          onSelectionChanged: (s) => setState(() => _period = s.first),
        ),
        AppSpacing.gapMd,
        const Center(child: StageBadge(stage: FeatureStage.reports)),
        AppSpacing.gapXl,
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: s.income,
                icon: Icons.trending_up_rounded,
                color: p.income,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: s.expenses,
                icon: Icons.trending_down_rounded,
                color: p.expense,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        SectionHeader(title: s.cashFlow),
        const AppCard(child: ChartPlaceholder(height: 180)),
        AppSpacing.gapXl,
        SectionHeader(title: s.byCategory),
        const AppCard(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: ChartPlaceholder(
            type: ChartPlaceholderType.donut,
            height: 180,
          ),
        ),
        AppSpacing.gapXl,
        SectionHeader(title: s.netWorthTrend),
        const AppCard(
          child: ChartPlaceholder(type: ChartPlaceholderType.line, height: 160),
        ),
      ],
    );
  }
}
