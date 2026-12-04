/// Sprint lifecycle UI: the create/edit form, start (with the 409 reason
/// when another sprint is active) and the complete dialog that decides where
/// unfinished items go.
library;

import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_date_picker.dart';
import 'agile_charts.dart' show formatAmount;
import 'agile_models.dart';
import 'agile_repository.dart';

// ------------------------------------------------------------------ editor

/// Create ([sprint] null) or edit a sprint. Returns the request body, or null
/// when cancelled. With [requireDates] (starting a sprint without an end
/// date) both dates must be set.
Future<Map<String, dynamic>?> showSprintEditor(BuildContext context, {Sprint? sprint, bool requireDates = false}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => SprintEditorDialog(sprint: sprint, requireDates: requireDates),
  );
}

class SprintEditorDialog extends StatefulWidget {
  const SprintEditorDialog({super.key, this.sprint, this.requireDates = false});

  final Sprint? sprint;
  final bool requireDates;

  @override
  State<SprintEditorDialog> createState() => _SprintEditorDialogState();
}

class _SprintEditorDialogState extends State<SprintEditorDialog> {
  late final _name = TextEditingController(text: widget.sprint?.name ?? '');
  late final _goal = TextEditingController(text: widget.sprint?.goal ?? '');
  late final _capacity = TextEditingController(
    text: widget.sprint?.capacityPoints == null ? '' : formatPlain(widget.sprint!.capacityPoints!),
  );
  late DateTime? _start = widget.sprint?.startDate;
  late DateTime? _end = widget.sprint?.endDate;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final now = DateTime.now();
    final initial = (start ? _start : _end) ?? (start ? now : (_start ?? now).add(const Duration(days: 13)));
    final picked = await showDfDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: start ? context.l10n.agileSprintStartDate : context.l10n.agileSprintEndDate,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        // A new start keeps a two-week sprint by default.
        _end ??= picked.add(const Duration(days: 13));
      } else {
        _end = picked;
      }
      _error = null;
    });
  }

  void _save() {
    final l10n = context.l10n;
    final capacityText = _capacity.text.trim().replaceAll(',', '.');
    final capacity = capacityText.isEmpty ? null : double.tryParse(capacityText);
    if (capacityText.isNotEmpty && (capacity == null || capacity < 0)) {
      setState(() => _error = l10n.agileCapacityInvalid);
      return;
    }
    if (_start != null && _end != null && _start!.isAfter(_end!)) {
      setState(() => _error = l10n.agileSprintDatesOrder);
      return;
    }
    if (widget.requireDates && (_start == null || _end == null)) {
      setState(() => _error = l10n.agileSprintDatesRequired);
      return;
    }
    final editing = widget.sprint != null;
    final name = _name.text.trim();
    final goal = _goal.text.trim();
    Navigator.pop(context, <String, dynamic>{
      if (name.isNotEmpty) 'name': name,
      if (goal.isNotEmpty) 'goal': goal else if (editing) 'goal': null,
      if (_start != null) 'startDate': ymd(_start!) else if (editing && widget.sprint!.startDate != null) 'startDate': null,
      if (_end != null) 'endDate': ymd(_end!) else if (editing && widget.sprint!.endDate != null) 'endDate': null,
      if (capacity != null) 'capacityPoints': capacity else if (editing) 'capacityPoints': null,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String dateText(DateTime? d) => d == null ? l10n.agileNoDate : DfFormat.date(context, d);
    return AlertDialog(
      title: Text(widget.sprint == null ? l10n.agileNewSprint : l10n.agileEditSprint),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('sprint-name'),
              controller: _name,
              autofocus: widget.sprint == null,
              decoration: InputDecoration(labelText: l10n.agileSprintName, hintText: l10n.agileSprintNameHint),
            ),
            const SizedBox(height: DfSpacing.sm),
            TextField(
              key: const ValueKey('sprint-goal'),
              controller: _goal,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.agileSprintGoal),
            ),
            const SizedBox(height: DfSpacing.sm),
            Row(children: [
              Expanded(
                child: _DateField(label: l10n.agileSprintStartDate, value: dateText(_start), onTap: () => _pick(true)),
              ),
              const SizedBox(width: DfSpacing.xs),
              Expanded(
                child: _DateField(label: l10n.agileSprintEndDate, value: dateText(_end), onTap: () => _pick(false)),
              ),
            ]),
            const SizedBox(height: DfSpacing.sm),
            TextField(
              key: const ValueKey('sprint-capacity'),
              controller: _capacity,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.agileSprintCapacity, helperText: l10n.agileSprintCapacityHint),
            ),
            if (_error != null) ...[
              const SizedBox(height: DfSpacing.sm),
              Text(_error!, style: const TextStyle(color: DfColors.danger)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DfRadius.md),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event_outlined, size: 18)),
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// "12" / "12.5" without grouping (form fields).
String formatPlain(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

// ------------------------------------------------------------------- start

/// Starts [sprint]: asks for dates first when it has no end date. A refused
/// start (another sprint is active, 409) is explained in a dialog. Returns
/// true when the sprint started.
Future<bool> startSprint(BuildContext context, AgileRepository repo, Sprint sprint, {List<Sprint> sprints = const []}) async {
  final l10n = context.l10n;
  String? start;
  String? end;
  if (sprint.endDate == null) {
    final body = await showSprintEditor(context, sprint: sprint, requireDates: true);
    if (body == null || !context.mounted) return false;
    start = body['startDate'] as String?;
    end = body['endDate'] as String?;
  } else if (sprint.startDate == null) {
    start = ymd(DateTime.now());
  }
  try {
    await repo.startSprint(sprint.id, startDate: start, endDate: end);
    return true;
  } on ApiException catch (e) {
    if (!context.mounted) return false;
    final active = e.data?['code'] == sprintAlreadyActive
        ? sprints.where((s) => s.id == e.data?['activeSprintId']).firstOrNull
        : null;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.block_rounded, color: DfColors.danger),
        title: Text(l10n.agileCannotStartSprint),
        content: Text(
          e.data?['code'] == sprintAlreadyActive
              ? (active == null ? l10n.agileSprintAlreadyActive(context.term.board.one, context.term.board.oneCap) : l10n.agileSprintAlreadyActiveNamed(active.name))
              : e.message,
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonOk))],
      ),
    );
    return false;
  }
}

// ---------------------------------------------------------------- complete

/// Asks where [sprint]'s unfinished items go. Returns `backlog`,
/// `new_sprint` or a planned sprint id, or null when cancelled.
Future<String?> showCompleteSprintDialog(BuildContext context, {required Sprint sprint, required List<Sprint> planned}) {
  return showDialog<String>(
    context: context,
    builder: (_) => SprintCompleteDialog(sprint: sprint, planned: planned),
  );
}

class SprintCompleteDialog extends StatefulWidget {
  const SprintCompleteDialog({super.key, required this.sprint, required this.planned});

  final Sprint sprint;

  /// Planned sprints that can take the unfinished items (in order).
  final List<Sprint> planned;

  @override
  State<SprintCompleteDialog> createState() => _SprintCompleteDialogState();
}

class _SprintCompleteDialogState extends State<SprintCompleteDialog> {
  // The next planned sprint is the usual destination.
  late String _target = widget.planned.isNotEmpty ? widget.planned.first.id : 'backlog';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = widget.sprint;
    final open = s.itemCount - s.doneCount;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(l10n.agileCompleteSprintTitle(s.name)),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              l10n.agileCompleteSummary(s.doneCount, s.itemCount, formatAmount(context, s.donePoints), formatAmount(context, s.points)),
              style: text.bodyMedium,
            ),
            const SizedBox(height: DfSpacing.sm),
            if (open == 0)
              Text(l10n.agileCompleteAllDone, style: text.bodySmall)
            else ...[
              Text(l10n.agileCompleteMoveOpen(open, context.term.item.one, context.term.item.many), style: text.titleSmall),
              RadioGroup<String>(
                groupValue: _target,
                onChanged: (v) => setState(() => _target = v ?? _target),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final p in widget.planned)
                    RadioListTile<String>(
                      key: ValueKey('complete-to-${p.id}'),
                      value: p.id,
                      contentPadding: EdgeInsets.zero,
                      title: Text(p.name),
                      subtitle: Text(l10n.agileSprintPlanned),
                    ),
                  RadioListTile<String>(
                    key: const ValueKey('complete-to-new'),
                    value: 'new_sprint',
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.agileMoveToNewSprint),
                  ),
                  RadioListTile<String>(
                    key: const ValueKey('complete-to-backlog'),
                    value: 'backlog',
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.agileBacklog),
                  ),
                ]),
              ),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const ValueKey('complete-sprint-confirm'),
          onPressed: () => Navigator.pop(context, open == 0 ? 'backlog' : _target),
          child: Text(l10n.agileCompleteSprint),
        ),
      ],
    );
  }
}
