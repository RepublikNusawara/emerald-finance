import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/feature_stages.dart';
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
import '../finance/ui/finance_visuals.dart';
import '../finance/ui/transaction_tile.dart';
import 'transaction_filter_sheet.dart';

enum ActivityFilter { all, income, expense, transfer, group }

extension on ActivityFilter {
  String label(S s) => switch (this) {
        ActivityFilter.all => s.filterAll,
        ActivityFilter.income => s.income,
        ActivityFilter.expense => s.expenses,
        ActivityFilter.transfer => s.filterTransfers,
        ActivityFilter.group => s.filterGroups,
      };

  TxnType? get type => switch (this) {
        ActivityFilter.income => TxnType.income,
        ActivityFilter.expense => TxnType.expense,
        ActivityFilter.transfer => TxnType.transfer,
        _ => null,
      };
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  static const _pageSize = 40;

  ActivityFilter _filter = ActivityFilter.all;
  TxnQuery _query = const TxnQuery();
  final _search = TextEditingController();
  Timer? _debounce;
  List<Txn> _items = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _request = 0;

  TxnQuery get _effective => TxnQuery(
        type: _filter.type,
        search: _search.text,
        categoryId: _query.categoryId,
        accountId: _query.accountId,
        from: _query.from,
        to: _query.to,
        oldestFirst: _query.oldestFirst,
      );

  @override
  void initState() {
    super.initState();
    FinanceEvents.instance.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    FinanceEvents.instance.removeListener(_reload);
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final req = ++_request;
    if (_filter == ActivityFilter.group) {
      setState(() {
        _items = const [];
        _loading = false;
        _hasMore = false;
      });
      return;
    }
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final items = await FinanceRepository.transactions(
        query: _effective,
        limit: _pageSize,
      );
      if (!mounted || req != _request) return;
      setState(() {
        _items = items;
        _hasMore = items.length == _pageSize;
      });
    } catch (e) {
      if (mounted && req == _request) setState(() => _error = '$e');
    } finally {
      if (mounted && req == _request) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final more = await FinanceRepository.transactions(
        query: _effective,
        limit: _pageSize,
        offset: _items.length,
      );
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

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _reload);
  }

  Future<void> _openFilters() async {
    final result = await TransactionFilterSheet.show(
      context,
      query: _query,
      type: _filter.type,
    );
    if (result == null) return;
    setState(() {
      _query = result;
      _items = const [];
    });
    _reload();
  }

  void _setQuery(TxnQuery q) {
    setState(() {
      _query = q;
      _items = const [];
    });
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final store = FinanceStore.instance;

    // Group rows by day.
    final groups = <DateTime, List<Txn>>{};
    for (final t in _items) {
      groups
          .putIfAbsent(DateTime(t.date.year, t.date.month, t.date.day), () => [])
          .add(t);
    }

    // Active filter chips.
    final chips = <Widget>[];
    void chip(String label, TxnQuery cleared) => chips.add(
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: InputChip(
              label: Text(label),
              onDeleted: () => _setQuery(cleared),
              shape: StadiumBorder(side: BorderSide(color: p.border)),
            ),
          ),
        );
    if (_query.categoryId != null) {
      final c = store.categories
          .where((c) => c.id == _query.categoryId)
          .firstOrNull;
      chip(
        c == null
            ? s.category
            : FinanceVisuals.categoryName(s, slug: c.slug, name: c.name),
        _query.copyWith(clearCategory: true),
      );
    }
    if (_query.accountId != null) {
      chip(store.account(_query.accountId)?.name ?? s.accounts,
          _query.copyWith(clearAccount: true));
    }
    if (_query.from != null || _query.to != null) {
      chip(
        '${_query.from == null ? '…' : DateLabels.short(_query.from!, s)} – '
        '${_query.to == null ? '…' : DateLabels.short(_query.to!, s)}',
        _query.copyWith(clearDates: true),
      );
    }
    if (_query.oldestFirst) {
      chip(s.oldestFirst, _query.copyWith(oldestFirst: false));
    }

    return PageScaffold(
      title: s.activity,
      largeTitle: true,
      actions: [
        IconButton(
          tooltip: s.recurringTransactions,
          icon: const Icon(Icons.event_repeat_rounded),
          onPressed: () => context.push(AppRoutes.recurring),
        ),
      ],
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: s.searchTransactionsHint,
                  prefixIcon:
                      Icon(Icons.search_rounded, color: p.textTertiary),
                ),
              ),
            ),
            AppSpacing.gapSm,
            Badge(
              isLabelVisible: _query.hasFilters,
              smallSize: 10,
              child: IconButton.filledTonal(
                tooltip: s.filtersAndSort,
                onPressed: _openFilters,
                icon: const Icon(Icons.tune_rounded),
              ),
            ),
          ],
        ),
        AppSpacing.gapLg,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ActivityFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(f.label(s)),
                    selected: _filter == f,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() {
                        _filter = f;
                        _items = const [];
                        // A category belongs to one type only.
                        if (f.type == TxnType.transfer) {
                          _query = _query.copyWith(clearCategory: true);
                        }
                      });
                      _reload();
                    },
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                ),
            ],
          ),
        ),
        if (chips.isNotEmpty) ...[
          AppSpacing.gapSm,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: chips),
          ),
        ],
        AppSpacing.gapXl,
        if (_filter == ActivityFilter.group)
          AppCard(
            child: PlaceholderState(
              icon: Icons.groups_rounded,
              title: s.noGroups,
              message: s.groupActivityLater,
              stage: FeatureStage.groups,
            ),
          )
        else if (_loading)
          const AsyncStateView(loading: true, error: null, onRetry: _noop)
        else if (_error != null && _items.isEmpty)
          AsyncStateView(loading: false, error: _error, onRetry: _reload)
        else if (_items.isEmpty)
          AppCard(
            child: PlaceholderState(
              icon: Icons.receipt_long_rounded,
              title: _search.text.isEmpty && !_query.hasFilters
                  ? s.noTransactionsYet
                  : s.noResults,
              message: _search.text.isEmpty && !_query.hasFilters
                  ? s.noTransactionsCta
                  : s.noResultsMsg,
              action: _search.text.isEmpty && !_query.hasFilters
                  ? FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.addExpense),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(s.addTransaction),
                    )
                  : null,
            ),
          )
        else ...[
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.xs,
                bottom: AppSpacing.sm,
                top: AppSpacing.sm,
              ),
              child: Text(
                _dayLabel(entry.key, s),
                style: context.text.labelMedium,
              ),
            ),
            MenuGroup(
              children: [
                for (final t in entry.value)
                  TransactionTile(txn: t, showDate: false),
              ],
            ),
            AppSpacing.gapMd,
          ],
          if (_hasMore)
            Center(
              child: TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(_loadingMore ? s.loading : s.loadMore),
              ),
            ),
        ],
      ],
    );
  }

  static String _dayLabel(DateTime d, S s) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return s.today;
    if (d == today.subtract(const Duration(days: 1))) return s.yesterday;
    return '${DateLabels.longDay(d, s)} ${d.year}';
  }

  static void _noop() {}
}
