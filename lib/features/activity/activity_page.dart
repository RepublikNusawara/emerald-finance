import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

enum ActivityFilter { all, income, expense, transfer, group }

extension on ActivityFilter {
  String get label => switch (this) {
        ActivityFilter.all => 'All',
        ActivityFilter.income => 'Income',
        ActivityFilter.expense => 'Expenses',
        ActivityFilter.transfer => 'Transfers',
        ActivityFilter.group => 'Groups',
      };
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  ActivityFilter _filter = ActivityFilter.all;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PageScaffold(
      title: 'Activity',
      largeTitle: true,
      children: [
        TextField(
          enabled: false,
          decoration: InputDecoration(
            hintText: 'Search transactions',
            prefixIcon: Icon(Icons.search_rounded, color: p.textTertiary),
          ),
        ),
        AppSpacing.gapLg,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ActivityFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(f.label),
                    selected: _filter == f,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = f),
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        AppCard(
          child: PlaceholderState(
            icon: Icons.receipt_long_rounded,
            title: 'Your history will live here',
            message:
                'Income, expenses, transfers and group bills — grouped by '
                'day with search and filters (${_filter.label.toLowerCase()} '
                'selected).',
            stage: FeatureStage.transactions,
          ),
        ),
      ],
    );
  }
}
