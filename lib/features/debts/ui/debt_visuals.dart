import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/debt_models.dart';

abstract final class DebtVisuals {
  static String statusName(S s, DebtStatus st) => switch (st) {
        DebtStatus.pending => s.dsPending,
        DebtStatus.partial => s.dsPartial,
        DebtStatus.paid => s.dsPaid,
        DebtStatus.overdue => s.dsOverdue,
      };

  static Color statusColor(BuildContext context, DebtStatus st) {
    final p = context.palette;
    return switch (st) {
      DebtStatus.pending => p.textSecondary,
      DebtStatus.partial => p.info,
      DebtStatus.paid => p.income,
      DebtStatus.overdue => p.expense,
    };
  }

  static IconData statusIcon(DebtStatus st) => switch (st) {
        DebtStatus.pending => Icons.schedule_rounded,
        DebtStatus.partial => Icons.timelapse_rounded,
        DebtStatus.paid => Icons.check_circle_outline_rounded,
        DebtStatus.overdue => Icons.error_outline_rounded,
      };

  static Color directionColor(BuildContext context, DebtDirection d) =>
      d == DebtDirection.owedToMe ? context.palette.income : context.palette.expense;

  static IconData directionIcon(DebtDirection d) =>
      d == DebtDirection.owedToMe ? Icons.south_west_rounded : Icons.north_east_rounded;

  static String dueText(S s, Debt d) {
    final days = d.daysLeft;
    if (d.status == DebtStatus.paid) {
      return d.lastPaidOn == null ? s.dsPaid : s.paidOffOn(DateLabels.short(d.lastPaidOn!, s));
    }
    if (days == null) return s.noDueDate;
    if (days < 0) return s.overdueByDays(-days);
    if (days == 0) return s.dueToday;
    if (days == 1) return s.dueTomorrow;
    return s.dueInDays(days);
  }
}

class DebtStatusChip extends StatelessWidget {
  const DebtStatusChip({super.key, required this.status});

  final DebtStatus status;

  @override
  Widget build(BuildContext context) {
    final c = DebtVisuals.statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: c.faded(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(DebtVisuals.statusIcon(status), size: 12, color: c),
          const SizedBox(width: 4),
          Text(
            DebtVisuals.statusName(context.s, status),
            style: context.text.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// One debt row: person, what/when, outstanding and status.
class DebtTile extends StatelessWidget {
  const DebtTile({super.key, required this.debt, this.onTap});

  final Debt debt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final d = debt;
    final color = DebtVisuals.directionColor(context, d.direction);
    final sub = [
      d.direction == DebtDirection.owedToMe ? s.owesYou : s.youOweTo,
      DebtVisuals.dueText(s, d),
      if (d.description != null) d.description!,
    ].join(' · ');
    return ListTile(
      onTap: onTap,
      leading: IconBadge(icon: DebtVisuals.directionIcon(d.direction), color: color),
      title: Text(d.person, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        sub,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: d.status == DebtStatus.overdue ? p.expense : null),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            Money.format(d.isOpen ? d.outstanding : d.amount, d.currency),
            style: context.text.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: d.isOpen ? color : p.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          DebtStatusChip(status: d.status),
        ],
      ),
    );
  }
}
