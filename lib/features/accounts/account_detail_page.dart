import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/widgets.dart';
import '../debts/ui/account_debt_movements.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import '../finance/ui/transaction_tile.dart';
import '../investments/portfolio_page.dart';
import '../transactions/widgets/transaction_form.dart';
import 'account_editor_sheet.dart';

/// One account: balance, details, quick actions and its transactions.
class AccountDetailPage extends StatefulWidget {
  const AccountDetailPage({super.key, required this.accountId});

  final String accountId;

  static Future<void> open(BuildContext context, String accountId) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => AccountDetailPage(accountId: accountId),
        ),
      );

  @override
  State<AccountDetailPage> createState() => _AccountDetailPageState();
}

class _AccountDetailPageState extends State<AccountDetailPage> {
  static const _pageSize = 30;
  final _store = FinanceStore.instance;
  List<Txn> _items = const [];
  bool _loading = true;
  bool _hasMore = true;
  bool _loadingMore = false;
  String? _error;

  TxnQuery get _query => TxnQuery(accountId: widget.accountId);

  @override
  void initState() {
    super.initState();
    FinanceEvents.instance.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    FinanceEvents.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final items =
          await FinanceRepository.transactions(query: _query, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _items = items;
        _hasMore = items.length == _pageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final more = await FinanceRepository.transactions(
          query: _query, limit: _pageSize, offset: _items.length);
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...more];
        _hasMore = more.length == _pageSize;
      });
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _add(TxnType kind) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TransactionForm(kind: kind, initialAccountId: widget.accountId),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final s = context.s;
        final p = context.palette;
        final a = _store.account(widget.accountId);
        if (a == null) {
          return PageScaffold(
            title: s.accounts,
            children: [
              AsyncStateView(
                loading: _store.isLoading || !_store.isLoaded,
                error: s.accountNotFound,
                onRetry: _store.load,
              ),
            ],
          );
        }

        return PageScaffold(
          title: a.name,
          actions: [
            IconButton(
              tooltip: s.editAccount,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => AccountEditorSheet.show(context, account: a),
            ),
          ],
          children: [
            if (a.isArchived) ...[
              InlineMessage.info(s.archivedAccountNote),
              AppSpacing.gapLg,
            ],
            if (a.excludeFromTotals) ...[
              InlineMessage.info(s.recordsOnlyNote),
              AppSpacing.gapLg,
            ],
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.heroStart, p.heroEnd],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(FinanceVisuals.accountIcon(a.type),
                          color: AppColors.white.faded(0.8), size: 20),
                      AppSpacing.gapSm,
                      Text(
                        '${FinanceVisuals.accountTypeName(s, a.type)} · ${a.currency}',
                        style: context.text.bodyMedium
                            ?.copyWith(color: AppColors.white.faded(0.75)),
                      ),
                    ],
                  ),
                  AppSpacing.gapSm,
                  Text(s.currentBalance,
                      style: context.text.labelSmall
                          ?.copyWith(color: AppColors.white.faded(0.6))),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Money.format(a.balance, a.currency),
                      style: AppTypography.amount(
                          size: 34, color: AppColors.white),
                    ),
                  ),
                  AppSpacing.gapXs,
                  if (a.type == AccountType.investment || a.type == AccountType.gold)
                    InvestmentBalanceStats(key: ValueKey('ib-${a.id}'), account: a)
                  else
                    Text(
                      s.openingBalanceIs(
                          Money.format(a.openingBalance, a.currency)),
                      style: context.text.bodySmall
                          ?.copyWith(color: AppColors.white.faded(0.65)),
                    ),
                ],
              ),
            ),
            if (!a.isArchived) ...[
              AppSpacing.gapLg,
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.south_west_rounded,
                      color: p.income,
                      label: s.income,
                      onTap: () => _add(TxnType.income),
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.north_east_rounded,
                      color: p.expense,
                      label: s.expense,
                      onTap: () => _add(TxnType.expense),
                    ),
                  ),
                  AppSpacing.gapSm,
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.swap_horiz_rounded,
                      color: p.info,
                      label: s.transfer,
                      onTap: () => _add(TxnType.transfer),
                    ),
                  ),
                ],
              ),
            ],
            if (a.type == AccountType.investment || a.type == AccountType.gold) ...[
              AppSpacing.gapXl,
              AccountHoldingsSection(key: ValueKey('h-${a.id}'), account: a),
            ],
            AppSpacing.gapXl,
            SectionHeader(title: s.accountTransactions),
            if (_loading)
              const AsyncStateView(loading: true, error: null, onRetry: _noop)
            else if (_error != null && _items.isEmpty)
              AsyncStateView(loading: false, error: _error, onRetry: _load)
            else if (_items.isEmpty)
              AppCard(
                child: PlaceholderState(
                  compact: true,
                  icon: Icons.receipt_long_rounded,
                  title: s.noTransactionsYet,
                  message: s.noAccountTransactions,
                ),
              )
            else ...[
              MenuGroup(
                children: [
                  for (final t in _items)
                    TransactionTile(txn: t, perspectiveAccountId: a.id),
                ],
              ),
              if (_hasMore)
                Center(
                  child: TextButton(
                    onPressed: _loadingMore ? null : _loadMore,
                    child: Text(_loadingMore ? s.loading : s.loadMore),
                  ),
                ),
            ],
            AccountDebtMovements(accountId: a.id),
          ],
        );
      },
    );
  }

  static void _noop() {}
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      onTap: onTap,
      child: Column(
        children: [
          IconBadge(icon: icon, color: color, size: 36, circle: true),
          AppSpacing.gapXs,
          Text(label, style: context.text.labelMedium),
        ],
      ),
    );
  }
}
