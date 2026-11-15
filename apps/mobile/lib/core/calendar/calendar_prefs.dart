import 'package:flutter/widgets.dart';

import '../../l10n/terminology.dart';
import '../settings/org_settings.dart';
import 'ethiopian_calendar.dart';

/// How the signed-in user sees dates: the effective `calendar`
/// (`calendarDisplay` override, else the organisation's) and week start.
///
/// * `gregorian` — Gregorian only.
/// * `ethiopian` — Ethiopian only.
/// * `both` — Ethiopian first with the Gregorian date as a secondary label
///   ("Meskerem 12, 2017 · Sep 22, 2024").
///
/// Dates are stored Gregorian whatever the mode; this only changes display,
/// pickers and date presets.
@immutable
class CalendarPrefs {
  const CalendarPrefs({this.display = 'gregorian', this.weekStart = 'monday'});

  final String display;
  final String weekStart;

  /// EC is the primary calendar (`ethiopian` or `both`).
  bool get ethiopian => display == 'ethiopian' || display == 'both';

  /// Show the Gregorian date as a secondary label.
  bool get both => display == 'both';

  /// The calendar date presets resolve in.
  String get presetCalendar => ethiopian ? 'ethiopian' : 'gregorian';

  /// [DateTime.monday] / [DateTime.sunday] / [DateTime.saturday].
  int get firstWeekday => switch (weekStart) {
        'sunday' => DateTime.sunday,
        'saturday' => DateTime.saturday,
        _ => DateTime.monday,
      };

  /// What context-less formatters use; the app keeps it in sync with the
  /// settings (like `Intl.defaultLocale`).
  static CalendarPrefs current = const CalendarPrefs();

  static CalendarPrefs fromSettings(OrgSettings settings) =>
      CalendarPrefs(display: settings.effective.calendar, weekStart: settings.effective.weekStart);

  /// The prefs of the [OrgScope] above [context], else [current].
  static CalendarPrefs of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OrgScope>();
    return scope == null ? current : fromSettings(scope.settings);
  }

  @override
  bool operator ==(Object other) => other is CalendarPrefs && other.display == display && other.weekStart == weekStart;

  @override
  int get hashCode => Object.hash(display, weekStart);
}

/// Month names in Ge'ez script for Amharic, else the transliteration.
bool useGeez(String? localeTag) => localeTag != null && localeTag.toLowerCase().startsWith('am');

/// "Meskerem 12" (EC month and day of [date]'s calendar day).
String ecMonthDay(DateTime date, {String? locale}) {
  final ec = ecOfDateTime(date);
  return '${ecMonthName(ec.month, geez: useGeez(locale))} ${ec.day}';
}

/// "Meskerem 12, 2017".
String ecFullDate(DateTime date, {String? locale}) => formatEc(ecOfDateTime(date), geez: useGeez(locale));

/// "Meskerem 2017".
String ecMonthYear(int year, int month, {String? locale}) => '${ecMonthName(month, geez: useGeez(locale))} $year';
