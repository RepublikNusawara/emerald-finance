import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../accounts/account_detail_page.dart';
import '../../accounts/account_editor_sheet.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/finance_visuals.dart';
import '../../debts/data/debt_models.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/ui/debt_detail_page.dart';
import '../../finance/data/finance_events.dart';
import '../../groups/data/group_models.dart';
import '../../groups/data/group_repository.dart';
import '../../groups/ui/group_visuals.dart';

String _month(S s, DateTime m) => s.monthsShort[m.month - 1];
String _monthYear(S s, DateTime m) => '${s.monthsShort[m.month - 1]} ${m.year}';

/// Owed to me · I owe · Remaining monthly budget.
class SummaryStats extends StatelessWidget {
  const SummaryStats({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final c = data.currency;
    final remaining = data.budgetRemaining;

    Widget tile(String label, IconData icon, Color color, String? value,
            {String? note, Color? valueColor, VoidCallback? onTap, Widget? valueWidget}) =>
        AppCard(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon: icon, color: color, size: 36),
              AppSpacing.gapMd,
              Text(label,
                  style: context.text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpacing.xxs),
              if (valueWidget != null)
                valueWidget
              else
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value ?? '—',
                  style: AppTypography.amount(
                    size: 18,
                    color: value == null
                        ? p.textTertiary
                        : (valueColor ?? p.textPrimary),
                  ),
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(note,
                    style: context.text.labelSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        );

    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 560;
      final tiles = [
        tile(s.owedToYou, Icons.south_west_rounded, p.income,
            Money.format(data.owedToMe, c),
            valueWidget: DebtTotalsValue(owedToMe: true, fallback: Money.format(data.owedToMe, c)),
            onTap: () => context.push(AppRoutes.debts)),
        tile(s.youOwe, Icons.north_east_rounded, p.expense,
            Money.format(data.iOwe, c),
            valueWidget: DebtTotalsValue(owedToMe: false, fallback: Money.format(data.iOwe, c)),
            note: data.overdueDebts > 0 ? s.overdueDebtsCount(data.overdueDebts) : null,
            onTap: () => context.push(AppRoutes.debts)),
        tile(
          s.remainingBudget,
          Icons.donut_small_outlined,
          AppColors.blue500,
          remaining == null ? null : Money.format(remaining, c),
          valueColor: remaining != null && remaining < 0 ? p.expense : null,
          note: remaining == null
              ? s.noBudgetYet
              : s.budgetOf(Money.format(data.budgetLimit!, c)),
          onTap: () => context.push(AppRoutes.budgets),
        ),
      ];
      if (wide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) AppSpacing.gapMd,
              Expanded(child: tiles[i]),
            ],
          ],
        );
      }
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: tiles[0]),
              AppSpacing.gapMd,
              Expanded(child: tiles[1]),
            ],
          ),
          AppSpacing.gapMd,
          tiles[2],
        ],
      );
    });
  }
}

/// Total owed to me / I owe across every currency — the same totals the
/// Debts page shows (from `debts_overview`).
class DebtTotalsValue extends StatefulWidget {
  const DebtTotalsValue({super.key, required this.owedToMe, required this.fallback});

  final bool owedToMe;
  final String fallback;

  @override
  State<DebtTotalsValue> createState() => _DebtTotalsValueState();
}

class _DebtTotalsValueState extends State<DebtTotalsValue> {
  static DebtsOverview? _cache;
  final _events = FinanceEvents.instance;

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
    try {
      final o = await DebtRepository.overview();
      if (!mounted) return;
      setState(() => _cache = o);
    } catch (_) {
      // Keep the dashboard figure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = widget.owedToMe ? p.income : p.expense;
    final o = _cache;
    final lines = <String>[];
    if (o != null) {
      for (final t in o.totals) {
        final v = widget.owedToMe ? t.owedToMe : t.iOwe;
        if (v > 0) lines.add(Money.format(v, t.currency));
      }
    }
    if (lines.isEmpty) lines.add(widget.fallback);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final l in lines)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(l, style: AppTypography.amount(size: 18, color: color)),
          ),
      ],
    );
  }
}

/// Card wrapper for a chart with title + optional subtitle.
class ChartCard extends StatelessWidget {
  const ChartCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.legend,
  });

  final String title;
  final String? subtitle;
  final Widget? legend;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleMedium),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(subtitle!, style: context.text.bodySmall),
          ],
          if (legend != null) ...[AppSpacing.gapMd, legend!],
          AppSpacing.gapLg,
          child,
        ],
      ),
    );
  }
}

class IncomeExpenseChart extends StatelessWidget {
  const IncomeExpenseChart({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = data.currency;
    final pts = data.incomeVsExpense;
    final series = [
      ChartSeries(
        name: s.income,
        color: FinanceVisuals.incomeColor,
        values: [for (final m in pts) m.income],
      ),
      ChartSeries(
        name: s.expenses,
        color: FinanceVisuals.expenseColor,
        values: [for (final m in pts) m.expense],
      ),
    ];
    return ChartCard(
      title: s.incomeVsExpense,
      subtitle: s.last6Months(c),
      legend: ChartLegend(series: series),
      child: BarChart(
        labels: [for (final m in pts) _month(s, m.month)],
        tooltipTitles: [for (final m in pts) _monthYear(s, m.month)],
        series: series,
        valueFormat: (v) => Money.format(v, c),
        axisFormat: (v) => Money.compact(v, c),
        semanticLabel: s.incomeVsExpense,
      ),
    );
  }
}

class CategorySpendChart extends StatelessWidget {
  const CategorySpendChart({
    super.key,
    required this.data,
    required this.rangeLabel,
  });

  final DashboardData data;
  final String rangeLabel;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final c = data.currency;
    final total = data.byCategory.fold<double>(0, (a, b) => a + b.total);

    // Donut: each slotted category keeps its own fixed color; the rest fold
    // into a single neutral "Other" segment.
    final segments = <DonutSegment>[];
    var other = 0.0;
    for (final cat in data.byCategory) {
      if (cat.colorSlot == null) {
        other += cat.total;
      } else {
        segments.add(DonutSegment(
            cat.total, FinanceVisuals.slotColor(context, cat.colorSlot)));
      }
    }
    if (other > 0) {
      segments.add(DonutSegment(other, FinanceVisuals.slotColor(context, null)));
    }

    return ChartCard(
      title: s.spendingByCategory,
      subtitle: '$rangeLabel · $c',
      child: total <= 0
          ? _ChartEmpty(message: s.noExpensesInRange)
          : LayoutBuilder(builder: (context, box) {
              final donut = DonutChart(
                segments: segments,
                size: 160,
                semanticLabel: s.spendingByCategory,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(s.total, style: context.text.labelSmall),
                    Text(Money.compact(total, c),
                        style: AppTypography.amount(
                            size: 20, color: p.textPrimary)),
                  ],
                ),
              );
              final list = Column(
                children: [
                  for (final cat in data.byCategory.take(6))
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: FinanceVisuals.slotColor(
                                  context, cat.colorSlot),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          AppSpacing.gapSm,
                          Icon(FinanceVisuals.categoryIcon(cat.icon),
                              size: 16, color: p.textSecondary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              FinanceVisuals.categoryName(s,
                                  slug: cat.slug, name: cat.name),
                              style: context.text.bodyMedium,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${(cat.total / total * 100).round()}%  ',
                            style: context.text.labelMedium,
                          ),
                          Text(Money.format(cat.total, c),
                              style: context.text.labelLarge),
                        ],
                      ),
                    ),
                  if (data.byCategory.length > 6)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        s.moreCategories(data.byCategory.length - 6),
                        style: context.text.bodySmall,
                      ),
                    ),
                ],
              );
              if (box.maxWidth >= 520) {
                return Row(
                  children: [
                    donut,
                    AppSpacing.gapXl,
                    Expanded(child: list),
                  ],
                );
              }
              return Column(
                children: [Center(child: donut), AppSpacing.gapLg, list],
              );
            }),
    );
  }
}

class WeeklySpendChart extends StatelessWidget {
  const WeeklySpendChart({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = data.currency;
    final days = data.weekly;
    final total = days.fold<double>(0, (a, d) => a + d.expense);
    final subtitle = days.isEmpty
        ? c
        : '${DateLabels.short(days.first.day, s)} – ${DateLabels.short(days.last.day, s)} · ${Money.format(total, c)}';
    return ChartCard(
      title: s.weeklySpending,
      subtitle: subtitle,
      child: BarChart(
        height: 160,
        labels: [for (final d in days) s.weekdaysShort[d.day.weekday - 1]],
        tooltipTitles: [for (final d in days) DateLabels.longDay(d.day, s)],
        series: [
          ChartSeries(
            name: s.expenses,
            color: FinanceVisuals.expenseColor,
            values: [for (final d in days) d.expense],
          ),
        ],
        valueFormat: (v) => Money.format(v, c),
        axisFormat: (v) => Money.compact(v, c),
        semanticLabel: s.weeklySpending,
      ),
    );
  }
}

class MonthlyTrendChart extends StatelessWidget {
  const MonthlyTrendChart({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = data.currency;
    final pts = data.trend;
    return ChartCard(
      title: s.monthlyTrend,
      subtitle: s.netCashFlow12(c),
      child: LineChart(
        labels: [for (final m in pts) _month(s, m.month)],
        tooltipTitles: [for (final m in pts) _monthYear(s, m.month)],
        series: ChartSeries(
          name: s.netCashFlow,
          color: FinanceVisuals.incomeColor,
          values: [for (final m in pts) m.net],
        ),
        valueFormat: (v) => Money.format(v, c, signed: true),
        axisFormat: (v) => Money.compact(v, c),
        semanticLabel: s.monthlyTrend,
      ),
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ChartPlaceholder(
          type: ChartPlaceholderType.donut,
          height: 120,
          label: message,
        ),
      ],
    );
  }
}

/// Upcoming recurring bills and debt deadlines (any currency).
class UpcomingPayments extends StatelessWidget {
  const UpcomingPayments({super.key, required this.items});

  final List<UpcomingItem> items;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    if (items.isEmpty) {
      return AppCard(
        child: PlaceholderState(
          compact: true,
          icon: Icons.event_note_outlined,
          title: s.noUpcoming,
          message: s.noUpcomingMsg,
          action: TextButton.icon(
            onPressed: () => context.push(AppRoutes.recurring),
            icon: const Icon(Icons.event_repeat_rounded),
            label: Text(s.recurringTransactions),
          ),
        ),
      );
    }
    final today = DateTime.now();
    final today0 = DateTime(today.year, today.month, today.day);
    return MenuGroup(
      children: [
        for (final u in items)
          () {
            final overdue = u.dueDate.isBefore(today0);
            final isIncoming = u.direction == 'owed_to_me';
            final color = u.kind == 'bill'
                ? p.warning
                : (isIncoming ? p.income : p.expense);
            final icon = u.kind == 'bill'
                ? Icons.receipt_long_outlined
                : (isIncoming
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded);
            final what = u.kind == 'bill'
                ? s.recurringBill
                : (isIncoming ? s.owesYou : s.youOweTo);
            return MenuTile(
              onTap: u.kind == 'debt' && u.id != null
                  ? () => DebtDetailPage.open(context, u.id!)
                  : () => context.push(AppRoutes.recurring),
              icon: icon,
              color: color,
              title: u.title,
              subtitle:
                  '$what · ${overdue ? s.overdue : s.dueOn(DateLabels.short(u.dueDate, s))}',
              trailing: Text(
                Money.format(u.amount, u.currency),
                style: context.text.labelLarge?.copyWith(
                    color: overdue ? p.expense : p.textPrimary),
              ),
            );
          }(),
      ],
    );
  }
}

/// Shared group balances are kept apart from personal figures.
class SharedGroupsSummary extends StatefulWidget {
  const SharedGroupsSummary({super.key});

  @override
  State<SharedGroupsSummary> createState() => _SharedGroupsSummaryState();
}

class _SharedGroupsSummaryState extends State<SharedGroupsSummary> {
  final _events = GroupEvents.instance;
  List<GroupSummary>? _groups;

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
    try {
      final g = await GroupRepository.myGroups();
      if (mounted) setState(() => _groups = g);
    } catch (_) {
      if (mounted) setState(() => _groups ??= const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final groups = _groups ?? const <GroupSummary>[];

    // Net per currency across groups (never mixed with personal totals).
    final net = <String, double>{};
    for (final g in groups) {
      net[g.currency] = (net[g.currency] ?? 0) + g.myNet;
    }
    final open = net.entries.where((e) => e.value != 0).toList();
    final toConfirm = groups.fold<int>(0, (a, g) => a + g.pendingForMe);

    return AppCard(
      onTap: () => context.go(AppRoutes.groups),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: Icons.groups_outlined, color: context.colors.primary),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.sharedGroups, style: context.text.titleSmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      groups.isEmpty ? s.sharedGroupsSeparate : s.groupsCountNote(groups.length),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
          if (groups.isNotEmpty) ...[
            AppSpacing.gapMd,
            if (open.isEmpty)
              Text(s.allSettledShort, style: context.text.bodyMedium?.copyWith(color: context.palette.income))
            else
              for (final e in open)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    GroupVisuals.netLabel(s, e.value, e.key),
                    style: context.text.bodyMedium?.copyWith(
                      color: GroupVisuals.netColor(context, e.value),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            if (toConfirm > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  s.paymentsToConfirm(toConfirm),
                  style: context.text.bodySmall?.copyWith(color: context.palette.warning),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// First-run card for users without accounts.
class OnboardingCard extends StatelessWidget {
  const OnboardingCard({super.key, required this.hasAccounts});

  final bool hasAccounts;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      child: PlaceholderState(
        compact: true,
        icon: hasAccounts
            ? Icons.receipt_long_rounded
            : Icons.account_balance_wallet_outlined,
        title: hasAccounts ? s.firstTransactionTitle : s.welcomeSetupTitle,
        message: hasAccounts ? s.firstTransactionMsg : s.welcomeSetupMsg,
        action: FilledButton.icon(
          onPressed: hasAccounts
              ? () => context.push(AppRoutes.addExpense)
              : () => AccountEditorSheet.show(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(hasAccounts ? s.addTransaction : s.addFirstAccount),
        ),
      ),
    );
  }
}

/// Horizontal strip of active accounts with their own balances.
class AccountsStrip extends StatelessWidget {
  const AccountsStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FinanceStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = context.s;
        final p = context.palette;
        final accounts = store.activeAccounts;
        if (accounts.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: s.accounts,
              actionLabel: s.seeAll,
              onAction: () => context.push(AppRoutes.accounts),
            ),
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: accounts.length,
                separatorBuilder: (_, __) => AppSpacing.gapMd,
                itemBuilder: (context, i) {
                  final a = accounts[i];
                  return SizedBox(
                    width: 168,
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      onTap: () => AccountDetailPage.open(context, a.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(FinanceVisuals.accountIcon(a.type),
                                  size: 18, color: context.colors.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(a.name,
                                    style: context.text.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                          const Spacer(),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              Money.format(a.balance, a.currency),
                              style: AppTypography.amount(
                                size: 17,
                                color: a.balance < 0
                                    ? p.expense
                                    : p.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '${FinanceVisuals.accountTypeName(s, a.type)} · ${a.currency}',
                            style: context.text.labelSmall,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
