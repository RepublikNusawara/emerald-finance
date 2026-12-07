import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/locale_data.dart';
import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/ui/attachment_picker.dart';
import '../../profile/data/profile_controller.dart';
import '../data/debt_models.dart';
import '../data/debt_repository.dart';

/// Create or edit a personal debt record.
class DebtEditorPage extends StatefulWidget {
  const DebtEditorPage({super.key, this.debt, this.direction, this.person});

  final Debt? debt;
  final DebtDirection? direction;

  /// Pre-filled person (adding to an existing person account).
  final String? person;

  static Future<String?> open(BuildContext context, {Debt? debt, DebtDirection? direction, String? person}) =>
      Navigator.of(context, rootNavigator: true).push<String>(
        MaterialPageRoute(builder: (_) => DebtEditorPage(debt: debt, direction: direction, person: person)),
      );

  @override
  State<DebtEditorPage> createState() => _DebtEditorPageState();
}

class _DebtEditorPageState extends State<DebtEditorPage> {
  static const _reminderOptions = <int?>[null, 0, 1, 3, 7, 14];

  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _person;
  late final TextEditingController _contact;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late final TextEditingController _notes;
  late DebtDirection _direction;
  late String _currency;
  late DateTime _borrowedOn;
  DateTime? _dueDate;
  int? _remind;
  String? _accountId;
  PickedAttachment? _newAttachment;
  bool _removeAttachment = false;
  bool _saving = false;
  String? _error;
  final String _clientRef = _uuidV4();

  /// Existing person accounts per direction, for quick pick.
  List<DebtPerson> _people = const [];

  bool get _isEdit => widget.debt != null;
  bool get _currencyLocked => (widget.debt?.paymentCount ?? 0) > 0;

  static String _uuidV4() {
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
    final d = widget.debt;
    _direction = d?.direction ?? widget.direction ?? DebtDirection.owedToMe;
    _currency = d?.currency ?? ProfileController.instance.profile?.currency ?? 'IDR';
    _person = TextEditingController(text: d?.person ?? widget.person ?? '');
    _contact = TextEditingController(text: d?.contact ?? '');
    _amount = TextEditingController(text: d == null ? '' : Money.toInput(d.amount, d.currency));
    _description = TextEditingController(text: d?.description ?? '');
    _notes = TextEditingController(text: d?.notes ?? '');
    _borrowedOn = d?.borrowedOn ?? DateTime.now();
    _dueDate = d?.dueDate;
    _remind = d == null ? 3 : d.remindDaysBefore;
    _accountId = d?.accountId;
    if (d == null && widget.person == null) _loadPeople();
  }

  Future<void> _loadPeople() async {
    try {
      final all = await DebtRepository.debts();
      if (mounted) setState(() => _people = DebtPerson.group(all));
    } catch (_) {
      // Suggestions are optional.
    }
  }

  @override
  void dispose() {
    for (final c in [_person, _contact, _amount, _description, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBorrowed() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _borrowedOn,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      _borrowedOn = picked;
      if (_dueDate != null && _dueDate!.isBefore(picked)) _dueDate = null;
    });
  }

  Future<void> _pickDue() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? _borrowedOn.add(const Duration(days: 30)),
      firstDate: _borrowedOn,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  /// Same person (case-insensitive) → reuse the account's spelling.
  String _matchPerson(String name) {
    final k = debtPersonKey(name);
    for (final x in _people) {
      if (x.direction == _direction && x.key == k) return x.name;
    }
    return name.trim();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? uploaded;
    try {
      final old = widget.debt?.attachmentPath;
      if (_newAttachment != null) {
        uploaded = await FinanceRepository.uploadAttachment(_newAttachment!.bytes, extension: _newAttachment!.extension);
      }
      final path = uploaded ?? (_removeAttachment ? null : old);
      final id = await DebtRepository.save(
        id: widget.debt?.id,
        direction: _direction,
        person: _matchPerson(_person.text),
        contact: _contact.text,
        amount: Money.parse(_amount.text, _currency)!,
        currency: _currency,
        borrowedOn: _borrowedOn,
        dueDate: _dueDate,
        description: _description.text,
        notes: _notes.text,
        attachmentPath: path,
        accountId: _accountId,
        remindDaysBefore: _remind,
        clientRef: _clientRef,
      );
      uploaded = null;
      if (old != null && old != path) await FinanceRepository.removeAttachment(old);
      if (!mounted) return;
      AppToast.success(context, context.s.debtSaved);
      Navigator.of(context).pop(id);
    } catch (e) {
      if (uploaded != null) await FinanceRepository.removeAttachment(uploaded);
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final color = _direction == DebtDirection.owedToMe ? p.income : p.expense;
    final accounts = _store.activeAccounts.where((a) => a.currency == _currency).toList();
    if (_accountId != null && !accounts.any((a) => a.id == _accountId)) {
      // Keep an archived/foreign account visible only if it is the saved one.
      final saved = _store.accounts.where((a) => a.id == _accountId).toList();
      accounts.addAll(saved);
    }

    return PageScaffold(
      title: _isEdit ? s.editDebt : s.recordDebt,
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isEdit) ...[
                SegmentedButton<DebtDirection>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: DebtDirection.owedToMe,
                      label: Text(s.iLent),
                      icon: const Icon(Icons.south_west_rounded),
                    ),
                    ButtonSegment(
                      value: DebtDirection.iOwe,
                      label: Text(s.iBorrowed),
                      icon: const Icon(Icons.north_east_rounded),
                    ),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (v) => setState(() => _direction = v.first),
                ),
                AppSpacing.gapXs,
                Text(
                  _direction == DebtDirection.owedToMe ? s.iLentHelp : s.iBorrowedHelp,
                  style: context.text.bodySmall,
                ),
                AppSpacing.gapLg,
              ],
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    Text(s.amount, style: context.text.bodySmall),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.amount(size: 40, color: color),
                      validator: (v) {
                        final a = Money.parse(v ?? '', _currency);
                        if (a == null || a <= 0) return s.vAmountInvalid;
                        final paid = widget.debt?.paid ?? 0;
                        if (a < paid) return s.vNotBelowPaid(Money.format(paid, _currency));
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: AppTypography.amount(size: 40, color: p.textTertiary),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                    OperatorRow(controller: _amount),
                  ],
                ),
              ),
              AppSpacing.gapLg,
              IgnorePointer(
                ignoring: _currencyLocked,
                child: Opacity(
                  opacity: _currencyLocked ? 0.6 : 1,
                  child: SelectField<String>(
                    label: s.currency,
                    initialValue: _currency,
                    options: [
                      for (final c in LocaleData.currencies)
                        SelectOption(value: c.code, label: '${c.code} · ${c.localName(s.code)}', leading: c.symbol),
                    ],
                    onChanged: (v) => setState(() {
                      _currency = v;
                      _accountId = null;
                    }),
                  ),
                ),
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: s.personName,
                controller: _person,
                hint: s.personNameHint,
                icon: Icons.person_outline,
                textCapitalization: TextCapitalization.words,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.personName);
                  if (t.length > 80) return s.vTooLong(80);
                  return null;
                },
              ),
              if (!_isEdit && _people.any((x) => x.direction == _direction)) ...[
                AppSpacing.gapSm,
                Text(s.pickExistingPerson, style: context.text.bodySmall),
                AppSpacing.gapXs,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final x in _people.where((x) => x.direction == _direction).take(20))
                      ChoiceChip(
                        avatar: const Icon(Icons.person_outline, size: 16),
                        label: Text(x.name),
                        selected: debtPersonKey(_person.text) == x.key,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _person.text = x.name),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                  ],
                ),
              ],
              AppSpacing.gapLg,
              AppTextField(
                label: s.contactOptional,
                controller: _contact,
                hint: s.contactHint,
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => (v ?? '').trim().length > 120 ? s.vTooLong(120) : null,
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: s.description,
                controller: _description,
                hint: s.debtDescriptionHint,
                icon: Icons.short_text_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => (v ?? '').trim().length > 140 ? s.vTooLong(140) : null,
              ),
              AppSpacing.gapLg,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.event_outlined,
                  title: _direction == DebtDirection.owedToMe ? s.dateLent : s.dateBorrowed,
                  subtitle: DateLabels.short(_borrowedOn, s),
                  onTap: _pickBorrowed,
                ),
                MenuTile(
                  icon: Icons.event_available_outlined,
                  title: s.dueDate,
                  subtitle: _dueDate == null ? s.noDueDate : DateLabels.short(_dueDate!, s),
                  onTap: _pickDue,
                  trailing: _dueDate == null
                      ? null
                      : IconButton(
                          tooltip: s.remove,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _dueDate = null),
                        ),
                ),
              ]),
              if (_dueDate != null) ...[
                AppSpacing.gapLg,
                Text(s.reminder, style: context.text.labelMedium),
                AppSpacing.gapSm,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final r in _reminderOptions)
                      ChoiceChip(
                        label: Text(r == null ? s.noReminder : (r == 0 ? s.onDueDay : s.daysBefore(r))),
                        selected: _remind == r,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _remind = r),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                  ],
                ),
                AppSpacing.gapXs,
                Text(s.reminderNote, style: context.text.bodySmall),
              ],
              AppSpacing.gapLg,
              SelectField<String>(
                key: ValueKey('acc-$_currency-${accounts.length}'),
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
                    ? s.debtNoAccountNote
                    : (_direction == DebtDirection.owedToMe ? s.debtLendAccountNote : s.debtBorrowAccountNote),
                style: context.text.bodySmall,
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLines: 4,
                minLines: 2,
                maxLength: 1000,
                decoration: InputDecoration(hintText: s.notesHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              AppSpacing.gapSm,
              AttachmentPicker(
                label: s.attachment,
                existingPath: widget.debt?.attachmentPath,
                onChanged: (picked, removed) {
                  _newAttachment = picked;
                  _removeAttachment = removed;
                },
              ),
              if (_error != null) ...[
                AppSpacing.gapLg,
                InlineMessage.error(_error!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
