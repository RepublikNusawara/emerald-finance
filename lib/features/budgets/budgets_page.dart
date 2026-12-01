import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PageScaffold(
      title: 'Budgets',
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Create budget')),
      ),
      children: [
        AppCard(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: ChartPlaceholder(
            type: ChartPlaceholderType.donut,
            height: 200,
            label: 'No budgets set',
          ),
        ),
        SizedBox(height: AppSpacing.xl),
        SectionHeader(title: 'Categories'),
        AppCard(
          child: PlaceholderState(
            icon: Icons.donut_small_outlined,
            title: 'Plan your month',
            message: 'Set monthly limits per category and see how much '
                'is left at a glance.',
            stage: FeatureStage.budgets,
          ),
        ),
      ],
    );
  }
}
