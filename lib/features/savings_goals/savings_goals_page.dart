import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class SavingsGoalsPage extends StatelessWidget {
  const SavingsGoalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PageScaffold(
      title: 'Savings goals',
      bottom: const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('New goal')),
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
                    Text('Goal name', style: context.text.titleSmall),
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
                    Text('— of —', style: context.text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        const AppCard(
          child: PlaceholderState(
            icon: Icons.savings_outlined,
            title: 'Start a savings goal',
            message: 'Holiday, emergency fund, new laptop — set a target and '
                'deadline, then watch progress grow.',
            stage: FeatureStage.savingsGoals,
          ),
        ),
      ],
    );
  }
}
