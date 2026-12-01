import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import '../transactions/widgets/transaction_form.dart';
import 'recurring_editor_page.dart';

/// All recurring schedules, grouped by status.
class RecurringPage extends StatefulWidget {
  const RecurringPage({super.key});

  @override
  State<RecurringPage> createState() => _RecurringPageState();
}

class _RecurringPageState extends State<RecurringPage> {
  List<RecurringRule> _rules = const [];
  bool _loading = true;
  String? _error;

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
      _loading = _rules.isEmpty;
      _error = null;
    });
    try {
      final rules = await FinanceRepository.recurring();
      if (mounted) setState(() => _rules = rules);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final s = context.s;
    final kind = await showModalBottomSheet<TxnType>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.south_west_rounded, color: ctx.palette.income),
              title: Text(s.recurringIncome),
              onTap: () => Navigator.pop(ctx, TxnType.income),
            ),
            ListTile(
              leading:
                  Icon(Icons.north_east_rounded, color: ctx.palette.expense),
              title: Text(s.recurringExpense),
              onTap: () => Navigator.pop(ctx, TxnType.expense),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      builder: (_) => TransactionForm(kind: kind, startRepeating: true),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final active =
        _rules.where((r) => r.status == RecurringStatus.active).toList();
    final paused =
        _rules.where((r) => r.status == RecurringStatus.paused).toList();
    final finished = _rules
        .where((r) =>
            r.status == RecurringStatus.cancelled ||
            r.status == RecurringStatus.ended)
        .toList();

    Widget section(String title, List<RecurringRule> rules) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: '$title (${rules.length})'),
            MenuGroup(
              children: [for (final r in rules) _RuleTile(rule: r)],
            ),
            AppSpacing.gapXl,
          ],
        );

    return PageScaffold(
      title: s.recurringTransactions,
      bottom: LoadingButton(
        label: s.newRecurring,
        icon: Icons.add_rounded,
        onPressed: _create,
      ),
      children: [
        InlineMessage.info(s.recurringPageNote),
        AppSpacing.gapXl,
        if (_loading)
          const AsyncStateView(loading: true, error: null, onRetry: _noop)
        else if (_error != null && _rules.isEmpty)
          AsyncStateView(loading: false, error: _error, onRetry: _load)
        else if (_rules.isEmpty)
          AppCard(
            child: PlaceholderState(
              icon: Icons.event_repeat_rounded,
              title: s.noRecurring,
              message: s.noRecurringMsg,
            ),
          )
        else ...[
          if (active.isNotEmpty) section(s.statusActive, active),
          if (paused.isNotEmpty) section(s.statusPaused, paused),
          if (finished.isNotEmpty) section(s.statusFinished, finished),
        ],
      ],
    );
  }

  static void _noop() {}
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({required this.rule});

  final RecurringRule rule;

  static String title(S s, RecurringRule r) {
    if (r.merchant?.isNotEmpty ?? false) return r.merchant!;
    if (r.description?.isNotEmpty ?? false) return r.description!;
    return FinanceVisuals.categoryName(s,
        slug: r.category?.slug, name: r.category?.name);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final r = rule;
    final color = FinanceVisuals.typeColor(context, r.type);
    final live = r.status == RecurringStatus.active;
    final status = switch (r.status) {
      RecurringStatus.active => s.nextOn(DateLabels.short(r.nextRunDate, s)),
      RecurringStatus.paused => s.statusPaused,
      RecurringStatus.cancelled => s.statusCancelled,
      RecurringStatus.ended => s.statusEnded,
    };
    return MenuTile(
      icon: r.category == null
          ? Icons.event_repeat_rounded
          : FinanceVisuals.categoryIcon(r.category!.icon),
      color: live ? color : p.textTertiary,
      title: title(s, r),
      subtitle:
          '${s.frequencyName(r.frequency.name)} · $status${r.accountName == null ? '' : ' · ${r.accountName}'}',
      trailing: Text(
        r.type == TxnType.income
            ? Money.format(r.amount, r.currency, signed: true)
            : Money.format(-r.amount, r.currency),
        style: AppTypography.amount(
          size: 14,
          weight: FontWeight.w700,
          color: live ? color : p.textTertiary,
        ),
      ),
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => RecurringEditorPage(rule: r)),
      ),
    );
  }
}
