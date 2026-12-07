import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';

/// Edit, pause/resume, cancel or delete a recurring schedule.
class RecurringEditorPage extends StatefulWidget {
  const RecurringEditorPage({super.key, required this.rule});

  final RecurringRule rule;

  @override
  State<RecurringEditorPage> createState() => _RecurringEditorPageState();
}

class _RecurringEditorPageState extends State<RecurringEditorPage> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late final TextEditingController _merchant;
  late final TextEditingController _notes;
  late String _accountId;
  late String? _categoryId;
  late Frequency _frequency;
  late DateTime _nextDate;
  late DateTime? _endDate;
  bool _busy = false;
  String? _error;

  RecurringRule get _r => widget.rule;
  bool get _editable =>
      _r.status == RecurringStatus.active || _r.status == RecurringStatus.paused;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: Money.toInput(_r.amount, _r.currency));
    _description = TextEditingController(text: _r.description ?? '');
    _merchant = TextEditingController(text: _r.merchant ?? '');
    _notes = TextEditingController(text: _r.notes ?? '');
    _accountId = _r.accountId;
    _categoryId = _r.categoryId;
    _frequency = _r.frequency;
    _nextDate = _r.nextRunDate;
    _endDate = _r.endDate;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _merchant.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _currency => _store.account(_accountId)?.currency ?? _r.currency;

  Future<void> _run(Future<void> Function() action, String success,
      {bool pop = true}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, success);
      if (pop) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final scheduleChanged =
        _frequency != _r.frequency || _nextDate != _r.nextRunDate;
    await _run(
      () => FinanceRepository.saveRecurring(
        id: _r.id,
        type: _r.type,
        accountId: _accountId,
        currency: _currency,
        amount: Money.parse(_amount.text, _currency)!,
        frequency: _frequency,
        // Changing the schedule restarts it from the chosen next date.
        startDate: scheduleChanged ? _nextDate : null,
        endDate: _endDate,
        clearEndDate: _endDate == null,
        categoryId: _categoryId,
        description: _description.text,
        merchant: _merchant.text,
        notes: _notes.text,
      ),
      context.s.recurringSaved,
    );
  }

  Future<void> _togglePause() => _run(
        () => FinanceRepository.setRecurringStatus(
          _r.id,
          _r.status == RecurringStatus.paused
              ? RecurringStatus.active
              : RecurringStatus.paused,
        ),
        _r.status == RecurringStatus.paused
            ? context.s.recurringResumed
            : context.s.recurringPaused,
      );

  Future<void> _cancel() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.cancelScheduleQ,
      message: s.cancelScheduleMsg,
      confirmLabel: s.cancelSchedule,
      destructive: true,
    );
    if (!ok) return;
    await _run(
      () => FinanceRepository.setRecurringStatus(
          _r.id, RecurringStatus.cancelled),
      s.recurringCancelled,
    );
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteScheduleQ,
      message: s.deleteScheduleMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok) return;
    await _run(() => FinanceRepository.deleteRecurring(_r.id),
        s.recurringDeleted);
  }

  Future<void> _pickNext() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => _nextDate = picked);
  }

  Future<void> _pickEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _nextDate.add(const Duration(days: 365)),
      firstDate: _nextDate,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final accent = FinanceVisuals.typeColor(context, _r.type);
    final categories = _store.categoriesFor(_r.type);

    return PageScaffold(
      title: s.editRecurring,
      bottom: _editable
          ? LoadingButton(label: s.saveChanges, loading: _busy, onPressed: _save)
          : null,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    IconBadge(
                      icon: Icons.event_repeat_rounded,
                      color: accent,
                      size: 48,
                      circle: true,
                    ),
                    AppSpacing.gapSm,
                    Text(
                      '${_r.type == TxnType.income ? s.income : s.expense} · ${switch (_r.status) {
                        RecurringStatus.active => s.statusActive,
                        RecurringStatus.paused => s.statusPaused,
                        RecurringStatus.cancelled => s.statusCancelled,
                        RecurringStatus.ended => s.statusEnded,
                      }}',
                      style: context.text.labelMedium,
                    ),
                    TextFormField(
                      controller: _amount,
                      enabled: _editable,
                      textAlign: TextAlign.center,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.amount(size: 36, color: accent),
                      validator: (v) => Money.parse(v ?? '', _currency) == null
                          ? s.vAmountInvalid
                          : null,
                      decoration: const InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                    OperatorRow(controller: _amount, enabled: _editable),
                    Text(s.currencyIs(_currency), style: context.text.bodySmall),
                    if (_r.lastRunDate != null) ...[
                      AppSpacing.gapXs,
                      Text(s.lastPosted(DateLabels.short(_r.lastRunDate!, s)),
                          style: context.text.bodySmall),
                    ],
                  ],
                ),
              ),
              AppSpacing.gapXl,
              IgnorePointer(
                ignoring: !_editable,
                child: Opacity(
                  opacity: _editable ? 1 : 0.6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SelectField<String>(
                        label: _r.type == TxnType.income
                            ? s.incomeCategory
                            : s.expenseCategory,
                        hint: s.selectCategory,
                        initialValue: _categoryId,
                        options: [
                          for (final c in categories)
                            SelectOption(
                              value: c.id,
                              label: FinanceVisuals.categoryName(s,
                                  slug: c.slug, name: c.name),
                              icon: FinanceVisuals.categoryIcon(c.icon),
                            ),
                        ],
                        onChanged: (v) => setState(() => _categoryId = v),
                      ),
                      AppSpacing.gapLg,
                      SelectField<String>(
                        label: _r.type == TxnType.income
                            ? s.receivingAccount
                            : s.paymentAccount,
                        initialValue: _accountId,
                        searchable: false,
                        options: [
                          for (final a in _store.activeAccounts)
                            SelectOption(
                              value: a.id,
                              label: a.name,
                              subtitle: a.currency,
                              icon: FinanceVisuals.accountIcon(a.type),
                            ),
                        ],
                        onChanged: (v) => setState(() => _accountId = v),
                      ),
                      if (_r.type == TxnType.expense) ...[
                        AppSpacing.gapLg,
                        AppTextField(
                          label: s.merchant,
                          controller: _merchant,
                          icon: Icons.storefront_outlined,
                        ),
                      ],
                      AppSpacing.gapLg,
                      AppTextField(
                        label: s.description,
                        controller: _description,
                        icon: Icons.short_text_rounded,
                      ),
                      AppSpacing.gapLg,
                      Text(s.frequency, style: context.text.labelMedium),
                      AppSpacing.gapSm,
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final f in Frequency.values)
                            ChoiceChip(
                              label: Text(s.frequencyName(f.name)),
                              selected: _frequency == f,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _frequency = f),
                              shape: StadiumBorder(
                                  side: BorderSide(color: p.border)),
                            ),
                        ],
                      ),
                      AppSpacing.gapLg,
                      MenuGroup(
                        children: [
                          MenuTile(
                            icon: Icons.event_outlined,
                            title: s.nextDate,
                            subtitle: DateLabels.short(_nextDate, s),
                            onTap: _pickNext,
                          ),
                          MenuTile(
                            icon: Icons.event_busy_outlined,
                            title: s.endDate,
                            subtitle: _endDate == null
                                ? s.noEndDate
                                : DateLabels.short(_endDate!, s),
                            onTap: _pickEnd,
                            trailing: _endDate == null
                                ? null
                                : IconButton(
                                    tooltip: s.remove,
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () =>
                                        setState(() => _endDate = null),
                                  ),
                          ),
                        ],
                      ),
                      AppSpacing.gapLg,
                      TextFormField(
                        controller: _notes,
                        maxLines: 4,
                        minLines: 2,
                        maxLength: 500,
                        decoration: InputDecoration(
                          hintText: s.notesHint,
                          prefixIcon: const Icon(Icons.notes_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                AppSpacing.gapLg,
                InlineMessage.error(_error!),
              ],
              AppSpacing.gapXl,
              if (_editable) ...[
                OutlinedButton.icon(
                  onPressed: _busy ? null : _togglePause,
                  icon: Icon(_r.status == RecurringStatus.paused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded),
                  label: Text(_r.status == RecurringStatus.paused
                      ? s.resumeSchedule
                      : s.pauseSchedule),
                ),
                AppSpacing.gapSm,
                OutlinedButton.icon(
                  onPressed: _busy ? null : _cancel,
                  style: OutlinedButton.styleFrom(foregroundColor: p.expense),
                  icon: const Icon(Icons.block_rounded),
                  label: Text(s.cancelSchedule),
                ),
                AppSpacing.gapSm,
              ],
              TextButton.icon(
                onPressed: _busy ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: p.expense),
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(s.deleteSchedule),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
