/// Money: the `currency` column (exact decimal amounts in an ISO 4217
/// currency) and the formatting/arithmetic helpers shared with the budget
/// widget. Amounts are decimal strings and are summed as scaled integers —
/// never as doubles — so totals are exact to the cent.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show ColumnSummary, CurrencySummary, FieldKind, MoneyTotal, ViewContext;
import 'column_type_definition.dart';

const _scaleDigits = 6;
final BigInt _scale = BigInt.from(10).pow(_scaleDigits);
final _amountPattern = RegExp(r'^([+-])?(\d+)(?:\.(\d+))?$');

/// A decimal string as integer units of 10^-6 (rounded half away from zero), or null.
BigInt? parseMoneyUnits(String input) {
  final m = _amountPattern.firstMatch(input.trim());
  if (m == null) return null;
  final frac = '${m.group(3) ?? ''}${'0' * (_scaleDigits + 1)}'.substring(0, _scaleDigits + 1);
  var units = BigInt.parse(m.group(2)!) * _scale + BigInt.parse(frac.substring(0, _scaleDigits));
  if (int.parse(frac[_scaleDigits]) >= 5) units += BigInt.one;
  return m.group(1) == '-' ? -units : units;
}

/// Units as a plain decimal string with exactly [decimals] digits (half away from zero).
String formatMoneyUnits(BigInt units, int decimals) {
  final step = BigInt.from(10).pow(_scaleDigits - decimals);
  final negative = units.isNegative;
  var abs = units.abs();
  final rest = abs % step;
  abs -= rest;
  if (rest * BigInt.two >= step) abs += step;
  final intPart = (abs ~/ _scale).toString();
  final frac = (abs % _scale).toString().padLeft(_scaleDigits, '0').substring(0, decimals);
  final text = decimals > 0 ? '$intPart.$frac' : intPart;
  return negative && abs != BigInt.zero ? '-$text' : text;
}

/// Canonical amount (as the API stores it), or null when [input] is not a decimal number.
String? canonicalMoney(String input, int decimals) {
  final units = parseMoneyUnits(input.replaceAll(RegExp(r'[\s_]'), ''));
  return units == null ? null : formatMoneyUnits(units, decimals);
}

/// Group and decimal separators of an organisation number format
/// (`Settings → Locale`); `locale` follows the reader's language.
({String group, String decimal}) moneySeparators(String numberFormat, {String? locale}) {
  switch (numberFormat) {
    case '1,234.56':
      return (group: ',', decimal: '.');
    case '1.234,56':
      return (group: '.', decimal: ',');
    case '1 234,56':
      return (group: ' ', decimal: ',');
    case '1234.56':
      return (group: '', decimal: '.');
    default:
      final symbols = NumberFormat.decimalPattern(locale).symbols;
      return (group: symbols.GROUP_SEP, decimal: symbols.DECIMAL_SEP);
  }
}

/// The symbol of an ISO 4217 code (`$`, `€`, `Br`…), or the code itself when there is none.
String currencySymbol(String code, {String? locale}) {
  try {
    final symbol = NumberFormat.simpleCurrency(locale: locale, name: code).currencySymbol;
    return symbol.isEmpty ? code : symbol;
  } catch (_) {
    return code;
  }
}

/// "Br 1,250.00" / "ETB 1.250,00" — exact (formats the decimal string, never a double).
String formatMoney(
  String amount,
  String currency, {
  int decimals = 2,
  String display = 'symbol',
  String numberFormat = 'locale',
  String? locale,
}) {
  final units = parseMoneyUnits(amount);
  if (units == null) return amount;
  final plain = formatMoneyUnits(units, decimals);
  final negative = plain.startsWith('-');
  final digits = negative ? plain.substring(1) : plain;
  final parts = digits.split('.');
  final sep = moneySeparators(numberFormat, locale: locale);
  final intPart = parts[0];
  final grouped = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) grouped.write(sep.group);
    grouped.write(intPart[i]);
  }
  final number = parts.length > 1 ? '$grouped${sep.decimal}${parts[1]}' : grouped.toString();
  final unit = display == 'code' ? currency : currencySymbol(currency, locale: locale);
  final spaced = unit.length == 1 ? '$unit$number' : '$unit $number';
  return negative ? '-$spaced' : spaced;
}

/// Column settings of a currency column.
({String currency, int decimals, String display, String? budgetRole}) currencySettingsOf(BoardColumn column) {
  final d = column.settings['decimals'];
  return (
    currency: column.settings['currency'] as String? ?? 'USD',
    decimals: d is num && d >= 0 && d <= 6 ? d.toInt() : 2,
    display: column.settings['display'] == 'code' ? 'code' : 'symbol',
    budgetRole: column.settings['budgetRole'] as String?,
  );
}

/// Per-currency totals of [cells] — different currencies are never added.
List<MoneyTotal> moneyTotals(Iterable<Map<String, dynamic>> cells, {required String fallbackCurrency, required int decimals}) {
  final sums = <String, BigInt>{};
  for (final cell in cells) {
    final amount = cell['amount'];
    if (amount is! String) continue;
    final units = parseMoneyUnits(amount);
    if (units == null) continue;
    final currency = cell['currency'] as String? ?? fallbackCurrency;
    sums[currency] = (sums[currency] ?? BigInt.zero) + units;
  }
  final keys = sums.keys.toList()..sort();
  return [for (final c in keys) MoneyTotal(currency: c, amount: formatMoneyUnits(sums[c]!, decimals), decimals: decimals)];
}

class CurrencyColumnType extends ColumnTypeDefinition {
  const CurrencyColumnType() : super('currency');

  @override
  IconData get pickerIcon => Icons.payments_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeCurrency;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeCurrency;
  @override
  double get defaultWidth => 140;
  @override
  Widget? chip(CellChipRequest r) => currencyCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editCurrencyCell(r);
  @override
  FieldKind get fieldKind => FieldKind.number;

  /// The amount as a number for filters and sorting (the API compares the same float).
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) {
    final amount = cell?['amount'];
    return amount is String && RegExp(r'^-?\d{1,15}(\.\d{1,6})?$').hasMatch(amount) ? double.parse(amount) : null;
  }

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);

  /// Sum per currency (`settings.summary == 'none'` hides it).
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final s = currencySettingsOf(column);
    final totals = moneyTotals([for (final i in items) ?cellOf(i, column.id)], fallbackCurrency: s.currency, decimals: s.decimals);
    return totals.isEmpty ? null : CurrencySummary(totals: totals, display: s.display);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintCurrency(l10n.term.group.one, l10n.term.group.oneCap);
}
