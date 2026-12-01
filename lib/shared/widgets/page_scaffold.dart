import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_spacing.dart';

/// Constrains content width on large screens and centers it.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.content,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1, // never expand vertically (safe in bottom bars)
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Standard page: app bar + scrollable, width-constrained body.
/// Use for every non-tab page so layout stays consistent.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.bottom,
    this.showAppBar = true,
    this.largeTitle = false,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

  /// Sticky bottom area, e.g. a primary button.
  final Widget? bottom;
  final bool showAppBar;

  /// Tab pages use a large in-body title instead of a small app bar title.
  final bool largeTitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showAppBar && !largeTitle
          ? AppBar(title: Text(title), actions: actions)
          : null,
      body: SafeArea(
        bottom: bottom == null,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (largeTitle)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.md,
                        bottom: AppSpacing.xl,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style:
                                  Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                          ...?actions,
                        ],
                      ),
                    ),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.lg,
                ),
                child: ResponsiveCenter(child: bottom!),
              ),
            ),
    );
  }
}
