import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return PageScaffold(
      title: s.budgets,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text(s.createBudget)),
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ChartPlaceholder(
            type: ChartPlaceholderType.donut,
            height: 200,
            label: s.noBudgetsSet,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader(title: s.categories),
        AppCard(
          child: PlaceholderState(
            icon: Icons.donut_small_outlined,
            title: s.planYourMonth,
            message: s.planYourMonthMsg,
            stage: FeatureStage.budgets,
          ),
        ),
      ],
    );
  }
}
