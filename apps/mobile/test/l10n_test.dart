import 'dart:convert';
import 'dart:io';

import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, dynamic>;

Set<String> _messageKeys(Map<String, dynamic> arb) => arb.keys.where((k) => !k.startsWith('@')).toSet();

/// Placeholder names used in an ICU message ("{count}", "{name}", plural
/// selectors) — a translation that drops or renames one would not compile into
/// the same API, or would silently lose data.
Set<String> _placeholders(String message) =>
    RegExp(r'\{(\w+)[,}]').allMatches(message).map((m) => m.group(1)!).toSet();

void main() {
  final template = _arb('en');
  final templateKeys = _messageKeys(template);
  final arbFiles = Directory('lib/l10n')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.arb'))
      .map((f) => RegExp(r'app_(\w+)\.arb$').firstMatch(f.path)!.group(1)!)
      .toList();

  test('ships English, Spanish and Chinese', () {
    expect(arbFiles.toSet(), containsAll(supportedLanguageCodes));
    expect(AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(), supportedLanguageCodes.toSet());
  });

  for (final locale in arbFiles.where((l) => l != 'en')) {
    test('app_$locale.arb has exactly the keys of app_en.arb', () {
      final keys = _messageKeys(_arb(locale));
      expect(templateKeys.difference(keys), isEmpty, reason: 'missing in app_$locale.arb');
      expect(keys.difference(templateKeys), isEmpty, reason: 'not in app_en.arb');
    });

    test('app_$locale.arb keeps every placeholder', () {
      final arb = _arb(locale);
      final mismatched = <String>[];
      for (final key in templateKeys) {
        final en = template[key];
        final other = arb[key];
        if (en is! String || other is! String) continue;
        // Terminology nouns may take another form per language ("{boardCap} name" /
        // "Nombre del {board}"): any form of the same noun counts.
        if (!_placeholders(other).map(_nounFamily).toSet().containsAll(
            _placeholders(en).where((p) => !_icuKeywords.contains(p)).map(_nounFamily))) {
          mismatched.add(key);
        }
      }
      expect(mismatched, isEmpty);
    });
  }

  test('every placeholder in app_en.arb is declared', () {
    final undeclared = <String>[];
    for (final key in templateKeys) {
      final message = template[key] as String;
      final used = _placeholders(message).where((p) => !_icuKeywords.contains(p));
      if (used.isEmpty) continue;
      final meta = template['@$key'] as Map<String, dynamic>?;
      final declared = (meta?['placeholders'] as Map<String, dynamic>?)?.keys.toSet() ?? const <String>{};
      if (!declared.containsAll(used)) undeclared.add(key);
    }
    expect(undeclared, isEmpty);
  });

  test('every supported locale resolves and formats plurals', () {
    for (final code in supportedLanguageCodes) {
      final l10n = lookupAppLocalizations(Locale(code));
      expect(l10n.timeMinutesAgo(5), contains('5'));
      expect(l10n.navHome, isNotEmpty);
    }
  });

  testWidgets('context.l10n falls back to English without a delegate', (tester) async {
    late String label;
    await tester.pumpWidget(Builder(builder: (context) {
      label = context.l10n.navHome;
      return const SizedBox.shrink();
    }));
    expect(label, 'Home');
  });

  test('stored language codes map onto supported locales', () {
    expect(supportedLocaleFor('es'), const Locale('es'));
    expect(supportedLocaleFor('zh-Hans'), const Locale('zh'));
    expect(supportedLocaleFor('fr'), isNull);
    expect(supportedLocaleFor(null), isNull);
  });
}

/// Words inside `{x, plural, =1{...} other{...}}` that the regex can catch.
const _icuKeywords = {'other', 'zero', 'one', 'two', 'few', 'many'};

/// `boardsCap`, `boards`, `boardCap` → `board`; other placeholders unchanged.
String _nounFamily(String placeholder) {
  final m = RegExp(r'^(workspace|board|group|item|subitem|update)s?(Cap)?$').firstMatch(placeholder);
  return m == null ? placeholder : m.group(1)!;
}
