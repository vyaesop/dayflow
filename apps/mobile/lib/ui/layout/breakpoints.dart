import 'package:flutter/widgets.dart';

/// Window size classes, after Material 3's: phone layouts below 600dp, a
/// navigation rail between 600 and 1024, and the full desktop shell (sidebar,
/// top bar, grid table, side panels) from 1024 up.
///
/// Decide with the **window** size ([DfWindowSize.of]) for app-level chrome —
/// shell, navigation, "does an item open in a panel or a route" — so every
/// screen agrees. Decide with the **constraints** ([DfAdaptiveBuilder]) for
/// how a component fills the space it was given.
enum DfWindowSize {
  compact,
  medium,
  expanded;

  static DfWindowSize forWidth(double width) {
    if (width >= DfBreakpoints.expanded) return expanded;
    if (width >= DfBreakpoints.medium) return medium;
    return compact;
  }

  /// The size class of the app window (via [MediaQuery], so it only rebuilds
  /// on size changes).
  static DfWindowSize of(BuildContext context) => forWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == compact;
  bool get isMedium => this == medium;
  bool get isExpanded => this == expanded;

  /// Medium or expanded — anything with persistent navigation chrome.
  bool get isWide => this != compact;
}

abstract final class DfBreakpoints {
  /// Lower bound of [DfWindowSize.medium].
  static const medium = 600.0;

  /// Lower bound of [DfWindowSize.expanded].
  static const expanded = 1024.0;

  /// Readable width cap for forms, settings and feeds on wide windows.
  static const contentMaxWidth = 840.0;

  /// Narrow cap for single-column forms (auth, dialogs-as-pages).
  static const formMaxWidth = 480.0;
}

extension DfWindowSizeContext on BuildContext {
  DfWindowSize get windowSize => DfWindowSize.of(this);
}
