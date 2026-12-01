import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'app_card.dart';
import 'icon_badge.dart';

/// Small KPI card. Pass value: null to show an empty "—".
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    this.value,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, color: color, size: 36),
          AppSpacing.gapMd,
          Text(label, style: context.text.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value ?? '—',
            style: AppTypography.amount(
              size: 20,
              color: value == null ? p.textTertiary : p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
