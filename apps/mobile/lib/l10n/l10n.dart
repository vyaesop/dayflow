import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../core/calendar/calendar_prefs.dart';
import '../core/calendar/ethiopian_calendar.dart';
import 'app_localizations.dart';

export '../core/calendar/calendar_prefs.dart' show CalendarPrefs;
export 'app_localizations.dart';
export 'terminology.dart' show TermL10n;

/// Languages the app ships translations for, in picker order. The codes are
/// what `PATCH /v1/me {language}` stores.
const supportedLanguageCodes = ['en', 'es', 'zh', 'am'];

extension L10nContext on BuildContext {
  /// The strings for the active locale.
  ///
  /// Falls back to English when no [AppLocalizations] delegate is in scope
  /// (bare `MaterialApp`s in widget tests), so a missing delegate never turns
  /// into a null-check crash.
  AppLocalizations get l10n => AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));

  /// The BCP-47 tag `intl` formatters should use for the active locale.
  String get localeTag {
    final locale = Localizations.maybeLocaleOf(this);
    return locale == null ? 'en' : Intl.canonicalizedLocale(locale.toLanguageTag());
  }
}

/// The native name of a language, for pickers ("English", "Español", "中文", "አማርኛ").
String languageName(AppLocalizations l10n, String code) => switch (code) {
      'es' => l10n.languageSpanish,
      'zh' => l10n.languageChinese,
      'am' => languageNameAmharic,
      _ => l10n.languageEnglish,
    };

/// Amharic's own name, shown the same in every UI language (like "Español").
const languageNameAmharic = 'አማርኛ';

/// Resolves a stored language code ("es", "es-MX", "zh_Hans") to a supported
/// locale, or null when the app has no translation for it.
Locale? supportedLocaleFor(String? code) {
  if (code == null || code.isEmpty) return null;
  final primary = code.split(RegExp('[-_]')).first.toLowerCase();
  return supportedLanguageCodes.contains(primary) ? Locale(primary) : null;
}

// ------------------------------------------------------------------ formatting

/// Locale-aware formatters. Prefer these (or `DateFormat.<skeleton>(context.localeTag)`)
/// over hand-built patterns like `DateFormat('MMM d')`, which hard-code the
/// English field order.
abstract final class DfFormat {
  /// "Mar 4" / "4 mar" / "3月4日"; "Meskerem 12" in the Ethiopian calendar,
  /// "Meskerem 12 · Sep 22" in `both`.
  static String monthDay(BuildContext context, DateTime date) =>
      formatMonthDay(date, locale: context.localeTag, prefs: CalendarPrefs.of(context));

  /// "Mar 4, 2026" / "4 mar 2026" / "2026年3月4日"; "Meskerem 12, 2017" in the
  /// Ethiopian calendar, "Meskerem 12, 2017 · Sep 22, 2024" in `both`.
  static String date(BuildContext context, DateTime date) =>
      formatFullDate(date, locale: context.localeTag, prefs: CalendarPrefs.of(context));

  /// Month day, adding the year only when it is not the current one (the
  /// current EC year in the Ethiopian calendar).
  static String shortDate(BuildContext context, DateTime date, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final prefs = CalendarPrefs.of(context);
    final sameYear = prefs.ethiopian ? ecOfDateTime(date).year == ecOfDateTime(today).year : date.year == today.year;
    return sameYear ? monthDay(context, date) : DfFormat.date(context, date);
  }

  /// "March 2026" / "marzo de 2026" / "2026年3月"; "Meskerem 2017" (the EC
  /// month of [date]) in the Ethiopian calendar.
  static String monthYear(BuildContext context, DateTime date) {
    if (CalendarPrefs.of(context).ethiopian) {
      final ec = ecOfDateTime(date);
      return ecMonthYear(ec.year, ec.month, locale: context.localeTag);
    }
    return DateFormat.yMMMM(context.localeTag).format(date);
  }

  /// "Mon" / "lun" / "周一".
  static String weekdayShort(BuildContext context, DateTime date) => DateFormat.E(context.localeTag).format(date);

  /// "3:05 PM" / "15:05".
  static String time(BuildContext context, DateTime date) => DateFormat.jm(context.localeTag).format(date);

  /// "Mar 4, 3:05 PM" ("Meskerem 12, 3:05 PM" in the Ethiopian calendar).
  static String dateTime(BuildContext context, DateTime date) {
    if (!CalendarPrefs.of(context).ethiopian) return DateFormat.MMMd(context.localeTag).add_jm().format(date);
    return '${ecMonthDay(date, locale: context.localeTag)}, ${time(context, date)}';
  }

  /// Ethiopian clock time: "1:30 (day)" for 07:30. Optional; [time] stays the default.
  static String ethiopianTime(BuildContext context, DateTime date) {
    final t = toEthiopianTime(date.hour, date.minute);
    final l10n = context.l10n;
    return '${t.hour}:${t.minute.toString().padLeft(2, '0')} ${t.night ? l10n.ecClockNight : l10n.ecClockDay}';
  }

  /// Grouped number: "12,345.5" / "12.345,5".
  static String number(BuildContext context, num value, {int? decimals}) {
    final f = NumberFormat.decimalPattern(context.localeTag);
    if (decimals != null) {
      f
        ..minimumFractionDigits = decimals
        ..maximumFractionDigits = decimals;
    }
    return f.format(value);
  }

  /// Compact number: "1.2K" / "1,2 mil" / "1200".
  static String compact(BuildContext context, num value) => NumberFormat.compact(locale: context.localeTag).format(value);

  /// "just now" · "5 minutes ago" · "3 hours ago" · "yesterday" · "4 days ago",
  /// then a date.
  static String relative(BuildContext context, DateTime at, {DateTime? now}) {
    final l10n = context.l10n;
    final delta = (now ?? DateTime.now()).difference(at);
    if (delta.inMinutes < 1) return l10n.timeJustNow;
    if (delta.inMinutes < 60) return l10n.timeMinutesAgo(delta.inMinutes);
    if (delta.inHours < 24) return l10n.timeHoursAgo(delta.inHours);
    if (delta.inDays < 2) return l10n.timeYesterday;
    if (delta.inDays < 7) return l10n.timeDaysAgo(delta.inDays);
    return shortDate(context, at, now: now);
  }

  /// Compact variant for dense rows: "just now" · "5m" · "3h" · "yesterday" · "4d", then a date.
  static String relativeShort(BuildContext context, DateTime at, {DateTime? now}) {
    final l10n = context.l10n;
    final delta = (now ?? DateTime.now()).difference(at);
    if (delta.inMinutes < 1) return l10n.timeJustNow;
    if (delta.inMinutes < 60) return l10n.timeMinutesShort(delta.inMinutes);
    if (delta.inHours < 24) return l10n.timeHoursShort(delta.inHours);
    if (delta.inDays == 1) return l10n.timeYesterday;
    if (delta.inDays < 7) return l10n.timeDaysShort(delta.inDays);
    return shortDate(context, at, now: now);
  }
}

// ------------------------------------------------------ calendar-aware helpers

/// [DfFormat.monthDay] without a BuildContext ([prefs] defaults to [CalendarPrefs.current]).
String formatMonthDay(DateTime date, {String? locale, CalendarPrefs? prefs}) {
  final p = prefs ?? CalendarPrefs.current;
  final gc = DateFormat.MMMd(locale).format(date);
  if (!p.ethiopian) return gc;
  final ec = ecMonthDay(date, locale: locale);
  return p.both ? '$ec · $gc' : ec;
}

/// [DfFormat.date] without a BuildContext ([prefs] defaults to [CalendarPrefs.current]).
String formatFullDate(DateTime date, {String? locale, CalendarPrefs? prefs}) {
  final p = prefs ?? CalendarPrefs.current;
  final gc = DateFormat.yMMMd(locale).format(date);
  if (!p.ethiopian) return gc;
  final ec = ecFullDate(date, locale: locale);
  return p.both ? '$ec · $gc' : ec;
}

/// A compact day label for ranges and chips: "Mar 4" or "Meskerem 12" (no
/// secondary Gregorian label, to keep "from – to" short).
String formatCompactDay(DateTime date, {String? locale, CalendarPrefs? prefs}) {
  final p = prefs ?? CalendarPrefs.current;
  return p.ethiopian ? ecMonthDay(date, locale: locale) : DateFormat.MMMd(locale).format(date);
}
