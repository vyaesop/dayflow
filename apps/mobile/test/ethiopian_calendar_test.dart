import 'dart:convert';
import 'dart:io';

import 'package:dayflow/core/calendar/calendar_prefs.dart';
import 'package:dayflow/core/calendar/ethiopian_calendar.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/features/board/cell_editors.dart' show formatTimelineLabel;
import 'package:dayflow/features/board/view_engine.dart' show resolveDateRange;
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:dayflow/ui/widgets/df_date_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The vectors shared with the API's test suite (generated independently
/// from the Julian calendar by packages/contracts/calendar/generate-vectors.py).
List<Map<String, dynamic>> _vectors() {
  final file = File('../../packages/contracts/calendar/ethiopian-vectors.json');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return (json['vectors'] as List).cast<Map<String, dynamic>>();
}

({String from, String to}) _r(JdnRange r) => r.iso;
int _j(String iso) => isoToJdn(iso)!;

OrgSettings _settings(String calendar, {String weekStart = 'monday'}) => OrgSettings(
      effective: OrgLocale(calendar: calendar, weekStart: weekStart),
      locale: OrgLocale(calendar: calendar, weekStart: weekStart),
    );

Widget _app(OrgSettings settings, Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: OrgScope(settings: settings, child: Scaffold(body: child)),
    );

void main() {
  group('shared vectors', () {
    final vectors = _vectors();

    test('at least 200 vectors spanning 1900–2100', () {
      expect(vectors.length, greaterThanOrEqualTo(200));
      expect((vectors.first['gc'] as String).startsWith('1900'), isTrue);
      expect((vectors.last['gc'] as String).startsWith('2100'), isTrue);
    });

    test('every vector converts both ways with weekday, leap, month length and EFY', () {
      for (final v in vectors) {
        final gc = v['gc'] as String;
        final ec = (v['ec'] as List).cast<int>();
        final expected = CalDate(ec[0], ec[1], ec[2]);
        expect(jdnToEc(_j(gc)), expected, reason: gc);
        expect(jdnToIso(ecToJdn(expected)), gc, reason: gc);
        expect(weekdayOfJdn(_j(gc)), v['weekday'], reason: gc);
        expect(isEcLeapYear(ec[0]), v['ecLeap'], reason: gc);
        expect(ecDaysInMonth(ec[0], ec[1]), v['daysInMonth'], reason: gc);
        expect(efyOfJdn(_j(gc)), v['efy'], reason: gc);
        expect(efyQuarterOfMonth(ec[1]), v['efyQuarter'], reason: gc);
      }
    });
  });

  group('periods (mirror the API spec)', () {
    test('Pagume is its own month', () {
      expect(_r(ecMonthRange(_j('2023-09-08'))), (from: '2023-09-06', to: '2023-09-11'));
      expect(_r(ecMonthRange(_j('2024-09-08'))), (from: '2024-09-06', to: '2024-09-10'));
      expect(_r(ecMonthRange(_j('2024-09-08'), 1)), (from: '2024-09-11', to: '2024-10-10'));
    });

    test('EFY and its quarters', () {
      expect(_r(efyRange(2017)), (from: '2024-07-08', to: '2025-07-07'));
      expect(_r(efyQuarterRange(2016, 1)), (from: '2023-07-08', to: '2023-10-11'));
      expect(_r(efyQuarterRangeOf(_j('2024-07-07'), 1)), (from: '2024-07-08', to: '2024-10-10'));
    });

    test('Ethiopian clock', () {
      expect(toEthiopianTime(7, 30), (hour: 1, minute: 30, night: false));
      expect(toEthiopianTime(18, 0), (hour: 12, minute: 0, night: true));
      for (var h = 0; h < 24; h++) {
        final t = toEthiopianTime(h, 5);
        expect(fromEthiopianTime(t.hour, t.minute, night: t.night), (hour: h, minute: 5));
      }
    });
  });

  group('resolveDateRange in the Ethiopian calendar', () {
    final saturday = DateTime(2026, 9, 12); // Meskerem 2, 2019

    test('EC months, quarters and years', () {
      expect(resolveDateRange('this_month', saturday, calendar: 'ethiopian'), (from: '2026-09-11', to: '2026-10-10'));
      expect(resolveDateRange('last_month', saturday, calendar: 'ethiopian'), (from: '2026-09-06', to: '2026-09-10'));
      expect(resolveDateRange('last_quarter', saturday, calendar: 'ethiopian'), (from: '2026-06-08', to: '2026-09-10'));
      expect(resolveDateRange('this_year', saturday, calendar: 'ethiopian'), (from: '2026-09-11', to: '2027-09-11'));
      expect(resolveDateRange('this_month', DateTime(2027, 9, 11), calendar: 'ethiopian'), (from: '2027-09-06', to: '2027-09-11'));
    });

    test('Gregorian quarters/years and EFY presets', () {
      expect(resolveDateRange('this_quarter', saturday), (from: '2026-07-01', to: '2026-09-30'));
      expect(resolveDateRange('next_year', saturday), (from: '2027-01-01', to: '2027-12-31'));
      expect(resolveDateRange('this_efy', saturday), (from: '2026-07-08', to: '2027-07-07'));
      expect(resolveDateRange('next_efy_quarter', saturday), (from: '2026-10-11', to: '2027-01-08'));
      expect(resolveDateRange('this_week', saturday, weekStart: 'saturday'), (from: '2026-09-12', to: '2026-09-18'));
    });
  });

  group('formatter', () {
    tearDown(() => CalendarPrefs.current = const CalendarPrefs());

    testWidgets('DfFormat honours gregorian / ethiopian / both', (tester) async {
      final day = DateTime(2024, 9, 22);
      final seen = <String, List<String>>{};
      for (final calendar in ['gregorian', 'ethiopian', 'both']) {
        await tester.pumpWidget(_app(
          _settings(calendar),
          Builder(builder: (context) {
            seen[calendar] = [
              DfFormat.date(context, day),
              DfFormat.monthDay(context, day),
              DfFormat.shortDate(context, day, now: DateTime(2024, 10, 1)),
              DfFormat.monthYear(context, day),
            ];
            return const SizedBox();
          }),
        ));
      }
      expect(seen['gregorian'], ['Sep 22, 2024', 'Sep 22', 'Sep 22', 'September 2024']);
      expect(seen['ethiopian'], ['Meskerem 12, 2017', 'Meskerem 12', 'Meskerem 12', 'Meskerem 2017']);
      expect(seen['both'], ['Meskerem 12, 2017 · Sep 22, 2024', 'Meskerem 12 · Sep 22', 'Meskerem 12 · Sep 22', 'Meskerem 2017']);
    });

    testWidgets('shortDate adds the EC year across Enkutatash', (tester) async {
      late String label;
      await tester.pumpWidget(_app(
        _settings('ethiopian'),
        Builder(builder: (context) {
          // Pagume 5, 2016 seen from Meskerem 1, 2017: a different EC year.
          label = DfFormat.shortDate(context, DateTime(2024, 9, 10), now: DateTime(2024, 9, 11));
          return const SizedBox();
        }),
      ));
      expect(label, 'Pagume 5, 2016');
    });

    test('context-less helpers follow CalendarPrefs.current', () {
      expect(formatTimelineLabel('2025-01-07', '2025-01-19', locale: 'en'), 'Jan 7 – Jan 19');
      CalendarPrefs.current = const CalendarPrefs(display: 'ethiopian');
      expect(formatTimelineLabel('2025-01-07', '2025-01-19', locale: 'en'), 'Tahsas 29 – Tir 11');
      expect(ecFullDate(DateTime(2023, 9, 11), locale: 'am'), 'ጳጉሜን 6, 2015');
    });
  });

  group('Ethiopian date picker', () {
    Future<DateTime?> pick(WidgetTester tester, Future<void> Function() interact) async {
      DateTime? result;
      var done = false;
      await tester.pumpWidget(_app(
        _settings('both'),
        EthiopianDatePicker(
          initialDate: DateTime(2023, 9, 1), // Nehase 26, 2015
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          onDone: (d) {
            result = d;
            done = true;
          },
        ),
      ));
      await interact();
      await tester.tap(find.byKey(const Key('ec-picker-ok')));
      await tester.pump();
      expect(done, isTrue);
      return result;
    }

    testWidgets('shows the EC selection with the Gregorian hint and navigates into a 6-day Pagume', (tester) async {
      final picked = await pick(tester, () async {
        expect(find.text('Nehase 26, 2015'), findsOneWidget);
        expect(find.text('Gregorian: Sep 1, 2023'), findsOneWidget);
        await tester.tap(find.byKey(const Key('ec-picker-next')));
        await tester.pump();
        expect(find.text('Pagume 2015'), findsOneWidget);
        expect(find.byKey(const Key('ec-day-6')), findsOneWidget); // leap Pagume
        expect(find.byKey(const Key('ec-day-7')), findsNothing);
        await tester.tap(find.byKey(const Key('ec-day-6')));
        await tester.pump();
        expect(find.text('Pagume 6, 2015'), findsOneWidget);
      });
      expect(picked, DateTime(2023, 9, 11));
    });

    testWidgets('the 13-month grid jumps to a month; a common-year Pagume has 5 days', (tester) async {
      final picked = await pick(tester, () async {
        await tester.tap(find.byKey(const Key('ec-picker-title')));
        await tester.pump();
        expect(find.byKey(const Key('ec-month-13')), findsOneWidget);
        await tester.tap(find.byKey(const Key('ec-picker-next'))); // year 2016
        await tester.pump();
        await tester.tap(find.byKey(const Key('ec-month-13')));
        await tester.pump();
        expect(find.text('Pagume 2016'), findsOneWidget);
        expect(find.byKey(const Key('ec-day-5')), findsOneWidget);
        expect(find.byKey(const Key('ec-day-6')), findsNothing);
        await tester.tap(find.byKey(const Key('ec-day-5')));
        await tester.pump();
      });
      expect(picked, DateTime(2024, 9, 10));
    });

    Widget opener(OrgSettings settings) => _app(
          settings,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDfDatePicker(
                context: context,
                initialDate: DateTime(2024, 9, 22),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              ),
              child: const Text('open'),
            ),
          ),
        );

    testWidgets('showDfDatePicker keeps the Material picker for Gregorian users', (tester) async {
      await tester.pumpWidget(opener(_settings('gregorian')));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.byType(EthiopianDatePicker), findsNothing);
    });

    testWidgets('showDfDatePicker opens the EC picker for Ethiopian users', (tester) async {
      await tester.pumpWidget(opener(_settings('ethiopian', weekStart: 'sunday')));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(EthiopianDatePicker), findsOneWidget);
      expect(find.text('Meskerem 2017'), findsOneWidget);
      expect(find.byKey(const Key('ec-picker-gregorian')), findsNothing); // ethiopian only: no GC hint
    });
  });
}
