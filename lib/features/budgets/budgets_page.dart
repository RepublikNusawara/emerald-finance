import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/ui/finance_visuals.dart';
import '../profile/data/profile_controller.dart';
import 'data/budget_models.dart';
import 'data/budget_repository.dart';
import 'ui/budget_detail_page.dart';
import 'ui/budget_editor_page.dart';
import 'ui/budget_visuals.dart';

/// Budget dashboard: totals, alerts, category progress and analytics.
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key});

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  final _events = FinanceEvents.instance;
  BudgetsOverview? _overview;
  BudgetAnalytics? _analytics;
  String? _currency;
  String? _error;
  bool _loading = true;
  bool _showInactive = false;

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

  List<String> _currencies(BudgetsOverview o) {
    final set = <String>{for (final t in o.totals) t.currency, for (final b in o.budgets) b.currency};
    final home = ProfileController.instance.profile?.currency ?? 'IDR';
    if (set.isEmpty) set.add(home);
    final list = set.toList()..sort();
    if (list.remove(home)) list.insert(0, home);
    return list;
  }

  Future<void> _load() async {
    try {
      final o = await BudgetRepository.overview();
      final currencies = _currencies(o);
      final cur = currencies.contains(_currency) ? _currency! : currencies.first;
      final a = await BudgetRepository.analytics(cur);
      if (!mounted) return;
      setState(() {
        _overview = o;
        _currency = cur;
        _analytics = a;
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

  Future<void> _switchCurrency(String c) async {
    setState(() {
      _currency = c;
      _analytics = null;
    });
    try {
      final a = await BudgetRepository.analytics(c);
      if (mounted && _currency == c) setState(() => _analytics = a);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  void _open(Budget b) => BudgetDetailPage.open(context, b);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final o = _overview;
    final cur = _currency;

    return PageScaffold(
      title: s.budgets,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => BudgetEditorPage.open(context, currency: cur),
          icon: const Icon(Icons.add_rounded),
          label: Text(s.createBudget),
        ),
      ),
      children: [
        if (o == null || cur == null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else
          ..._content(context, s, o, cur),
      ],
    );
  }

  List<Widget> _content(BuildContext context, S s, BudgetsOverview o, String cur) {
    final p = context.palette;
    final currencies = _currencies(o);
    final inCur = o.budgets.where((b) => b.currency == cur).toList();
    final active = inCur.where((b) => b.isActive).toList();
    final inactive = inCur.where((b) => !b.isActive).toList();
    final totals = o.totals.where((t) => t.currency == cur).firstOrNullCompat;
    final alerts = o.alerts;

    return [
      if (currencies.length > 1) ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final c in currencies) ...[
                ChoiceChip(
                  label: Text(c),
                  selected: c == cur,
                  showCheckmark: false,
                  onSelected: (_) => _switchCurrency(c),
                ),
                AppSpacing.gapSm,
              ],
            ],
          ),
        ),
        AppSpacing.gapMd,
      ],

      // ------------------------------------------------ Summary
      _Summary(totals: totals, currency: cur),
      AppSpacing.gapSm,
      Text(s.budgetEligibleNote, style: context.text.bodySmall),

      // ------------------------------------------------ Alerts (all currencies)
      if (alerts.isNotEmpty) ...[
        AppSpacing.gapXl,
        SectionHeader(title: s.budgetAlerts),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final b in alerts)
                ListTile(
                  onTap: () => _open(b),
                  leading: Icon(BudgetVisuals.alertIcon(b.alert!), color: BudgetVisuals.levelColor(context, b)),
                  title: Text(BudgetVisuals.title(s, b)),
                  subtitle: Text(
                    '${BudgetVisuals.alertLabel(s, b.alert!)} · '
                    '${s.spentOf(Money.format(b.spent ?? 0, b.currency), Money.format(b.amount, b.currency))}',
                  ),
                  trailing: Text(
                    '${(b.pct ?? 0).toStringAsFixed(0)}%',
                    style: context.text.titleSmall?.copyWith(
                      color: BudgetVisuals.levelColor(context, b),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],

      // ------------------------------------------------ Budgets
      AppSpacing.gapXl,
      SectionHeader(title: s.categoryProgress),
      if (active.isEmpty)
        AppCard(
          child: PlaceholderState(
            icon: Icons.donut_small_outlined,
            title: s.planYourMonth,
            message: s.planYourMonthMsg,
            compact: true,
          ),
        )
      else
        for (final b in active) ...[
          BudgetProgressTile(budget: b, onTap: () => _open(b)),
          AppSpacing.gapSm,
        ],
      if (inactive.isNotEmpty) ...[
        TextButton.icon(
          onPressed: () => setState(() => _showInactive = !_showInactive),
          icon: Icon(_showInactive ? Icons.expand_less_rounded : Icons.expand_more_rounded),
          label: Text(s.otherBudgetsCount(inactive.length)),
        ),
        if (_showInactive)
          for (final b in inactive) ...[
            BudgetProgressTile(budget: b, onTap: () => _open(b)),
            AppSpacing.gapSm,
          ],
      ],

      // ------------------------------------------------ Analytics
      AppSpacing.gapXl,
      SectionHeader(title: s.budgetAnalytics),
      if (_analytics == null)
        const AsyncStateView(loading: true, error: null, onRetry: _noop)
      else
        _Analytics(analytics: _analytics!, active: active, palette: p),
    ];
  }

  static void _noop() {}
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNullCompat => isEmpty ? null : first;
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals, required this.currency});

  final BudgetTotals? totals;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = totals;
    final allocated = t?.allocated ?? 0;
    final spent = t?.spent ?? 0;
    final remaining = t?.remaining ?? 0;
    final pct = t?.pct ?? 0;
    final color = pct >= 100 ? p.expense : (pct >= 80 ? p.warning : context.colors.primary);

    Widget fig(String label, String value, {Color? c}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: context.text.bodySmall),
              const SizedBox(height: AppSpacing.xxs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AppTypography.amount(size: 17, color: c ?? p.textPrimary)),
              ),
            ],
          ),
        );

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.thisPeriod, style: context.text.titleSmall)),
              Text(
                '${pct.toStringAsFixed(pct % 1 == 0 ? 0 : 1)}%',
                style: context.text.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          AppSpacing.gapSm,
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: allocated <= 0 ? 0 : (spent / allocated).clamp(0, 1).toDouble(),
              minHeight: 10,
              color: color,
              backgroundColor: p.surfaceMuted,
            ),
          ),
          AppSpacing.gapLg,
          Row(
            children: [
              fig(s.totalAllocated, Money.format(allocated, currency)),
              fig(s.totalSpent, Money.format(spent, currency)),
              fig(
                remaining >= 0 ? s.remainingBudget : s.overBudget,
                Money.format(remaining.abs(), currency),
                c: remaining >= 0 ? p.income : p.expense,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Analytics extends StatelessWidget {
  const _Analytics({required this.analytics, required this.active, required this.palette});

  final BudgetAnalytics analytics;
  final List<Budget> active;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final a = analytics;
    final c = a.currency;
    final first = FinanceVisuals.slotColor(context, 1);
    final second = FinanceVisuals.slotColor(context, 2);
    String money(double v) => Money.format(v, c);
    String axis(double v) => Money.compact(v, c);
    final change = a.lastMonth == 0 ? null : (a.thisMonth - a.lastMonth) / a.lastMonth * 100;

    // Actual vs budget (budgets running now, up to 8).
    final shown = active.take(8).toList();
    final budgetSeries = [
      ChartSeries(name: s.budgetLabel, color: first, values: [for (final b in shown) b.amount]),
      ChartSeries(name: s.actualSpending, color: second, values: [for (final b in shown) b.spent ?? 0]),
    ];

    // 6 months: spending vs monthly budget.
    final hasMonthBudget = a.months.any((m) => m.budget != null);
    final monthSeries = [
      if (hasMonthBudget)
        ChartSeries(name: s.monthlyBudget, color: first, values: [for (final m in a.months) m.budget ?? 0]),
      ChartSeries(name: s.actualSpending, color: second, values: [for (final m in a.months) m.spent]),
    ];

    // This month vs last month by category (top 6).
    final cats = a.categories.take(6).toList();
    final catSeries = [
      ChartSeries(name: s.lastMonth, color: first, values: [for (final x in cats) x.lastMonth]),
      ChartSeries(name: s.thisMonth, color: second, values: [for (final x in cats) x.thisMonth]),
    ];
    String catName(CategoryCompare x) =>
        x.categoryId == null ? s.uncategorized : FinanceVisuals.categoryName(s, slug: x.slug, name: x.name);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------------- Actual vs budget
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.actualVsBudget, style: context.text.titleSmall),
              AppSpacing.gapSm,
              if (shown.isEmpty)
                Text(s.noActiveBudgets, style: context.text.bodySmall)
              else ...[
                ChartLegend(series: budgetSeries),
                AppSpacing.gapSm,
                BarChart(
                  labels: [for (final b in shown) _short(BudgetVisuals.title(s, b))],
                  tooltipTitles: [for (final b in shown) BudgetVisuals.title(s, b)],
                  series: budgetSeries,
                  valueFormat: money,
                  axisFormat: axis,
                  semanticLabel: s.actualVsBudget,
                ),
              ],
            ],
          ),
        ),
        AppSpacing.gapMd,

        // ---------------- This month vs last month
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.thisVsLastMonth, style: context.text.titleSmall),
              AppSpacing.gapSm,
              Row(
                children: [
                  Expanded(child: _Fig(label: s.thisMonth, value: money(a.thisMonth))),
                  Expanded(child: _Fig(label: s.lastMonth, value: money(a.lastMonth))),
                  Expanded(
                    child: _Fig(
                      label: s.change,
                      value: change == null ? '—' : '${change >= 0 ? '+' : '−'}${change.abs().toStringAsFixed(0)}%',
                      color: change == null ? null : (change > 0 ? palette.expense : palette.income),
                    ),
                  ),
                ],
              ),
              if (cats.isNotEmpty) ...[
                AppSpacing.gapMd,
                ChartLegend(series: catSeries),
                AppSpacing.gapSm,
                BarChart(
                  labels: [for (final x in cats) _short(catName(x))],
                  tooltipTitles: [for (final x in cats) catName(x)],
                  series: catSeries,
                  valueFormat: money,
                  axisFormat: axis,
                  semanticLabel: s.thisVsLastMonth,
                ),
              ],
            ],
          ),
        ),
        AppSpacing.gapMd,

        // ---------------- 6 months
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.spendingVsBudget6m, style: context.text.titleSmall),
              AppSpacing.gapSm,
              ChartLegend(series: monthSeries),
              AppSpacing.gapSm,
              BarChart(
                labels: [for (final m in a.months) s.monthsShort[m.month.month - 1]],
                tooltipTitles: [for (final m in a.months) '${s.monthsShort[m.month.month - 1]} ${m.month.year}'],
                series: monthSeries,
                valueFormat: money,
                axisFormat: axis,
                semanticLabel: s.spendingVsBudget6m,
              ),
              if (!hasMonthBudget) ...[
                AppSpacing.gapXs,
                Text(s.noMonthlyBudgetNote, style: context.text.bodySmall),
              ],
            ],
          ),
        ),
        AppSpacing.gapMd,

        // ---------------- Category performance
        if (active.isNotEmpty)
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xs),
                  child: Text(s.categoryPerformance, style: context.text.titleSmall),
                ),
                for (final b in active)
                  ListTile(
                    dense: true,
                    title: Text(BudgetVisuals.title(s, b)),
                    subtitle: Text(b.prevSpent == null
                        ? s.noPreviousPeriod
                        : s.prevPeriodSpent(money(b.prevSpent!))),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (b.prevSpent != null && b.prevSpent! > 0) ...[
                          Icon(
                            (b.spent ?? 0) > b.prevSpent! ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                            size: 18,
                            color: (b.spent ?? 0) > b.prevSpent! ? palette.expense : palette.income,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        Text(
                          '${(b.pct ?? 0).toStringAsFixed(0)}%',
                          style: context.text.titleSmall?.copyWith(
                            color: BudgetVisuals.levelColor(context, b),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                AppSpacing.gapSm,
              ],
            ),
          ),
      ],
    );
  }

  static String _short(String v) => v.length <= 9 ? v : '${v.substring(0, 8)}…';
}

class _Fig extends StatelessWidget {
  const _Fig({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.bodySmall),
        const SizedBox(height: AppSpacing.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
