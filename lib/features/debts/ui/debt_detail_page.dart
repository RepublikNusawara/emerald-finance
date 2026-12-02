import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_events.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/ui/attachment_picker.dart';
import '../data/debt_models.dart';
import '../data/debt_repository.dart';
import 'debt_editor_page.dart';
import 'debt_visuals.dart';

/// One debt: outstanding balance, status, details and installment history.
class DebtDetailPage extends StatefulWidget {
  const DebtDetailPage({super.key, required this.debtId});

  final String debtId;

  static Future<void> open(BuildContext context, String id) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => DebtDetailPage(debtId: id)),
      );

  @override
  State<DebtDetailPage> createState() => _DebtDetailPageState();
}

class _DebtDetailPageState extends State<DebtDetailPage> {
  final _events = FinanceEvents.instance;
  Debt? _debt;
  List<DebtPayment> _payments = const [];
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
      final r = await Future.wait([DebtRepository.debt(widget.debtId), DebtRepository.payments(widget.debtId)]);
      if (!mounted) return;
      setState(() {
        _debt = r[0] as Debt;
        _payments = r[1] as List<DebtPayment>;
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

  static String? _accountName(String? id) {
    if (id == null) return null;
    for (final a in FinanceStore.instance.accounts) {
      if (a.id == id) return a.name;
    }
    return null;
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteDebtQ,
      message: _debt!.accountId != null || _payments.any((p) => p.accountId != null)
          ? s.deleteDebtAccountMsg
          : s.deleteDebtMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = 'delete');
    try {
      _gone = true;
      await DebtRepository.delete(_debt!);
      if (!mounted) return;
      AppToast.success(context, s.debtDeleted);
      Navigator.of(context).pop();
    } catch (e) {
      _gone = false;
      if (mounted) {
        setState(() => _busy = null);
        AppToast.error(context, '$e');
      }
    }
  }

  Future<void> _deletePayment(DebtPayment pay) async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteInstallmentQ,
      message: s.deleteInstallmentMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = pay.id);
    try {
      await DebtRepository.deletePayment(pay.id);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final d = _debt;
    if (d == null) {
      return PageScaffold(
        title: s.debtDetails,
        children: [AsyncStateView(loading: _loading, error: _error ?? s.couldNotLoad, onRetry: _load)],
      );
    }
    final color = DebtVisuals.directionColor(context, d.direction);
    final accountName = _accountName(d.accountId);

    return PageScaffold(
      title: d.person,
      actions: [
        IconButton(
          tooltip: s.edit,
          onPressed: () => DebtEditorPage.open(context, debt: d),
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          tooltip: s.delete,
          onPressed: _busy == null ? _delete : null,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
      bottom: d.isOpen
          ? FilledButton.icon(
              onPressed: () => PaymentSheet.show(context, debt: d),
              icon: const Icon(Icons.add_rounded),
              label: Text(d.direction == DebtDirection.owedToMe ? s.recordRepaymentReceived : s.recordRepaymentMade),
            )
          : null,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              IconBadge(icon: DebtVisuals.directionIcon(d.direction), color: color, size: 48, circle: true),
              AppSpacing.gapMd,
              Text(
                d.direction == DebtDirection.owedToMe ? s.owesYouName(d.person) : s.youOweName(d.person),
                style: context.text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              AppSpacing.gapXs,
              Text(
                Money.format(d.outstanding, d.currency),
                style: AppTypography.amount(size: 34, color: d.isOpen ? color : p.textTertiary),
              ),
              Text(s.outstandingBalance, style: context.text.bodySmall),
              AppSpacing.gapMd,
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: d.progress,
                  minHeight: 8,
                  color: p.income,
                  backgroundColor: p.surfaceMuted,
                ),
              ),
              AppSpacing.gapSm,
              Text(
                s.paidOfTotal(Money.format(d.paid, d.currency), Money.format(d.amount, d.currency)),
                style: context.text.bodySmall,
              ),
              AppSpacing.gapSm,
              DebtStatusChip(status: d.status),
              if (d.isOpen && d.dueDate != null) ...[
                AppSpacing.gapXs,
                Text(
                  DebtVisuals.dueText(s, d),
                  style: context.text.bodySmall?.copyWith(
                    color: d.status == DebtStatus.overdue ? p.expense : (d.reminderDue ? p.warning : null),
                  ),
                ),
              ],
            ],
          ),
        ),
        AppSpacing.gapLg,
        MenuGroup(children: [
          if (d.contact != null) MenuTile(icon: Icons.alternate_email_rounded, title: s.contact, subtitle: d.contact),
          MenuTile(
            icon: Icons.event_outlined,
            title: d.direction == DebtDirection.owedToMe ? s.dateLent : s.dateBorrowed,
            subtitle: DateLabels.short(d.borrowedOn, s),
          ),
          MenuTile(
            icon: Icons.event_available_outlined,
            title: s.dueDate,
            subtitle: d.dueDate == null ? s.noDueDate : DateLabels.short(d.dueDate!, s),
          ),
          if (d.dueDate != null)
            MenuTile(
              icon: Icons.notifications_none_rounded,
              title: s.reminder,
              subtitle: d.remindDaysBefore == null
                  ? s.noReminder
                  : (d.remindDaysBefore == 0 ? s.onDueDay : s.daysBefore(d.remindDaysBefore!)),
            ),
          MenuTile(
            icon: Icons.account_balance_wallet_outlined,
            title: s.linkedAccount,
            subtitle: accountName ?? s.noAccountRecordOnly,
          ),
          if (d.description != null) MenuTile(icon: Icons.short_text_rounded, title: s.description, subtitle: d.description),
        ]),
        if (d.notes != null) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.notes),
          AppCard(child: Text(d.notes!, style: context.text.bodyMedium)),
        ],
        if (d.attachmentPath != null) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.attachment),
          AppCard(
            padding: EdgeInsets.zero,
            onTap: () => openAttachment(context, d.attachmentPath!),
            child: ClipRRect(
              borderRadius: AppRadius.lgAll,
              child: SizedBox(height: 180, width: double.infinity, child: AttachmentThumb(path: d.attachmentPath!)),
            ),
          ),
        ],
        AppSpacing.gapXl,
        SectionHeader(title: s.paymentHistory),
        if (_payments.isEmpty)
          AppCard(child: Text(s.noInstallmentsYet, style: context.text.bodyMedium))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final pay in _payments)
                  ListTile(
                    leading: Icon(Icons.check_circle_outline_rounded, color: p.income),
                    title: Text(Money.format(pay.amount, d.currency),
                        style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text([
                      DateLabels.short(pay.paidOn, s),
                      if (pay.accountId != null) _accountName(pay.accountId) ?? s.linkedAccount,
                      if (pay.note != null) pay.note!,
                    ].join(' · ')),
                    trailing: _busy == pay.id
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : PopupMenuButton<String>(
                            onSelected: (v) => v == 'edit'
                                ? PaymentSheet.show(context, debt: d, payment: pay)
                                : _deletePayment(pay),
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'edit', child: Text(s.edit)),
                              PopupMenuItem(value: 'delete', child: Text(s.delete)),
                            ],
                          ),
                  ),
              ],
            ),
          ),
        AppSpacing.gapSm,
        Text(s.debtsSeparateNote, style: context.text.bodySmall),
      ],
    );
  }
}

/// Record or edit one installment (full or partial).
class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key, required this.debt, this.payment});

  final Debt debt;
  final DebtPayment? payment;

  static Future<void> show(BuildContext context, {required Debt debt, DebtPayment? payment}) =>
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => PaymentSheet(debt: debt, payment: payment),
      );

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _date;
  String? _accountId;
  bool _saving = false;
  String? _error;
  final String _clientRef = _uuid();

  Debt get _d => widget.debt;

  /// Most this installment can be: what is open plus its own current amount.
  double get _max => _d.outstanding + (widget.payment?.amount ?? 0);

  static String _uuid() {
    final r = math.Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  void initState() {
    super.initState();
    final pay = widget.payment;
    _amount = TextEditingController(text: Money.toInput(pay?.amount ?? _d.outstanding, _d.currency));
    _note = TextEditingController(text: pay?.note ?? '');
    _date = pay?.paidOn ?? DateTime.now();
    _accountId = pay == null ? _d.accountId : pay.accountId;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await DebtRepository.savePayment(
        id: widget.payment?.id,
        debtId: _d.id,
        amount: Money.parse(_amount.text, _d.currency)!,
        currency: _d.currency,
        paidOn: _date,
        accountId: _accountId,
        note: _note.text,
        clientRef: _clientRef,
      );
      if (!mounted) return;
      AppToast.success(context, context.s.installmentSaved);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final cur = _d.currency;
    final accounts = FinanceStore.instance.activeAccounts.where((a) => a.currency == cur).toList();
    final current = Money.parse(_amount.text, cur);
    final isFull = current != null && (current - _max).abs() < 1e-9;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.payment != null
                    ? s.editInstallment
                    : (_d.direction == DebtDirection.owedToMe ? s.recordRepaymentReceived : s.recordRepaymentMade),
                style: context.text.titleLarge,
              ),
              AppSpacing.gapXs,
              Text(s.outstandingUpTo(Money.format(_max, cur)), style: context.text.bodySmall),
              AppSpacing.gapLg,
              Row(
                children: [
                  ChoiceChip(
                    label: Text(s.fullPayment),
                    selected: isFull,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _amount.text = Money.toInput(_max, cur)),
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                  AppSpacing.gapSm,
                  ChoiceChip(
                    label: Text(s.partialPayment),
                    selected: !isFull,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _amount.clear()),
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                  ),
                ],
              ),
              AppSpacing.gapMd,
              TextFormField(
                controller: _amount,
                autofocus: widget.payment == null && _amount.text.isEmpty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTypography.amount(size: 28, color: p.income),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: s.amount, suffixText: cur),
                validator: (v) {
                  final a = Money.parse(v ?? '', cur);
                  if (a == null || a <= 0) return s.vAmountInvalid;
                  if (a > _max + 1e-9) return s.vMaxAmount(Money.format(_max, cur));
                  return null;
                },
              ),
              AppSpacing.gapMd,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.event_outlined,
                  title: s.date,
                  subtitle: DateLabels.short(_date, s),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: _d.borrowedOn,
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ]),
              AppSpacing.gapMd,
              SelectField<String>(
                label: s.linkedAccountOptional,
                initialValue: _accountId ?? '',
                searchable: false,
                options: [
                  SelectOption(value: '', label: s.noAccountRecordOnly, icon: Icons.notes_rounded),
                  for (final a in accounts)
                    SelectOption(value: a.id, label: a.name, icon: Icons.account_balance_wallet_outlined),
                ],
                onChanged: (v) => setState(() => _accountId = v.isEmpty ? null : v),
              ),
              AppSpacing.gapXs,
              Text(
                _accountId == null
                    ? s.installmentNoAccountNote
                    : (_d.direction == DebtDirection.owedToMe ? s.installmentInNote : s.installmentOutNote),
                style: context.text.bodySmall,
              ),
              AppSpacing.gapMd,
              TextFormField(
                controller: _note,
                maxLength: 300,
                decoration: InputDecoration(hintText: s.paymentNoteHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              if (_error != null) ...[
                AppSpacing.gapSm,
                InlineMessage.error(_error!),
              ],
              AppSpacing.gapMd,
              LoadingButton(label: s.save, loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
