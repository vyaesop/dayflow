import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/keyboard.dart';

class OpenSearchIntent extends Intent {
  const OpenSearchIntent();
}

class ShowShortcutsIntent extends Intent {
  const ShowShortcutsIntent();
}

/// App-wide keyboard shortcuts for the signed-in shell: `/` or Ctrl/Cmd+K
/// opens search, `?` lists the shortcuts. Screen-level shortcuts (the board
/// grid's arrows/Enter, Esc on side panels) live with their screens and win
/// because they sit closer to the focused widget.
class AppShortcuts extends StatelessWidget {
  const AppShortcuts({super.key, required this.child});

  final Widget child;

  static void openSearch(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.routerDelegate.currentConfiguration.uri.path == '/search') return;
    router.push('/search');
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        // Character activators follow the typed character, so they work on
        // layouts where / and ? need Shift or AltGr.
        const CharacterActivator('/'): const OpenSearchIntent(),
        for (final activator in primaryShortcut(LogicalKeyboardKey.keyK)) activator: const OpenSearchIntent(),
        const CharacterActivator('?'): const ShowShortcutsIntent(),
      },
      child: Actions(
        actions: {
          OpenSearchIntent: _OpenSearchAction(() => openSearch(context)),
          ShowShortcutsIntent: NotWhileTypingAction<ShowShortcutsIntent>(
            onInvoke: (_) => showShortcutsSheet(context),
          ),
        },
        // Pages pushed on the shell navigator focus their own scope, which sits
        // below this widget, so the shortcuts are live as soon as a page shows.
        child: child,
      ),
    );
  }
}

/// `/` must not fire while typing (it is a character); Ctrl/Cmd+K always may.
class _OpenSearchAction extends Action<OpenSearchIntent> {
  _OpenSearchAction(this.onOpen);

  final VoidCallback onOpen;

  bool get _modified => isPrimaryModifierPressed;

  @override
  bool isEnabled(OpenSearchIntent intent) => _modified || !isTypingInTextField();

  @override
  bool consumesKey(OpenSearchIntent intent) => isEnabled(intent);

  @override
  Object? invoke(OpenSearchIntent intent) {
    onOpen();
    return null;
  }
}

/// The `?` sheet: every keyboard shortcut, grouped.
Future<void> showShortcutsSheet(BuildContext context) {
  final l10n = context.l10n;
  final mod = primaryModifierLabel;
  final sections = <(String, List<(List<String>, String)>)>[
    (
      l10n.shortcutsSectionGeneral,
      [
        (['/'], l10n.shortcutsSearch),
        ([mod, 'K'], l10n.shortcutsSearch),
        (['Esc'], l10n.shortcutsClose),
        (['?'], l10n.shortcutsHelp),
      ],
    ),
    (
      l10n.shortcutsSectionTable(context.term.board.one, context.term.board.oneCap),
      [
        (['↑', '↓', '←', '→'], l10n.shortcutsMoveCell),
        (['Enter'], l10n.shortcutsEditCell),
        (['Shift', 'Enter'], l10n.shortcutsOpenItem(context.term.item.one, context.term.item.oneCap)),
        ([mod, 'Enter'], l10n.shortcutsAddBelow(context.term.item.one, context.term.item.oneCap)),
      ],
    ),
  ];

  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final text = Theme.of(dialogContext).textTheme;
      return AlertDialog(
        title: Text(l10n.shortcutsTitle, style: text.titleMedium),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (title, rows) in sections) ...[
                Padding(
                  padding: const EdgeInsets.only(top: DfSpacing.sm, bottom: DfSpacing.xxs),
                  child: Text(title, style: text.labelMedium),
                ),
                for (final (keys, label) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: DfSpacing.xxs),
                    child: Row(children: [
                      Expanded(child: Text(label, style: text.bodyMedium)),
                      Wrap(spacing: 4, children: [for (final key in keys) _KeyCap(key)]),
                    ]),
                  ),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.commonClose)),
        ],
      );
    },
  );
}

class _KeyCap extends StatelessWidget {
  const _KeyCap(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        borderRadius: BorderRadius.circular(DfRadius.sm / 2),
        border: Border.all(color: isDark ? DfColors.borderStrongDark : DfColors.borderStrong),
      ),
      alignment: Alignment.center,
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
