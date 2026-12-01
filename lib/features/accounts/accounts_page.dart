import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PageScaffold(
      title: 'Accounts',
      bottom: const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Add account')),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: 'Net worth',
                icon: Icons.account_balance_outlined,
                color: context.colors.primary,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: 'Liabilities',
                icon: Icons.credit_card_outlined,
                color: p.expense,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        const SectionHeader(title: 'All accounts'),
        const AppCard(
          child: PlaceholderState(
            icon: Icons.account_balance_wallet_outlined,
            title: 'No accounts yet',
            message: 'Add cash, bank, e-wallet or credit card accounts to '
                'track balances.',
            stage: FeatureStage.accounts,
          ),
        ),
      ],
    );
  }
}
