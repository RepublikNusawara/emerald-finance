import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_events.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/transaction_tile.dart';
import '../data/budget_models.dart';
import '../data/budget_repository.dart';
import 'budget_editor_page.dart';
import 'budget_visuals.dart';

/// One budget: progress this period, previous period and the expenses counted.
class BudgetDetailPage extends StatefulWidget {
  const BudgetDetailPage({super.key, required this.budgetId});

  final String budgetId;

  static Future<void> open(BuildContext context, Budget b) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => BudgetDetailPage(budgetId: b.id)),
      );

  @override
  State<BudgetDetailPage> createState() => _BudgetDetailPageState();
}

class _BudgetDetailPageState extends State<BudgetDetailPage> {
  final _events = FinanceEvents.instance;
  Budget? _b;
  List<Txn> _txns = const [];
  String? _error;
  bool _loading = true;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _events.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _events.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (_gone) return;
    try {
      final o = await BudgetRepository.overview();
      final match = o.budgets.where((b) => b.id == widget.budgetId);
      if (match.isEmpty) throw context.s.couldNotLoad;
      final b = match.first;
      var txns = const <Txn>[];
      if (b.isActive) {
        final list = await FinanceRepository.transactions(
          query: TxnQuery(
            type: TxnType.expense,
            categoryId: b.categoryId,
            from: b.periodStart,
            to: b.periodEnd,
          ),
          limit: 100,
        );
        // Same rule as the server: personal expenses (the query already
        // excludes group rows) in the budget currency.
        txns = list.where((t) => t.currency == b.currency).toList();
      }
      if (!mounted) return;
      setState(() {
        _b = b;
        _txns = txns;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteBudgetQ,
      message: s.deleteBudgetMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      _gone = true;
      await BudgetRepository.delete(widget.budgetId);
      if (!mounted) return;
      AppToast.success(context, s.budgetDeleted);
      Navigator.of(context).pop();
    } catch (e) {
      _gone = false;
      if (mounted) AppToast.error(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final b = _b;
    if (b == null) {
      return PageScaffold(
        title: s.budgets,
        children: [AsyncStateView(loading: _loading, error: _error, onRetry: _load)],
      );
    }
    final prevChange = b.prevSpent == null || b.prevSpent == 0 || b.spent == null
        ? null
        : (b.spent! - b.prevSpent!) / b.prevSpent! * 100;

    return PageScaffold(
      title: BudgetVisuals.title(s, b),
      actions: [
        IconButton(
          tooltip: s.edit,
          onPressed: () => BudgetEditorPage.open(context, budget: b),
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(tooltip: s.delete, onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
      ],
      children: [
        BudgetProgressTile(budget: b),
        AppSpacing.gapLg,
        MenuGroup(children: [
          MenuTile(icon: BudgetVisuals.icon(b), title: s.category, subtitle: BudgetVisuals.scope(s, b)),
          MenuTile(icon: Icons.repeat_rounded, title: s.recurrence, subtitle: BudgetVisuals.recurrenceName(s, b.recurrence)),
          MenuTile(
            icon: Icons.event_outlined,
            title: s.startDate,
            subtitle: DateLabels.short(b.startDate, s),
          ),
          MenuTile(
            icon: Icons.event_available_outlined,
            title: s.endDate,
            subtitle: b.endDate == null ? s.noEndDate : DateLabels.short(b.endDate!, s),
          ),
          if (b.prevStart != null)
            MenuTile(
              icon: Icons.history_rounded,
              title: s.previousPeriod,
              subtitle: '${DateLabels.short(b.prevStart!, s)} – ${DateLabels.short(b.prevEnd!, s)}',
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(Money.format(b.prevSpent ?? 0, b.currency), style: context.text.labelLarge),
                  if (prevChange != null)
                    Text(
                      '${prevChange >= 0 ? '+' : '−'}${prevChange.abs().toStringAsFixed(0)}% ${s.vsPrevious}',
                      style: context.text.bodySmall?.copyWith(color: prevChange > 0 ? p.expense : p.income),
                    ),
                ],
              ),
            ),
        ]),
        if (b.isActive) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.countedExpenses),
          if (_txns.isEmpty)
            AppCard(child: Text(s.noCountedExpenses, style: context.text.bodyMedium))
          else
            MenuGroup(children: [for (final t in _txns) TransactionTile(txn: t)]),
          AppSpacing.gapSm,
          Text(s.budgetEligibleNote, style: context.text.bodySmall),
        ],
      ],
    );
  }
}
