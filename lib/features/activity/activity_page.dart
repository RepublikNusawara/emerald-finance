import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';

enum ActivityFilter { all, income, expense, transfer, group }

extension on ActivityFilter {
  String label(S s) => switch (this) {
        ActivityFilter.all => s.filterAll,
        ActivityFilter.income => s.income,
        ActivityFilter.expense => s.expenses,
        ActivityFilter.transfer => s.filterTransfers,
        ActivityFilter.group => s.filterGroups,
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
    final s = context.s;
    return PageScaffold(
      title: s.activity,
      largeTitle: true,
      children: [
        TextField(
          enabled: false,
          decoration: InputDecoration(
            hintText: s.searchTransactions,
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
                    label: Text(f.label(s)),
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
            title: s.historyTitle,
            message: s.historyMsg(_filter.label(s).toLowerCase()),
            stage: FeatureStage.transactions,
          ),
        ),
      ],
    );
  }
}
