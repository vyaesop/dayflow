/// Time tracking sheet: live total, start/stop for the viewer, manual entries,
/// and the entry list with edit/delete (docs/api/relations.md).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/api_errors.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../ui/widgets/df_button.dart';
import '../../../ui/widgets/df_misc.dart';
import 'relations_api.dart';

/// Opens the sheet; returns true when the cell changed on the server.
Future<bool> showTimeTrackingSheet(
  BuildContext context, {
  required String itemId,
  required BoardColumn column,
  Map<String, dynamic>? cell,
  String? meUserId,
  bool canEdit = true,
}) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.8,
      child: TimeTrackingPanel(
        itemId: itemId,
        column: column,
        initialCell: cell,
        meUserId: meUserId,
        canEdit: canEdit,
        onChanged: () => changed = true,
      ),
    ),
  );
  return changed;
}

class TimeTrackingPanel extends StatefulWidget {
  const TimeTrackingPanel({
    super.key,
    required this.itemId,
    required this.column,
    this.initialCell,
    this.meUserId,
    this.canEdit = true,
    this.onChanged,
    this.clock,
  });

  final String itemId;
  final BoardColumn column;
  final Map<String, dynamic>? initialCell;
  final String? meUserId;
  final bool canEdit;
  final VoidCallback? onChanged;

  /// Injected clock (tests).
  final DateTime Function()? clock;

  @override
  State<TimeTrackingPanel> createState() => _TimeTrackingPanelState();
}

class _TimeTrackingPanelState extends State<TimeTrackingPanel> {
  late TimeTrackingValue _value = TimeTrackingValue.fromCell(widget.initialCell);
  List<TimeEntry> _entries = const [];
  bool _loading = true;
  bool _busy = false;
  Timer? _ticker;

  RelationsApi get _api => RelationsApi.instance;
  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _syncTicker();
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (_value.isRunning) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _adopt(Map<String, dynamic>? value) {
    _value = TimeTrackingValue.fromCell(value);
    _syncTicker();
  }

  Future<void> _load() async {
    try {
      final result = await _api.timeEntries(widget.itemId, widget.column.id);
      if (!mounted) return;
      setState(() {
        _entries = result.entries;
        _adopt(result.value);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    }
  }

  /// Runs a write, then reloads the entries.
  Future<void> _run(Future<void> Function() call) async {
    setState(() => _busy = true);
    try {
      await call();
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleTimer() => _run(() async {
        final mine = _value.runningFor(widget.meUserId);
        final value = mine
            ? await _api.stopTimer(widget.itemId, widget.column.id)
            : await _api.startTimer(widget.itemId, widget.column.id);
        if (mounted) setState(() => _adopt(value));
      });

  Future<void> _addManual() async {
    final entry = await showTimeEntryDialog(context, now: _now());
    if (entry == null) return;
    await _run(() => _api.addTimeEntry(widget.itemId, widget.column.id,
        startedAt: entry.startedAt, durationSeconds: entry.durationSeconds, note: entry.note));
  }

  Future<void> _edit(TimeEntry entry) async {
    final edited = await showTimeEntryDialog(context, now: _now(), initial: entry);
    if (edited == null) return;
    await _run(() => _api.updateTimeEntry(entry.id,
        startedAt: edited.startedAt, durationSeconds: entry.running ? null : edited.durationSeconds, note: edited.note));
  }

  Future<void> _delete(TimeEntry entry) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(l10n.timeTrackDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(
            key: const ValueKey('time-entry-delete-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => _api.deleteTimeEntry(entry.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final now = _now();
    final mine = _value.runningFor(widget.meUserId);
    final others = _value.running.where((r) => r.userId != widget.meUserId).length;
    final loc = MaterialLocalizations.of(context);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, 0),
        child: Text(widget.column.title, style: text.titleMedium),
      ),
      Padding(
        padding: const EdgeInsets.all(DfSpacing.md),
        child: Column(children: [
          Text(l10n.timeTrackTotal, style: text.labelMedium),
          Text(
            formatDuration(_value.secondsAt(now)),
            key: const ValueKey('time-tracking-elapsed'),
            style: text.headlineMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: _value.isRunning ? DfColors.success : null,
            ),
          ),
          if (others > 0) Text(l10n.timeTrackOthersRunning(others), style: text.bodySmall),
          const SizedBox(height: DfSpacing.sm),
          if (widget.canEdit)
            Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, alignment: WrapAlignment.center, children: [
              DfButton(
                key: const ValueKey('time-tracking-toggle'),
                label: mine ? l10n.timeTrackStop : l10n.timeTrackStart,
                icon: Icon(mine ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 18),
                expand: false,
                height: 40,
                loading: _busy,
                onPressed: _busy ? null : _toggleTimer,
              ),
              DfButton(
                key: const ValueKey('time-tracking-add'),
                label: l10n.timeTrackAddManual,
                icon: const Icon(Icons.add_rounded, size: 18),
                variant: DfButtonVariant.tonal,
                expand: false,
                height: 40,
                onPressed: _busy ? null : _addManual,
              ),
            ]),
        ]),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, 0),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text(l10n.timeTrackEntries, style: text.labelMedium)),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _entries.isEmpty
                ? Center(child: Text(l10n.timeTrackNoEntries, style: text.bodySmall))
                : ListView(children: [
                    for (final entry in _entries)
                      ListTile(
                        key: ValueKey('time-entry-${entry.id}'),
                        dense: true,
                        leading: Icon(
                          entry.running ? Icons.timer_rounded : (entry.source == 'manual' ? Icons.edit_calendar_outlined : Icons.timer_outlined),
                          color: entry.running ? DfColors.success : DfColors.textSecondary,
                        ),
                        title: Text('${entry.userName} · ${formatDuration(entry.secondsAt(now))}'),
                        subtitle: Text([
                          '${loc.formatShortDate(entry.startedAt)} ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(entry.startedAt))}',
                          if (entry.running) l10n.timeTrackRunning,
                          if (entry.source == 'manual') l10n.timeTrackManual,
                          if (entry.note != null && entry.note!.isNotEmpty) entry.note!,
                        ].join(' · ')),
                        trailing: widget.canEdit
                            ? PopupMenuButton<String>(
                                key: ValueKey('time-entry-menu-${entry.id}'),
                                tooltip: l10n.commonMore,
                                onSelected: (action) => action == 'edit' ? _edit(entry) : _delete(entry),
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
                                  PopupMenuItem(value: 'delete', child: Text(l10n.commonDelete)),
                                ],
                              )
                            : null,
                      ),
                  ]),
      ),
    ]);
  }
}

typedef TimeEntryInput = ({DateTime startedAt, int durationSeconds, String? note});

/// Manual entry / edit dialog: date, hours, minutes and a note. A running
/// entry keeps its start and only edits the note.
Future<TimeEntryInput?> showTimeEntryDialog(BuildContext context, {required DateTime now, TimeEntry? initial}) {
  return showDialog<TimeEntryInput>(
    context: context,
    builder: (_) => _TimeEntryDialog(now: now, initial: initial),
  );
}

class _TimeEntryDialog extends StatefulWidget {
  const _TimeEntryDialog({required this.now, this.initial});

  final DateTime now;
  final TimeEntry? initial;

  @override
  State<_TimeEntryDialog> createState() => _TimeEntryDialogState();
}

class _TimeEntryDialogState extends State<_TimeEntryDialog> {
  late final int _initialSeconds = widget.initial?.durationSeconds ?? 0;
  late final _hours = TextEditingController(text: widget.initial == null ? '' : '${_initialSeconds ~/ 3600}');
  late final _minutes = TextEditingController(text: widget.initial == null ? '' : '${(_initialSeconds % 3600) ~/ 60}');
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late DateTime _day = DateUtils.dateOnly(widget.initial?.startedAt ?? widget.now);
  String? _error;

  bool get _running => widget.initial?.running ?? false;

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final initial = widget.initial;
    if (_running && initial != null) {
      Navigator.pop<TimeEntryInput>(context, (startedAt: initial.startedAt, durationSeconds: 0, note: _note.text));
      return;
    }
    final h = int.tryParse(_hours.text.trim()) ?? 0;
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    final seconds = h * 3600 + m * 60;
    if (seconds <= 0 || h < 0 || m < 0) {
      setState(() => _error = context.l10n.timeTrackInvalidDuration);
      return;
    }
    // Keep the original start time of day when editing; new entries on
    // today end now, on earlier days start at 09:00.
    final DateTime startedAt;
    if (initial != null && DateUtils.isSameDay(initial.startedAt, _day)) {
      startedAt = initial.startedAt;
    } else if (DateUtils.isSameDay(_day, widget.now)) {
      startedAt = widget.now.subtract(Duration(seconds: seconds));
    } else {
      startedAt = _day.add(const Duration(hours: 9));
    }
    Navigator.pop<TimeEntryInput>(context, (startedAt: startedAt, durationSeconds: seconds, note: _note.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loc = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.initial == null ? l10n.timeTrackManualTitle : l10n.timeTrackEditTitle),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!_running) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text(l10n.timeTrackDate),
              trailing: Text(loc.formatMediumDate(_day)),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _day,
                  firstDate: widget.now.subtract(const Duration(days: 3650)),
                  lastDate: widget.now,
                );
                if (picked != null) setState(() => _day = picked);
              },
            ),
            Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('time-entry-hours'),
                  controller: _hours,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.timeTrackHours),
                ),
              ),
              const SizedBox(width: DfSpacing.sm),
              Expanded(
                child: TextField(
                  key: const ValueKey('time-entry-minutes'),
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.timeTrackMinutes),
                ),
              ),
            ]),
          ],
          TextField(
            key: const ValueKey('time-entry-note'),
            controller: _note,
            decoration: InputDecoration(labelText: l10n.timeTrackNote),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: DfSpacing.xs),
              child: Text(_error!, style: const TextStyle(color: DfColors.danger)),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        TextButton(key: const ValueKey('time-entry-save'), onPressed: _submit, child: Text(l10n.commonSave)),
      ],
    );
  }
}
