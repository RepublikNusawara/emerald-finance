import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/services/file_saver.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/ui/finance_visuals.dart';
import '../home/widgets/dashboard_sections.dart' show ChartCard;
import '../profile/data/profile_controller.dart';
import 'data/report_models.dart';
import 'data/report_repository.dart';
import 'report_export.dart';

/// Financial reports: daily / weekly / monthly / annual / custom, per currency.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _events = FinanceEvents.instance;
  ReportKind _kind = ReportKind.monthly;
  DateTime _anchor = _today();
  DateTimeRange? _custom;
  String? _currency;
  List<String> _currencies = const [];
  FinancialReport? _report;
  String? _error;
  bool _loading = true;
  String? _exporting;
  int _req = 0;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _events.addListener(_load);
    _init();
  }

  @override
  void dispose() {
    _events.removeListener(_load);
    super.dispose();
  }

  Future<void> _init() async {
    final home = ProfileController.instance.profile?.currency ?? 'IDR';
    try {
      final list = await ReportRepository.currencies();
      final set = {...list, home}.toList()..sort();
      set.remove(home);
      set.insert(0, home);
      if (!mounted) return;
      setState(() {
        _currencies = set;
        _currency = home;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currencies = [home];
        _currency = home;
      });
    }
    await _load();
  }

  // ---------------------------------------------------------------- range
  DateTimeRange get _range {
    final a = _anchor;
    switch (_kind) {
      case ReportKind.daily:
        return DateTimeRange(start: a, end: a);
      case ReportKind.weekly:
        final start = a.subtract(Duration(days: a.weekday - 1));
        return DateTimeRange(start: start, end: start.add(const Duration(days: 6)));
      case ReportKind.monthly:
        return DateTimeRange(start: DateTime(a.year, a.month, 1), end: DateTime(a.year, a.month + 1, 0));
      case ReportKind.annual:
        return DateTimeRange(start: DateTime(a.year, 1, 1), end: DateTime(a.year, 12, 31));
      case ReportKind.custom:
        return _custom ??
            DateTimeRange(start: DateTime(a.year, a.month, 1), end: a);
    }
  }

  String get _bucket {
    switch (_kind) {
      case ReportKind.daily:
      case ReportKind.weekly:
      case ReportKind.monthly:
        return 'day';
      case ReportKind.annual:
        return 'month';
      case ReportKind.custom:
        final days = _range.end.difference(_range.start).inDays + 1;
        return days <= 31 ? 'day' : (days <= 182 ? 'week' : 'month');
    }
  }

  void _shift(int dir) {
    final a = _anchor;
    setState(() {
      _anchor = switch (_kind) {
        ReportKind.daily => a.add(Duration(days: dir)),
        ReportKind.weekly => a.add(Duration(days: 7 * dir)),
        ReportKind.monthly => DateTime(a.year, a.month + dir, 1),
        ReportKind.annual => DateTime(a.year + dir, 1, 1),
        ReportKind.custom => a,
      };
    });
    _load();
  }

  Future<void> _pickCustom() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _range,
    );
    if (picked == null) return;
    setState(() {
      _kind = ReportKind.custom;
      _custom = DateTimeRange(
        start: DateTime(picked.start.year, picked.start.month, picked.start.day),
        end: DateTime(picked.end.year, picked.end.month, picked.end.day),
      );
    });
    _load();
  }

  Future<void> _load() async {
    final cur = _currency;
    if (cur == null) return;
    final id = ++_req;
    setState(() {
      _loading = _report == null;
      _error = null;
    });
    try {
      final r = await ReportRepository.report(
        currency: cur,
        from: _range.start,
        to: _range.end,
        bucket: _bucket,
      );
      if (!mounted || id != _req) return;
      setState(() {
        _report = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _req) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  String _periodLabel(S s) {
    final r = _range;
    switch (_kind) {
      case ReportKind.daily:
        return DateLabels.longDay(r.start, s);
      case ReportKind.monthly:
        return '${s.monthsLong[r.start.month - 1]} ${r.start.year}';
      case ReportKind.annual:
        return '${r.start.year}';
      case ReportKind.weekly:
      case ReportKind.custom:
        return '${DateLabels.short(r.start, s)} – ${DateLabels.short(r.end, s)}';
    }
  }

  String _kindName(S s, ReportKind k) => switch (k) {
        ReportKind.daily => s.rkDaily,
        ReportKind.weekly => s.rkWeekly,
        ReportKind.monthly => s.rkMonthly,
        ReportKind.annual => s.rkAnnual,
        ReportKind.custom => s.rkCustom,
      };

  // ---------------------------------------------------------------- export
  Future<void> _export(String format) async {
    final r = _report;
    if (r == null) return;
    final s = context.s;
    setState(() => _exporting = format);
    try {
      final txns = await FinanceRepository.transactionsForReport(currency: r.currency, from: r.from, to: r.to);
      final ex = ReportExport(
        report: r,
        transactions: txns,
        s: s,
        title: '${_kindName(s, _kind)} · ${_periodLabel(s)}',
      );
      switch (format) {
        case 'pdf':
          await FileSaver.save(await ex.pdf(), fileName: '${ex.baseName}.pdf', mimeType: 'application/pdf');
        case 'xlsx':
          await FileSaver.save(ex.xlsx(),
              fileName: '${ex.baseName}.xlsx',
              mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
        default:
          await FileSaver.save(ex.csv(), fileName: '${ex.baseName}-transactions.csv', mimeType: 'text/csv');
      }
      if (mounted) AppToast.success(context, s.exportReady);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  // ---------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final r = _report;
    return PageScaffold(
      title: s.reports,
      largeTitle: true,
      children: [
        _filters(context, s),
        AppSpacing.gapLg,
        if (r == null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else ...[
          if (_error != null) ...[InlineMessage.error(_error!), AppSpacing.gapMd],
          ..._body(context, s, r),
        ],
      ],
    );
  }

  Widget _filters(BuildContext context, S s) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final k in ReportKind.values) ...[
                ChoiceChip(
                  label: Text(_kindName(s, k)),
                  selected: _kind == k,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (k == ReportKind.custom) {
                      _pickCustom();
                      return;
                    }
                    setState(() {
                      _kind = k;
                      _anchor = _today();
                    });
                    _load();
                  },
                  shape: StadiumBorder(side: BorderSide(color: p.border)),
                ),
                AppSpacing.gapSm,
              ],
            ],
          ),
        ),
        AppSpacing.gapSm,
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
          child: Row(
            children: [
              if (_kind != ReportKind.custom)
                IconButton(
                  tooltip: s.previous,
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _pickCustom,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Column(
                      children: [
                        Text(_periodLabel(s), style: context.text.titleSmall, textAlign: TextAlign.center),
                        Text(_kindName(s, _kind), style: context.text.bodySmall),
                      ],
                    ),
                  ),
                ),
              ),
              if (_kind != ReportKind.custom)
                IconButton(
                  tooltip: s.next,
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              if (_currencies.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: s.currency,
                  onSelected: (c) {
                    setState(() {
                      _currency = c;
                      _report = null;
                    });
                    _load();
                  },
                  itemBuilder: (_) => [
                    for (final c in _currencies) CheckedPopupMenuItem(value: c, checked: c == _currency, child: Text(c)),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_currency ?? '', style: context.text.labelLarge),
                        const Icon(Icons.expand_more_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _body(BuildContext context, S s, FinancialReport r) {
    final p = context.palette;
    final c = r.currency;
    String money(double v) => Money.format(v, c);
    String axis(double v) => Money.compact(v, c);
    String bucketLabel(ReportBucket b) => switch (r.bucket) {
          'month' => s.monthsShort[b.start.month - 1],
          'week' => '${b.start.day}/${b.start.month}',
          _ => '${b.start.day}',
        };
    String bucketTitle(ReportBucket b) =>
        b.start == b.end ? DateLabels.longDay(b.start, s) : '${DateLabels.short(b.start, s)} – ${DateLabels.short(b.end, s)}';
    final pp = r.previousPeriod;

    return [
      // -------------------------------------------- Summary
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 560 ? 4 : 2;
        final w = (box.maxWidth - AppSpacing.md * (cols - 1)) / cols;
        final tiles = [
          _Kpi(label: s.totalIncome, value: money(r.income), color: p.income, change: _pct(r.income, pp.prevIncome), goodUp: true),
          _Kpi(label: s.totalExpenses, value: money(r.expense), color: p.expense, change: _pct(r.expense, pp.prevExpense), goodUp: false),
          _Kpi(
            label: s.netCashFlow,
            value: money(r.net),
            color: r.net >= 0 ? p.income : p.expense,
            change: _pct(r.net, pp.prevNet),
            goodUp: true,
          ),
          _Kpi(
            label: s.savingsRate,
            value: r.savingsRate == null ? '—' : '${r.savingsRate!.toStringAsFixed(1)}%',
            color: context.colors.primary,
          ),
        ];
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      }),
      AppSpacing.gapSm,
      Text(
        '${s.vsPreviousPeriod} · ${s.transactionsCountN(r.transactionCount)} · ${s.transfersExcludedN(r.transferCount)}',
        style: context.text.bodySmall,
      ),

      // -------------------------------------------- Income vs expense
      AppSpacing.gapXl,
      ChartCard(
        title: s.incomeVsExpense,
        subtitle: '${_periodLabel(s)} · $c',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChartLegend(series: _ieSeries(s, r)),
            AppSpacing.gapSm,
            BarChart(
              labels: [for (final b in r.series) bucketLabel(b)],
              tooltipTitles: [for (final b in r.series) bucketTitle(b)],
              series: _ieSeries(s, r),
              valueFormat: money,
              axisFormat: axis,
              semanticLabel: s.incomeVsExpense,
            ),
          ],
        ),
      ),

      // -------------------------------------------- Cash flow + savings progress
      AppSpacing.gapMd,
      ChartCard(
        title: s.cashFlow,
        subtitle: s.cashFlowSub,
        child: LineChart(
          labels: [for (final b in r.series) bucketLabel(b)],
          tooltipTitles: [for (final b in r.series) bucketTitle(b)],
          series: ChartSeries(name: s.netCashFlow, color: context.colors.primary, values: [for (final b in r.series) b.net]),
          valueFormat: money,
          axisFormat: axis,
          semanticLabel: s.cashFlow,
        ),
      ),
      AppSpacing.gapMd,
      ChartCard(
        title: s.savingsProgress,
        subtitle: s.savingsProgressSub,
        child: LineChart(
          labels: [for (final b in r.series) bucketLabel(b)],
          tooltipTitles: [for (final b in r.series) bucketTitle(b)],
          series: ChartSeries(name: s.cumulative, color: FinanceVisuals.incomeColor, values: [for (final b in r.series) b.cumulative]),
          valueFormat: money,
          axisFormat: axis,
          semanticLabel: s.savingsProgress,
        ),
      ),

      // -------------------------------------------- Distributions
      AppSpacing.gapMd,
      _Distribution(title: s.expenseDistribution, items: r.expenseByCategory, total: r.expense, currency: c),
      AppSpacing.gapMd,
      _Distribution(title: s.incomeDistribution, items: r.incomeByCategory, total: r.income, currency: c),

      // -------------------------------------------- Monthly spending trend
      AppSpacing.gapMd,
      ChartCard(
        title: s.monthlySpendingTrend,
        subtitle: s.last12Months,
        child: BarChart(
          labels: [for (final m in r.monthlyTrend) s.monthsShort[m.month.month - 1]],
          tooltipTitles: [for (final m in r.monthlyTrend) '${s.monthsShort[m.month.month - 1]} ${m.month.year}'],
          series: [
            ChartSeries(name: s.expenses, color: FinanceVisuals.expenseColor, values: [for (final m in r.monthlyTrend) m.expense]),
          ],
          valueFormat: money,
          axisFormat: axis,
          semanticLabel: s.monthlySpendingTrend,
        ),
      ),

      // -------------------------------------------- Category trends
      if (r.categoryTrends.isNotEmpty) ...[
        AppSpacing.gapMd,
        ChartCard(
          title: s.categorySpendingTrends,
          subtitle: s.last6MonthsTop3,
          child: Builder(builder: (context) {
            final top = r.categoryTrends.take(3).toList();
            final series = [
              for (final t in top)
                ChartSeries(
                  name: t.slug == null && t.name == null
                      ? s.uncategorized
                      : FinanceVisuals.categoryName(s, slug: t.slug, name: t.name),
                  color: FinanceVisuals.slotColor(context, t.colorSlot),
                  values: [for (final m in t.months) m.$2],
                ),
            ];
            final months = top.first.months;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChartLegend(series: series),
                AppSpacing.gapSm,
                BarChart(
                  labels: [for (final m in months) s.monthsShort[m.$1.month - 1]],
                  tooltipTitles: [for (final m in months) '${s.monthsShort[m.$1.month - 1]} ${m.$1.year}'],
                  series: series,
                  valueFormat: money,
                  axisFormat: axis,
                  semanticLabel: s.categorySpendingTrends,
                ),
              ],
            );
          }),
        ),
      ],

      // -------------------------------------------- Budget comparison
      if (r.budgets.isNotEmpty) ...[
        AppSpacing.gapMd,
        ChartCard(
          title: s.budgetComparison,
          subtitle: s.budgetsRunningOn(DateLabels.short(r.to.isAfter(_today()) ? _today() : r.to, s)),
          child: Builder(builder: (context) {
            final b = r.budgets.take(8).toList();
            final series = [
              ChartSeries(name: s.budgetLabel, color: FinanceVisuals.slotColor(context, 1), values: [for (final x in b) x.amount]),
              ChartSeries(name: s.actualSpending, color: FinanceVisuals.slotColor(context, 2), values: [for (final x in b) x.spent]),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ChartLegend(series: series),
                AppSpacing.gapSm,
                BarChart(
                  labels: [for (final x in b) x.title.length <= 9 ? x.title : '${x.title.substring(0, 8)}…'],
                  tooltipTitles: [for (final x in b) x.title],
                  series: series,
                  valueFormat: money,
                  axisFormat: axis,
                  semanticLabel: s.budgetComparison,
                ),
              ],
            );
          }),
        ),
      ],

      // -------------------------------------------- Comparisons
      AppSpacing.gapXl,
      SectionHeader(title: s.comparisons),
      _CompareCard(
        title: s.monthVsPrevious,
        current: '${s.monthsShort[r.to.month - 1]} ${r.to.year}',
        previous: '${s.monthsShort[DateTime(r.to.year, r.to.month - 1).month - 1]} ${DateTime(r.to.year, r.to.month - 1).year}',
        data: r.monthCompare,
        currency: c,
      ),
      AppSpacing.gapMd,
      _CompareCard(
        title: s.yearVsPrevious,
        current: '${r.year}',
        previous: '${r.year - 1}',
        data: r.yearCompare,
        currency: c,
      ),

      // -------------------------------------------- Accounts & net worth
      AppSpacing.gapXl,
      SectionHeader(title: s.accountBalances),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final a in r.accounts)
              ListTile(
                dense: true,
                title: Text(a.name),
                trailing: Text(money(a.balance), style: context.text.labelLarge),
              ),
            if (r.netWorthOwedToMe != 0)
              ListTile(
                dense: true,
                title: Text(s.owedToYou),
                trailing: Text(money(r.netWorthOwedToMe), style: context.text.labelLarge?.copyWith(color: p.income)),
              ),
            if (r.netWorthIOwe != 0)
              ListTile(
                dense: true,
                title: Text(s.youOwe),
                trailing: Text(money(-r.netWorthIOwe), style: context.text.labelLarge?.copyWith(color: p.expense)),
              ),
            const Divider(height: 1),
            ListTile(
              title: Text(s.netWorth, style: context.text.titleSmall),
              subtitle: Text(s.netWorthNote),
              trailing: Text(
                money(r.netWorth),
                style: AppTypography.amount(size: 18, color: r.netWorth >= 0 ? p.textPrimary : p.expense),
              ),
            ),
          ],
        ),
      ),

      // -------------------------------------------- Export
      AppSpacing.gapXl,
      SectionHeader(title: s.export),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.exportHelp(_periodLabel(s), c), style: context.text.bodySmall),
            AppSpacing.gapMd,
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (f, label, icon) in [
                  ('pdf', s.exportPdf, Icons.picture_as_pdf_outlined),
                  ('xlsx', s.exportExcel, Icons.grid_on_rounded),
                  ('csv', s.exportCsv, Icons.table_rows_outlined),
                ])
                  OutlinedButton.icon(
                    onPressed: _exporting == null ? () => _export(f) : null,
                    icon: _exporting == f
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(icon),
                    label: Text(label),
                  ),
              ],
            ),
          ],
        ),
      ),
      AppSpacing.gapSm,
      Text(s.reportRulesNote, style: context.text.bodySmall),
    ];
  }

  static List<ChartSeries> _ieSeries(S s, FinancialReport r) => [
        ChartSeries(name: s.income, color: FinanceVisuals.incomeColor, values: [for (final b in r.series) b.income]),
        ChartSeries(name: s.expenses, color: FinanceVisuals.expenseColor, values: [for (final b in r.series) b.expense]),
      ];

  static double? _pct(double now, double before) {
    if (before == 0) return null;
    return (now - before) / before.abs() * 100;
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.color, this.change, this.goodUp = true});

  final String label;
  final String value;
  final Color color;
  final double? change;
  final bool goodUp;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ch = change;
    final good = ch == null ? null : (goodUp ? ch >= 0 : ch <= 0);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: AppSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.amount(size: 18, color: color)),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            ch == null ? '—' : '${ch >= 0 ? '▲' : '▼'} ${ch.abs().toStringAsFixed(0)}%',
            style: context.text.labelSmall?.copyWith(
              color: good == null ? p.textTertiary : (good ? p.income : p.expense),
            ),
          ),
        ],
      ),
    );
  }
}

class _Distribution extends StatelessWidget {
  const _Distribution({required this.title, required this.items, required this.total, required this.currency});

  final String title;
  final List<ReportCategory> items;
  final double total;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    String name(ReportCategory c) =>
        c.categoryId == null ? s.uncategorized : FinanceVisuals.categoryName(s, slug: c.slug, name: c.name);
    final segments = <DonutSegment>[];
    var other = 0.0;
    for (final c in items) {
      if (c.colorSlot == null) {
        other += c.total;
      } else {
        segments.add(DonutSegment(c.total, FinanceVisuals.slotColor(context, c.colorSlot)));
      }
    }
    if (other > 0) segments.add(DonutSegment(other, FinanceVisuals.slotColor(context, null)));

    return ChartCard(
      title: title,
      subtitle: currency,
      child: total <= 0
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text(s.nothingInPeriod, style: context.text.bodySmall, textAlign: TextAlign.center),
            )
          : LayoutBuilder(builder: (context, box) {
              final donut = DonutChart(
                segments: segments,
                size: 150,
                semanticLabel: title,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.total, style: context.text.labelSmall),
                    Text(Money.compact(total, currency), style: AppTypography.amount(size: 18, color: p.textPrimary)),
                  ],
                ),
              );
              final list = Column(
                children: [
                  for (final c in items.take(8))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: FinanceVisuals.slotColor(context, c.colorSlot),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          AppSpacing.gapSm,
                          Expanded(child: Text(name(c), style: context.text.bodyMedium, overflow: TextOverflow.ellipsis)),
                          Text('${(c.total / total * 100).toStringAsFixed(0)}%  ', style: context.text.labelMedium),
                          Text(Money.format(c.total, currency), style: context.text.labelLarge),
                        ],
                      ),
                    ),
                  if (items.length > 8)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(s.moreCategories(items.length - 8), style: context.text.bodySmall),
                    ),
                ],
              );
              if (box.maxWidth >= 520) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [donut, AppSpacing.gapXl, Expanded(child: list)],
                );
              }
              return Column(children: [Center(child: donut), AppSpacing.gapLg, list]);
            }),
    );
  }
}

class _CompareCard extends StatelessWidget {
  const _CompareCard({
    required this.title,
    required this.current,
    required this.previous,
    required this.data,
    required this.currency,
  });

  final String title;
  final String current;
  final String previous;
  final Compare data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    Widget row(String label, double now, double before, {required bool goodUp}) {
      final ch = before == 0 ? null : (now - before) / before.abs() * 100;
      final good = ch == null ? null : (goodUp ? ch >= 0 : ch <= 0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(flex: 3, child: Text(label, style: context.text.bodyMedium)),
            Expanded(
              flex: 4,
              child: Text(Money.format(now, currency), style: context.text.labelLarge, textAlign: TextAlign.end),
            ),
            Expanded(
              flex: 4,
              child: Text(Money.format(before, currency), style: context.text.bodySmall, textAlign: TextAlign.end),
            ),
            SizedBox(
              width: 56,
              child: Text(
                ch == null ? '—' : '${ch >= 0 ? '+' : '−'}${ch.abs().toStringAsFixed(0)}%',
                textAlign: TextAlign.end,
                style: context.text.labelSmall?.copyWith(
                  color: good == null ? p.textTertiary : (good ? p.income : p.expense),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.text.titleSmall),
          AppSpacing.gapSm,
          Row(
            children: [
              const Expanded(flex: 3, child: SizedBox()),
              Expanded(flex: 4, child: Text(current, style: context.text.labelSmall, textAlign: TextAlign.end)),
              Expanded(flex: 4, child: Text(previous, style: context.text.labelSmall, textAlign: TextAlign.end)),
              const SizedBox(width: 56),
            ],
          ),
          row(s.income, data.income, data.prevIncome, goodUp: true),
          row(s.expenses, data.expense, data.prevExpense, goodUp: false),
          row(s.netCashFlow, data.net, data.prevNet, goodUp: true),
        ],
      ),
    );
  }
}
