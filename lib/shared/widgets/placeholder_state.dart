import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import 'stage_badge.dart';

/// Empty / not-yet-implemented state. Always shows which stage delivers it,
/// so nothing in the UI looks like working financial logic.
class PlaceholderState extends StatelessWidget {
  const PlaceholderState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.stage,
    this.compact = false,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  /// Roadmap stage number; when set, a "Coming in Stage X" badge is shown.
  final String? stage;
  final bool compact;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final iconBox = compact ? 56.0 : 80.0;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? AppSpacing.lg : AppSpacing.xxl,
        horizontal: AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.colors.primary.withAlpha(22),
              border: Border.all(color: context.colors.primary.withAlpha(40)),
            ),
            child: Icon(icon,
                size: iconBox * 0.42, color: context.colors.primary),
          ),
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: compact ? context.text.titleMedium : context.text.titleLarge,
          ),
          AppSpacing.gapXs,
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style:
                  context.text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
          ),
          if (stage != null) ...[
            AppSpacing.gapMd,
            StageBadge(stage: stage!),
          ],
          if (action != null) ...[AppSpacing.gapLg, action!],
        ],
      ),
    );
  }
}
