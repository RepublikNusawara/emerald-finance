import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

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
    return PageScaffold(
      title: 'Reports',
      largeTitle: true,
      children: [
        SegmentedButton<ReportPeriod>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: ReportPeriod.week, label: Text('Week')),
            ButtonSegment(value: ReportPeriod.month, label: Text('Month')),
            ButtonSegment(value: ReportPeriod.year, label: Text('Year')),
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
                label: 'Income',
                icon: Icons.trending_up_rounded,
                color: p.income,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: 'Expenses',
                icon: Icons.trending_down_rounded,
                color: p.expense,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        const SectionHeader(title: 'Cash flow'),
        const AppCard(child: ChartPlaceholder(height: 180)),
        AppSpacing.gapXl,
        const SectionHeader(title: 'By category'),
        const AppCard(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: ChartPlaceholder(
            type: ChartPlaceholderType.donut,
            height: 180,
          ),
        ),
        AppSpacing.gapXl,
        const SectionHeader(title: 'Net worth trend'),
        const AppCard(
          child: ChartPlaceholder(type: ChartPlaceholderType.line, height: 160),
        ),
      ],
    );
  }
}
