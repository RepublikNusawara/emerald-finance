import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/ui/attachment_picker.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_visuals.dart';
import 'record_payment_page.dart';

/// "Settle up" tab: what I owe / am owed, payments to confirm, the server's
/// minimum-transfer plan, member balances and settlement history.
class SettlementView extends StatefulWidget {
  const SettlementView({super.key, required this.group});

  final GroupOverview group;

  @override
  State<SettlementView> createState() => _SettlementViewState();
}

class _SettlementViewState extends State<SettlementView> {
  final Set<String> _busy = {};
  bool _showAllHistory = false;

  GroupOverview get _g => widget.group;

  String _name(String id) {
    final s = context.s;
    return id == _g.me ? s.you : _g.nameOf(id, fallback: s.formerMember);
  }

  Future<void> _act(String id, Future<void> Function() action, String success) async {
    setState(() => _busy.add(id));
    try {
      await action();
      GroupEvents.instance.changed();
      if (mounted) AppToast.success(context, success);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _confirm(GroupPayment p) async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.confirmPaymentQ,
      message: s.confirmPaymentMsg(_name(p.from), Money.format(p.amount, p.currency)),
      confirmLabel: s.confirmReceived,
    );
    if (!ok || !mounted) return;
    await _act(p.id, () => GroupRepository.confirmPayment(p.id), s.paymentConfirmed);
  }

  Future<void> _reject(GroupPayment p) async {
    final s = context.s;
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.rejectPaymentQ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.rejectPaymentMsg(_name(p.from), Money.format(p.amount, p.currency)), style: ctx.text.bodyMedium),
            AppSpacing.gapMd,
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 300,
              decoration: InputDecoration(hintText: s.rejectReasonHint),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, ctrl.text.trim());
            },
            child: Text(s.rejectPayment),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (reason == null || !mounted) return;
    await _act(p.id, () => GroupRepository.rejectPayment(p.id, reason), s.paymentRejected);
  }

  Future<void> _cancel(GroupPayment p) async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.cancelPaymentQ,
      message: s.cancelPaymentMsg,
      confirmLabel: s.cancelPayment,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _act(p.id, () => GroupRepository.cancelPayment(p.id), s.paymentCancelled);
  }

  Widget _spinner() =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final g = _g;
    final cur = g.currency;
    final toConfirm = g.awaitingMyConfirmation;
    final mySent = g.myPendingSent;
    final history = _showAllHistory ? g.payments : g.payments.take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------ You owe / you are owed
        Row(
          children: [
            Expanded(
              child: _Total(
                label: s.youOwe,
                value: Money.format(g.myOwe, cur),
                color: g.myOwe > 0 ? p.expense : p.textSecondary,
                icon: Icons.call_made_rounded,
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: _Total(
                label: s.youAreOwedLabel,
                value: Money.format(g.myOwed, cur),
                color: g.myOwed > 0 ? p.income : p.textSecondary,
                icon: Icons.call_received_rounded,
              ),
            ),
          ],
        ),
        AppSpacing.gapMd,
        OutlinedButton.icon(
          onPressed: () => RecordPaymentPage.open(context, group: g),
          icon: const Icon(Icons.add_card_outlined),
          label: Text(s.recordPayment),
        ),

        // ------------------------------------------------ Waiting for me
        if (toConfirm.isNotEmpty) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.awaitingYourConfirmation),
          for (final pay in toConfirm) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.paidYouAmount(_name(pay.from), Money.format(pay.amount, cur)),
                    style: context.text.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '${RecordPaymentPage.methodName(s, pay.method)} · ${DateLabels.short(pay.createdAt, s)}'
                    '${pay.note == null ? '' : ' · ${pay.note}'}',
                    style: context.text.bodySmall,
                  ),
                  if (pay.proofPath != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => openAttachment(context, pay.proofPath!, resolveUrl: GroupRepository.fileUrl),
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: Text(s.viewProof),
                      ),
                    ),
                  AppSpacing.gapSm,
                  if (_busy.contains(pay.id))
                    Center(child: _spinner())
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _reject(pay),
                            style: OutlinedButton.styleFrom(foregroundColor: p.expense),
                            child: Text(s.rejectPayment),
                          ),
                        ),
                        AppSpacing.gapMd,
                        Expanded(
                          child: FilledButton(onPressed: () => _confirm(pay), child: Text(s.confirmReceived)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            AppSpacing.gapSm,
          ],
        ],

        // ------------------------------------------------ My payments waiting
        if (mySent.isNotEmpty) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.waitingForConfirmation),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final pay in mySent)
                  ListTile(
                    leading: Icon(Icons.hourglass_top_rounded, color: p.warning),
                    title: Text(s.youPaidAmountTo(Money.format(pay.amount, cur), _name(pay.to))),
                    subtitle: Text(s.waitingFor(_name(pay.to))),
                    trailing: pay.recordedBy != g.me
                        ? null
                        : (_busy.contains(pay.id)
                            ? _spinner()
                            : TextButton(onPressed: () => _cancel(pay), child: Text(s.cancel))),
                  ),
              ],
            ),
          ),
        ],

        // ------------------------------------------------ Suggested payments
        AppSpacing.gapXl,
        SectionHeader(title: s.suggestedPayments),
        if (g.suggestions.isEmpty)
          AppCard(
            child: PlaceholderState(
              icon: Icons.verified_outlined,
              title: s.allSettled,
              message: g.payments.any((x) => x.status == PaymentStatus.pending)
                  ? s.allSettledPendingMsg
                  : s.allSettledMsg,
              compact: true,
            ),
          )
        else ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final sg in g.suggestions)
                  ListTile(
                    leading: Icon(
                      Icons.arrow_forward_rounded,
                      color: sg.from == g.me ? p.expense : (sg.to == g.me ? p.income : p.textSecondary),
                    ),
                    title: Text(s.paysTo(_name(sg.from), _name(sg.to))),
                    subtitle: Text(Money.format(sg.amount, cur),
                        style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    trailing: sg.from == g.me
                        ? FilledButton.tonal(
                            onPressed: () => RecordPaymentPage.open(context, group: g, from: sg.from, to: sg.to, amount: sg.amount),
                            child: Text(s.pay),
                          )
                        : sg.to == g.me
                            ? TextButton(
                                onPressed: () => RecordPaymentPage.open(context, group: g, from: sg.from, to: sg.to, amount: sg.amount),
                                child: Text(s.markReceived),
                              )
                            : g.isGuest(sg.from) || g.isGuest(sg.to)
                                ? TextButton(
                                    onPressed: () => RecordPaymentPage.open(context, group: g, from: sg.from, to: sg.to, amount: sg.amount),
                                    child: Text(s.record),
                                  )
                                : null,
                  ),
              ],
            ),
          ),
          AppSpacing.gapSm,
          Text(s.suggestionsExplain(g.suggestions.length), style: context.text.bodySmall),
        ],

        // ------------------------------------------------ Member balances
        AppSpacing.gapXl,
        SectionHeader(title: s.memberBalances),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final m in g.members)
                ListTile(
                  leading: MemberAvatar(member: m),
                  title: Text(m.userId == g.me ? '${m.name} (${s.you})' : m.name),
                  subtitle: Text(
                    s.paidAndShare(Money.format(m.paid, cur, hideDecimalsWhenWhole: true),
                        Money.format(m.share, cur, hideDecimalsWhenWhole: true)),
                    maxLines: 2,
                  ),
                  trailing: NetAmount(net: m.net, currency: cur),
                ),
            ],
          ),
        ),
        AppSpacing.gapSm,
        Text(s.balancesExplain, style: context.text.bodySmall),

        // ------------------------------------------------ History
        AppSpacing.gapXl,
        SectionHeader(title: s.settlementHistory),
        if (g.payments.isEmpty)
          AppCard(child: Text(s.noPaymentsYet, style: context.text.bodyMedium))
        else ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final pay in history) _historyTile(pay),
              ],
            ),
          ),
          if (g.payments.length > history.length)
            TextButton(
              onPressed: () => setState(() => _showAllHistory = true),
              child: Text(s.showAll(g.payments.length)),
            ),
        ],
      ],
    );
  }

  Widget _historyTile(GroupPayment pay) {
    final s = context.s;
    final p = context.palette;
    final (label, color, icon) = switch (pay.status) {
      PaymentStatus.confirmed => (s.psConfirmed, p.income, Icons.check_circle_outline),
      PaymentStatus.pending => (s.psPending, p.warning, Icons.hourglass_top_rounded),
      PaymentStatus.rejected => (s.psRejected, p.expense, Icons.cancel_outlined),
      PaymentStatus.cancelled => (s.psCancelled, p.textTertiary, Icons.block_rounded),
    };
    final details = [
      RecordPaymentPage.methodName(s, pay.method),
      DateLabels.short(pay.createdAt, s),
      if (pay.note != null) pay.note!,
      if (pay.status == PaymentStatus.rejected && pay.responseNote != null) s.rejectReason(pay.responseNote!),
    ].join(' · ');
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(s.paysTo(_name(pay.from), _name(pay.to))),
      subtitle: Text('$label · $details', maxLines: 3),
      isThreeLine: pay.status == PaymentStatus.rejected,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            Money.format(pay.amount, pay.currency),
            style: context.text.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              decoration: pay.status == PaymentStatus.confirmed || pay.status == PaymentStatus.pending
                  ? null
                  : TextDecoration.lineThrough,
            ),
          ),
          if (pay.proofPath != null)
            InkWell(
              onTap: () => openAttachment(context, pay.proofPath!, resolveUrl: GroupRepository.fileUrl),
              child: Text(s.viewProof, style: context.text.bodySmall?.copyWith(color: context.colors.primary)),
            ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color, required this.icon});

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: context.text.bodySmall),
            ],
          ),
          AppSpacing.gapXs,
          Text(
            value,
            style: context.text.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
