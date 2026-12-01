import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class DebtsPage extends StatelessWidget {
  const DebtsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PageScaffold(
      title: 'Debts',
      bottom: const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Record a debt')),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: 'You owe',
                icon: Icons.north_east_rounded,
                color: p.expense,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: 'Owed to you',
                icon: Icons.south_west_rounded,
                color: p.income,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        const SectionHeader(title: 'Open debts'),
        const AppCard(
          child: PlaceholderState(
            icon: Icons.handshake_outlined,
            title: 'All clear',
            message: 'Personal loans and IOUs — plus balances from your '
                'groups — will be tracked here.',
            stage: FeatureStage.debts,
          ),
        ),
      ],
    );
  }
}
