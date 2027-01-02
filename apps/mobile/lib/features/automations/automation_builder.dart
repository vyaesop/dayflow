/// The custom rule builder: "When … if … then …".
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../board/cell_editors.dart' show editCell, promptForText;
import '../board/filter_builder_sheet.dart' show RuleEditorRow, filterableFields, newFilterRule;
import '../board/view_engine.dart' show FilterGroup;
import 'automation_logic.dart';
import 'automation_models.dart';
import 'automation_pickers.dart';
import 'dry_run.dart';
import 'recipe_form.dart' show FormErrorBanner;

/// Builds or edits a rule. [rule] null = a new one.
class AutomationBuilder extends ConsumerStatefulWidget {
  const AutomationBuilder({
    super.key,
    required this.board,
    required this.members,
    this.rule,
    required this.onSaved,
    this.onCancel,
  });

  final BoardDetail board;
  final List<BoardMember> members;
  final AutomationRule? rule;
  final ValueChanged<AutomationRule> onSaved;
  final VoidCallback? onCancel;

  @override
  ConsumerState<AutomationBuilder> createState() => AutomationBuilderState();
}

@visibleForTesting
class AutomationBuilderState extends ConsumerState<AutomationBuilder> {
  late final RuleDraft draft = widget.rule == null
      ? RuleDraft(timezone: context.org.effective.timezone, triggerConfig: {})
      : RuleDraft.fromRule(widget.rule!);
  late final TextEditingController _name = TextEditingController(text: widget.rule?.name ?? '');

  /// Field path → message (client validation or the server's 400).
  Map<String, String> errors = const {};
  String? formError;
  bool _saving = false;
  bool _showErrors = false;

  /// Names of other boards picked for move-to-board, for the sentence.
  final Map<String, String> _boardNames = {};

  BoardDetail get board => widget.board;
  AutomationNames get names => AutomationNames(board: board, members: widget.members, boards: _boardNames);
  String get _scope => draft.triggerType == 'subitem_created' ? 'subitems' : 'items';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {
      if (_showErrors) errors = validateRuleDraft(context.l10n, context.term, draft, board);
      if (errors.isEmpty) formError = null;
    });
  }

  /// Runs client validation; true when the draft may be sent.
  bool validate() {
    final result = validateRuleDraft(context.l10n, context.term, draft, board);
    setState(() {
      _showErrors = true;
      errors = result;
      formError = result.isEmpty ? null : context.l10n.autoFixFields;
    });
    return result.isEmpty;
  }

  /// Maps a server 400 onto the field it names.
  void applyServerError(ApiException e) {
    final message = context.apiErrorText(e, columns: board.columns);
    setState(() {
      formError = message;
      final field = builderFieldFor(e.path);
      if (field != 'form') errors = {...errors, field: _stripPath(e.message)};
    });
  }

  /// "trigger.toLabelId: unknown label" → "unknown label".
  static String _stripPath(String message) {
    final i = message.indexOf(': ');
    return i > 0 && !message.substring(0, i).contains(' ') ? message.substring(i + 2) : message;
  }

  Future<void> _save() async {
    draft.name = _name.text;
    if (!validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(automationRepositoryProvider);
      final body = draft.toJson();
      final saved = widget.rule == null ? await repo.create(board.id, body) : await repo.update(widget.rule!.id, body);
      if (mounted) widget.onSaved(saved);
    } on ApiException catch (e) {
      if (mounted) applyServerError(e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _dryRun() async {
    draft.name = _name.text;
    if (!validate()) return;
    await showDryRunSheet(
      context,
      board: board,
      names: names,
      run: (itemId) => ref.read(automationRepositoryProvider).testDraft(board.id, draft.toJson(includeName: false), itemId),
      onError: applyServerError,
    );
  }

  // ------------------------------------------------------------- trigger

  Future<void> _pickTrigger() async {
    final l10n = context.l10n;
    final picked = await showOptionSheet<String>(
      context,
      title: l10n.autoWhen,
      selected: draft.triggerType,
      options: [
        for (final t in automationTriggerTypes)
          (value: t, label: triggerTypeLabel(l10n, context.term, t), leading: Icon(triggerIcon(t), color: DfColors.primary), subtitle: null),
      ],
    );
    if (picked == null || picked == draft.triggerType) return;
    draft
      ..triggerType = picked
      ..triggerConfig = picked == 'recurring' ? {'frequency': 'daily', 'time': '09:00'} : (picked == 'date_arrives' ? {'offsetDays': 0} : {});
    _changed();
  }

  Future<void> _pickTriggerColumn(List<String>? types, {bool optional = false}) async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    if (optional) {
      final any = await showOptionSheet<String>(
        context,
        title: l10n.autoPickColumn,
        selected: c['columnId'] as String? ?? '*',
        options: [
          (value: '*', label: l10n.autoAnyColumn, leading: null, subtitle: null),
          for (final col in board.columns.where((col) => col.scope == 'items' && (types == null || types.contains(col.type))))
            (value: col.id, label: col.title, leading: null, subtitle: null),
        ],
      );
      if (any == null) return;
      any == '*' ? c.remove('columnId') : c['columnId'] = any;
      _changed();
      return;
    }
    final id = await pickColumn(
      context,
      board,
      types: types,
      current: c['columnId'] as String?,
      where: draft.triggerType == 'column_changed' ? (col) => !readOnlyColumnTypes.contains(col.type) : null,
    );
    if (id == null) return;
    if (id != c['columnId']) {
      c
        ..remove('fromLabelId')
        ..remove('toLabelId')
        ..remove('value')
        ..remove('step');
    }
    c['columnId'] = id;
    _changed();
  }

  Future<void> _pickTriggerLabel(String key) async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    final column = names.columnOf(c['columnId']);
    final picked = await showOptionSheet<String>(
      context,
      title: l10n.autoPickLabel,
      selected: c[key] as String? ?? '*',
      empty: l10n.autoPickLabelFirst,
      options: column == null
          ? const []
          : [
              (value: '*', label: l10n.autoAnyLabel, leading: null, subtitle: null),
              for (final label in column.statusLabels)
                (
                  value: label.id,
                  label: label.label,
                  leading: CircleAvatar(radius: 8, backgroundColor: DfColors.token(label.color)),
                  subtitle: null,
                ),
            ],
    );
    if (picked == null) return;
    picked == '*' ? c.remove(key) : c[key] = picked;
    _changed();
  }

  Future<void> _pickColumnValue() async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    final column = names.columnOf(c['columnId']);
    if (column == null) return;
    final mode = await showOptionSheet<String>(
      context,
      title: l10n.autoChangesTo,
      options: [
        (value: 'any', label: l10n.autoAnyChange, leading: null, subtitle: null),
        (value: 'cleared', label: l10n.autoIsCleared, leading: null, subtitle: null),
        (value: 'value', label: l10n.autoSpecificValue, leading: null, subtitle: null),
      ],
    );
    if (mode == null || !mounted) return;
    switch (mode) {
      case 'any':
        c.remove('value');
      case 'cleared':
        c['value'] = null;
      default:
        final value = await _editValue(column, c['value'] as Map<String, dynamic>?);
        if (value == null) return;
        c['value'] = value;
    }
    _changed();
  }

  /// Opens the column type's own cell editor on a stand-in item.
  Future<Map<String, dynamic>?> _editValue(BoardColumn column, Map<String, dynamic>? current) async {
    final result = await editCell(
      context: context,
      column: column,
      item: BoardItem(id: '__automation__', name: '', position: 0, updatesCount: 0, values: {column.id: ?current}),
      members: widget.members,
      boardColumns: board.columns,
    );
    return result.changed ? result.value : null;
  }

  Future<void> _pickOffset() async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    const presets = [-7, -3, -1, 0, 1, 3, 7];
    final picked = await showOptionSheet<int>(
      context,
      title: l10n.autoWhenExactly,
      selected: (c['offsetDays'] as num?)?.toInt() ?? 0,
      options: [
        for (final p in presets) (value: p, label: offsetLabel(l10n, p), leading: null, subtitle: null),
        (value: 9999, label: l10n.autoCustomDays, leading: null, subtitle: null),
      ],
    );
    if (picked == null || !mounted) return;
    var offset = picked;
    if (picked == 9999) {
      final custom = await pickInt(context, title: l10n.autoCustomDaysHint, current: (c['offsetDays'] as num?)?.toInt(), min: -365, max: 365);
      if (custom == null) return;
      offset = custom;
    }
    c['offsetDays'] = offset;
    _changed();
  }

  Future<void> _pickTriggerTime({bool optional = false}) async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    if (optional) {
      final mode = await showOptionSheet<String>(
        context,
        title: l10n.recipeFieldTime,
        options: [
          (value: 'cell', label: l10n.autoTimeFromCell, leading: null, subtitle: null),
          (value: 'pick', label: l10n.autoTimePick, leading: null, subtitle: null),
        ],
      );
      if (mode == null || !mounted) return;
      if (mode == 'cell') {
        c.remove('time');
        _changed();
        return;
      }
    }
    final time = await pickTime(context, current: c['time'] as String?);
    if (time == null) return;
    c['time'] = time;
    _changed();
  }

  Future<void> _pickStep() async {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    final steps = names.columnOf(c['columnId'])?.settings['steps'] as List<dynamic>? ?? const [];
    final picked = await showOptionSheet<int>(
      context,
      title: l10n.autoPickStep,
      selected: (c['step'] as num?)?.toInt() ?? -1,
      options: [
        (value: -1, label: l10n.autoAnyStep, leading: null, subtitle: null),
        for (final (i, s) in steps.indexed)
          (value: i, label: l10n.autoStepN(i + 1), leading: null, subtitle: s is Map ? s['name'] as String? : null),
      ],
    );
    if (picked == null) return;
    picked < 0 ? c.remove('step') : c['step'] = picked;
    _changed();
  }

  List<Widget> _triggerFields() {
    final l10n = context.l10n;
    final c = draft.triggerConfig;
    String? col() => c['columnId'] == null ? null : names.column(l10n, c['columnId']);
    Widget field(String label, String path, String? value, VoidCallback onTap, {String? placeholder}) => FieldRow(
          label: label,
          value: value,
          placeholder: placeholder ?? l10n.autoErrValue,
          error: errors[path],
          onTap: onTap,
          chipKey: ValueKey('field-$path'),
        );
    switch (draft.triggerType) {
      case 'column_changed':
        return [
          field(l10n.autoFieldColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(null)),
          if (c['columnId'] != null)
            field(
              l10n.autoChangesTo,
              'trigger.value',
              !c.containsKey('value')
                  ? l10n.autoAnyChange
                  : c['value'] == null
                      ? l10n.autoIsCleared
                      : names.value(l10n, c['columnId'], c['value']),
              _pickColumnValue,
            ),
        ];
      case 'status_changed':
        return [
          field(l10n.autoFieldStatusColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(['status'])),
          field(l10n.autoFieldFrom, 'trigger.fromLabelId',
              c['fromLabelId'] == null ? l10n.autoAnyLabel : names.label(l10n, c['columnId'], c['fromLabelId']), () => _pickTriggerLabel('fromLabelId')),
          field(l10n.autoFieldTo, 'trigger.toLabelId',
              c['toLabelId'] == null ? l10n.autoAnyLabel : names.label(l10n, c['columnId'], c['toLabelId']), () => _pickTriggerLabel('toLabelId')),
        ];
      case 'item_moved_to_group':
        return [
          field(context.term.group.oneCap, 'trigger.groupId', c['groupId'] == null ? l10n.autoAnyGroup(context.term.group.one) : names.group(l10n, c['groupId']),
              () async {
            final picked = await showOptionSheet<String>(
              context,
              title: l10n.autoPickGroup(context.term.group.one),
              selected: c['groupId'] as String? ?? '*',
              options: [
                (value: '*', label: l10n.autoAnyGroup(context.term.group.one), leading: null, subtitle: null),
                for (final g in board.groups) (value: g.id, label: g.title, leading: null, subtitle: null),
              ],
            );
            if (picked == null) return;
            picked == '*' ? c.remove('groupId') : c['groupId'] = picked;
            _changed();
          }),
        ];
      case 'person_assigned':
        return [
          field(l10n.autoFieldPeopleColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(['people'])),
          field(l10n.autoFieldPerson, 'trigger.userId', c['userId'] == null ? l10n.autoAnyone : names.user(l10n, c['userId']), () async {
            final picked = await showOptionSheet<String>(
              context,
              title: l10n.autoFieldPerson,
              selected: c['userId'] as String? ?? '*',
              options: [
                (value: '*', label: l10n.autoAnyone, leading: null, subtitle: null),
                for (final m in widget.members) (value: m.userId, label: m.fullName, leading: null, subtitle: null),
              ],
            );
            if (picked == null) return;
            picked == '*' ? c.remove('userId') : c['userId'] = picked;
            _changed();
          }),
        ];
      case 'date_arrives':
        return [
          field(l10n.autoFieldDateColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(['date'])),
          field(l10n.autoWhenExactly, 'trigger.offsetDays', offsetLabel(l10n, (c['offsetDays'] as num?)?.toInt() ?? 0), _pickOffset),
          field(l10n.recipeFieldTime, 'trigger.time', c['time'] as String? ?? l10n.autoTimeFromCell, () => _pickTriggerTime(optional: true)),
        ];
      case 'recurring':
        final freq = c['frequency'] as String? ?? 'daily';
        return [
          field(l10n.autoPickFrequency, 'trigger.frequency', frequencyLabel(l10n, freq), () async {
            final picked = await pickFrequency(context, current: freq);
            if (picked == null) return;
            c['frequency'] = picked;
            if (picked != 'weekly') c.remove('weekdays');
            if (picked != 'monthly') c.remove('dayOfMonth');
            if (picked != freq) c..remove('calendar')..remove('lastDay')..remove('dayOfQuarter');
            if (picked == 'weekly') c['weekdays'] ??= [1];
            if (picked == 'monthly') c['dayOfMonth'] ??= 1;
            _changed();
          }),
          if (freq == 'weekly')
            field(l10n.recipeFieldWeekdays, 'trigger.weekdays', (c['weekdays'] as List?)?.isNotEmpty == true ? weekdaysText(l10n, c['weekdays']) : null,
                () async {
              final picked = await pickWeekdays(context, current: [...(c['weekdays'] as List? ?? const []).cast<int>()]);
              if (picked == null) return;
              c['weekdays'] = picked;
              _changed();
            }),
          if (freq == 'monthly')
            field(l10n.recipeFieldDayOfMonth, 'trigger.dayOfMonth', c['dayOfMonth']?.toString(), () async {
              final picked = await pickInt(context, title: l10n.recipeFieldDayOfMonth, current: c['dayOfMonth'] as int?, min: 1, max: 31);
              if (picked == null) return;
              c['dayOfMonth'] = picked;
              _changed();
            }),
          field(l10n.recipeFieldTime, 'trigger.time', c['time'] as String?, _pickTriggerTime),
        ];
      case 'file_version_added':
        return [field(l10n.autoFieldFilesColumn, 'trigger.columnId', col() ?? l10n.autoAnyColumn, () => _pickTriggerColumn(['files'], optional: true))];
      case 'approval_approved' || 'approval_rejected':
        return [field(l10n.autoFieldApprovalColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(['approval']))];
      case 'approval_step_reached':
        return [
          field(l10n.autoFieldApprovalColumn, 'trigger.columnId', col(), () => _pickTriggerColumn(['approval'])),
          if (c['columnId'] != null)
            field(l10n.autoPickStep, 'trigger.step', c['step'] == null ? l10n.autoAnyStep : l10n.autoStepN((c['step'] as num).toInt() + 1), _pickStep),
        ];
      default:
        return const [];
    }
  }

  // -------------------------------------------------------------- actions

  Future<void> _addAction() async {
    final l10n = context.l10n;
    final picked = await showOptionSheet<String>(
      context,
      title: l10n.autoThen,
      options: [
        for (final t in automationActionTypes)
          (value: t, label: actionTypeLabel(l10n, context.term, t), leading: Icon(actionIcon(t), color: DfColors.primary), subtitle: null),
      ],
    );
    if (picked == null) return;
    draft.actions.add(switch (picked) {
      'notify' => {'type': 'notify', 'recipients': <String, dynamic>{}, 'message': l10n.autoDefaultMessage('{item.name}')},
      'create_item' => {'type': 'create_item', 'name': l10n.autoDefaultItemName('{item.name}')},
      'create_subitem' => {'type': 'create_subitem', 'name': ''},
      'create_update' => {'type': 'create_update', 'body': ''},
      _ => {'type': picked},
    });
    _changed();
  }

  void _moveAction(int from, int to) {
    final moved = draft.actions.removeAt(from);
    draft.actions.insert(to, moved);
    _clearActionErrors();
    _changed();
  }

  void _removeAction(int index) {
    draft.actions.removeAt(index);
    _clearActionErrors();
    _changed();
  }

  void _clearActionErrors() => errors = {for (final e in errors.entries) if (!e.key.startsWith('actions')) e.key: e.value};

  Future<void> _pickActionColumn(Map<String, dynamic> a, {List<String>? types, bool Function(BoardColumn)? where}) async {
    final id = await pickColumn(context, board, types: types, scope: _scope, current: a['columnId'] as String?, where: where);
    if (id == null) return;
    if (id != a['columnId']) {
      a
        ..remove('value')
        ..remove('dynamic')
        ..remove('mode');
    }
    a['columnId'] = id;
    _changed();
  }

  Future<void> _pickSetValue(Map<String, dynamic> a) async {
    final l10n = context.l10n;
    final column = names.columnOf(a['columnId']);
    if (column == null) return;
    if (column.type == 'date' || column.type == 'people') {
      final scheduled = scheduledTriggers.contains(draft.triggerType);
      final mode = await showOptionSheet<String>(
        context,
        title: l10n.autoFieldValue,
        options: column.type == 'date'
            ? [
                (value: 'today', label: l10n.autoValueToday, leading: null, subtitle: null),
                (value: 'today_plus', label: l10n.autoValueTodayPlus, leading: null, subtitle: null),
                (value: 'fixed', label: l10n.autoValueFixed, leading: null, subtitle: null),
              ]
            : [
                if (!scheduled) (value: 'trigger_user', label: l10n.autoRecipientTriggerUser, leading: null, subtitle: null),
                (value: 'item_creator', label: l10n.autoRecipientCreator(context.term.item.one), leading: null, subtitle: null),
                (value: 'fixed', label: l10n.autoValuePeople, leading: null, subtitle: null),
              ],
      );
      if (mode == null || !mounted) return;
      switch (mode) {
        case 'today':
          a
            ..remove('value')
            ..['dynamic'] = {'kind': 'today', 'offsetDays': 0};
        case 'today_plus':
          final days = await pickInt(context, title: l10n.autoCustomDaysHint, current: 1, min: -3650, max: 3650);
          if (days == null) return;
          a
            ..remove('value')
            ..['dynamic'] = {'kind': 'today', 'offsetDays': days};
        case 'trigger_user' || 'item_creator':
          a
            ..remove('value')
            ..['dynamic'] = {'kind': mode};
        default:
          final value = await _editValue(column, a['value'] as Map<String, dynamic>?);
          if (value == null) return;
          a
            ..remove('dynamic')
            ..['value'] = value;
      }
      _changed();
      return;
    }
    final value = await _editValue(column, a['value'] as Map<String, dynamic>?);
    if (value == null) return;
    a['value'] = value;
    _changed();
  }

  Future<void> _editText(Map<String, dynamic> a, String key, String title) async {
    final text = await promptForText(context, title: title, initial: a[key] as String? ?? '', hint: context.l10n.autoTemplateHint('{item.name}, {group.name}, {board.name}, {user.name}'));
    if (text == null) return;
    a[key] = text;
    _changed();
  }

  Future<void> _editRecipients(Map<String, dynamic> a) async {
    final l10n = context.l10n;
    final r = Map<String, dynamic>.from(a['recipients'] as Map? ?? const {});
    final scheduled = scheduledTriggers.contains(draft.triggerType);
    final peopleColumns = board.columns.where((c) => c.scope == _scope && c.type == 'people').toList();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final users = [...(r['userIds'] as List? ?? const []).cast<String>()];
          final cols = [...(r['peopleColumnIds'] as List? ?? const []).cast<String>()];
          return ListView(shrinkWrap: true, padding: const EdgeInsets.all(DfSpacing.md), children: [
            Row(children: [
              Expanded(child: Text(l10n.autoFieldRecipients, style: Theme.of(sheetContext).textTheme.titleMedium)),
              TextButton(onPressed: () => Navigator.pop(sheetContext, r), child: Text(l10n.commonDone)),
            ]),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_add_alt_outlined),
              title: Text(l10n.autoPickPeople),
              subtitle: Text(users.isEmpty ? l10n.autoRecipientNobody : joinAnd(l10n, [for (final id in users) names.user(l10n, id)])),
              onTap: () async {
                final picked = await pickUsers(sheetContext, boardId: board.id, members: widget.members, selected: users);
                if (picked != null) setSheet(() => picked.isEmpty ? r.remove('userIds') : r['userIds'] = picked);
              },
            ),
            for (final col in peopleColumns)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: cols.contains(col.id),
                title: Text(l10n.autoRecipientColumn(col.title)),
                onChanged: (on) => setSheet(() {
                  final next = [...cols.where((id) => id != col.id), if (on == true) col.id];
                  next.isEmpty ? r.remove('peopleColumnIds') : r['peopleColumnIds'] = next;
                }),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: r['itemCreator'] == true,
              title: Text(l10n.autoRecipientCreator(context.term.item.one)),
              onChanged: (on) => setSheet(() => on == true ? r['itemCreator'] = true : r.remove('itemCreator')),
            ),
            if (!scheduled || r['triggerUser'] == true)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: r['triggerUser'] == true,
                title: Text(l10n.autoRecipientTriggerUser),
                onChanged: (on) => setSheet(() => on == true ? r['triggerUser'] = true : r.remove('triggerUser')),
              ),
          ]);
        },
      ),
    );
    if (result == null) return;
    a['recipients'] = result;
    _changed();
  }

  List<Widget> _actionFields(int index, Map<String, dynamic> a) {
    final l10n = context.l10n;
    final path = 'actions.$index';
    String? col() => a['columnId'] == null ? null : names.column(l10n, a['columnId']);
    Widget field(String label, String key, String? value, VoidCallback onTap) => FieldRow(
          label: label,
          value: value,
          placeholder: l10n.autoErrValue,
          error: errors['$path.$key'],
          onTap: onTap,
          chipKey: ValueKey('field-$path.$key'),
        );
    String? text(String key) {
      final v = a[key];
      return v is String && v.trim().isNotEmpty ? v : null;
    }

    switch (a['type']) {
      case 'notify':
        final r = a['recipients'];
        final hasRecipients = r is Map && r.isNotEmpty;
        return [
          field(l10n.autoFieldRecipients, 'recipients', hasRecipients ? recipientsText(l10n, context.term, names, r) : null, () => _editRecipients(a)),
          field(l10n.recipeFieldMessage, 'message', text('message'), () => _editText(a, 'message', l10n.recipeFieldMessage)),
        ];
      case 'set_column':
        final dyn = a['dynamic'];
        final column = names.columnOf(a['columnId']);
        return [
          field(l10n.autoFieldColumn, 'columnId', col(), () => _pickActionColumn(a, where: columnSettableByAutomation)),
          if (column != null)
            field(
              l10n.autoFieldValue,
              dyn is Map ? 'dynamic' : 'value',
              dyn is Map
                  ? dynamicValueLabel(l10n, context.term, dyn)
                  : a['value'] == null
                      ? null
                      : names.value(l10n, a['columnId'], a['value']),
              () => _pickSetValue(a),
            ),
          if (column?.type == 'people' && dyn is! Map)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: a['mode'] == 'add',
              title: Text(l10n.autoAddPeopleMode),
              onChanged: (on) {
                on ? a['mode'] = 'add' : a.remove('mode');
                _changed();
              },
            ),
        ];
      case 'clear_column':
        return [field(l10n.autoFieldColumn, 'columnId', col(), () => _pickActionColumn(a, where: (c) => !readOnlyColumnTypes.contains(c.type)))];
      case 'assign_creator':
        return [field(l10n.autoFieldPeopleColumn, 'columnId', col(), () => _pickActionColumn(a, types: ['people']))];
      case 'submit_for_approval':
        return [field(l10n.autoFieldApprovalColumn, 'columnId', col(), () => _pickActionColumn(a, types: ['approval']))];
      case 'move_to_group':
        return [
          field(context.term.group.oneCap, 'groupId', a['groupId'] == null ? null : names.group(l10n, a['groupId']), () async {
            final id = await pickGroup(context, board.groups, current: a['groupId'] as String?);
            if (id == null) return;
            a['groupId'] = id;
            _changed();
          }),
        ];
      case 'move_to_board':
        return [
          field(context.term.board.oneCap, 'boardId', a['boardId'] == null ? null : (_boardNames[a['boardId']] ?? l10n.autoAnotherBoard(context.term.board.one)),
              () async {
            final picked = await pickBoardGroup(context, ref, currentBoardId: board.id);
            if (picked == null) return;
            _boardNames[picked.boardId] = '${picked.boardName} · ${picked.groupName}';
            a
              ..['boardId'] = picked.boardId
              ..['groupId'] = picked.groupId;
            _changed();
          }),
        ];
      case 'create_item':
        return [
          field(context.term.group.oneCap, 'groupId', a['groupId'] == null ? null : names.group(l10n, a['groupId']), () async {
            final id = await pickGroup(context, board.groups, current: a['groupId'] as String?);
            if (id == null) return;
            a['groupId'] = id;
            _changed();
          }),
          field(l10n.recipeFieldName, 'name', text('name'), () => _editText(a, 'name', l10n.recipeFieldName)),
        ];
      case 'create_subitem':
        return [field(l10n.recipeFieldName, 'name', text('name'), () => _editText(a, 'name', l10n.recipeFieldName))];
      case 'create_update':
        return [field(l10n.autoFieldBody, 'body', text('body'), () => _editText(a, 'body', l10n.autoFieldBody))];
      default:
        return const [];
    }
  }

  // ------------------------------------------------------------- build

  Future<void> _pickTimezone() async {
    final l10n = context.l10n;
    final zones = {
      draft.timezone,
      context.org.effective.timezone,
      context.org.locale.timezone,
      'UTC',
      'Africa/Addis_Ababa',
      'Africa/Nairobi',
      'America/New_York',
      'America/Los_Angeles',
      'America/Mexico_City',
      'Asia/Shanghai',
      'Europe/London',
      'Europe/Madrid',
    }.toList();
    final picked = await showOptionSheet<String>(
      context,
      title: l10n.autoTimezone,
      selected: draft.timezone,
      options: [for (final z in zones) (value: z, label: z, leading: null, subtitle: null)],
    );
    if (picked == null) return;
    draft.timezone = picked;
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final fields = filterableFields(board, l10n: l10n);
    final conditionsAllowed = !itemlessTriggers.contains(draft.triggerType);
    final usesTime = scheduledTriggers.contains(draft.triggerType);
    final sentence = ruleSentence(
      l10n,
      context.term,
      names,
      triggerType: draft.triggerType,
      triggerConfig: draft.triggerConfig,
      conditionCount: conditionsAllowed ? draft.conditions.rules.length : 0,
      actions: draft.actions,
    );

    return ListView(
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        TextField(
          controller: _name,
          decoration: InputDecoration(labelText: l10n.autoName, hintText: l10n.autoNameHint, errorText: errors['name']),
        ),
        const SizedBox(height: DfSpacing.sm),
        _SentencePreview(sentence: sentence),
        const SizedBox(height: DfSpacing.md),
        // ---- When
        SectionCard(
          title: l10n.autoWhen,
          icon: Icons.bolt_rounded,
          error: errors['trigger'],
          children: [
            BlankChip(
              key: const ValueKey('trigger-type'),
              label: triggerTypeLabel(l10n, context.term, draft.triggerType),
              filled: true,
              icon: triggerIcon(draft.triggerType),
              onTap: _pickTrigger,
            ),
            ..._triggerFields(),
            if (usesTime)
              FieldRow(label: l10n.autoTimezone, value: draft.timezone, placeholder: 'UTC', error: errors['timezone'], onTap: _pickTimezone),
          ],
        ),
        const SizedBox(height: DfSpacing.sm),
        // ---- If
        SectionCard(
          title: l10n.autoIf,
          icon: Icons.filter_alt_outlined,
          error: errors['conditions'],
          children: [
            if (!conditionsAllowed)
              Text(l10n.autoErrNoConditions(context.term.item.one, context.term.item.oneCap), style: text.bodySmall)
            else ...[
              if (draft.conditions.rules.length > 1)
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 'and', label: Text(l10n.filterSheetMatchAll)),
                    ButtonSegment(value: 'or', label: Text(l10n.filterSheetMatchAny)),
                  ],
                  selected: {draft.conditions.conjunction},
                  onSelectionChanged: (s) {
                    draft.conditions = draft.conditions.copyWith(conjunction: s.first);
                    _changed();
                  },
                ),
              if (draft.conditions.rules.isEmpty) Text(l10n.autoNoConditions, style: text.bodySmall),
              for (final (i, rule) in draft.conditions.rules.indexed)
                RuleEditorRow(
                  key: ValueKey('cond-${rule.id}'),
                  prefix: i == 0 ? l10n.filterSheetWhere : (draft.conditions.conjunction == 'or' ? l10n.filterSheetOr : l10n.filterSheetAnd),
                  rule: rule,
                  board: board,
                  members: widget.members,
                  fields: fields,
                  onChanged: (next) {
                    final rules = [...draft.conditions.rules]..[i] = next;
                    draft.conditions = draft.conditions.copyWith(rules: rules);
                    _changed();
                  },
                  onDelete: () {
                    final rules = [...draft.conditions.rules]..removeAt(i);
                    draft.conditions = FilterGroup(conjunction: draft.conditions.conjunction, rules: rules);
                    _changed();
                  },
                ),
              if (draft.conditions.rules.length < maxAutomationConditions)
                AddRowButton(
                  label: l10n.autoAddCondition,
                  onPressed: () {
                    draft.conditions = draft.conditions.copyWith(rules: [...draft.conditions.rules, newFilterRule(fields)]);
                    _changed();
                  },
                ),
            ],
          ],
        ),
        const SizedBox(height: DfSpacing.sm),
        // ---- Then
        SectionCard(
          title: l10n.autoThen,
          icon: Icons.play_arrow_rounded,
          error: errors['actions'],
          children: [
            if (draft.actions.isEmpty) Text(l10n.autoErrNoActions, style: text.bodySmall),
            for (final (i, a) in draft.actions.indexed)
              _ActionCard(
                key: ValueKey('action-$i-${a['type']}'),
                index: i,
                count: draft.actions.length,
                title: actionTypeLabel(l10n, context.term, a['type'] as String? ?? ''),
                icon: actionIcon(a['type'] as String? ?? ''),
                error: errors['actions.$i'],
                onUp: i == 0 ? null : () => _moveAction(i, i - 1),
                onDown: i == draft.actions.length - 1 ? null : () => _moveAction(i, i + 1),
                onRemove: () => _removeAction(i),
                children: _actionFields(i, a),
              ),
            if (draft.actions.length < maxAutomationActions) AddRowButton(label: l10n.autoAddAction, onPressed: _addAction),
          ],
        ),
        const SizedBox(height: DfSpacing.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.enabled,
          title: Text(l10n.autoEnabled),
          onChanged: (on) {
            draft.enabled = on;
            _changed();
          },
        ),
        if (formError != null) ...[
          const SizedBox(height: DfSpacing.xs),
          FormErrorBanner(key: const ValueKey('form-error'), message: formError!),
        ],
        const SizedBox(height: DfSpacing.md),
        Row(children: [
          Expanded(
            child: DfButton(
              label: l10n.autoTest,
              variant: DfButtonVariant.tonal,
              icon: const Icon(Icons.science_outlined, size: 18),
              onPressed: _saving ? null : _dryRun,
            ),
          ),
          const SizedBox(width: DfSpacing.sm),
          Expanded(child: DfButton(label: l10n.commonSave, loading: _saving, onPressed: board.canEdit ? _save : null)),
        ]),
        if (widget.onCancel != null) DfButton(label: l10n.commonCancel, variant: DfButtonVariant.text, onPressed: widget.onCancel),
      ],
    );
  }
}

// ------------------------------------------------------------- labels

String triggerTypeLabel(AppLocalizations l10n, Terms terms, String type) => switch (type) {
      'item_created' => l10n.autoTrigItemCreated(terms.item.one),
      'subitem_created' => l10n.autoTrigItemCreated(terms.subitem.one),
      'status_changed' => l10n.autoPickTrigStatus,
      'column_changed' => l10n.autoPickTrigColumn,
      'person_assigned' => l10n.autoPickTrigPerson,
      'item_moved_to_group' => l10n.autoTrigMovedAnyGroup(terms.item.one, terms.group.one),
      'update_posted' => l10n.autoTrigUpdatePosted(terms.update.one),
      'date_arrives' => l10n.autoPickTrigDate,
      'recurring' => l10n.autoPickTrigSchedule,
      'file_version_added' => l10n.autoTrigFileVersion,
      'item_archived' => l10n.autoTrigItemArchived(terms.item.one),
      'approval_approved' => l10n.autoPickTrigApproved,
      'approval_rejected' => l10n.autoPickTrigRejected,
      'approval_step_reached' => l10n.autoPickTrigStep,
      _ => type,
    };

String actionTypeLabel(AppLocalizations l10n, Terms terms, String type) => switch (type) {
      'notify' => l10n.autoPickActNotify,
      'set_column' => l10n.autoPickActSet,
      'clear_column' => l10n.autoPickActClear,
      'assign_creator' => l10n.autoPickActAssignCreator,
      'move_to_group' => l10n.autoPickActMoveGroup(terms.group.one),
      'move_to_board' => l10n.autoPickActMoveBoard(terms.board.one),
      'duplicate_item' => l10n.autoActDuplicate(terms.item.one),
      'create_item' => l10n.autoPickActCreate(terms.item.one),
      'create_subitem' => l10n.autoActCreateSubitem(terms.subitem.one),
      'archive_item' => l10n.autoActArchive(terms.item.one),
      'delete_item' => l10n.autoActDelete(terms.item.one),
      'create_update' => l10n.autoActPostUpdate(terms.update.one),
      'submit_for_approval' => l10n.autoPickActSubmit,
      _ => type,
    };

IconData triggerIcon(String type) => switch (type) {
      'item_created' || 'subitem_created' => Icons.add_box_outlined,
      'status_changed' => Icons.donut_large_rounded,
      'column_changed' => Icons.view_column_outlined,
      'person_assigned' => Icons.person_add_alt_outlined,
      'item_moved_to_group' => Icons.drive_file_move_outline,
      'update_posted' => Icons.chat_bubble_outline_rounded,
      'date_arrives' => Icons.event_outlined,
      'recurring' => Icons.repeat_rounded,
      'file_version_added' => Icons.upload_file_outlined,
      'item_archived' => Icons.archive_outlined,
      'approval_approved' => Icons.verified_outlined,
      'approval_rejected' => Icons.block_rounded,
      'approval_step_reached' => Icons.linear_scale_rounded,
      _ => Icons.bolt_rounded,
    };

IconData actionIcon(String type) => switch (type) {
      'notify' => Icons.notifications_none_rounded,
      'set_column' => Icons.edit_outlined,
      'clear_column' => Icons.backspace_outlined,
      'assign_creator' => Icons.person_add_alt_outlined,
      'move_to_group' || 'move_to_board' => Icons.drive_file_move_outline,
      'duplicate_item' => Icons.copy_rounded,
      'create_item' || 'create_subitem' => Icons.add_box_outlined,
      'archive_item' => Icons.archive_outlined,
      'delete_item' => Icons.delete_outline_rounded,
      'create_update' => Icons.chat_bubble_outline_rounded,
      'submit_for_approval' => Icons.how_to_reg_outlined,
      _ => Icons.play_arrow_rounded,
    };

/// "today", "today + 3 days", "the person who triggered it", …
String dynamicValueLabel(AppLocalizations l10n, Terms terms, Map<dynamic, dynamic> dyn) {
  switch (dyn['kind']) {
    case 'today':
      final offset = (dyn['offsetDays'] as num?)?.toInt() ?? 0;
      return offset == 0 ? l10n.autoValueToday : l10n.autoValueTodayOffset(offset > 0 ? '+$offset' : '$offset');
    case 'trigger_user':
      return l10n.autoRecipientTriggerUser;
    default:
      return l10n.autoRecipientCreator(terms.item.one);
  }
}

String offsetLabel(AppLocalizations l10n, int offset) =>
    offset == 0 ? l10n.autoOnTheDay : (offset < 0 ? l10n.autoDaysBefore(-offset) : l10n.autoDaysAfter(offset));

String frequencyLabel(AppLocalizations l10n, String f) =>
    switch (f) { 'weekly' => l10n.autoEveryWeek, 'monthly' => l10n.autoEveryMonth, 'quarterly' => l10n.autoPeriodQuarter, _ => l10n.autoEveryDay };

// ------------------------------------------------------------- pieces

class _SentencePreview extends StatelessWidget {
  const _SentencePreview({required this.sentence});

  final String sentence;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(DfSpacing.sm),
      decoration: BoxDecoration(
        color: isDark ? DfColors.primary.withValues(alpha: 0.18) : DfColors.primarySubtle,
        borderRadius: BorderRadius.circular(DfRadius.md),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.auto_awesome_rounded, size: 18, color: DfColors.primary),
        const SizedBox(width: DfSpacing.xs),
        Expanded(child: Text(sentence, key: const ValueKey('rule-sentence'), style: Theme.of(context).textTheme.bodyMedium)),
      ]),
    );
  }
}

/// A "When" / "If" / "Then" block.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.icon, required this.children, this.error});

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(DfSpacing.sm),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceDark : DfColors.surface,
        borderRadius: BorderRadius.circular(DfRadius.md),
        border: Border.all(color: error != null ? DfColors.danger : (isDark ? DfColors.borderDark : DfColors.border)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: DfColors.primary),
          const SizedBox(width: DfSpacing.xxs),
          Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        if (error != null) ...[
          const SizedBox(height: 2),
          Text(error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
        ],
        const SizedBox(height: DfSpacing.xs),
        for (final c in children) Padding(padding: const EdgeInsets.only(bottom: DfSpacing.xs), child: c),
      ]),
    );
  }
}

/// "Label  [value chip]" with the field's error underneath.
class FieldRow extends StatelessWidget {
  const FieldRow({
    super.key,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.error,
    this.chipKey,
  });

  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final String? error;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: DfSpacing.xs, runSpacing: 4, children: [
        Text(label, style: text.bodySmall),
        BlankChip(key: chipKey, label: value ?? placeholder, filled: value != null, error: error != null, onTap: onTap),
      ]),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(error!, style: text.labelSmall?.copyWith(color: DfColors.danger)),
        ),
    ]);
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    super.key,
    required this.index,
    required this.count,
    required this.title,
    required this.icon,
    required this.children,
    required this.onRemove,
    this.onUp,
    this.onDown,
    this.error,
  });

  final int index;
  final int count;
  final String title;
  final IconData icon;
  final List<Widget> children;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.fromLTRB(DfSpacing.sm, DfSpacing.xxs, DfSpacing.xxs, DfSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        borderRadius: BorderRadius.circular(DfRadius.sm),
        border: Border.all(color: error != null ? DfColors.danger : Colors.transparent),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 10, backgroundColor: DfColors.primary, child: Text('${index + 1}', style: text.labelSmall?.copyWith(color: DfColors.textOnColor))),
          const SizedBox(width: DfSpacing.xs),
          Icon(icon, size: 16, color: DfColors.textSecondary),
          const SizedBox(width: 4),
          Expanded(child: Text(title, style: text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
          IconButton(visualDensity: VisualDensity.compact, tooltip: l10n.autoMoveUp, icon: const Icon(Icons.arrow_upward_rounded, size: 18), onPressed: onUp),
          IconButton(visualDensity: VisualDensity.compact, tooltip: l10n.autoMoveDown, icon: const Icon(Icons.arrow_downward_rounded, size: 18), onPressed: onDown),
          IconButton(visualDensity: VisualDensity.compact, tooltip: l10n.commonRemove, icon: const Icon(Icons.close_rounded, size: 18), onPressed: onRemove),
        ]),
        if (error != null) Text(error!, style: text.labelSmall?.copyWith(color: DfColors.danger)),
        for (final c in children) Padding(padding: const EdgeInsets.only(top: DfSpacing.xxs), child: c),
      ]),
    );
  }
}
