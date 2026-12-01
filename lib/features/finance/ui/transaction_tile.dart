import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../transactions/transaction_detail_page.dart';
import '../data/models.dart';
import 'finance_visuals.dart';

/// One transaction row: icon · description · category/account · date · amount.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.txn,
    this.showDate = true,
    this.perspectiveAccountId,
  });

  final Txn txn;
  final bool showDate;

  /// When shown inside an account page, transfers display as money out (−)
  /// or money in (+) for that account.
  final String? perspectiveAccountId;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = txn;
    final isTransfer = t.type == TxnType.transfer;
    final categoryName = isTransfer
        ? s.transfer
        : FinanceVisuals.categoryName(s,
            slug: t.category?.slug, name: t.category?.name);
    final named = (t.merchant?.isNotEmpty ?? false)
        ? t.merchant!
        : (t.description?.isNotEmpty ?? false)
            ? t.description!
            : null;
    final title = named ?? categoryName;
    final where = isTransfer
        ? '${t.account?.name ?? '?'} → ${t.toAccount?.name ?? '?'}'
        : (t.account?.name ?? '');
    final subtitle = [
      if (named != null) categoryName,
      if (where.isNotEmpty) where,
      if (showDate) DateLabels.short(t.date, s),
    ].join(' · ');

    final color = FinanceVisuals.typeColor(context, t.type);
    final icon = isTransfer || t.category == null
        ? FinanceVisuals.typeIcon(t.type)
        : FinanceVisuals.categoryIcon(t.category!.icon);
    final amountText = switch (t.type) {
      TxnType.income => Money.format(t.amount, t.currency, signed: true),
      TxnType.expense => Money.format(-t.amount, t.currency),
      TxnType.transfer => perspectiveAccountId == null
          ? Money.format(t.amount, t.currency)
          : perspectiveAccountId == t.toAccount?.id
              ? Money.format(t.transferAmount ?? t.amount,
                  t.toAccount!.currency, signed: true)
              : Money.format(-t.amount, t.currency),
    };

    return InkWell(
      borderRadius: AppRadius.mdAll,
      onTap: () => TransactionDetailPage.open(context, t),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconBadge(icon: icon, color: color),
                // Income/expense indicator (shape + color, not color alone).
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: p.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(FinanceVisuals.typeIcon(t.type),
                        size: 11, color: color),
                  ),
                ),
              ],
            ),
            AppSpacing.gapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(title,
                            style: context.text.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (t.recurringId != null) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.event_repeat_rounded,
                            size: 14, color: p.textTertiary),
                      ],
                      if (t.attachmentPath != null) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.attach_file_rounded,
                            size: 14, color: p.textTertiary),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(subtitle,
                      style: context.text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            AppSpacing.gapSm,
            Text(
              amountText,
              style: AppTypography.amount(
                size: 15,
                weight: FontWeight.w700,
                color: t.type == TxnType.transfer ? p.textPrimary : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
