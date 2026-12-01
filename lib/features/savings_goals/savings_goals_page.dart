import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class SavingsGoalsPage extends StatelessWidget {
  const SavingsGoalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return PageScaffold(
      title: s.savingsGoals,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text(s.newGoal)),
      ),
      children: [
        // Skeleton of a goal card — shows layout only, no values.
        AppCard(
          child: Row(
            children: [
              const IconBadge(
                icon: Icons.flag_outlined,
                color: AppColors.violet500,
                size: 48,
              ),
              AppSpacing.gapLg,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.goalName, style: context.text.titleSmall),
                    AppSpacing.gapSm,
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: 0,
                        minHeight: 8,
                        backgroundColor: p.surfaceMuted,
                      ),
                    ),
                    AppSpacing.gapSm,
                    Text(s.goalProgressEmpty, style: context.text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        AppCard(
          child: PlaceholderState(
            icon: Icons.savings_outlined,
            title: s.startSavingsGoal,
            message: s.startSavingsGoalMsg,
            stage: FeatureStage.savingsGoals,
          ),
        ),
      ],
    );
  }
}
