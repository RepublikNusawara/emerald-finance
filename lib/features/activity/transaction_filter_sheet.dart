import 'package:flutter/material.dart';

import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import '../home/dashboard_filter.dart';

/// Category · account · date range · sort. Returns the new query.
class TransactionFilterSheet extends StatefulWidget {
  const TransactionFilterSheet({super.key, required this.query, this.type});

  final TxnQuery query;
  final TxnType? type;

  static Future<TxnQuery?> show(
    BuildContext context, {
    required TxnQuery query,
    TxnType? type,
  }) =>
      showModalBottomSheet<TxnQuery>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => TransactionFilterSheet(query: query, type: type),
      );

  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  late String? _categoryId = widget.query.categoryId;
  late String? _accountId = widget.query.accountId;
  late DateTime? _from = widget.query.from;
  late DateTime? _to = widget.query.to;
  late bool _oldestFirst = widget.query.oldestFirst;

  Future<void> _customRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _from = picked.start;
        _to = picked.end;
      });
    }
  }

  void _preset(RangePreset p) {
    final r = DashboardRange.preset(p);
    setState(() {
      _from = r.from;
      _to = r.to;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final store = FinanceStore.instance;
    final categories = store.categories
        .where((c) => widget.type == null || c.kind == widget.type)
        .toList();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.page, 0, AppSpacing.page, AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.filtersAndSort, style: context.text.headlineSmall),
            AppSpacing.gapXl,
            if (widget.type != TxnType.transfer) ...[
              SelectField<String>(
                label: s.category,
                initialValue: _categoryId ?? '',
                options: [
                  SelectOption<String>(value: '', label: s.allCategories),
                  for (final c in categories)
                    SelectOption<String>(
                      value: c.id,
                      label: FinanceVisuals.categoryName(s,
                          slug: c.slug, name: c.name),
                      subtitle: c.kind == TxnType.income ? s.income : s.expense,
                      icon: FinanceVisuals.categoryIcon(c.icon),
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v.isEmpty ? null : v),
              ),
              AppSpacing.gapLg,
            ],
            SelectField<String>(
              label: s.account,
              initialValue: _accountId ?? '',
              searchable: false,
              options: [
                SelectOption<String>(value: '', label: s.allAccounts),
                for (final a in store.accounts)
                  SelectOption<String>(
                    value: a.id,
                    label: a.name,
                    subtitle: a.currency,
                    icon: FinanceVisuals.accountIcon(a.type),
                  ),
              ],
              onChanged: (v) => setState(() => _accountId = v.isEmpty ? null : v),
            ),
            AppSpacing.gapLg,
            Text(s.date, style: context.text.labelMedium),
            AppSpacing.gapSm,
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (preset, label) in [
                  (RangePreset.thisWeek, s.rangeThisWeek),
                  (RangePreset.thisMonth, s.rangeThisMonth),
                  (RangePreset.lastMonth, s.rangeLastMonth),
                  (RangePreset.thisYear, s.rangeThisYear),
                ])
                  ActionChip(
                    label: Text(label),
                    onPressed: () => _preset(preset),
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(s.rangeCustom),
                  onPressed: _customRange,
                  shape: StadiumBorder(side: BorderSide(color: p.border)),
                ),
              ],
            ),
            AppSpacing.gapSm,
            Row(
              children: [
                Expanded(
                  child: Text(
                    _from == null && _to == null
                        ? s.anyDate
                        : '${_from == null ? '…' : DateLabels.short(_from!, s)} – '
                            '${_to == null ? '…' : DateLabels.short(_to!, s)}',
                    style: context.text.bodyMedium,
                  ),
                ),
                if (_from != null || _to != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _from = null;
                      _to = null;
                    }),
                    child: Text(s.clear),
                  ),
              ],
            ),
            AppSpacing.gapLg,
            Text(s.sortBy, style: context.text.labelMedium),
            AppSpacing.gapSm,
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(s.newestFirst)),
                ButtonSegment(value: true, label: Text(s.oldestFirst)),
              ],
              selected: {_oldestFirst},
              onSelectionChanged: (v) => setState(() => _oldestFirst = v.first),
            ),
            AppSpacing.gapXl,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(const TxnQuery()),
                    child: Text(s.reset),
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(TxnQuery(
                      categoryId: _categoryId,
                      accountId: _accountId,
                      from: _from,
                      to: _to,
                      oldestFirst: _oldestFirst,
                    )),
                    child: Text(s.apply),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
