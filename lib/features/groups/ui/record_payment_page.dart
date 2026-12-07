import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/ui/attachment_picker.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';

/// Record a payment between me and another member (or, when a guest is
/// involved, between any two members). The server re-checks the
/// amount against the outstanding balance; only confirmed payments count.
class RecordPaymentPage extends StatefulWidget {
  const RecordPaymentPage({
    super.key,
    required this.group,
    this.from,
    this.to,
    this.amount,
  });

  final GroupOverview group;
  final String? from;
  final String? to;
  final double? amount;

  static Future<void> open(
    BuildContext context, {
    required GroupOverview group,
    String? from,
    String? to,
    double? amount,
  }) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => RecordPaymentPage(group: group, from: from, to: to, amount: amount),
        ),
      );

  static String methodName(S s, PaymentMethod m) => switch (m) {
        PaymentMethod.cash => s.pmCash,
        PaymentMethod.bankTransfer => s.pmBank,
        PaymentMethod.eWallet => s.pmEwallet,
        PaymentMethod.card => s.pmCard,
        PaymentMethod.other => s.pmOther,
      };

  static IconData methodIcon(PaymentMethod m) => switch (m) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.bankTransfer => Icons.account_balance_outlined,
        PaymentMethod.eWallet => Icons.account_balance_wallet_outlined,
        PaymentMethod.card => Icons.credit_card_rounded,
        PaymentMethod.other => Icons.more_horiz_rounded,
      };

  @override
  State<RecordPaymentPage> createState() => _RecordPaymentPageState();
}

class _RecordPaymentPageState extends State<RecordPaymentPage> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _clientRef = GroupRepository.newClientRef();
  late bool _iPaid;
  String? _other;
  PaymentMethod _method = PaymentMethod.bankTransfer;
  PickedAttachment? _proof;
  bool _saving = false;
  String? _error;

  GroupOverview get _g => widget.group;
  String get _cur => _g.currency;

  /// A payment between two other people (only allowed when one is a guest).
  bool get _thirdParty =>
      widget.from != null && widget.to != null && widget.from != _g.me && widget.to != _g.me;

  @override
  void initState() {
    super.initState();
    final me = _g.me;
    _iPaid = widget.to != me;
    if (!_thirdParty) {
      _other = _iPaid ? widget.to : widget.from;
      if (_other == me) _other = null;
      _other ??= _defaultOther();
    }
    final a = widget.amount ?? _suggested();
    if (a != null && a > 0) _amount.text = Money.toInput(a, _cur);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Effective balance with pending payments treated as done (as on the server).
  double _eff(String id) {
    final m = _g.member(id);
    if (m == null) return 0;
    return m.net + m.pendingOut - m.pendingIn;
  }

  String? _defaultOther() {
    final me = _g.me;
    for (final s in _g.suggestions) {
      if (_iPaid && s.from == me) return s.to;
      if (!_iPaid && s.to == me) return s.from;
    }
    final others = _g.activeMembers.where((m) => m.userId != me).toList();
    return others.isEmpty ? null : others.first.userId;
  }

  String get _payer => _thirdParty ? widget.from! : (_iPaid ? _g.me : (_other ?? ''));
  String get _receiver => _thirdParty ? widget.to! : (_iPaid ? (_other ?? '') : _g.me);

  /// Recorded as confirmed at once: I am the receiver, or the receiver is a guest.
  bool get _confirmsNow => _receiver == _g.me || _g.isGuest(_receiver);

  /// Largest amount the server will accept for this pair right now.
  double get _max {
    if (_payer.isEmpty || _receiver.isEmpty) return 0;
    final owed = -_eff(_payer);
    final credit = _eff(_receiver);
    return math.max(0, math.min(owed, credit));
  }

  double? _suggested() {
    for (final s in _g.suggestions) {
      if (s.from == _payer && s.to == _receiver) return s.amount;
    }
    final m = _max;
    return m > 0 ? m : null;
  }

  void _resetAmount() {
    final a = _suggested();
    _amount.text = a == null ? '' : Money.toInput(a, _cur);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? uploaded;
    try {
      if (_proof != null) {
        uploaded = await GroupRepository.uploadFile(_g.id, _proof!.bytes, extension: _proof!.extension, prefix: 'proof');
      }
      await GroupRepository.recordPayment(
        groupId: _g.id,
        from: _payer,
        to: _receiver,
        amount: Money.parse(_amount.text, _cur)!,
        currency: _cur,
        method: _method,
        note: _note.text,
        proofPath: uploaded,
        clientRef: _clientRef,
      );
      GroupEvents.instance.changed();
      if (!mounted) return;
      final s = context.s;
      AppToast.success(
        context,
        _confirmsNow ? s.paymentRecorded : s.paymentSentForConfirmation(_g.nameOf(_receiver, fallback: s.member)),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (uploaded != null) await GroupRepository.removeFile(uploaded);
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final me = _g.me;
    final others = _g.activeMembers.where((m) => m.userId != me).toList();
    final max = _max;
    final receiverName = _g.nameOf(_receiver, fallback: s.member);
    final ready = _thirdParty || others.isNotEmpty;

    return PageScaffold(
      title: s.recordPayment,
      bottom: LoadingButton(label: s.recordPayment, loading: _saving, onPressed: ready ? _save : null),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_thirdParty)
                AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.swap_horiz_rounded),
                    title: Text(s.paysTo(_g.nameOf(_payer, fallback: s.member), receiverName)),
                  ),
                )
              else ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: true, label: Text(s.iPaid), icon: const Icon(Icons.call_made_rounded)),
                  ButtonSegment(value: false, label: Text(s.iReceived), icon: const Icon(Icons.call_received_rounded)),
                ],
                selected: {_iPaid},
                onSelectionChanged: (v) => setState(() {
                  _iPaid = v.first;
                  _other = _defaultOther();
                  _resetAmount();
                }),
              ),
              AppSpacing.gapLg,
              if (others.isEmpty)
                InlineMessage.info(s.noOtherMembers)
              else
                SelectField<String>(
                  key: ValueKey('other-$_iPaid'),
                  label: _iPaid ? s.paidTo : s.receivedFrom,
                  initialValue: _other,
                  searchable: false,
                  options: [
                    for (final m in others)
                      SelectOption(value: m.userId, label: m.name, icon: Icons.person_outline),
                  ],
                  onChanged: (v) => setState(() {
                    _other = v;
                    _resetAmount();
                  }),
                ),
              ],
              AppSpacing.gapLg,
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    Text(s.amount, style: context.text.bodySmall),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.amount(size: 36, color: p.income),
                      validator: (v) {
                        final a = Money.parse(v ?? '', _cur);
                        if (a == null || a <= 0) return s.vAmountInvalid;
                        if (max <= 0) return s.errNothingToSettle;
                        if (a > max + 1e-9) return s.vMaxAmount(Money.format(max, _cur));
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: AppTypography.amount(size: 36, color: p.textTertiary),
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
                      max > 0 ? s.outstandingUpTo(Money.format(max, _cur)) : s.errNothingToSettle,
                      style: context.text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    if (max > 0) ...[
                      AppSpacing.gapXs,
                      Text(s.partialAllowed, style: context.text.bodySmall, textAlign: TextAlign.center),
                    ],
                  ],
                ),
              ),
              AppSpacing.gapLg,
              Text(s.paymentMethod, style: context.text.labelMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final m in PaymentMethod.values)
                    ChoiceChip(
                      avatar: Icon(RecordPaymentPage.methodIcon(m), size: 18),
                      label: Text(RecordPaymentPage.methodName(s, m)),
                      selected: _method == m,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _method = m),
                      shape: StadiumBorder(side: BorderSide(color: p.border)),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _note,
                maxLength: 300,
                maxLines: 3,
                minLines: 1,
                decoration: InputDecoration(hintText: s.paymentNoteHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              AppSpacing.gapSm,
              AttachmentPicker(
                label: s.paymentProof,
                resolveUrl: GroupRepository.fileUrl,
                onChanged: (picked, _) => _proof = picked,
              ),
              AppSpacing.gapMd,
              if (_receiver.isNotEmpty)
                InlineMessage.info(_g.isGuest(_receiver)
                    ? s.guestPaymentNow
                    : (_confirmsNow ? s.receiverConfirmsNow : s.needsConfirmationBy(receiverName))),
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
