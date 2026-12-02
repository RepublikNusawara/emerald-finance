import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/ui/attachment_picker.dart';
import '../../finance/ui/finance_visuals.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_expense_form.dart';
import 'group_visuals.dart';

/// Who paid, who owes, each share, payment status and history.
class GroupExpenseDetailPage extends StatefulWidget {
  const GroupExpenseDetailPage({super.key, required this.expenseId});

  final String expenseId;

  static Future<void> open(BuildContext context, String id) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => GroupExpenseDetailPage(expenseId: id)),
      );

  @override
  State<GroupExpenseDetailPage> createState() => _GroupExpenseDetailPageState();
}

class _GroupExpenseDetailPageState extends State<GroupExpenseDetailPage> {
  final _events = GroupEvents.instance;
  GroupExpenseDetail? _e;
  String? _error;
  bool _loading = true;
  bool _gone = false;
  String? _busy;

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
      final e = await GroupRepository.expense(widget.expenseId);
      if (mounted) {
        setState(() {
          _e = e;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggle(SplitShare sp) async {
    setState(() => _busy = sp.id);
    try {
      await GroupRepository.setSettled(sp.id, !sp.settled);
      GroupEvents.instance.changed();
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _edit() async {
    final e = _e!;
    try {
      final g = await GroupRepository.overview(e.groupId);
      if (!mounted) return;
      await GroupExpenseForm.open(context, group: g, existing: e);
    } catch (err) {
      if (mounted) AppToast.error(context, '$err');
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteGroupExpenseQ,
      message: s.deleteGroupExpenseMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'delete');
    try {
      await GroupRepository.deleteExpense(_e!.id);
      _gone = true;
      GroupEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.groupExpenseDeleted);
      Navigator.of(context).pop();
    } catch (err) {
      if (mounted) {
        setState(() => _busy = null);
        AppToast.error(context, '$err');
      }
    }
  }

  String _historyText(S s, HistoryEntry h, String currency) {
    final d = h.detail;
    String amt() => d['amount'] == null ? '' : Money.format(num.parse('${d['amount']}'), '${d['currency'] ?? currency}');
    return switch (h.action) {
      'created' => s.histCreated(h.actor, amt()),
      'updated' => s.histUpdated(h.actor, amt()),
      'settled' => s.histSettled(h.actor, '${d['member'] ?? ''}', amt()),
      'unsettled' => s.histUnsettled(h.actor, '${d['member'] ?? ''}'),
      'deleted' => s.histDeleted(h.actor),
      _ => h.action,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final e = _e;
    if (e == null) {
      return PageScaffold(
        title: s.groupExpense,
        children: [AsyncStateView(loading: _loading, error: _error ?? s.couldNotLoad, onRetry: _load)],
      );
    }
    final open = e.splits.where((x) => !x.settled && x.userId != e.paidBy).toList();
    final category = e.categorySlug == null && e.categoryName == null
        ? s.uncategorized
        : FinanceVisuals.categoryName(s, slug: e.categorySlug, name: e.categoryName);

    return PageScaffold(
      title: s.groupExpense,
      actions: [
        if (e.canEdit) IconButton(tooltip: s.edit, onPressed: _edit, icon: const Icon(Icons.edit_outlined)),
      ],
      bottom: e.canEdit
          ? TextButton.icon(
              onPressed: _busy == null ? _delete : null,
              style: TextButton.styleFrom(foregroundColor: p.expense),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(s.deleteGroupExpense),
            )
          : null,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              IconBadge(icon: FinanceVisuals.categoryIcon(e.categoryIcon), color: p.expense, size: 48, circle: true),
              AppSpacing.gapMd,
              Text(e.description, style: context.text.titleMedium, textAlign: TextAlign.center),
              AppSpacing.gapXs,
              Text(Money.format(e.amount, e.currency), style: AppTypography.amount(size: 32, color: p.expense)),
              AppSpacing.gapXs,
              Text(
                open.isEmpty ? s.fullySettled : s.openShares(open.length),
                style: context.text.bodySmall?.copyWith(color: open.isEmpty ? p.income : p.warning),
              ),
            ],
          ),
        ),
        AppSpacing.gapLg,
        MenuGroup(children: [
          MenuTile(icon: Icons.person_outline, title: s.paidBy, subtitle: e.paidBy == e.me ? '${e.paidByName} (${s.you})' : e.paidByName),
          MenuTile(icon: Icons.calendar_today_outlined, title: s.date, subtitle: DateLabels.short(e.date, s)),
          MenuTile(icon: Icons.category_outlined, title: s.category, subtitle: category),
          MenuTile(icon: GroupVisuals.methodIcon(e.method), title: s.splitMethod, subtitle: GroupVisuals.methodName(s, e.method)),
        ]),
        AppSpacing.gapXl,
        SectionHeader(title: s.individualShares),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final sp in e.splits) _shareRow(e, sp),
            ],
          ),
        ),
        AppSpacing.gapSm,
        Text(s.markPaidHelp, style: context.text.bodySmall),
        if (e.notes != null) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.notes),
          AppCard(child: Text(e.notes!, style: context.text.bodyMedium)),
        ],
        if (e.receiptPath != null) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.receiptAttachment),
          AppCard(
            padding: EdgeInsets.zero,
            onTap: () => openAttachment(context, e.receiptPath!, resolveUrl: GroupRepository.fileUrl),
            child: ClipRRect(
              borderRadius: AppRadius.lgAll,
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: AttachmentThumb(path: e.receiptPath!, resolveUrl: GroupRepository.fileUrl),
              ),
            ),
          ),
        ],
        AppSpacing.gapXl,
        SectionHeader(title: s.expenseHistory),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final h in e.history.reversed)
                ListTile(
                  dense: true,
                  leading: Icon(switch (h.action) {
                    'created' => Icons.add_circle_outline,
                    'updated' => Icons.edit_outlined,
                    'settled' => Icons.check_circle_outline,
                    'unsettled' => Icons.undo_rounded,
                    _ => Icons.history_rounded,
                  }, size: 20),
                  title: Text(_historyText(s, h, e.currency), style: context.text.bodyMedium),
                  subtitle: Text('${DateLabels.short(h.at, s)} · ${TimeOfDay.fromDateTime(h.at).format(context)}'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _shareRow(GroupExpenseDetail e, SplitShare sp) {
    final s = context.s;
    final p = context.palette;
    final isPayer = sp.userId == e.paidBy;
    final canToggle = !isPayer && (e.me == sp.userId || e.me == e.paidBy);
    final who = sp.userId == e.me ? '${sp.name} (${s.you})' : sp.name;
    final input = switch (e.method) {
      SplitMethod.percentage when sp.input != null => ' · ${sp.input!.toStringAsFixed(sp.input! % 1 == 0 ? 0 : 2)}%',
      SplitMethod.shares when sp.input != null => ' · ${sp.input!.toStringAsFixed(sp.input! % 1 == 0 ? 0 : 2)}×',
      _ => '',
    };
    final status = isPayer ? s.paidTheBill : (sp.settled ? s.paid : s.owes);
    final statusColor = isPayer || sp.settled ? p.income : p.expense;
    return ListTile(
      title: Text(who, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$status$input', style: TextStyle(color: statusColor)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Money.format(sp.share, e.currency), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (canToggle) ...[
            AppSpacing.gapSm,
            _busy == sp.id
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : IconButton(
                    tooltip: sp.settled ? s.markUnpaid : s.markAsPaid,
                    onPressed: () => _toggle(sp),
                    icon: Icon(
                      sp.settled ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: sp.settled ? p.income : p.textTertiary,
                    ),
                  ),
          ],
        ],
      ),
    );
  }
}
