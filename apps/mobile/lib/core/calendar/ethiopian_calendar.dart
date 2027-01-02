/// Ethiopian (Ge'ez) calendar arithmetic — the Dart twin of
/// `apps/api/src/common/ethiopian-calendar.ts`. Both are checked against
/// `packages/contracts/calendar/ethiopian-vectors.json`.
///
/// Conventions (docs/api/ethiopian-calendar.md):
///  * Amete Mihret era; Meskerem 1, 1 EC = Julian Day Number 1724221.
///  * 12 months of 30 days, then Pagume (month 13) with 5 days, or 6 when
///    `(year + 1) % 4 == 0`.
///  * Dates are stored Gregorian (`YYYY-MM-DD`); conversion happens only for
///    display, input and calendar-aware computations.
///  * Ethiopian fiscal year (EFY): Hamle 1 – Sene 30, numbered by the EC year
///    it ends in ("2017 EFY" = 8 Jul 2024 – 7 Jul 2025). Quarters: Q1
///    Hamle–Meskerem (incl. Pagume), Q2 Tikimt–Tahsas, Q3 Tir–Megabit,
///    Q4 Miyazia–Sene.
///  * EC calendar quarters: Q1 Meskerem–Hidar, Q2 Tahsas–Yekatit,
///    Q3 Megabit–Ginbot, Q4 Sene–Pagume.
library;

/// A Gregorian or Ethiopian y/m/d triple (no time zone).
class CalDate {
  const CalDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  @override
  bool operator ==(Object other) => other is CalDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-$month-$day';
}

/// An inclusive range of Julian Day Numbers.
class JdnRange {
  const JdnRange(this.from, this.to);
  final int from;
  final int to;

  ({String from, String to}) get iso => (from: jdnToIso(from), to: jdnToIso(to));
}

class EcMonthName {
  const EcMonthName(this.translit, this.geez, this.english, this.short);
  final String translit;
  final String geez;
  final String english;
  final String short;
}

const ecEpochJdn = 1724221;

const ecMonths = [
  EcMonthName('Meskerem', 'መስከረም', 'September', 'Mes'),
  EcMonthName('Tikimt', 'ጥቅምት', 'October', 'Tik'),
  EcMonthName('Hidar', 'ኅዳር', 'November', 'Hid'),
  EcMonthName('Tahsas', 'ታኅሣሥ', 'December', 'Tah'),
  EcMonthName('Tir', 'ጥር', 'January', 'Tir'),
  EcMonthName('Yekatit', 'የካቲት', 'February', 'Yek'),
  EcMonthName('Megabit', 'መጋቢት', 'March', 'Meg'),
  EcMonthName('Miyazia', 'ሚያዝያ', 'April', 'Miy'),
  EcMonthName('Ginbot', 'ግንቦት', 'May', 'Gin'),
  EcMonthName('Sene', 'ሰኔ', 'June', 'Sen'),
  EcMonthName('Hamle', 'ሐምሌ', 'July', 'Ham'),
  EcMonthName('Nehase', 'ነሐሴ', 'August', 'Neh'),
  EcMonthName('Pagume', 'ጳጉሜን', 'Pagume', 'Pag'),
];

/// Sunday-first weekday names: (transliteration, Ge'ez).
const ecWeekdays = [
  ('Ehud', 'እሑድ'),
  ('Segno', 'ሰኞ'),
  ('Maksegno', 'ማክሰኞ'),
  ('Rob', 'ረቡዕ'),
  ('Hamus', 'ሐሙስ'),
  ('Arb', 'ዓርብ'),
  ('Kidame', 'ቅዳሜ'),
];

int _floorDiv(int a, int b) => (a / b).floor();

// ------------------------------------------------------------ Gregorian ↔ JDN

int gcToJdn(CalDate gc) {
  final a = _floorDiv(14 - gc.month, 12);
  final y = gc.year + 4800 - a;
  final m = gc.month + 12 * a - 3;
  return gc.day + _floorDiv(153 * m + 2, 5) + 365 * y + _floorDiv(y, 4) - _floorDiv(y, 100) + _floorDiv(y, 400) - 32045;
}

CalDate jdnToGc(int jdn) {
  final a = jdn + 32044;
  final b = _floorDiv(4 * a + 3, 146097);
  final c = a - _floorDiv(146097 * b, 4);
  final d = _floorDiv(4 * c + 3, 1461);
  final e = c - _floorDiv(1461 * d, 4);
  final m = _floorDiv(5 * e + 2, 153);
  return CalDate(100 * b + d - 4800 + _floorDiv(m, 10), m + 3 - 12 * _floorDiv(m, 10), e - _floorDiv(153 * m + 2, 5) + 1);
}

// ------------------------------------------------------------- Ethiopian ↔ JDN

bool isEcLeapYear(int year) => (year + 1) % 4 == 0;

int ecDaysInMonth(int year, int month) => month < 13 ? 30 : (isEcLeapYear(year) ? 6 : 5);

bool isValidEcDate(CalDate ec) => ec.month >= 1 && ec.month <= 13 && ec.day >= 1 && ec.day <= ecDaysInMonth(ec.year, ec.month);

int ecToJdn(CalDate ec) => ecEpochJdn + 365 * (ec.year - 1) + _floorDiv(ec.year, 4) + 30 * (ec.month - 1) + ec.day - 1;

CalDate jdnToEc(int jdn) {
  var year = _floorDiv(4 * (jdn - ecEpochJdn) + 1463, 1461);
  while (ecToJdn(CalDate(year + 1, 1, 1)) <= jdn) {
    year++;
  }
  while (ecToJdn(CalDate(year, 1, 1)) > jdn) {
    year--;
  }
  final doy = jdn - ecToJdn(CalDate(year, 1, 1));
  return CalDate(year, doy ~/ 30 + 1, doy % 30 + 1);
}

CalDate gcToEc(CalDate gc) => jdnToEc(gcToJdn(gc));
CalDate ecToGc(CalDate ec) => jdnToGc(ecToJdn(ec));

// --------------------------------------------------------------- ISO helpers

final _iso = RegExp(r'^(\d{4,})-(\d{2})-(\d{2})');

CalDate? parseIsoDay(String iso) {
  final m = _iso.firstMatch(iso);
  if (m == null) return null;
  return CalDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

String formatIsoDay(CalDate gc) =>
    '${gc.year.toString().padLeft(4, '0')}-${gc.month.toString().padLeft(2, '0')}-${gc.day.toString().padLeft(2, '0')}';

int? isoToJdn(String iso) {
  final gc = parseIsoDay(iso);
  return gc == null ? null : gcToJdn(gc);
}

String jdnToIso(int jdn) => formatIsoDay(jdnToGc(jdn));

/// The calendar day of a [DateTime] (its own y/m/d fields; no zone shift).
int dateTimeToJdn(DateTime d) => gcToJdn(CalDate(d.year, d.month, d.day));

/// A local-midnight [DateTime] for a JDN.
DateTime jdnToDateTime(int jdn) {
  final gc = jdnToGc(jdn);
  return DateTime(gc.year, gc.month, gc.day);
}

CalDate ecOfDateTime(DateTime d) => jdnToEc(dateTimeToJdn(d));

/// 0 = Sunday … 6 = Saturday.
int weekdayOfJdn(int jdn) => ((jdn + 1) % 7 + 7) % 7;

// ----------------------------------------------------------------- formatting

String ecMonthName(int month, {bool geez = false, bool short = false}) {
  if (month < 1 || month > 13) throw RangeError.range(month, 1, 13, 'month');
  final m = ecMonths[month - 1];
  return geez ? m.geez : (short ? m.short : m.translit);
}

/// "Meskerem 12, 2017".
String formatEc(CalDate ec, {bool geez = false}) => '${ecMonthName(ec.month, geez: geez)} ${ec.day}, ${ec.year}';

// ------------------------------------------------------------------- periods

const _weekStartDay = {'sunday': 0, 'monday': 1, 'saturday': 6};

JdnRange weekRange(int jdn, [String weekStart = 'monday']) {
  final offset = (weekdayOfJdn(jdn) - (_weekStartDay[weekStart] ?? 1) + 7) % 7;
  return JdnRange(jdn - offset, jdn - offset + 6);
}

/// The EC month containing [jdn], shifted by [delta] months (Pagume counts).
JdnRange ecMonthRange(int jdn, [int delta = 0]) {
  final ec = jdnToEc(jdn);
  final index = ec.year * 13 + (ec.month - 1) + delta;
  final year = _floorDiv(index, 13);
  final month = index - year * 13 + 1;
  final from = ecToJdn(CalDate(year, month, 1));
  return JdnRange(from, from + ecDaysInMonth(year, month) - 1);
}

int ecQuarterOfMonth(int month) => month >= 10 ? 4 : (month + 2) ~/ 3;

const _ecQuarterMonths = {1: (1, 3), 2: (4, 6), 3: (7, 9), 4: (10, 13)};

JdnRange ecQuarterRange(int jdn, [int delta = 0]) {
  final ec = jdnToEc(jdn);
  final index = ec.year * 4 + ecQuarterOfMonth(ec.month) - 1 + delta;
  final year = _floorDiv(index, 4);
  final (first, last) = _ecQuarterMonths[index - year * 4 + 1]!;
  return JdnRange(ecToJdn(CalDate(year, first, 1)), ecToJdn(CalDate(year, last, ecDaysInMonth(year, last))));
}

JdnRange ecYearRange(int jdn, [int delta = 0]) {
  final year = jdnToEc(jdn).year + delta;
  return JdnRange(ecToJdn(CalDate(year, 1, 1)), ecToJdn(CalDate(year + 1, 1, 1)) - 1);
}

// ------------------------------------------------------------ fiscal year

int efyOfEc(CalDate ec) => ec.month >= 11 ? ec.year + 1 : ec.year;

int efyOfJdn(int jdn) => efyOfEc(jdnToEc(jdn));

int efyQuarterOfMonth(int month) {
  if (month >= 11 || month == 1) return 1;
  if (month <= 4) return 2;
  if (month <= 7) return 3;
  return 4;
}

JdnRange efyRange(int efy) => JdnRange(ecToJdn(CalDate(efy - 1, 11, 1)), ecToJdn(CalDate(efy, 10, 30)));

const _efyQuarterSpan = {1: (-1, 11, 0, 1), 2: (0, 2, 0, 4), 3: (0, 5, 0, 7), 4: (0, 8, 0, 10)};

JdnRange efyQuarterRange(int efy, int quarter) {
  final (yo, first, yo2, last) = _efyQuarterSpan[quarter]!;
  return JdnRange(ecToJdn(CalDate(efy + yo, first, 1)), ecToJdn(CalDate(efy + yo2, last, 30)));
}

JdnRange efyQuarterRangeOf(int jdn, [int delta = 0]) {
  final ec = jdnToEc(jdn);
  final index = efyOfEc(ec) * 4 + efyQuarterOfMonth(ec.month) - 1 + delta;
  final efy = _floorDiv(index, 4);
  return efyQuarterRange(efy, index - efy * 4 + 1);
}

// ------------------------------------------------------------ Ethiopian clock

/// Ethiopian clock time: hour 1–12 counted from 06:00 (`day`) / 18:00 (`night`).
({int hour, int minute, bool night}) toEthiopianTime(int hour24, int minute) {
  final h = (hour24 % 24 + 24) % 24;
  final shifted = (h + 18) % 12;
  return (hour: shifted == 0 ? 12 : shifted, minute: minute, night: h < 6 || h >= 18);
}

({int hour, int minute}) fromEthiopianTime(int hour, int minute, {required bool night}) {
  final base = hour % 12 + 6;
  return (hour: night ? (base + 12) % 24 : base, minute: minute);
}
