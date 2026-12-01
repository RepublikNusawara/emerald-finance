import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_store.dart';
import '../finance/ui/finance_visuals.dart';
import 'account_editor_sheet.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FinanceStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = context.s;
        final accounts = store.accounts;
        final currencies = store.currencies;
        return PageScaffold(
          title: s.accounts,
          bottom: LoadingButton(
            label: s.addAccount,
            icon: Icons.add_rounded,
            onPressed: () => AccountEditorSheet.show(context),
          ),
          children: [
            if (!store.isLoaded && store.error == null)
              const AsyncStateView(loading: true, error: null, onRetry: _noop)
            else if (store.error != null && accounts.isEmpty)
              AsyncStateView(
                loading: false,
                error: store.error,
                onRetry: store.load,
              )
            else if (accounts.isEmpty)
              AppCard(
                child: PlaceholderState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: s.noAccounts,
                  message: s.noAccountsMsg,
                  action: FilledButton.icon(
                    onPressed: () => AccountEditorSheet.show(context),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(s.addFirstAccount),
                  ),
                ),
              )
            else ...[
              // One total per currency — never summed across currencies.
              SectionHeader(title: s.totalPerCurrency),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final c in currencies)
                    _CurrencyTotal(
                      currency: c,
                      total: accounts
                          .where((a) => a.currency == c && !a.isArchived)
                          .fold(0.0, (t, a) => t + a.balance),
                    ),
                ],
              ),
              AppSpacing.gapXl,
              SectionHeader(title: s.allAccounts),
              MenuGroup(
                children: [
                  for (final a in accounts)
                    MenuTile(
                      icon: FinanceVisuals.accountIcon(a.type),
                      title: a.name,
                      subtitle:
                          '${FinanceVisuals.accountTypeName(s, a.type)} · ${a.currency}',
                      trailing: Text(
                        Money.format(a.balance, a.currency),
                        style: AppTypography.amount(
                          size: 15,
                          weight: FontWeight.w700,
                          color: a.balance < 0
                              ? context.palette.expense
                              : context.palette.textPrimary,
                        ),
                      ),
                      onTap: () =>
                          AccountEditorSheet.show(context, account: a),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  static void _noop() {}
}

class _CurrencyTotal extends StatelessWidget {
  const _CurrencyTotal({required this.currency, required this.total});

  final String currency;
  final double total;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 150),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(currency, style: context.text.labelMedium),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              Money.format(total, currency),
              style: AppTypography.amount(
                size: 20,
                color: total < 0
                    ? context.palette.expense
                    : context.palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
