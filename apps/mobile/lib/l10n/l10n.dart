import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Languages the app ships translations for, in picker order. The codes are
/// what `PATCH /v1/me {language}` stores.
const supportedLanguageCodes = ['en', 'es', 'zh'];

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

/// The native name of a language, for pickers ("English", "Español", "中文").
String languageName(AppLocalizations l10n, String code) => switch (code) {
      'es' => l10n.languageSpanish,
      'zh' => l10n.languageChinese,
      _ => l10n.languageEnglish,
    };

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
  /// "Mar 4" / "4 mar" / "3月4日".
  static String monthDay(BuildContext context, DateTime date) => DateFormat.MMMd(context.localeTag).format(date);

  /// "Mar 4, 2026" / "4 mar 2026" / "2026年3月4日".
  static String date(BuildContext context, DateTime date) => DateFormat.yMMMd(context.localeTag).format(date);

  /// Month day, adding the year only when it is not the current one.
  static String shortDate(BuildContext context, DateTime date, {DateTime? now}) {
    final today = now ?? DateTime.now();
    return date.year == today.year ? monthDay(context, date) : DfFormat.date(context, date);
  }

  /// "March 2026" / "marzo de 2026" / "2026年3月".
  static String monthYear(BuildContext context, DateTime date) => DateFormat.yMMMM(context.localeTag).format(date);

  /// "Mon" / "lun" / "周一".
  static String weekdayShort(BuildContext context, DateTime date) => DateFormat.E(context.localeTag).format(date);

  /// "3:05 PM" / "15:05".
  static String time(BuildContext context, DateTime date) => DateFormat.jm(context.localeTag).format(date);

  /// "Mar 4, 3:05 PM".
  static String dateTime(BuildContext context, DateTime date) =>
      DateFormat.MMMd(context.localeTag).add_jm().format(date);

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
