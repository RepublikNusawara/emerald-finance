import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import 'account_detail_page.dart';
import 'account_editor_sheet.dart';

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final store = FinanceStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = context.s;
        final active = store.activeAccounts;
        final archived = store.accounts.where((a) => a.isArchived).toList();
        final currencies = [
          for (final c in store.currencies)
            if (store.activeAccounts.any((a) => a.currency == c && !a.excludeFromTotals)) c,
        ];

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
            else if (store.error != null && store.accounts.isEmpty)
              AsyncStateView(
                loading: false,
                error: store.error,
                onRetry: store.load,
              )
            else if (store.accounts.isEmpty)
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
              if (currencies.isNotEmpty) ...[
                SectionHeader(title: s.combinedByCurrency),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    for (final c in currencies)
                      _CurrencyTotal(
                        currency: c,
                        count: active
                            .where((a) => a.currency == c && !a.excludeFromTotals)
                            .length,
                        total: active
                            .where((a) => a.currency == c && !a.excludeFromTotals)
                            .fold(0.0, (t, a) => t + a.balance),
                      ),
                  ],
                ),
                AppSpacing.gapXl,
              ],
              SectionHeader(title: s.allAccounts),
              if (active.isEmpty)
                AppCard(
                  child: PlaceholderState(
                    compact: true,
                    icon: Icons.account_balance_wallet_outlined,
                    title: s.noActiveAccounts,
                    message: s.noActiveAccountsMsg,
                  ),
                )
              else
                MenuGroup(
                  children: [for (final a in active) _AccountTile(account: a)],
                ),
              if (archived.isNotEmpty) ...[
                AppSpacing.gapXl,
                InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap: () => setState(() => _showArchived = !_showArchived),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.archivedAccounts} (${archived.length})',
                            style: context.text.titleLarge,
                          ),
                        ),
                        Icon(_showArchived
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded),
                      ],
                    ),
                  ),
                ),
                if (_showArchived) ...[
                  AppSpacing.gapSm,
                  MenuGroup(
                    children: [
                      for (final a in archived) _AccountTile(account: a),
                    ],
                  ),
                ],
              ],
            ],
          ],
        );
      },
    );
  }

  static void _noop() {}
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final a = account;
    return MenuTile(
      icon: FinanceVisuals.accountIcon(a.type),
      color: a.isArchived ? p.textTertiary : null,
      title: a.name,
      subtitle: '${FinanceVisuals.accountTypeName(s, a.type)} · ${a.currency}'
          '${a.excludeFromTotals ? ' · ${s.recordsOnly}' : ''}'
          '${a.isArchived ? ' · ${s.archived}' : ''}',
      trailing: Text(
        Money.format(a.balance, a.currency),
        style: AppTypography.amount(
          size: 15,
          weight: FontWeight.w700,
          color: a.isArchived
              ? p.textTertiary
              : (a.balance < 0 ? p.expense : p.textPrimary),
        ),
      ),
      onTap: () => AccountDetailPage.open(context, a.id),
    );
  }
}

class _CurrencyTotal extends StatelessWidget {
  const _CurrencyTotal({
    required this.currency,
    required this.total,
    required this.count,
  });

  final String currency;
  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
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
            const SizedBox(height: AppSpacing.xxs),
            Text(s.accountsCount(count), style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}
