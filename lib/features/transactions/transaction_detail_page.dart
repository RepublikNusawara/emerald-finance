import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../currencies/ui/converted_amount.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/models.dart';
import '../finance/ui/attachment_picker.dart';
import '../finance/ui/finance_visuals.dart';
import 'widgets/transaction_form.dart';

/// Read-only view of one transaction with edit / delete actions.
class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({super.key, required this.initial});

  final Txn initial;

  static Future<void> open(BuildContext context, Txn txn) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => TransactionDetailPage(initial: txn),
        ),
      );

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  late Txn _txn = widget.initial;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    FinanceEvents.instance.addListener(_refresh);
  }

  @override
  void dispose() {
    FinanceEvents.instance.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final t = await FinanceRepository.transaction(_txn.id);
      if (mounted) setState(() => _txn = t);
    } catch (_) {
      // Deleted elsewhere → close.
      if (mounted && !_deleting) Navigator.of(context).maybePop();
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
      await FinanceRepository.deleteTransaction(_txn);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.transactionDeleted);
      Navigator.of(context).pop();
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
    final t = _txn;
    final color = FinanceVisuals.typeColor(context, t.type);
    final isTransfer = t.type == TxnType.transfer;
    final category = isTransfer
        ? s.transfer
        : FinanceVisuals.categoryName(s,
            slug: t.category?.slug, name: t.category?.name);
    final amount = switch (t.type) {
      TxnType.income => Money.format(t.amount, t.currency, signed: true),
      TxnType.expense => Money.format(-t.amount, t.currency),
      TxnType.transfer => Money.format(t.amount, t.currency),
    };

    Widget row(IconData icon, String label, String value) => MenuTile(
          icon: icon,
          title: value,
          subtitle: label,
          color: p.textSecondary,
        );

    return PageScaffold(
      title: s.transactionDetails,
      actions: [
        IconButton(
          tooltip: s.edit,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => TransactionForm.openEditor(context, t),
        ),
      ],
      bottom: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _deleting ? null : _delete,
              style: OutlinedButton.styleFrom(foregroundColor: p.expense),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(s.delete),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: FilledButton.icon(
              onPressed: () => TransactionForm.openEditor(context, t),
              icon: const Icon(Icons.edit_outlined),
              label: Text(s.edit),
            ),
          ),
        ],
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              IconBadge(
                icon: isTransfer || t.category == null
                    ? FinanceVisuals.typeIcon(t.type)
                    : FinanceVisuals.categoryIcon(t.category!.icon),
                color: color,
                size: 56,
                circle: true,
              ),
              AppSpacing.gapMd,
              Text(
                switch (t.type) {
                  TxnType.income => s.income,
                  TxnType.expense => s.expense,
                  TxnType.transfer => s.transfer,
                },
                style: context.text.labelMedium?.copyWith(color: color),
              ),
              AppSpacing.gapXs,
              FittedBox(
                child: Text(amount,
                    style: AppTypography.amount(
                        size: 34,
                        color: isTransfer ? p.textPrimary : color)),
              ),
              AppSpacing.gapXs,
              ConvertedAmount(amount: t.amount, currency: t.currency, date: t.date),
              if (isTransfer &&
                  t.transferAmount != null &&
                  t.toAccount != null &&
                  t.toAccount!.currency != t.currency) ...[
                AppSpacing.gapXs,
                Text(
                  '→ ${Money.format(t.transferAmount!, t.toAccount!.currency)}',
                  style: context.text.bodyMedium,
                ),
              ],
              if (t.recurringId != null) ...[
                AppSpacing.gapSm,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_repeat_rounded,
                        size: 16, color: p.textSecondary),
                    const SizedBox(width: 4),
                    Text(s.fromRecurring, style: context.text.bodySmall),
                  ],
                ),
              ],
            ],
          ),
        ),
        AppSpacing.gapXl,
        MenuGroup(
          children: [
            if (!isTransfer)
              row(
                isTransfer || t.category == null
                    ? Icons.category_outlined
                    : FinanceVisuals.categoryIcon(t.category!.icon),
                s.category,
                category,
              ),
            row(Icons.calendar_today_outlined, s.date,
                '${DateLabels.longDay(t.date, s)} ${t.date.year}'),
            row(
              Icons.account_balance_wallet_outlined,
              switch (t.type) {
                TxnType.income => s.receivingAccount,
                TxnType.expense => s.paymentAccount,
                TxnType.transfer => s.fromAccount,
              },
              t.account?.name ?? '—',
            ),
            if (isTransfer)
              row(Icons.call_received_rounded, s.toAccount,
                  t.toAccount?.name ?? '—'),
            if (t.merchant?.isNotEmpty ?? false)
              row(Icons.storefront_outlined, s.merchant, t.merchant!),
            if (t.description?.isNotEmpty ?? false)
              row(Icons.short_text_rounded, s.description, t.description!),
          ],
        ),
        if (t.notes?.isNotEmpty ?? false) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.notes),
          AppCard(
            child: Text(t.notes!, style: context.text.bodyMedium),
          ),
        ],
        if (t.attachmentPath != null) ...[
          AppSpacing.gapXl,
          SectionHeader(
            title: t.type == TxnType.expense
                ? s.receiptAttachment
                : s.attachment,
            actionLabel: s.open,
            onAction: () => openAttachment(context, t.attachmentPath!),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            onTap: () => openAttachment(context, t.attachmentPath!),
            child: SizedBox(
              height: t.attachmentPath!.toLowerCase().endsWith('.pdf')
                  ? 96
                  : 260,
              width: double.infinity,
              child: AttachmentThumb(
                path: t.attachmentPath!,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
