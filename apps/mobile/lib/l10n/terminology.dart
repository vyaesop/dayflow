import 'package:flutter/widgets.dart';

import '../core/settings/org_settings.dart';
import 'l10n.dart';

/// One noun in the active language: lower-case forms for mid-sentence use,
/// capitalised forms for labels and sentence starts.
///
/// ```dart
/// Text(context.l10n.boardScreenNewItem(context.term.item.one))   // "New task"
/// Text(context.term.board.manyCap)                                 // "Projects"
/// ```
class TermNoun {
  const TermNoun(this.one, this.many);

  /// Singular, lower case unless the noun is an acronym ("board", "KPI").
  final String one;

  /// Plural, same casing rule.
  final String many;

  String get oneCap => _capitalize(one);
  String get manyCap => _capitalize(many);

  @override
  String toString() => oneCap;
}

/// The organisation's nouns for the active language: its terminology
/// overrides on top of the l10n defaults (`termBoard`, `termBoards`, …).
class Terms {
  const Terms({
    required this.workspace,
    required this.board,
    required this.group,
    required this.item,
    required this.subitem,
    required this.update,
  });

  final TermNoun workspace;
  final TermNoun board;
  final TermNoun group;
  final TermNoun item;
  final TermNoun subitem;
  final TermNoun update;

  /// Defaults from [l10n], overridden by [overrides] (noun → forms) for this language.
  factory Terms.resolve(AppLocalizations l10n, String languageCode, Map<String, ({String? singular, String? plural})>? overrides) {
    TermNoun noun(String key, String one, String many) {
      final o = overrides?[key];
      final singular = _clean(o?.singular);
      final plural = _clean(o?.plural);
      if (singular == null && plural == null) return TermNoun(one, many);
      final s = singular != null ? _lowerFirst(singular) : one;
      final p = plural != null ? _lowerFirst(plural) : (singular != null ? _pluralize(s, languageCode) : many);
      return TermNoun(s, p);
    }

    return Terms(
      workspace: noun('workspace', l10n.termWorkspace, l10n.termWorkspaces),
      board: noun('board', l10n.termBoard, l10n.termBoards),
      group: noun('group', l10n.termGroup, l10n.termGroups),
      item: noun('item', l10n.termItem, l10n.termItems),
      subitem: noun('subitem', l10n.termSubitem, l10n.termSubitems),
      update: noun('update', l10n.termUpdate, l10n.termUpdates),
    );
  }

  TermNoun byKey(String key) => switch (key) {
        'workspace' => workspace,
        'board' => board,
        'group' => group,
        'item' => item,
        'subitem' => subitem,
        _ => update,
      };
}

/// Puts the organisation settings (branding, terminology, feature flags) in
/// scope for [context.term], [context.org] and [context.featureOn]. Placed
/// above the router by `DayflowApp`; without it everything falls back to
/// defaults, so bare `MaterialApp`s in tests keep working.
class OrgScope extends InheritedWidget {
  const OrgScope({super.key, required this.settings, required super.child});

  final OrgSettings settings;

  /// The organisation settings of the running app, for code that has an
  /// [AppLocalizations] but no [BuildContext] (`l10n.term`). Set by
  /// `DayflowApp` next to `CalendarPrefs.current`; defaults until then.
  static OrgSettings current = OrgSettings.defaults;

  static OrgSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OrgScope>()?.settings ?? OrgSettings.defaults;

  @override
  bool updateShouldNotify(OrgScope oldWidget) => !identical(settings, oldWidget.settings);
}

extension TermContext on BuildContext {
  /// The organisation's nouns in the active language.
  Terms get term {
    final languageCode = Localizations.maybeLocaleOf(this)?.languageCode ?? 'en';
    return Terms.resolve(l10n, languageCode, OrgScope.of(this).terminology[languageCode]);
  }

  /// The organisation settings in scope (defaults when none).
  OrgSettings get org => OrgScope.of(this);

  /// Whether the organisation has [feature] switched on.
  bool featureOn(OrgFeature feature) => OrgScope.of(this).enabled(feature);
}

extension TermL10n on AppLocalizations {
  /// The organisation's nouns in this language, from [OrgScope.current] — for
  /// helpers that receive an [AppLocalizations] rather than a context
  /// (activity text, API error messages). Widgets use `context.term`.
  Terms get term => Terms.resolve(this, localeName, OrgScope.current.terminology[localeName]);
}

String? _clean(String? s) {
  final t = s?.trim();
  return t == null || t.isEmpty ? null : t;
}

String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Project" → "project", but "KPI" and "OKRs" stay as they are.
String _lowerFirst(String s) {
  if (s.length > 1 && s[1].toUpperCase() == s[1] && s[1].toLowerCase() != s[1]) return s;
  return s[0].toLowerCase() + s.substring(1);
}

/// Best-effort plural when an organisation gave only the singular.
String _pluralize(String s, String languageCode) {
  if (languageCode == 'en') {
    if (RegExp(r'[^aeiou]y$').hasMatch(s)) return '${s.substring(0, s.length - 1)}ies';
    if (RegExp(r'(s|x|z|ch|sh)$').hasMatch(s)) return '${s}es';
    return '${s}s';
  }
  if (languageCode == 'es') return RegExp(r'[aeiouáéó]$').hasMatch(s) ? '${s}s' : '${s}es';
  return s; // zh, am: no inflection worth guessing
}
