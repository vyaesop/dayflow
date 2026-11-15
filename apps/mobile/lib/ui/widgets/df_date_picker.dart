import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/calendar/calendar_prefs.dart';
import '../../core/calendar/ethiopian_calendar.dart';
import '../../l10n/l10n.dart';

/// Picks a day in the user's calendar: the Material picker for Gregorian
/// users, [EthiopianDatePicker] when the effective calendar is `ethiopian`
/// or `both`. Always returns a Gregorian local-midnight [DateTime] — storage
/// stays Gregorian.
Future<DateTime?> showDfDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  final prefs = CalendarPrefs.of(context);
  if (!prefs.ethiopian) {
    return showDatePicker(context: context, initialDate: initialDate, firstDate: firstDate, lastDate: lastDate, helpText: helpText);
  }
  return showDialog<DateTime>(
    context: context,
    builder: (context) => Dialog(
      child: EthiopianDatePicker(
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
        helpText: helpText,
        weekStart: prefs.weekStart,
        showGregorian: prefs.both,
        onDone: (picked) => Navigator.pop(context, picked),
      ),
    ),
  );
}

/// An Ethiopian-calendar day picker: a day grid per EC month (Pagume shows
/// its 5 or 6 days) and a 13-month grid per EC year (tap the title).
class EthiopianDatePicker extends StatefulWidget {
  const EthiopianDatePicker({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.onDone,
    this.helpText,
    this.weekStart = 'monday',
    this.showGregorian = true,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? helpText;
  final String weekStart;
  final bool showGregorian;

  /// Called with the chosen day, or null on cancel.
  final ValueChanged<DateTime?> onDone;

  @override
  State<EthiopianDatePicker> createState() => _EthiopianDatePickerState();
}

class _EthiopianDatePickerState extends State<EthiopianDatePicker> {
  late int _selected = dateTimeToJdn(widget.initialDate);
  late CalDate _shown = jdnToEc(_selected); // year/month in view (day ignored)
  bool _monthGrid = false;

  int get _first => dateTimeToJdn(widget.firstDate);
  int get _last => dateTimeToJdn(widget.lastDate);

  void _shiftMonth(int delta) {
    final r = ecMonthRange(ecToJdn(CalDate(_shown.year, _shown.month, 1)), delta);
    setState(() => _shown = jdnToEc(r.from));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    final locale = context.localeTag;
    final selectedDay = jdnToDateTime(_selected);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: 328,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.helpText ?? material.datePickerHelpText, style: text.labelMedium),
          const SizedBox(height: 4),
          Text(ecFullDate(selectedDay, locale: locale), key: const Key('ec-picker-selection'), style: text.headlineSmall),
          if (widget.showGregorian)
            Text(
              l10n.ecPickerGregorianHint(DateFormat.yMMMd(locale).format(selectedDay)),
              key: const Key('ec-picker-gregorian'),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 8),
          Row(children: [
            IconButton(
              key: const Key('ec-picker-prev'),
              tooltip: _monthGrid ? l10n.ecPickerPreviousYear : l10n.ecPickerPreviousMonth,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: () => _monthGrid ? setState(() => _shown = CalDate(_shown.year - 1, _shown.month, 1)) : _shiftMonth(-1),
            ),
            Expanded(
              child: TextButton(
                key: const Key('ec-picker-title'),
                onPressed: () => setState(() => _monthGrid = !_monthGrid),
                child: Text(
                  _monthGrid ? '${_shown.year}' : ecMonthYear(_shown.year, _shown.month, locale: locale),
                  semanticsLabel: l10n.ecPickerChooseMonth,
                ),
              ),
            ),
            IconButton(
              key: const Key('ec-picker-next'),
              tooltip: _monthGrid ? l10n.ecPickerNextYear : l10n.ecPickerNextMonth,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: () => _monthGrid ? setState(() => _shown = CalDate(_shown.year + 1, _shown.month, 1)) : _shiftMonth(1),
            ),
          ]),
          if (_monthGrid) _months(context) else _days(context),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => widget.onDone(null), child: Text(material.cancelButtonLabel)),
            TextButton(
              key: const Key('ec-picker-ok'),
              onPressed: () => widget.onDone(selectedDay),
              child: Text(material.okButtonLabel),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _months(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final geez = useGeez(context.localeTag);
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.8,
      children: [
        for (var m = 1; m <= 13; m++)
          TextButton(
            key: Key('ec-month-$m'),
            style: m == _shown.month ? TextButton.styleFrom(backgroundColor: scheme.primaryContainer) : null,
            onPressed: () => setState(() {
              _shown = CalDate(_shown.year, m, 1);
              _monthGrid = false;
            }),
            child: Text(ecMonthName(m, geez: geez, short: !geez), maxLines: 1),
          ),
      ],
    );
  }

  Widget _days(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = ecToJdn(CalDate(_shown.year, _shown.month, 1));
    final days = ecDaysInMonth(_shown.year, _shown.month);
    final lead = first - weekRange(first, widget.weekStart).from;
    final today = dateTimeToJdn(DateTime.now());
    final weekdayStart = weekRange(first, widget.weekStart).from;
    final weekdayLabels = [
      for (var i = 0; i < 7; i++) DateFormat.E(context.localeTag).format(jdnToDateTime(weekdayStart + i)),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        for (final w in weekdayLabels)
          Expanded(child: Center(child: Text(w, style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)))),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < lead; i++) const SizedBox.shrink(),
          for (var d = 1; d <= days; d++)
            Builder(builder: (context) {
              final jdn = first + d - 1;
              final enabled = jdn >= _first && jdn <= _last;
              final selected = jdn == _selected;
              return Padding(
                padding: const EdgeInsets.all(2),
                child: Material(
                  color: selected ? scheme.primary : Colors.transparent,
                  shape: CircleBorder(side: jdn == today && !selected ? BorderSide(color: scheme.primary) : BorderSide.none),
                  child: InkWell(
                    key: Key('ec-day-$d'),
                    customBorder: const CircleBorder(),
                    onTap: enabled ? () => setState(() => _selected = jdn) : null,
                    child: Center(
                      child: Text(
                        '$d',
                        style: TextStyle(
                          color: selected ? scheme.onPrimary : (enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.38)),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    ]);
  }
}
