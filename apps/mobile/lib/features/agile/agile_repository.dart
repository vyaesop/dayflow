import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/realtime/realtime_client.dart';
import 'agile_models.dart';

/// The agile endpoints (`docs/api/agile.md`). Screens go through the
/// providers below; tests override [agileRepositoryProvider] with a fake.
class AgileRepository {
  AgileRepository(this._api);

  final ApiClient _api;

  // settings
  Future<AgileSettings> settings(String boardId) async => AgileSettings.fromJson(await _api.get('/boards/$boardId/agile'));

  Future<AgileSettings> updateSettings(String boardId, Map<String, dynamic> patch) async =>
      AgileSettings.fromJson(await _api.patch('/boards/$boardId/agile', body: patch));

  Future<List<AgileItem>> items(String boardId) async {
    final json = await _api.get('/boards/$boardId/agile/items');
    return [for (final i in (json['items'] as List<dynamic>? ?? const [])) AgileItem.fromJson(i as Map<String, dynamic>)];
  }

  /// Imports older status changes from the activity log (safe to repeat);
  /// returns how many were added.
  Future<int> backfillHistory(String boardId) async =>
      (await _api.post('/boards/$boardId/agile/backfill-history'))['inserted'] as int? ?? 0;

  // sprints & backlog
  Future<BacklogData> backlog(String boardId) async => BacklogData.fromJson(await _api.get('/boards/$boardId/backlog'));

  Future<List<Sprint>> sprints(String boardId, {bool includeClosed = true}) async => [
        for (final s in await _api.getList('/boards/$boardId/sprints', query: {if (includeClosed) 'includeClosed': 'true'}))
          Sprint.fromJson(s as Map<String, dynamic>),
      ];

  Future<Sprint> createSprint(String boardId, Map<String, dynamic> body) async =>
      Sprint.fromJson(await _api.post('/boards/$boardId/sprints', body: body));

  Future<Sprint> updateSprint(String sprintId, Map<String, dynamic> body) async =>
      Sprint.fromJson(await _api.patch('/sprints/$sprintId', body: body));

  Future<void> deleteSprint(String sprintId) => _api.delete('/sprints/$sprintId');

  Future<void> addToSprint(String sprintId, List<String> itemIds) => _api.post('/sprints/$sprintId/items', body: {'itemIds': itemIds});

  Future<void> removeFromSprint(String sprintId, List<String> itemIds) =>
      _api.post('/sprints/$sprintId/items/remove', body: {'itemIds': itemIds});

  Future<void> startSprint(String sprintId, {String? startDate, String? endDate}) => _api.post(
        '/sprints/$sprintId/start',
        body: {'startDate': ?startDate, 'endDate': ?endDate},
      );

  /// [moveOpenItemsTo]: `backlog`, `new_sprint` or a planned sprint id.
  Future<Map<String, dynamic>> completeSprint(String sprintId, String moveOpenItemsTo) =>
      _api.post('/sprints/$sprintId/complete', body: {'moveOpenItemsTo': moveOpenItemsTo});

  /// Board-wide fractional rank: [itemIds] go after [afterItemId] (null = top)
  /// or before [beforeItemId].
  Future<void> rank(String boardId, List<String> itemIds, {String? afterItemId, String? beforeItemId, bool top = false}) => _api.post(
        '/boards/$boardId/backlog/rank',
        body: {
          'itemIds': itemIds,
          if (top) 'afterItemId': null else 'afterItemId': ?afterItemId,
          'beforeItemId': ?beforeItemId,
        },
      );

  // releases
  Future<List<Release>> releases(String boardId) async => [
        for (final r in await _api.getList('/boards/$boardId/releases')) Release.fromJson(r as Map<String, dynamic>),
      ];

  Future<Release> createRelease(String boardId, Map<String, dynamic> body) async =>
      Release.fromJson(await _api.post('/boards/$boardId/releases', body: body));

  Future<Release> updateRelease(String releaseId, Map<String, dynamic> body) async =>
      Release.fromJson(await _api.patch('/releases/$releaseId', body: body));

  Future<void> deleteRelease(String releaseId) => _api.delete('/releases/$releaseId');

  Future<void> setFixVersions(String itemId, List<String> releaseIds) => _api.put('/items/$itemId/fix-versions', body: {'releaseIds': releaseIds});

  Future<ReleaseNotes> releaseNotes(String releaseId) async => ReleaseNotes.fromJson(await _api.get('/releases/$releaseId/notes'));

  /// [unresolved]: `move` (to [moveToReleaseId]), `remove` or `keep`; null
  /// asks the server, which answers 422 `release_has_unresolved_items` when
  /// there are any.
  Future<void> release(String releaseId, {String? unresolved, String? moveToReleaseId}) => _api.post(
        '/releases/$releaseId/release',
        body: {'unresolved': ?unresolved, 'moveToReleaseId': ?moveToReleaseId},
      );

  Future<void> unrelease(String releaseId) => _api.post('/releases/$releaseId/unrelease');

  // reports
  Future<BurndownReport> burndown(String sprintId, {String unit = 'points'}) async =>
      BurndownReport.fromJson(await _api.get('/sprints/$sprintId/burndown', query: {'unit': unit}));

  Future<VelocityReport> velocity(String boardId, {String unit = 'points', int limit = 10}) async =>
      VelocityReport.fromJson(await _api.get('/boards/$boardId/reports/velocity', query: {'unit': unit, 'limit': '$limit'}));

  Future<CumulativeFlowReport> cumulativeFlow(String boardId, {required String from, required String to}) async =>
      CumulativeFlowReport.fromJson(await _api.get('/boards/$boardId/reports/cumulative-flow', query: {'from': from, 'to': to}));

  Future<CycleTimeReport> cycleTime(String boardId, {required String from, required String to}) async =>
      CycleTimeReport.fromJson(await _api.get('/boards/$boardId/reports/cycle-time', query: {'from': from, 'to': to}));

  /// [groupBy] `month` / `quarter` adds `periods` (EC months / EFY quarters
  /// for Ethiopian-calendar organisations).
  Future<CreatedVsResolvedReport> createdVsResolved(String boardId, {required String from, required String to, String? groupBy}) async =>
      CreatedVsResolvedReport.fromJson(await _api.get(
        '/boards/$boardId/reports/created-vs-resolved',
        query: {'from': from, 'to': to, 'groupBy': ?groupBy},
      ));
}

final agileRepositoryProvider = Provider<AgileRepository>((ref) => AgileRepository(ApiClient.instance));

// ---------------------------------------------------------------- freshness

/// Bumped when someone else changes the board's agile data (realtime), so
/// the providers below refetch. Our own writes invalidate them directly.
final agileRevisionProvider = NotifierProvider.autoDispose.family<AgileRevision, int, String>(AgileRevision.new);

class AgileRevision extends AutoDisposeFamilyNotifier<int, String> {
  Timer? _debounce;

  @override
  int build(String boardId) {
    final sub = RealtimeClient.instance.events.where((e) => e.boardId == boardId && _relevant(e)).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), () => state++);
    });
    ref.onDispose(() {
      _debounce?.cancel();
      sub.cancel();
    });
    return 0;
  }

  /// Sprint/rank/release changes, cells (sprint, type, estimate, status) and
  /// item lifecycle; never presence.
  static bool _relevant(BoardEvent e) =>
      !e.type.startsWith('presence') && (e.type != 'board.updated' || e.patch?['agile'] != null || e.patch == null);

  void bump() => state++;
}

final agileSettingsProvider = FutureProvider.autoDispose.family<AgileSettings, String>((ref, boardId) {
  ref.watch(agileRevisionProvider(boardId));
  return ref.watch(agileRepositoryProvider).settings(boardId);
});

final backlogProvider = FutureProvider.autoDispose.family<BacklogData, String>((ref, boardId) {
  ref.watch(agileRevisionProvider(boardId));
  return ref.watch(agileRepositoryProvider).backlog(boardId);
});

final agileItemsProvider = FutureProvider.autoDispose.family<List<AgileItem>, String>((ref, boardId) {
  ref.watch(agileRevisionProvider(boardId));
  return ref.watch(agileRepositoryProvider).items(boardId);
});

/// Every sprint of the board, closed ones included (sprint column chips,
/// report pickers).
final sprintsProvider = FutureProvider.autoDispose.family<List<Sprint>, String>((ref, boardId) {
  ref.watch(agileRevisionProvider(boardId));
  return ref.watch(agileRepositoryProvider).sprints(boardId);
});

final releasesProvider = FutureProvider.autoDispose.family<List<Release>, String>((ref, boardId) {
  ref.watch(agileRevisionProvider(boardId));
  return ref.watch(agileRepositoryProvider).releases(boardId);
});

final releaseNotesProvider = FutureProvider.autoDispose.family<ReleaseNotes, String>((ref, releaseId) {
  return ref.watch(agileRepositoryProvider).releaseNotes(releaseId);
});

/// Refetches everything agile for a board after one of our own writes.
void refreshAgile(WidgetRef ref, String boardId) => ref.read(agileRevisionProvider(boardId).notifier).bump();

// ------------------------------------------------------- column → board map

/// Which board each loaded column belongs to. Sprint / item-type cell chips
/// only get the column, so they look the board up here to resolve sprint
/// names and type definitions. Filled by the board controller on load.
abstract final class AgileColumnDirectory {
  static final Map<String, String> _boards = {};

  static void register(String boardId, Iterable<BoardColumn> columns) {
    for (final c in columns) {
      if (c.type == 'sprint' || c.type == 'item_type') _boards[c.id] = boardId;
    }
  }

  static String? boardOf(String columnId) => _boards[columnId];
}
