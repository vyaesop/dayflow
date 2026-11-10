import 'package:flutter/material.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import 'breakpoints.dart';

export 'breakpoints.dart';

/// Builds a different widget per size class of the space it was **given**
/// (not the window). [medium] falls back to [compact], [expanded] to [medium].
class DfAdaptiveBuilder extends StatelessWidget {
  const DfAdaptiveBuilder({super.key, required this.compact, this.medium, this.expanded});

  final WidgetBuilder compact;
  final WidgetBuilder? medium;
  final WidgetBuilder? expanded;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = DfWindowSize.forWidth(constraints.maxWidth);
      final builder = switch (size) {
        DfWindowSize.expanded => expanded ?? medium ?? compact,
        DfWindowSize.medium => medium ?? compact,
        DfWindowSize.compact => compact,
      };
      return builder(context);
    });
  }
}

/// Centers [child] and caps its width — phone-first screens (forms, settings,
/// feeds) stay readable in a wide window instead of stretching edge to edge.
class DfMaxWidth extends StatelessWidget {
  const DfMaxWidth({super.key, required this.child, this.maxWidth = DfBreakpoints.contentMaxWidth});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
    );
  }
}

/// A content area with an optional right-hand panel that slides in (the item
/// card next to the board grid). The panel keeps a fixed width; the content
/// takes the rest. Esc handling is up to the panel's owner.
class DfSidePanelLayout extends StatelessWidget {
  const DfSidePanelLayout({
    super.key,
    required this.child,
    required this.panel,
    this.panelWidth = 440,
  });

  final Widget child;

  /// Null hides the panel.
  final Widget? panel;
  final double panelWidth;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(builder: (context, constraints) {
      // Never let the panel squeeze the content below a usable width.
      final width = panelWidth.clamp(320.0, constraints.maxWidth * 0.6);
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: child),
        AnimatedSwitcher(
          duration: DfMotion.expressiveShort,
          switchInCurve: DfMotion.enter,
          switchOutCurve: DfMotion.exit,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            axis: Axis.horizontal,
            alignment: AlignmentDirectional.centerStart,
            child: child,
          ),
          child: panel == null
              ? const SizedBox.shrink()
              : Container(
                  key: panel!.key ?? const ValueKey('df-side-panel'),
                  width: width,
                  decoration: BoxDecoration(
                    color: isDark ? DfColors.surfaceDark : DfColors.surface,
                    border: Border(left: BorderSide(color: isDark ? DfColors.borderDark : DfColors.border)),
                    boxShadow: DfShadows.floating,
                  ),
                  child: panel,
                ),
        ),
      ]);
    });
  }
}
