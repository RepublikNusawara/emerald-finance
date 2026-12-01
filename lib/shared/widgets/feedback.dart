import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/i18n/locale_controller.dart';

/// Primary button with built-in loading spinner.
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final style = destructive
        ? FilledButton.styleFrom(backgroundColor: context.palette.expense)
        : null;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: style,
        onPressed: loading ? null : onPressed,
        child: AnimatedSwitcher(
          duration: AppDurations.fast,
          child: loading
              ? const SizedBox(
                  key: ValueKey('spin'),
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AppColors.white,
                  ),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20),
                      AppSpacing.gapSm,
                    ],
                    Text(label),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Inline message box for errors / success / info inside forms.
class InlineMessage extends StatelessWidget {
  const InlineMessage.error(this.message, {super.key}) : kind = _Kind.error;
  const InlineMessage.success(this.message, {super.key})
      : kind = _Kind.success;
  const InlineMessage.info(this.message, {super.key}) : kind = _Kind.info;

  final String message;
  final _Kind kind;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (color, icon) = switch (kind) {
      _Kind.error => (p.expense, Icons.error_outline_rounded),
      _Kind.success => (p.income, Icons.check_circle_outline_rounded),
      _Kind.info => (p.info, Icons.info_outline_rounded),
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.faded(0.10),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: color.faded(0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          AppSpacing.gapSm,
          Expanded(
            child: Text(
              message,
              style: context.text.bodyMedium?.copyWith(color: p.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Kind { error, success, info }

/// Floating snackbars with consistent styling.
abstract final class AppToast {
  static void success(BuildContext context, String message) =>
      _show(context, message, Icons.check_circle_rounded, AppColors.emerald400);

  static void error(BuildContext context, String message) =>
      _show(context, message, Icons.error_rounded, AppColors.red400);

  static void _show(
    BuildContext context,
    String message,
    IconData icon,
    Color color,
  ) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: color, size: 20),
              AppSpacing.gapSm,
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
  }
}

/// Confirmation dialog. Returns true when confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: ctx.palette.expense)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Full-page loading / error state for data-driven screens.
class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          InlineMessage.error(error ?? context.s.couldNotLoad),
          AppSpacing.gapMd,
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(context.s.tryAgain),
          ),
        ],
      ),
    );
  }
}
