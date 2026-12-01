import 'package:flutter/material.dart';

import '../../core/navigation/nav_items.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import 'add_action_button.dart';
import '../../core/i18n/locale_controller.dart';

/// Five-slot bottom bar: 2 tabs · prominent Add · 2 tabs.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.onAddPressed,
  });

  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tabs = AppNavItems.tabs;

    Widget tab(int i) => Expanded(
          child: _NavButton(
            item: tabs[i],
            selected: i == currentIndex,
            onTap: () => onDestinationSelected(i),
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              for (var i = 0; i < AppNavItems.addSlot; i++) tab(i),
              Expanded(
                child: Center(
                  child: AddActionButton(
                    onPressed: onAddPressed,
                    tooltip: context.s.addTransaction,
                  ),
                ),
              ),
              for (var i = AppNavItems.addSlot; i < tabs.length; i++) tab(i),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? context.colors.primary : context.palette.textTertiary;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label(context.s),
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: AppDurations.normal,
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? context.colors.primary.withAlpha(28)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              item.label(context.s),
              style: context.text.labelSmall?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
