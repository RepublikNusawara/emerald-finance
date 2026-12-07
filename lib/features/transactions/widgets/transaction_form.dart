import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../accounts/account_editor_sheet.dart';
import '../../finance/data/finance_events.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/attachment_picker.dart';
import '../receipt_scan_page.dart';
import '../../finance/ui/finance_visuals.dart';

/// Add or edit an income, expense or transfer — saved to Supabase.
/// New income/expense entries can also be saved as a recurring schedule.
class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.kind,
    this.existing,
    this.startRepeating = false,
    this.initialAccountId,
  });

  /// Pre-selects the (source) account, e.g. when opened from an account page.
  final String? initialAccountId;

  final TxnType kind;

  /// Opens with "Repeat" switched on (used from the recurring page).
  final bool startRepeating;

  /// When set, the form edits this transaction.
  final Txn? existing;

  static Future<void> openEditor(BuildContext context, Txn txn) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => TransactionForm(kind: txn.type, existing: txn),
        ),
      );

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _amount;
  late final TextEditingController _received;
  late final TextEditingController _rate;

  /// Idempotency key: the same form can only ever create one transaction.
  final String _clientRef = _uuidV4();
  bool _syncingFx = false;
  late final TextEditingController _description;
  late final TextEditingController _merchant;
  late final TextEditingController _notes;
  late DateTime _date;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  PickedAttachment? _newAttachment;
  bool _removeAttachment = false;

  /// Receipt already uploaded by the scanner (used unless replaced).
  String? _scannedPath;
  String? _scanNote;
  bool _saved = false;
  bool _repeat = false;
  Frequency _frequency = Frequency.monthly;
  DateTime? _endDate;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  TxnType get _kind => widget.kind;
  bool get _isEdit => widget.existing != null;
  bool get _canRepeat => !_isEdit && _kind != TxnType.transfer;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    _accountId = e?.account?.id ?? widget.initialAccountId ?? _defaultAccountId();
    _toAccountId = e?.toAccount?.id;
    _categoryId = e?.category?.id;
    _amount = TextEditingController(
        text: e == null ? '' : Money.toInput(e.amount, e.currency));
    _received = TextEditingController(
      text: e?.transferAmount == null || e?.toAccount == null
          ? ''
          : Money.toInput(e!.transferAmount!, e.toAccount!.currency),
    );
    _rate = TextEditingController(
      text: e?.exchangeRate == null ? '' : _fmtRate(e!.exchangeRate!),
    );
    _amount.addListener(() => _syncFx(fromRate: true));
    _rate.addListener(() => _syncFx(fromRate: true));
    _received.addListener(() => _syncFx(fromRate: false));
    _description = TextEditingController(text: e?.description ?? '');
    _merchant = TextEditingController(text: e?.merchant ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _repeat = widget.startRepeating && _canRepeat;
    _store.addListener(_onStore);
  }

  static String _uuidV4() {
    final r = math.Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  static String _fmtRate(double v) {
    var t = v.toStringAsFixed(8);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    return t;
  }

  static double? _parseRate(String v) {
    final t = v.trim().replaceAll(',', '.');
    final d = double.tryParse(t);
    return d == null || d <= 0 ? null : d;
  }

  /// Keeps "exchange rate" and "amount received" consistent.
  void _syncFx({required bool fromRate}) {
    if (_syncingFx || !_crossCurrency) return;
    final sent = Money.parse(_amount.text, _currency);
    if (sent == null) return;
    _syncingFx = true;
    final toCur = _toAccount!.currency;
    if (fromRate) {
      final rate = _parseRate(_rate.text);
      if (rate != null) {
        final dec = Money.decimalsFor(toCur);
        final received = (sent * rate * math.pow(10, dec)).round() /
            math.pow(10, dec);
        _received.text = Money.toInput(received, toCur);
      }
    } else {
      final received = Money.parse(_received.text, toCur);
      if (received != null) _rate.text = _fmtRate(received / sent);
    }
    _syncingFx = false;
  }

  String? _defaultAccountId() {
    final active = _store.activeAccounts;
    return active.length == 1 ? active.first.id : null;
  }

  void _onStore() {
    if (!mounted) return;
    setState(() => _accountId ??= _defaultAccountId());
  }

  @override
  void dispose() {
    if (_scannedPath != null && !_saved) FinanceRepository.removeAttachment(_scannedPath!);
    _store.removeListener(_onStore);
    _amount.dispose();
    _received.dispose();
    _rate.dispose();
    _description.dispose();
    _merchant.dispose();
    _notes.dispose();
    super.dispose();
  }

  Account? get _account => _store.account(_accountId);

  /// Fill the form from a confirmed receipt scan. Still not saved: the user
  /// reviews the form and presses Save.
  Future<void> _scanReceipt() async {
    final s = context.s;
    final out = await ReceiptScanPage.open(context);
    if (out == null || !mounted) return;
    final scan = out.scan;
    if (_scannedPath != null && _scannedPath != out.attachmentPath) {
      await FinanceRepository.removeAttachment(_scannedPath!);
    }
    setState(() {
      _scannedPath = out.attachmentPath;
      _newAttachment = null;
      _removeAttachment = false;
      _scanNote = s.scanFilledNote;
      if (scan == null) return;
      if (scan.merchant != null && scan.merchant!.isNotEmpty) _merchant.text = scan.merchant!;
      if (scan.date != null) _date = scan.date!;
      if (scan.categorySlug != null) {
        for (final c in _store.categoriesFor(TxnType.expense)) {
          if (c.slug == scan.categorySlug) _categoryId = c.id;
        }
      }
      final extra = [
        if (scan.tax != null) '${s.tax}: ${scan.tax}',
        if (scan.items.isNotEmpty) scan.itemsAsNotes(),
      ].join('\n');
      if (extra.isNotEmpty && _notes.text.trim().isEmpty) {
        _notes.text = extra.length > 500 ? extra.substring(0, 500) : extra;
      }
      if (scan.total != null) {
        final cur = scan.currency;
        if (cur != null && cur != _currency) {
          // Prefer an account in the receipt's currency; never convert silently.
          final match = _store.activeAccounts.where((a) => a.currency == cur).toList();
          if (match.isNotEmpty) {
            _accountId = match.first.id;
            _amount.text = Money.toInput(scan.total!, cur);
          } else {
            _scanNote = s.scanCurrencyMismatch(cur, _currency);
          }
        } else {
          _amount.text = Money.toInput(scan.total!, _currency);
        }
      }
    });
  }
  Account? get _toAccount => _store.account(_toAccountId);
  String get _currency =>
      _account?.currency ?? widget.existing?.currency ?? 'USD';
  bool get _crossCurrency =>
      _kind == TxnType.transfer &&
      _account != null &&
      _toAccount != null &&
      _account!.currency != _toAccount!.currency;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _date.add(const Duration(days: 365)),
      firstDate: _date,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? uploaded;
    try {
      final amount = Money.parse(_amount.text, _currency)!;

      if (_canRepeat && _repeat) {
        await FinanceRepository.saveRecurring(
          type: _kind,
          accountId: _accountId!,
          currency: _currency,
          amount: amount,
          frequency: _frequency,
          startDate: _date,
          endDate: _endDate,
          categoryId: _categoryId,
          description: _description.text,
          merchant: _merchant.text,
          notes: _notes.text,
        );
      } else {
        // Possible accidental duplicate transfer?
        if (_kind == TxnType.transfer && !_isEdit) {
          final dup = await FinanceRepository.hasRecentTransfer(
            fromId: _accountId!,
            toId: _toAccountId!,
            amount: amount,
            currency: _currency,
            date: _date,
          );
          if (dup) {
            if (!mounted) return;
            final go = await confirmDialog(
              context,
              title: s.duplicateTransferQ,
              message: s.duplicateTransferMsg,
              confirmLabel: s.saveAnyway,
            );
            if (!go) return;
          }
        }
        final oldPath = widget.existing?.attachmentPath;
        if (_newAttachment != null) {
          uploaded = await FinanceRepository.uploadAttachment(
            _newAttachment!.bytes,
            extension: _newAttachment!.extension,
          );
        }
        final path = uploaded ?? (_removeAttachment ? null : (_scannedPath ?? oldPath));
        await FinanceRepository.saveTransaction(
          id: widget.existing?.id,
          type: _kind,
          accountId: _accountId!,
          currency: _currency,
          amount: amount,
          date: _date,
          categoryId: _categoryId,
          description: _description.text,
          merchant: _merchant.text,
          notes: _notes.text,
          attachmentPath: path,
          toAccountId: _toAccountId,
          toCurrency: _toAccount?.currency,
          transferAmount: _crossCurrency
              ? Money.parse(_received.text, _toAccount!.currency)
              : null,
          exchangeRate: _crossCurrency ? _parseRate(_rate.text) : null,
          clientRef: _clientRef,
        );
        uploaded = null; // saved — keep the file
        _saved = true;
        if (_scannedPath != null && _scannedPath != path) {
          await FinanceRepository.removeAttachment(_scannedPath!);
        }
        if (oldPath != null && oldPath != path) {
          await FinanceRepository.removeAttachment(oldPath);
        }
      }
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(
          context, _repeat && _canRepeat ? s.recurringSaved : s.transactionSaved);
      Navigator.of(context).pop();
    } catch (e) {
      if (uploaded != null) await FinanceRepository.removeAttachment(uploaded);
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteTransactionQ,
      message: s.deleteTransactionMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await FinanceRepository.deleteTransaction(widget.existing!);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.transactionDeleted);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        AppToast.error(context, '$e');
      }
    }
  }

  String _title(S s) => switch (_kind) {
        TxnType.income => _isEdit ? s.editIncome : s.addIncome,
        TxnType.expense => _isEdit ? s.editExpense : s.addExpense,
        TxnType.transfer => _isEdit ? s.editTransfer : s.addTransfer,
      };

  String _saveLabel(S s) => switch (_kind) {
        TxnType.income => s.saveIncome,
        TxnType.expense => s.saveExpense,
        TxnType.transfer => s.saveTransfer,
      };

  List<SelectOption<String>> _accountOptions(S s, {String? exclude}) => [
        for (final a in _store.activeAccounts)
          if (a.id != exclude)
            SelectOption(
              value: a.id,
              label: a.name,
              subtitle:
                  '${FinanceVisuals.accountTypeName(s, a.type)} · ${Money.format(a.balance, a.currency)}',
              icon: FinanceVisuals.accountIcon(a.type),
            ),
      ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final accent = FinanceVisuals.typeColor(context, _kind);
    final hasAccounts = _store.activeAccounts.isNotEmpty;

    if (_store.isLoaded && !hasAccounts) {
      return PageScaffold(
        title: _title(s),
        children: [
          AppCard(
            child: PlaceholderState(
              icon: Icons.account_balance_wallet_outlined,
              title: s.needAccountFirst,
              message: s.needAccountFirstMsg,
              action: FilledButton.icon(
                onPressed: () => AccountEditorSheet.show(context),
                icon: const Icon(Icons.add_rounded),
                label: Text(s.addAccount),
              ),
            ),
          ),
        ],
      );
    }

    final categories = _kind == TxnType.transfer
        ? const <TxnCategory>[]
        : _store.categoriesFor(_kind);
    final repeating = _canRepeat && _repeat;

    return PageScaffold(
      title: _title(s),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoadingButton(
            label: repeating ? s.saveRecurring : _saveLabel(s),
            loading: _saving,
            onPressed: _deleting ? null : _save,
          ),
          if (_isEdit)
            TextButton.icon(
              onPressed: _saving || _deleting ? null : _delete,
              style: TextButton.styleFrom(foregroundColor: p.expense),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(s.deleteTransaction),
            ),
        ],
      ),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_kind == TxnType.expense && !_isEdit) ...[
                OutlinedButton.icon(
                  onPressed: _saving ? null : _scanReceipt,
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: Text(s.scanReceipt),
                ),
                if (_scanNote != null) ...[
                  AppSpacing.gapSm,
                  InlineMessage.info(_scanNote!),
                ],
                AppSpacing.gapMd,
              ],
              // Amount
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    IconBadge(
                      icon: FinanceVisuals.typeIcon(_kind),
                      color: accent,
                      size: 48,
                      circle: true,
                    ),
                    AppSpacing.gapMd,
                    Text(
                      _kind == TxnType.transfer ? s.amountSent : s.amount,
                      style: context.text.bodySmall,
                    ),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      style: AppTypography.amount(size: 40, color: accent),
                      validator: (v) => Money.parse(v ?? '', _currency) == null
                          ? s.vAmountInvalid
                          : null,
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: AppTypography.amount(
                            size: 40, color: p.textTertiary),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                    OperatorRow(controller: _amount),
                    Text(
                      _account == null
                          ? s.selectAccountForCurrency
                          : s.currencyIs(_currency),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXl,

              if (_kind != TxnType.transfer) ...[
                SelectField<String>(
                  key: ValueKey('cat-${categories.length}'),
                  label: _kind == TxnType.income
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
                        iconColor: c.colorSlot == null
                            ? null
                            : FinanceVisuals.slotColor(context, c.colorSlot),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                  validator: (v) => v == null ? s.selectCategory : null,
                ),
                AppSpacing.gapLg,
              ],

              SelectField<String>(
                key: ValueKey('from-${_store.accounts.length}'),
                label: switch (_kind) {
                  TxnType.income => s.receivingAccount,
                  TxnType.expense => s.paymentAccount,
                  TxnType.transfer => s.fromAccount,
                },
                hint: s.selectAccount,
                initialValue: _accountId,
                searchable: false,
                options: _accountOptions(s),
                onChanged: (v) => setState(() {
                  _accountId = v;
                  if (_toAccountId == v) _toAccountId = null;
                }),
                validator: (v) => v == null ? s.selectAccount : null,
              ),

              if (_kind == TxnType.transfer) ...[
                AppSpacing.gapLg,
                SelectField<String>(
                  key: ValueKey('to-$_accountId-${_store.accounts.length}'),
                  label: s.toAccount,
                  hint: s.selectAccount,
                  initialValue: _toAccountId,
                  searchable: false,
                  options: _accountOptions(s, exclude: _accountId),
                  onChanged: (v) => setState(() {
                    _toAccountId = v;
                    _syncFx(fromRate: true);
                  }),
                  validator: (v) => v == null ? s.selectAccount : null,
                ),
                if (_store.activeAccounts.length < 2) ...[
                  AppSpacing.gapSm,
                  InlineMessage.info(s.transferNeedsTwo),
                ],
                if (_crossCurrency) ...[
                  AppSpacing.gapLg,
                  InlineMessage.info(s.crossCurrencyNote),
                  AppSpacing.gapLg,
                  AppTextField(
                    label: s.exchangeRateLabel(
                        _account!.currency, _toAccount!.currency),
                    controller: _rate,
                    hint: '0',
                    icon: Icons.currency_exchange_rounded,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) =>
                        _parseRate(v ?? '') == null ? s.vRateRequired : null,
                  ),
                  AppSpacing.gapLg,
                  AppTextField(
                    label: s.amountReceived(_toAccount!.currency),
                    controller: _received,
                    icon: Icons.call_received_rounded,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) =>
                        Money.parse(v ?? '', _toAccount!.currency) == null
                            ? s.vAmountInvalid
                            : null,
                  ),
                ],
                AppSpacing.gapSm,
                Text(s.transferNotIncomeNote, style: context.text.bodySmall),
              ],

              if (_kind == TxnType.expense) ...[
                AppSpacing.gapLg,
                AppTextField(
                  label: s.merchant,
                  controller: _merchant,
                  hint: s.merchantHint,
                  icon: Icons.storefront_outlined,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) =>
                      (v ?? '').trim().length > 80 ? s.vTooLong(80) : null,
                ),
              ],

              AppSpacing.gapLg,
              AppTextField(
                label: s.description,
                controller: _description,
                hint: s.descriptionHint,
                icon: Icons.short_text_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) =>
                    (v ?? '').trim().length > 140 ? s.vTooLong(140) : null,
              ),

              AppSpacing.gapLg,
              MenuGroup(
                children: [
                  MenuTile(
                    icon: Icons.calendar_today_outlined,
                    title: repeating ? s.firstDate : s.date,
                    subtitle: DateLabels.short(_date, s),
                    onTap: _pickDate,
                  ),
                  if (_canRepeat)
                    MenuTile(
                      icon: Icons.event_repeat_rounded,
                      title: s.repeat,
                      subtitle: _repeat
                          ? s.frequencyName(_frequency.name)
                          : s.doesNotRepeat,
                      trailing: Switch(
                        value: _repeat,
                        onChanged: (v) => setState(() => _repeat = v),
                      ),
                    ),
                  if (_kind == TxnType.expense && !_isEdit)
                    MenuTile(
                      icon: Icons.groups_outlined,
                      title: s.splitWithGroup,
                      subtitle: s.splitWithGroupHint,
                      onTap: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        router.go(AppRoutes.groups);
                      },
                    ),
                ],
              ),

              if (repeating) ...[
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
                        onSelected: (_) => setState(() => _frequency = f),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                  ],
                ),
                AppSpacing.gapMd,
                MenuGroup(
                  children: [
                    MenuTile(
                      icon: Icons.event_busy_outlined,
                      title: s.endDate,
                      subtitle: _endDate == null
                          ? s.noEndDate
                          : DateLabels.short(_endDate!, s),
                      onTap: _pickEndDate,
                      trailing: _endDate == null
                          ? null
                          : IconButton(
                              tooltip: s.remove,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _endDate = null),
                            ),
                    ),
                  ],
                ),
                AppSpacing.gapSm,
                InlineMessage.info(s.recurringAutoNote),
              ],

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

              if (!repeating && _kind != TxnType.transfer) ...[
                AppSpacing.gapSm,
                AttachmentPicker(
                  label: _kind == TxnType.expense
                      ? s.receiptAttachment
                      : s.attachment,
                  key: ValueKey('att-$_scannedPath'),
                  existingPath: _scannedPath ?? widget.existing?.attachmentPath,
                  onChanged: (picked, removed) {
                    _newAttachment = picked;
                    _removeAttachment = removed;
                  },
                ),
              ],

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
