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
import '../finance/data/models.dart';
import '../finance/ui/transaction_tile.dart';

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
  final _search = TextEditingController();
  Timer? _debounce;
  List<Txn> _items = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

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
        limit: _pageSize,
        type: _filter.type,
        search: _search.text,
      );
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
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final more = await FinanceRepository.transactions(
        limit: _pageSize,
        offset: _items.length,
        type: _filter.type,
        search: _search.text,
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;

    // Group rows by day.
    final groups = <DateTime, List<Txn>>{};
    for (final t in _items) {
      groups
          .putIfAbsent(DateTime(t.date.year, t.date.month, t.date.day), () => [])
          .add(t);
    }

    return PageScaffold(
      title: s.activity,
      largeTitle: true,
      children: [
        TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: s.searchTransactions,
            prefixIcon: Icon(Icons.search_rounded, color: p.textTertiary),
          ),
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
                      });
                      _reload();
                    },
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                ),
            ],
          ),
        ),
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
              title: _search.text.isEmpty ? s.noTransactionsYet : s.noResults,
              message:
                  _search.text.isEmpty ? s.noTransactionsCta : s.noResultsMsg,
              action: _search.text.isEmpty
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
    return DateLabels.longDay(d, s);
  }

  static void _noop() {}
}
