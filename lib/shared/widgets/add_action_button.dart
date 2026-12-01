import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// The prominent emerald "+" used in the bottom bar and side rail.
class AddActionButton extends StatelessWidget {
  const AddActionButton({
    super.key,
    required this.onPressed,
    this.size = 56,
    this.tooltip = 'Add',
  });

  final VoidCallback onPressed;
  final double size;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.emerald400, AppColors.emerald700],
          ),
          boxShadow: AppShadows.raised(AppColors.emerald600.faded(0.4)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: Icon(
              Icons.add_rounded,
              color: AppColors.white,
              size: size * 0.5,
            ),
          ),
        ),
      ),
    );
  }
}
