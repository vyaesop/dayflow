import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// True while a text field has keyboard focus — single-key shortcuts (`/`,
/// `?`, arrows) must stand aside so the keystroke reaches the field.
bool isTypingInTextField() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  if (context.widget is EditableText) return true;
  return context.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Ctrl on Windows/Linux/web-on-PC, Cmd on Apple platforms.
bool get isPrimaryModifierPressed {
  final keyboard = HardwareKeyboard.instance;
  return switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => keyboard.isMetaPressed,
    _ => keyboard.isControlPressed,
  };
}

/// The label of the primary modifier for shortcut hints ("Ctrl" / "⌘").
String get primaryModifierLabel => switch (defaultTargetPlatform) {
      TargetPlatform.macOS || TargetPlatform.iOS => '⌘',
      _ => 'Ctrl',
    };

/// Both Ctrl+key and Cmd+key, so a shortcut works whichever modifier the
/// platform (or a browser on another OS) reports.
List<ShortcutActivator> primaryShortcut(LogicalKeyboardKey key) => [
      SingleActivator(key, control: true),
      SingleActivator(key, meta: true),
    ];

/// An [Action] that is disabled while the user types in a text field, so the
/// key falls through to the field instead of being swallowed.
class NotWhileTypingAction<T extends Intent> extends CallbackAction<T> {
  NotWhileTypingAction({required super.onInvoke});

  @override
  bool isEnabled(T intent) => !isTypingInTextField();

  @override
  bool consumesKey(T intent) => isEnabled(intent);
}
