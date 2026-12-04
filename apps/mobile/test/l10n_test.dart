import 'dart:convert';
import 'dart:io';

import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

  test('ships English, Spanish, Chinese and Amharic', () {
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

  test('app_am.arb uses exactly the placeholders app_en.arb declares', () {
    // Stricter than the family check above: gen-l10n builds one method
    // signature from app_en.arb, so Amharic may only pick among the declared
    // forms ({board} / {boardCap} print the same word in Ge'ez) and must keep
    // every non-noun placeholder (names, counts).
    final am = _arb('am');
    final problems = <String>[];
    for (final key in templateKeys) {
      final en = template[key] as String;
      final declared = ((template['@$key'] as Map<String, dynamic>?)?['placeholders'] as Map<String, dynamic>?)?.keys.toSet() ??
          _placeholders(en).difference(_icuKeywords);
      final used = _placeholders(am[key] as String).difference(_icuKeywords);
      if (!declared.containsAll(used)) problems.add('$key uses ${used.difference(declared)}');
      final required = _placeholders(en).difference(_icuKeywords).where((p) => !_nounForm.hasMatch(p));
      if (!used.containsAll(required)) problems.add('$key drops ${required.toSet().difference(used)}');
    }
    expect(problems, isEmpty);
  });

  test('Material and Cupertino ship Amharic too', () {
    const am = Locale('am');
    expect(GlobalMaterialLocalizations.delegate.isSupported(am), isTrue);
    expect(GlobalCupertinoLocalizations.delegate.isSupported(am), isTrue);
    expect(GlobalWidgetsLocalizations.delegate.isSupported(am), isTrue);
  });

  group('DfFormat in Amharic', () {
    Future<Map<String, String>> formatted(WidgetTester tester, String calendar) async {
      final settings = OrgSettings.fromJson({
        'effective': {'calendar': calendar, 'language': 'am'},
        'locale': {'calendar': calendar},
      });
      late Map<String, String> out;
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('am'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OrgScope(
          settings: settings,
          child: Builder(builder: (context) {
            final d = DateTime(2025, 9, 22, 15, 5); // Meskerem 12, 2018 EC
            out = {
              'date': DfFormat.date(context, d),
              'monthYear': DfFormat.monthYear(context, d),
              'weekday': DfFormat.weekdayShort(context, d),
              'time': DfFormat.time(context, d),
              'number': DfFormat.number(context, 12345.5, decimals: 1),
              'relative': DfFormat.relative(context, d.subtract(const Duration(minutes: 5)), now: d),
            };
            return const SizedBox.shrink();
          }),
        ),
      ));
      return out;
    }

    final ethiopic = RegExp('[ሀ-፿]');

    testWidgets('Gregorian dates use the am locale data', (tester) async {
      final f = await formatted(tester, 'gregorian');
      expect(f['date'], allOf(contains('2025'), matches(ethiopic)));
      expect(f['monthYear'], matches(ethiopic));
      expect(f['weekday'], matches(ethiopic));
      expect(f['number'], '12,345.5');
      expect(f['relative'], allOf(contains('5'), matches(ethiopic)));
    });

    testWidgets('Ethiopian calendar months are written in Ge\x27ez', (tester) async {
      final f = await formatted(tester, 'ethiopian');
      expect(f['date'], 'መስከረም 12, 2018');
      expect(f['monthYear'], contains('መስከረም'));
    });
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
    expect(supportedLocaleFor('am'), const Locale('am'));
    expect(supportedLocaleFor('am-ET'), const Locale('am'));
    expect(supportedLocaleFor('fr'), isNull);
    expect(supportedLocaleFor(null), isNull);
  });
}

/// A terminology placeholder (`board`, `itemsCap`, …).
final _nounForm = RegExp(r'^(workspace|board|group|item|subitem|update)s?(Cap)?$');

/// Words inside `{x, plural, =1{...} other{...}}` that the regex can catch.
const _icuKeywords = {'other', 'zero', 'one', 'two', 'few', 'many'};

/// `boardsCap`, `boards`, `boardCap` → `board`; other placeholders unchanged.
String _nounFamily(String placeholder) {
  final m = RegExp(r'^(workspace|board|group|item|subitem|update)s?(Cap)?$').firstMatch(placeholder);
  return m == null ? placeholder : m.group(1)!;
}
