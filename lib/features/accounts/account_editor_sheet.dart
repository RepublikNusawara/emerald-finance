import 'package:flutter/material.dart';

import '../../core/constants/locale_data.dart';
import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import '../investments/data/investment_repository.dart';
import '../profile/data/profile_controller.dart';

/// Create or edit an account.
class AccountEditorSheet extends StatefulWidget {
  const AccountEditorSheet({super.key, this.account});

  final Account? account;

  static Future<void> show(BuildContext context, {Account? account}) =>
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => AccountEditorSheet(account: account),
      );

  @override
  State<AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends State<AccountEditorSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _opening;
  late AccountType _type;
  late String _currency;
  String? _exchange;
  late bool _recordsOnly;
  bool _saving = false;
  bool _deleting = false;
  bool _archiving = false;
  String? _error;

  bool get _isEdit => widget.account != null;

  @override
  void initState() {
    super.initState();
    final a = widget.account;
    _name = TextEditingController(text: a?.name ?? '');
    _type = a?.type ?? AccountType.bank;
    _exchange = a?.exchange;
    _recordsOnly = a?.excludeFromTotals ?? false;
    _currency = a?.currency ??
        ProfileController.instance.profile?.currency ??
        'USD';
    _opening = TextEditingController(
      text: a == null || a.openingBalance == 0
          ? ''
          : Money.toInput(a.openingBalance, a.currency),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final text = _opening.text.trim();
      final negative = text.startsWith('-') || text.startsWith('−');
      final value = text.isEmpty ? 0.0 : (Money.parse(text, _currency) ?? 0);
      await FinanceRepository.saveAccount(
        id: widget.account?.id,
        name: _name.text,
        type: _type,
        currency: _currency,
        openingBalance: negative ? -value : value,
        exchange: _exchange,
        excludeFromTotals: _recordsOnly,
      );
      FinanceEvents.instance.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      AppToast.success(context, context.s.accountSaved);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleArchive() async {
    final s = context.s;
    final a = widget.account!;
    if (!a.isArchived) {
      final ok = await confirmDialog(
        context,
        title: s.archiveAccountQ(a.name),
        message: s.archiveAccountMsg,
        confirmLabel: s.archive,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _archiving = true);
    try {
      await FinanceRepository.setAccountArchived(a.id, !a.isArchived);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      AppToast.success(
          context, a.isArchived ? s.accountUnarchived : s.accountArchived);
    } catch (e) {
      if (mounted) {
        setState(() => _archiving = false);
        AppToast.error(context, '$e');
      }
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteAccountQTitle(widget.account!.name),
      message: s.deleteFinAccountMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await FinanceRepository.deleteAccount(widget.account!.id);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      AppToast.success(context, s.accountDeleted);
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        AppToast.error(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.xl,
          ),
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_isEdit ? s.editAccount : s.addAccount,
                    style: context.text.headlineSmall),
                AppSpacing.gapXl,
                AppTextField(
                  label: s.accountName,
                  controller: _name,
                  hint: s.accountNameHint,
                  icon: Icons.label_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => Validators.required(v, s.accountName),
                ),
                AppSpacing.gapLg,
                Text(s.accountType, style: context.text.labelMedium),
                AppSpacing.gapSm,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final t in AccountType.values)
                      if (t != AccountType.other || _type == AccountType.other)
                      ChoiceChip(
                        avatar: Icon(FinanceVisuals.accountIcon(t), size: 18),
                        label: Text(FinanceVisuals.accountTypeName(s, t)),
                        selected: _type == t,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _type = t),
                        shape:
                            StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                  ],
                ),
                if (_type == AccountType.investment) ...[
                  AppSpacing.gapLg,
                  Text(s.exchangeLabel, style: context.text.labelMedium),
                  AppSpacing.gapSm,
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final e in StockExchange.values)
                        ChoiceChip(
                          label: Text(s.exchangeName(e.db)),
                          selected: _exchange == e.db,
                          showCheckmark: false,
                          onSelected: (_) => setState(() {
                            _exchange = e.db;
                            _currency = e.currency;
                          }),
                          shape: StadiumBorder(side: BorderSide(color: p.border)),
                        ),
                      ChoiceChip(
                        label: Text(s.exchangeNone),
                        selected: _exchange == null,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _exchange = null),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                    ],
                  ),
                ],
                AppSpacing.gapLg,
                IgnorePointer(
                  ignoring: _type == AccountType.investment && _exchange != null,
                  child: Opacity(
                    opacity: _type == AccountType.investment && _exchange != null ? 0.6 : 1,
                    child: SelectField<String>(
                      key: ValueKey(_currency),
                      label: s.currency,
                      initialValue: _currency,
                      options: [
                        for (final c in LocaleData.currencies)
                          SelectOption(
                            value: c.code,
                            label: '${c.code} · ${c.localName(s.code)}',
                            leading: c.symbol,
                          ),
                      ],
                      onChanged: (v) => setState(() => _currency = v),
                    ),
                  ),
                ),
                if (_isEdit) ...[
                  AppSpacing.gapXs,
                  Text(s.currencyLockedNote, style: context.text.bodySmall),
                ],
                AppSpacing.gapLg,
                AppTextField(
                  label: s.openingBalance,
                  controller: _opening,
                  hint: '0',
                  icon: Icons.account_balance_wallet_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: true),
                  textInputAction: TextInputAction.done,
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty || t == '0') return null;
                    return Money.parse(t, _currency) == null
                        ? s.vAmountInvalid
                        : null;
                  },
                ),
                AppSpacing.gapXs,
                Text(
                  _type == AccountType.investment && _exchange != null
                      ? s.investmentOpeningNote
                      : s.openingBalanceNote,
                  style: context.text.bodySmall,
                ),
                AppSpacing.gapLg,
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _recordsOnly,
                  onChanged: (v) => setState(() => _recordsOnly = v),
                  title: Text(s.recordsOnly, style: context.text.titleSmall),
                  subtitle: Text(s.recordsOnlyNote, style: context.text.bodySmall),
                ),
                if (_error != null) ...[
                  AppSpacing.gapLg,
                  InlineMessage.error(_error!),
                ],
                AppSpacing.gapXl,
                LoadingButton(
                  label: s.save,
                  loading: _saving,
                  onPressed: _deleting ? null : _save,
                ),
                if (_isEdit) ...[
                  AppSpacing.gapSm,
                  OutlinedButton.icon(
                    onPressed: _saving || _deleting || _archiving
                        ? null
                        : _toggleArchive,
                    icon: Icon(widget.account!.isArchived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined),
                    label: Text(widget.account!.isArchived
                        ? s.unarchiveAccount
                        : s.archiveAccount),
                  ),
                  TextButton.icon(
                    onPressed: _saving || _deleting ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: p.expense),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(s.deleteThisAccount),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
