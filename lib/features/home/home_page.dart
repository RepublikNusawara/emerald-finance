import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/transaction_tile.dart';
import '../profile/data/profile_controller.dart';
import 'dashboard_filter.dart';
import 'widgets/balance_card.dart';
import 'widgets/dashboard_sections.dart';
import 'widgets/quick_access_grid.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DashboardRange _range = DashboardRange.preset(RangePreset.thisMonth);
  String? _currency; // null → automatic (profile currency / first held)
  DashboardData? _data;
  List<Txn> _recent = const [];
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    FinanceEvents.instance.addListener(_load);
    ProfileController.instance.addListener(_onProfile);
    _load();
  }

  @override
  void dispose() {
    FinanceEvents.instance.removeListener(_load);
    ProfileController.instance.removeListener(_onProfile);
    super.dispose();
  }

  String? _lastProfileCurrency;
  void _onProfile() {
    final c = ProfileController.instance.profile?.currency;
    if (c != _lastProfileCurrency) {
      _lastProfileCurrency = c;
      if (_currency == null) _load();
    }
    if (mounted) setState(() {});
  }

  String get _effectiveCurrency {
    if (_currency != null) return _currency!;
    final held = FinanceStore.instance.currencies;
    final pref = ProfileController.instance.profile?.currency;
    if (pref != null && (held.isEmpty || held.contains(pref))) return pref;
    return held.isNotEmpty ? held.first : (pref ?? 'USD');
  }

  Future<void> _load() async {
    if (!mounted) return;
    final req = ++_request;
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      // Make sure account currencies are known before choosing a default.
      if (!FinanceStore.instance.isLoaded) await FinanceStore.instance.load();
      final results = await Future.wait([
        FinanceRepository.dashboard(
          currency: _effectiveCurrency,
          from: _range.from,
          to: _range.to,
        ),
        FinanceRepository.transactions(limit: 5),
      ]);
      if (!mounted || req != _request) return;
      setState(() {
        _data = results[0] as DashboardData;
        _recent = results[1] as List<Txn>;
      });
    } catch (e) {
      if (mounted && req == _request) setState(() => _error = '$e');
    } finally {
      if (mounted && req == _request) setState(() => _loading = false);
    }
  }

  Future<void> _selectRange(RangePreset p) async {
    if (p == RangePreset.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
      );
      if (picked == null) return;
      setState(() => _range = DashboardRange(p, picked.start, picked.end));
    } else {
      setState(() => _range = DashboardRange.preset(p));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final s = context.s;
    final d = _data;
    final currencies = {
      ...FinanceStore.instance.currencies,
      if (d != null) d.currency,
    }.toList()
      ..sort();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              AppSpacing.xxl,
            ),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(now: now),
                    AppSpacing.gapLg,
                    _RangeChips(range: _range, onSelect: _selectRange),
                    if (currencies.length > 1) ...[
                      AppSpacing.gapSm,
                      _CurrencyChips(
                        currencies: currencies,
                        selected: d?.currency ?? _effectiveCurrency,
                        onSelect: (c) {
                          setState(() => _currency = c);
                          _load();
                        },
                      ),
                    ],
                    AppSpacing.gapLg,
                    BalanceCard(data: d, rangeLabel: _range.label(s)),
                    AppSpacing.gapLg,
                    const AccountsStrip(),
                    AppSpacing.gapLg,
                    if (_loading && d == null)
                      const AsyncStateView(
                          loading: true, error: null, onRetry: _noop)
                    else if (_error != null && d == null)
                      AsyncStateView(
                          loading: false, error: _error, onRetry: _load)
                    else if (d != null) ...[
                      if (_error != null) ...[
                        InlineMessage.error(_error!),
                        AppSpacing.gapLg,
                      ],
                      if (!d.hasTransactions) ...[
                        OnboardingCard(hasAccounts: d.hasAccounts),
                        AppSpacing.gapLg,
                      ],
                      SummaryStats(data: d),
                      AppSpacing.gapXl,
                      SectionHeader(title: s.personalFinance),
                      IncomeExpenseChart(data: d),
                      AppSpacing.gapLg,
                      CategorySpendChart(
                          data: d, rangeLabel: _range.label(s)),
                      AppSpacing.gapLg,
                      WeeklySpendChart(data: d),
                      AppSpacing.gapLg,
                      MonthlyTrendChart(data: d),
                      AppSpacing.gapXl,
                      SectionHeader(
                        title: s.recentActivity,
                        actionLabel: s.seeAll,
                        onAction: () => context.go(AppRoutes.activity),
                      ),
                      if (_recent.isEmpty)
                        AppCard(
                          child: PlaceholderState(
                            compact: true,
                            icon: Icons.receipt_long_rounded,
                            title: s.noTransactionsYet,
                            message: s.noTransactionsMsg,
                          ),
                        )
                      else
                        MenuGroup(
                          children: [
                            for (final t in _recent) TransactionTile(txn: t),
                          ],
                        ),
                      AppSpacing.gapXl,
                      SectionHeader(title: s.upcomingPayments),
                      UpcomingPayments(items: d.upcoming),
                      AppSpacing.gapXl,
                      SectionHeader(title: s.sharedGroups),
                      const SharedGroupsSummary(),
                    ],
                    AppSpacing.gapXl,
                    SectionHeader(title: s.manage),
                    const QuickAccessGrid(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _noop() {}
}

class _Header extends StatelessWidget {
  const _Header({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(DateLabels.longDay(now, s),
                  style: context.text.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              ListenableBuilder(
                listenable: ProfileController.instance,
                builder: (context, _) {
                  final name =
                      ProfileController.instance.profile?.firstName ?? '';
                  return Text(
                    name.isEmpty
                        ? DateLabels.greeting(now, s)
                        : '${DateLabels.greeting(now, s)}, $name',
                    style: context.text.headlineSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
            ],
          ),
        ),
        _HeaderIcon(
          icon: Icons.notifications_none_rounded,
          tooltip: s.notifications,
          onTap: () => context.push(AppRoutes.notifications),
        ),
        AppSpacing.gapSm,
        _HeaderIcon(
          icon: Icons.person_outline_rounded,
          tooltip: s.profile,
          onTap: () => context.push(AppRoutes.profile),
        ),
      ],
    );
  }
}

class _RangeChips extends StatelessWidget {
  const _RangeChips({required this.range, required this.onSelect});

  final DashboardRange range;
  final ValueChanged<RangePreset> onSelect;

  String _label(S s, RangePreset p) => switch (p) {
        RangePreset.thisWeek => s.rangeThisWeek,
        RangePreset.thisMonth => s.rangeThisMonth,
        RangePreset.lastMonth => s.rangeLastMonth,
        RangePreset.thisYear => s.rangeThisYear,
        RangePreset.custom => range.preset == RangePreset.custom
            ? range.label(s)
            : s.rangeCustom,
      };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final preset in RangePreset.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                avatar: preset == RangePreset.custom
                    ? const Icon(Icons.date_range_rounded, size: 18)
                    : null,
                label: Text(_label(s, preset)),
                selected: range.preset == preset,
                showCheckmark: false,
                onSelected: (_) => onSelect(preset),
                shape: StadiumBorder(side: BorderSide(color: p.border)),
              ),
            ),
        ],
      ),
    );
  }
}

class _CurrencyChips extends StatelessWidget {
  const _CurrencyChips({
    required this.currencies,
    required this.selected,
    required this.onSelect,
  });

  final List<String> currencies;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Icon(Icons.currency_exchange_rounded,
              size: 18, color: p.textTertiary),
          AppSpacing.gapSm,
          for (final c in currencies)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                label: Text(c),
                selected: c == selected,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onSelect(c),
                shape: StadiumBorder(side: BorderSide(color: p.border)),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.surface,
        shape: CircleBorder(side: BorderSide(color: p.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: p.textPrimary, size: 22),
          ),
        ),
      ),
    );
  }
}
