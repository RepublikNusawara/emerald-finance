import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return PageScaffold(
      title: s.accounts,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text(s.addAccount)),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: s.netWorth,
                icon: Icons.account_balance_outlined,
                color: context.colors.primary,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: StatTile(
                label: s.liabilities,
                icon: Icons.credit_card_outlined,
                color: p.expense,
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        SectionHeader(title: s.allAccounts),
        AppCard(
          child: PlaceholderState(
            icon: Icons.account_balance_wallet_outlined,
            title: s.noAccounts,
            message: s.noAccountsMsg,
            stage: FeatureStage.accounts,
          ),
        ),
      ],
    );
  }
}
