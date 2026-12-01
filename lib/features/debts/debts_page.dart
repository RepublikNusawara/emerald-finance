import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class DebtsPage extends StatelessWidget {
  const DebtsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return PageScaffold(
      title: s.debts,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text(s.recordDebt)),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: s.youOwe,
                icon: Icons.north_east_rounded,
                color: p.expense,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: s.owedToYou,
                icon: Icons.south_west_rounded,
                color: p.income,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        SectionHeader(title: s.openDebts),
        AppCard(
          child: PlaceholderState(
            icon: Icons.handshake_outlined,
            title: s.allClear,
            message: s.allClearMsg,
            stage: FeatureStage.debts,
          ),
        ),
      ],
    );
  }
}
