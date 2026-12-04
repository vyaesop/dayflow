/// Localized sentences for automation rules, and client-side validation that
/// mirrors the server's (`apps/api/src/modules/automations/automation-config.ts`).
library;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import 'automation_models.dart';

// ------------------------------------------------------------ name lookups

/// Names for the ids a rule refers to.
class AutomationNames {
  const AutomationNames({required this.board, this.members = const [], this.boards = const {}});

  final BoardDetail board;
  final List<BoardMember> members;

  /// Other boards (id → name), for move-to-board.
  final Map<String, String> boards;

  BoardColumn? columnOf(Object? id) => board.columns.where((c) => c.id == id).firstOrNull;

  String column(AppLocalizations l10n, Object? id) => columnOf(id)?.title ?? l10n.autoMissingColumn;

  String label(AppLocalizations l10n, Object? columnId, Object? labelId) =>
      columnOf(columnId)?.statusLabels.where((l) => l.id == labelId).firstOrNull?.label ?? l10n.autoMissingLabel;

  String group(AppLocalizations l10n, Object? id) =>
      board.groups.where((g) => g.id == id).firstOrNull?.title ?? l10n.autoMissingGroup(l10n.term.group.one, l10n.term.group.oneCap);

  String user(AppLocalizations l10n, Object? id) =>
      members.where((m) => m.userId == id).firstOrNull?.fullName ??
      board.members.where((m) => m.userId == id).firstOrNull?.fullName ??
      l10n.commonSomeone;

  /// A cell value of [columnId] as plain text (`{labelId}` → label name, …).
  String value(AppLocalizations l10n, Object? columnId, Object? value) {
    if (value == null) return l10n.autoValueEmpty;
    if (value is! Map) return '$value';
    final column = columnOf(columnId);
    if (value['labelId'] is String) return label(l10n, columnId, value['labelId']);
    if (value['userIds'] is List) return joinAnd(l10n, [for (final id in value['userIds'] as List) user(l10n, id)]);
    if (value['checked'] == true) return l10n.autoValueChecked;
    if (value['optionIds'] is List && column != null) {
      return joinAnd(l10n, [
        for (final id in value['optionIds'] as List)
          column.options.where((o) => o['id'] == id).firstOrNull?['label']?.toString() ?? '$id',
      ]);
    }
    for (final key in const ['date', 'number', 'text', 'rating', 'url', 'email', 'phone']) {
      if (value[key] != null) return '${value[key]}';
    }
    return l10n.autoValueSet;
  }
}

/// "a, b and c" in the active language.
String joinAnd(AppLocalizations l10n, List<String> parts) {
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first;
  return '${parts.sublist(0, parts.length - 1).join(', ')} ${l10n.autoAnd} ${parts.last}';
}

// --------------------------------------------------------------- sentences

/// "When Status changes to Done".
String triggerSentence(AppLocalizations l10n, Terms terms, AutomationNames names, String type, Map<String, dynamic> c) {
  final item = terms.item.one;
  String col() => names.column(l10n, c['columnId']);
  String? time() => c['time'] is String ? c['time'] as String : null;
  switch (type) {
    case 'item_created':
      return l10n.autoTrigItemCreated(item);
    case 'subitem_created':
      return l10n.autoTrigItemCreated(terms.subitem.one);
    case 'column_changed':
      if (!c.containsKey('value')) return l10n.autoTrigColumnChanged(col());
      if (c['value'] == null) return l10n.autoTrigColumnCleared(col());
      return l10n.autoTrigColumnChangedTo(col(), names.value(l10n, c['columnId'], c['value']));
    case 'status_changed':
      final from = c['fromLabelId'] == null ? null : names.label(l10n, c['columnId'], c['fromLabelId']);
      final to = c['toLabelId'] == null ? null : names.label(l10n, c['columnId'], c['toLabelId']);
      if (from != null && to != null) return l10n.autoTrigStatusFromTo(col(), from, to);
      if (to != null) return l10n.autoTrigColumnChangedTo(col(), to);
      if (from != null) return l10n.autoTrigStatusFrom(col(), from);
      return l10n.autoTrigColumnChanged(col());
    case 'item_moved_to_group':
      return c['groupId'] == null
          ? l10n.autoTrigMovedAnyGroup(item, terms.group.one)
          : l10n.autoTrigMovedToGroup(item, names.group(l10n, c['groupId']));
    case 'person_assigned':
      return c['userId'] == null
          ? l10n.autoTrigPersonAssigned(col())
          : l10n.autoTrigUserAssigned(names.user(l10n, c['userId']), col());
    case 'update_posted':
      return l10n.autoTrigUpdatePosted(terms.update.one);
    case 'date_arrives':
      final offset = (c['offsetDays'] as num?)?.toInt() ?? 0;
      final at = time();
      final base = offset == 0
          ? l10n.autoTrigDateArrives(col())
          : offset < 0
              ? l10n.autoTrigDaysBefore(-offset, col())
              : l10n.autoTrigDaysAfter(offset, col());
      return at == null ? base : l10n.autoAtTime(base, at);
    case 'recurring':
      final at = time() ?? '09:00';
      return switch (c['frequency']) {
        'weekly' => l10n.autoTrigEveryWeek(weekdaysText(l10n, c['weekdays']), at),
        'monthly' => _monthlyText(l10n, c, at),
        'quarterly' => _quarterlyText(l10n, c, at),
        _ => l10n.autoTrigEveryDay(at),
      };
    case 'item_archived':
      return l10n.autoTrigItemArchived(item);
    case 'file_version_added':
      return c['columnId'] == null ? l10n.autoTrigFileVersion : l10n.autoTrigFileVersionIn(col());
    case 'approval_approved':
      return l10n.autoTrigApproved(col());
    case 'approval_rejected':
      return l10n.autoTrigRejected(col());
    case 'approval_step_reached':
      final step = (c['step'] as num?)?.toInt();
      return step == null ? l10n.autoTrigAnyStep(col()) : l10n.autoTrigStep(col(), step + 1);
    default:
      return type;
  }
}

/// "Mon, Wed and Fri" for `[1, 3, 5]` (0 = Sunday).
String weekdaysText(AppLocalizations l10n, Object? raw) {
  final days = [for (final d in (raw is List ? raw : const [])) if (d is num) d.toInt()]..sort();
  return joinAnd(l10n, [for (final d in days) weekdayName(l10n, d)]);
}

/// Short weekday name; 0 = Sunday … 6 = Saturday (the API's numbering).
String weekdayName(AppLocalizations l10n, int day) {
  // 2023-01-01 was a Sunday.
  return DateFormat.E(l10n.localeName).format(DateTime(2023, 1, 1 + day));
}

/// "notify Ada", "move the item to Done", …
String actionSentence(AppLocalizations l10n, Terms terms, AutomationNames names, Map<String, dynamic> a) {
  final item = terms.item.one;
  String col() => names.column(l10n, a['columnId']);
  switch (a['type']) {
    case 'notify':
      return l10n.autoActNotify(recipientsText(l10n, terms, names, a['recipients']));
    case 'set_column':
      final dynamic_ = a['dynamic'];
      if (dynamic_ is Map) {
        switch (dynamic_['kind']) {
          case 'today':
            final offset = (dynamic_['offsetDays'] as num?)?.toInt() ?? 0;
            if (offset == 0) return l10n.autoActSetToday(col());
            return offset > 0 ? l10n.autoActSetTodayPlus(col(), offset) : l10n.autoActSetTodayMinus(col(), -offset);
          case 'trigger_user':
            return l10n.autoActAssignTriggerUser(col());
          case 'item_creator':
            return l10n.autoActAssignCreator(col(), item);
        }
      }
      return l10n.autoActSetColumn(col(), names.value(l10n, a['columnId'], a['value']));
    case 'clear_column':
      return l10n.autoActClear(col());
    case 'assign_creator':
      return l10n.autoActAssignCreator(col(), item);
    case 'move_to_group':
      return l10n.autoActMoveToGroup(item, names.group(l10n, a['groupId']));
    case 'move_to_board':
      return l10n.autoActMoveToBoard(item, names.boards[a['boardId']] ?? l10n.autoAnotherBoard(terms.board.one));
    case 'duplicate_item':
      return l10n.autoActDuplicate(item);
    case 'create_item':
      return l10n.autoActCreateItem(item, names.group(l10n, a['groupId']));
    case 'create_subitem':
      return l10n.autoActCreateSubitem(terms.subitem.one);
    case 'archive_item':
      return l10n.autoActArchive(item);
    case 'delete_item':
      return l10n.autoActDelete(item);
    case 'create_update':
      return l10n.autoActPostUpdate(terms.update.one);
    case 'submit_for_approval':
      return l10n.autoActSubmitApproval(col());
    default:
      return '${a['type']}';
  }
}

String recipientsText(AppLocalizations l10n, Terms terms, AutomationNames names, Object? raw) {
  final r = raw is Map ? raw : const {};
  final parts = <String>[
    for (final id in (r['userIds'] is List ? r['userIds'] as List : const [])) names.user(l10n, id),
    for (final id in (r['peopleColumnIds'] is List ? r['peopleColumnIds'] as List : const []))
      l10n.autoRecipientColumn(names.column(l10n, id)),
    if (r['itemCreator'] == true) l10n.autoRecipientCreator(terms.item.one),
    if (r['triggerUser'] == true) l10n.autoRecipientTriggerUser,
  ];
  return parts.isEmpty ? l10n.autoRecipientNobody : joinAnd(l10n, parts);
}

/// The whole rule: "When …, if 2 conditions match, notify … and move …".
String ruleSentence(
  AppLocalizations l10n,
  Terms terms,
  AutomationNames names, {
  required String triggerType,
  required Map<String, dynamic> triggerConfig,
  required int conditionCount,
  required List<Map<String, dynamic>> actions,
}) {
  final when = triggerSentence(l10n, terms, names, triggerType, triggerConfig);
  final then = joinAnd(l10n, [for (final a in actions) actionSentence(l10n, terms, names, a)]);
  return conditionCount == 0 ? l10n.autoRuleSentence(when, then) : l10n.autoRuleSentenceIf(when, conditionCount, then);
}

extension AutomationSentences on BuildContext {
  String ruleText(AutomationRule rule, AutomationNames names) => ruleSentence(
        l10n,
        term,
        names,
        triggerType: rule.triggerType,
        triggerConfig: rule.triggerConfig,
        conditionCount: rule.conditions?.rules.length ?? 0,
        actions: rule.actions,
      );
}

// --------------------------------------------------------------- validation

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

bool isHhMm(Object? v) => v is String && _hhmm.hasMatch(v);

/// Problems with [draft], keyed by field path (`trigger.columnId`,
/// `actions.1.groupId`, `conditions`, …) — the same paths the server reports,
/// so a server 400 lands on the same field. Empty = valid.
Map<String, String> validateRuleDraft(AppLocalizations l10n, Terms terms, RuleDraft draft, BoardDetail board) {
  final errors = <String, String>{};
  void err(String path, String message) => errors.putIfAbsent(path, () => message);

  final type = draft.triggerType;
  final c = draft.triggerConfig;
  final scheduled = scheduledTriggers.contains(type);
  final itemScope = type == 'subitem_created' ? 'subitems' : 'items';

  BoardColumn? column(String path, Object? id, {List<String>? types, String scope = 'items', bool required = true}) {
    if (id == null || id == '') {
      if (required) err(path, l10n.autoErrPickColumn);
      return null;
    }
    final col = board.columns.where((c) => c.id == id).firstOrNull;
    if (col == null) {
      err(path, l10n.autoErrColumnGone);
      return null;
    }
    if (col.scope != scope || (types != null && !types.contains(col.type))) {
      err(path, l10n.autoErrPickColumn);
      return null;
    }
    return col;
  }

  void label(String path, BoardColumn? col, Object? labelId) {
    if (col == null || labelId == null) return;
    if (!col.statusLabels.any((l) => l.id == labelId)) err(path, l10n.autoErrLabelGone);
  }

  void group(String path, Object? id, {bool required = true}) {
    if (id == null || id == '') {
      if (required) err(path, l10n.autoErrPickGroup(terms.group.one));
      return;
    }
    if (!board.groups.any((g) => g.id == id)) err(path, l10n.autoErrGroupGone(terms.group.oneCap));
  }

  void template(String path, Object? text) {
    final s = text is String ? text.trim() : '';
    if (s.isEmpty) {
      err(path, l10n.autoErrText);
    } else if (s.length > maxTemplateLength) {
      err(path, l10n.autoErrTooLong);
    }
  }

  bool settable(BoardColumn col) => !readOnlyColumnTypes.contains(col.type) && col.type != 'files';

  // ---- trigger
  switch (type) {
    case 'column_changed':
      final col = column('trigger.columnId', c['columnId']);
      if (col != null && readOnlyColumnTypes.contains(col.type)) err('trigger.columnId', l10n.autoErrReadOnlyColumn);
    case 'status_changed':
      final col = column('trigger.columnId', c['columnId'], types: ['status']);
      label('trigger.fromLabelId', col, c['fromLabelId']);
      label('trigger.toLabelId', col, c['toLabelId']);
    case 'item_moved_to_group':
      group('trigger.groupId', c['groupId'], required: false);
    case 'person_assigned':
      column('trigger.columnId', c['columnId'], types: ['people']);
    case 'date_arrives':
      column('trigger.columnId', c['columnId'], types: ['date']);
      final offset = c['offsetDays'];
      if (offset != null && (offset is! int || offset < -365 || offset > 365)) err('trigger.offsetDays', l10n.autoErrOffset);
      if (c['time'] != null && !isHhMm(c['time'])) err('trigger.time', l10n.autoErrTime);
    case 'recurring':
      if (!const ['daily', 'weekly', 'monthly', 'quarterly'].contains(c['frequency'])) err('trigger.frequency', l10n.autoErrValue);
      if (!isHhMm(c['time'])) err('trigger.time', l10n.autoErrTime);
      if (c['frequency'] == 'weekly' && (c['weekdays'] is! List || (c['weekdays'] as List).isEmpty)) {
        err('trigger.weekdays', l10n.autoErrWeekdays);
      }
      final day = c['dayOfMonth'];
      final lastDay = c['lastDay'] == true;
      final maxDay = c['calendar'] == 'ethiopian' ? 30 : 31;
      if (c['frequency'] == 'monthly' && !lastDay && (day is! int || day < 1 || day > maxDay)) err('trigger.dayOfMonth', l10n.autoErrDayOfMonth);
      final dayOfQuarter = c['dayOfQuarter'];
      if (c['frequency'] == 'quarterly' && !lastDay && (dayOfQuarter is! int || dayOfQuarter < 1 || dayOfQuarter > 92)) {
        err('trigger.dayOfQuarter', l10n.autoErrValue);
      }
    case 'file_version_added':
      column('trigger.columnId', c['columnId'], types: ['files'], required: false);
    case 'approval_approved' || 'approval_rejected':
      column('trigger.columnId', c['columnId'], types: ['approval']);
    case 'approval_step_reached':
      final col = column('trigger.columnId', c['columnId'], types: ['approval']);
      final step = c['step'];
      final steps = (col?.settings['steps'] as List<dynamic>? ?? const []).length;
      if (col != null && step is int && step >= steps) err('trigger.step', l10n.autoErrStep);
  }

  // ---- conditions
  if (draft.conditions.rules.isNotEmpty) {
    if (itemlessTriggers.contains(type)) {
      err('conditions', l10n.autoErrNoConditions(l10n.term.item.one, l10n.term.item.oneCap));
    } else if (draft.conditions.rules.length > maxAutomationConditions) {
      err('conditions', l10n.autoErrTooMany(maxAutomationConditions));
    }
  }

  // ---- actions
  if (draft.actions.isEmpty) err('actions', l10n.autoErrNoActions);
  if (draft.actions.length > maxAutomationActions) err('actions', l10n.autoErrTooMany(maxAutomationActions));
  var hasItem = !itemlessTriggers.contains(type);
  for (final (i, a) in draft.actions.indexed) {
    final path = 'actions.$i';
    final t = a['type'] as String? ?? '';
    if (i > 0 && terminalActions.contains(draft.actions[i - 1]['type'])) {
      err(path, l10n.autoErrAfterTerminal(terms.item.one, l10n.term.board.one, l10n.term.board.oneCap));
    }
    if (itemActions.contains(t) && !hasItem) err(path, l10n.autoErrNeedsItem(terms.item.one));
    if (type == 'item_archived' && !archivedItemActions.contains(t)) err(path, l10n.autoErrArchived(terms.item.one));
    switch (t) {
      case 'notify':
        final r = a['recipients'] is Map ? a['recipients'] as Map : const {};
        final users = r['userIds'] is List ? r['userIds'] as List : const [];
        final cols = r['peopleColumnIds'] is List ? r['peopleColumnIds'] as List : const [];
        for (final id in cols) {
          column('$path.recipients', id, types: ['people'], scope: itemScope);
        }
        if (r['triggerUser'] == true && scheduled) err('$path.recipients', l10n.autoErrNoTriggerUser);
        if (!hasItem && (cols.isNotEmpty || r['itemCreator'] == true)) err('$path.recipients', l10n.autoErrNoItemYet(terms.item.one));
        if (users.isEmpty && cols.isEmpty && r['itemCreator'] != true && r['triggerUser'] != true) {
          err('$path.recipients', l10n.autoErrRecipients);
        }
        template('$path.message', a['message']);
      case 'set_column':
        final col = column('$path.columnId', a['columnId'], scope: itemScope);
        final dyn = a['dynamic'];
        if (col == null) break;
        if (dyn is Map) {
          final kind = dyn['kind'];
          if (kind == 'today' && col.type != 'date') err('$path.columnId', l10n.autoErrPickColumn);
          if ((kind == 'trigger_user' || kind == 'item_creator') && col.type != 'people') err('$path.columnId', l10n.autoErrPickColumn);
          if (kind == 'trigger_user' && scheduled) err('$path.dynamic', l10n.autoErrNoTriggerUser);
          if (kind == 'today') {
            final offset = dyn['offsetDays'];
            if (offset != null && (offset is! int || offset < -3650 || offset > 3650)) err('$path.dynamic', l10n.autoErrValue);
          }
        } else {
          if (!settable(col)) {
            err('$path.columnId', l10n.autoErrReadOnlyColumn);
          } else if (a['value'] == null) {
            err('$path.value', l10n.autoErrValue);
          }
        }
        if (a['mode'] != null && col.type != 'people') err('$path.mode', l10n.autoErrValue);
      case 'clear_column':
        final col = column('$path.columnId', a['columnId'], scope: itemScope);
        if (col != null && readOnlyColumnTypes.contains(col.type)) err('$path.columnId', l10n.autoErrReadOnlyColumn);
      case 'assign_creator':
        column('$path.columnId', a['columnId'], types: ['people'], scope: itemScope);
      case 'move_to_group':
        if (itemScope == 'subitems') err(path, l10n.autoErrSubitemMove(terms.subitem.manyCap));
        group('$path.groupId', a['groupId']);
      case 'move_to_board':
        if (itemScope == 'subitems') err(path, l10n.autoErrSubitemMove(terms.subitem.manyCap));
        if (a['boardId'] == null || a['boardId'] == '') {
          err('$path.boardId', l10n.autoErrPickBoard(terms.board.one));
        } else if (a['boardId'] == board.id) {
          err('$path.boardId', l10n.autoErrSameBoard(terms.item.one, terms.board.one));
        } else if (a['groupId'] == null || a['groupId'] == '') {
          err('$path.groupId', l10n.autoErrPickGroup(terms.group.one));
        }
      case 'create_item':
        group('$path.groupId', a['groupId']);
        template('$path.name', a['name']);
        if (a['name'] is String && (a['name'] as String).trim().length > 500) err('$path.name', l10n.autoErrTooLong);
      case 'create_subitem':
        if (itemScope == 'subitems') err(path, l10n.autoErrNestedSubitems(terms.subitem.manyCap));
        template('$path.name', a['name']);
        if (a['name'] is String && (a['name'] as String).trim().length > 500) err('$path.name', l10n.autoErrTooLong);
      case 'create_update':
        template('$path.body', a['body']);
      case 'submit_for_approval':
        column('$path.columnId', a['columnId'], types: ['approval'], scope: itemScope);
      case 'duplicate_item' || 'archive_item' || 'delete_item':
        break;
      default:
        err(path, l10n.autoErrValue);
    }
    if (t == 'create_item') hasItem = true;
  }

  if (draft.timezone.trim().isEmpty) err('timezone', l10n.autoErrValue);
  if (draft.name.trim().length > 200) err('name', l10n.autoErrTooLong);
  return errors;
}

/// Maps a server error `path` (`trigger.config.toLabelId`,
/// `actions.1.recipients.userIds.0`) to the builder's field keys.
String builderFieldFor(String? serverPath) {
  if (serverPath == null || serverPath.isEmpty) return 'form';
  final parts = serverPath.split('.').where((p) => p != 'config').toList();
  switch (parts.first) {
    case 'trigger':
      if (parts.length < 2) return 'trigger';
      return 'trigger.${parts[1]}';
    case 'actions':
      if (parts.length < 2 || int.tryParse(parts[1]) == null) return 'actions';
      final base = 'actions.${parts[1]}';
      if (parts.length < 3) return base;
      const fields = {'columnId', 'value', 'dynamic', 'mode', 'recipients', 'message', 'groupId', 'boardId', 'name', 'body'};
      return fields.contains(parts[2]) ? '$base.${parts[2]}' : base;
    case 'conditions':
      return 'conditions';
    case 'timezone' || 'name':
      return parts.first;
    default:
      return 'form';
  }
}

/// Column types a `set_column` action can write.
bool columnSettableByAutomation(BoardColumn column) =>
    !readOnlyColumnTypes.contains(column.type) && column.type != 'files' && column.type != 'approval';

/// A monthly schedule: Gregorian or Ethiopian months (Pagume counts as a
/// month), a day of the month or the last day.
String _monthlyText(AppLocalizations l10n, Map<String, dynamic> c, String at) {
  final ethiopian = c['calendar'] == 'ethiopian';
  if (c['lastDay'] == true) return ethiopian ? l10n.autoTrigLastDayOfEcMonth(at) : l10n.autoTrigLastDayOfMonth(at);
  final day = '${c['dayOfMonth'] ?? 1}';
  return ethiopian ? l10n.autoTrigEveryEcMonth(day, at) : l10n.autoTrigEveryMonth(day, at);
}

/// A quarterly schedule: Gregorian, Ethiopian calendar or EFY quarters.
String _quarterlyText(AppLocalizations l10n, Map<String, dynamic> c, String at) {
  final period = switch (c['calendar']) {
    'efy' => l10n.autoPeriodEfyQuarter,
    'ethiopian' => l10n.autoPeriodEcQuarter,
    _ => l10n.autoPeriodQuarter,
  };
  if (c['lastDay'] == true) return l10n.autoTrigQuarterLastDay(period, at);
  return l10n.autoTrigQuarterDay('${c['dayOfQuarter'] ?? 1}', period, at);
}
