/// Data layer for the relation and computed column types (docs/api/relations.md,
/// docs/api/formulas.md): computed values, formula validation, time entries
/// and the item/board lookups their editors need.
///
/// Cell editors have no `WidgetRef`, so the API is a replaceable singleton:
/// widget tests assign a fake to [RelationsApi.instance].
library;

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';

Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};

/// One function of `GET /formulas/functions`.
class FormulaFunction {
  const FormulaFunction({required this.name, required this.minArgs, this.maxArgs, this.params = const [], this.returns = 'any'});

  final String name;
  final int minArgs;

  /// Null = variadic.
  final int? maxArgs;
  final List<String> params;
  final String returns;

  /// `IF(boolean, any, any?)`-style signature for the function list.
  String get signature {
    final parts = <String>[
      for (final (i, p) in params.indexed) i >= minArgs ? '$p?' : p,
      if (maxArgs == null) '…',
    ];
    return '$name(${parts.join(', ')})';
  }

  factory FormulaFunction.fromJson(Map<String, dynamic> json) => FormulaFunction(
        name: json['name'] as String? ?? '',
        minArgs: (json['minArgs'] as num?)?.toInt() ?? 0,
        maxArgs: (json['maxArgs'] as num?)?.toInt(),
        params: [for (final p in (json['params'] as List<dynamic>? ?? const [])) '$p'],
        returns: json['returns'] as String? ?? 'any',
      );
}

/// A successful `POST /boards/:id/formulas/validate`.
class FormulaValidation {
  const FormulaValidation({required this.formula, required this.display, required this.resultType});

  /// Canonical form (`{<columnId>}` references) — what is saved.
  final String formula;

  /// The canonical form with column titles (`{Budget} * 2`).
  final String display;
  final String resultType;

  factory FormulaValidation.fromJson(Map<String, dynamic> json) => FormulaValidation(
        formula: json['formula'] as String? ?? '',
        display: json['display'] as String? ?? '',
        resultType: json['resultType'] as String? ?? 'any',
      );
}

/// One row of `GET /items/:id/columns/:columnId/time-entries`.
class TimeEntry {
  const TimeEntry({
    required this.id,
    required this.userId,
    required this.userName,
    required this.startedAt,
    this.endedAt,
    this.durationSeconds,
    this.note,
    this.source = 'timer',
    this.running = false,
  });

  final String id;
  final String userId;
  final String userName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int? durationSeconds;
  final String? note;
  final String source;
  final bool running;

  /// Elapsed seconds; a running entry counts up to [now].
  int secondsAt(DateTime now) => running || durationSeconds == null
      ? now.difference(startedAt).inSeconds.clamp(0, 1 << 31)
      : durationSeconds!;

  factory TimeEntry.fromJson(Map<String, dynamic> json) {
    final user = _map(json['user']);
    return TimeEntry(
      id: json['id'] as String,
      userId: user['userId'] as String? ?? '',
      userName: user['fullName'] as String? ?? '',
      startedAt: DateTime.parse(json['startedAt'] as String).toLocal(),
      endedAt: json['endedAt'] is String ? DateTime.parse(json['endedAt'] as String).toLocal() : null,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      note: json['note'] as String?,
      source: json['source'] as String? ?? 'timer',
      running: json['running'] as bool? ?? false,
    );
  }
}

/// A time tracking cell: `{totalSeconds, completedSeconds, running:[{userId,startedAt}], entryCount, asOf}`.
class TimeTrackingValue {
  const TimeTrackingValue({this.completedSeconds = 0, this.totalSeconds = 0, this.running = const [], this.entryCount = 0});

  final int completedSeconds;
  final int totalSeconds;
  final List<({String userId, DateTime startedAt})> running;
  final int entryCount;

  bool get isRunning => running.isNotEmpty;
  bool runningFor(String? userId) => userId != null && running.any((r) => r.userId == userId);

  /// Total at [now]: completed time plus every running timer ticked from its start.
  int secondsAt(DateTime now) {
    if (running.isEmpty) return totalSeconds;
    var total = completedSeconds;
    for (final r in running) {
      final s = now.difference(r.startedAt).inSeconds;
      if (s > 0) total += s;
    }
    return total;
  }

  factory TimeTrackingValue.fromCell(Map<String, dynamic>? cell) {
    if (cell == null) return const TimeTrackingValue();
    final total = (cell['totalSeconds'] as num?)?.toInt() ?? 0;
    return TimeTrackingValue(
      totalSeconds: total,
      completedSeconds: (cell['completedSeconds'] as num?)?.toInt() ?? total,
      entryCount: (cell['entryCount'] as num?)?.toInt() ?? 0,
      running: [
        for (final r in (cell['running'] as List<dynamic>? ?? const []))
          if (r is Map && r['startedAt'] is String && DateTime.tryParse(r['startedAt'] as String) != null)
            (userId: '${r['userId']}', startedAt: DateTime.parse(r['startedAt'] as String).toLocal()),
      ],
    );
  }
}

/// `H:MM:SS` (hours unbounded).
String formatDuration(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  return '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
}

/// A candidate item for a dependency / connect editor (`POST /items/query`).
class ItemRef {
  const ItemRef({required this.id, required this.name, required this.boardId, this.boardName = '', this.status});

  final String id;
  final String name;
  final String boardId;
  final String boardName;
  final StatusLabel? status;

  factory ItemRef.fromJson(Map<String, dynamic> json) => ItemRef(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        boardId: json['boardId'] as String? ?? '',
        boardName: json['boardName'] as String? ?? '',
        // Link and query payloads carry the label without its id.
        status: json['status'] is Map<String, dynamic>
            ? StatusLabel.fromJson({'id': '', ...json['status'] as Map<String, dynamic>})
            : null,
      );
}

/// Column → board id for the relation types, filled when a board loads
/// (columns do not carry their board id).
abstract final class RelationColumnDirectory {
  static final Map<String, String> _boards = {};

  static void register(String boardId, Iterable<BoardColumn> columns) {
    for (final c in columns) {
      _boards[c.id] = boardId;
    }
  }

  static String? boardOf(String columnId) => _boards[columnId];
}

class RelationsApi {
  RelationsApi([ApiClient? api]) : _apiOverride = api;

  /// Replace in widget tests.
  static RelationsApi instance = RelationsApi();

  final ApiClient? _apiOverride;
  ApiClient get _api => _apiOverride ?? ApiClient.instance;

  // ------------------------------------------------------------- computed

  /// `GET /boards/:id/computed` → itemId → columnId → value.
  Future<Map<String, Map<String, dynamic>>> computed(String boardId, List<String> itemIds) async {
    final json = await _api.get('/boards/$boardId/computed', query: {'itemIds': itemIds.join(',')});
    return {
      for (final e in _map(json['values']).entries) e.key: _map(e.value),
    };
  }

  // ------------------------------------------------------------- formulas

  List<FormulaFunction>? _functions;

  Future<List<FormulaFunction>> formulaFunctions() async {
    final cached = _functions;
    if (cached != null) return cached;
    final list = await _api.getList('/formulas/functions');
    return _functions = [for (final f in list) if (f is Map<String, dynamic>) FormulaFunction.fromJson(f)];
  }

  /// Throws an [ApiException] (400 `Formula error: …`) when invalid.
  Future<FormulaValidation> validateFormula(String boardId, String formula, {String? columnId, String scope = 'items'}) async =>
      FormulaValidation.fromJson(await _api.post('/boards/$boardId/formulas/validate', body: {
        'formula': formula,
        'columnId': ?columnId,
        'scope': scope,
      }));

  // -------------------------------------------------------- time tracking

  String _cell(String itemId, String columnId) => '/items/$itemId/columns/$columnId';

  Future<({List<TimeEntry> entries, Map<String, dynamic>? value})> timeEntries(String itemId, String columnId) async {
    final json = await _api.get('${_cell(itemId, columnId)}/time-entries');
    return (
      entries: [for (final e in (json['entries'] as List<dynamic>? ?? const [])) TimeEntry.fromJson(e as Map<String, dynamic>)],
      value: json['value'] as Map<String, dynamic>?,
    );
  }

  Future<Map<String, dynamic>?> startTimer(String itemId, String columnId) async =>
      (await _api.post('${_cell(itemId, columnId)}/timer/start'))['value'] as Map<String, dynamic>?;

  Future<Map<String, dynamic>?> stopTimer(String itemId, String columnId) async =>
      (await _api.post('${_cell(itemId, columnId)}/timer/stop'))['value'] as Map<String, dynamic>?;

  Future<void> addTimeEntry(String itemId, String columnId, {required DateTime startedAt, required int durationSeconds, String? note}) =>
      _api.post('${_cell(itemId, columnId)}/time-entries', body: {
        'startedAt': startedAt.toUtc().toIso8601String(),
        'durationSeconds': durationSeconds,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      });

  Future<void> updateTimeEntry(String entryId, {required DateTime startedAt, int? durationSeconds, String? note}) =>
      _api.patch('/time-entries/$entryId', body: {
        'startedAt': startedAt.toUtc().toIso8601String(),
        'durationSeconds': ?durationSeconds,
        'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
      });

  Future<void> deleteTimeEntry(String entryId) => _api.delete('/time-entries/$entryId');

  // --------------------------------------------------------------- lookups

  /// Live top-level items on [boardIds] whose name contains [query].
  Future<List<ItemRef>> searchItems(List<String> boardIds, String query) async {
    if (boardIds.isEmpty) return const [];
    final json = await _api.post('/items/query', body: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      'boardIds': boardIds,
      'includeSubitems': false,
      'sort': 'name',
      'limit': 50,
    });
    return [for (final i in (json['items'] as List<dynamic>? ?? const [])) ItemRef.fromJson(i as Map<String, dynamic>)];
  }

  /// Every board the caller can see, `(id, name)`, from `GET /workspaces`.
  Future<List<({String id, String name})>> boards() async {
    final list = await _api.getList('/workspaces');
    return [
      for (final w in list)
        for (final b in (_map(w)['boards'] as List<dynamic>? ?? const []))
          if (b is Map<String, dynamic> && b['id'] is String) (id: b['id'] as String, name: b['name'] as String? ?? ''),
    ];
  }

  /// The columns of another board (mirror targets).
  Future<List<BoardColumn>> boardColumns(String boardId) async {
    final json = await _api.get('/boards/$boardId');
    return [for (final c in (json['columns'] as List<dynamic>? ?? const [])) BoardColumn.fromJson(c as Map<String, dynamic>)];
  }

  /// The board an item lives on (when the column directory does not know it).
  Future<String> boardIdOfItem(String itemId) async => (await _api.get('/items/$itemId'))['boardId'] as String? ?? '';

  /// Writes a link cell (`{itemIds}`) and returns the stored value.
  Future<Map<String, dynamic>?> writeCell(String itemId, String columnId, Map<String, dynamic>? value) async =>
      (await _api.put(_cell(itemId, columnId), body: {'value': value}))['value'] as Map<String, dynamic>?;
}
