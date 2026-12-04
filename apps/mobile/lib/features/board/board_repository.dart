import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/offline/outbox.dart';
import 'board_paging.dart';

/// Every board mutation the client can perform.
///
/// The writes a field worker makes offline — item create, rename, move and
/// cell writes — go through the [Outbox]: sent at once when possible, queued
/// (with an idempotency key) otherwise. See docs/architecture/offline.md.
class BoardRepository {
  BoardRepository(this._api);

  final ApiClient _api;

  Future<BoardDetail> fetch(String boardId) async =>
      BoardDetail.fromJson(await _api.get('/boards/$boardId'));

  /// The board with its items when it has at most [maxItems] of them,
  /// otherwise structure only (columns, groups, views, members, counts).
  Future<BoardLoad> fetchAuto(String boardId, {int maxItems = pagedBoardThreshold}) async =>
      BoardLoad.fromJson(await _api.get('/boards/$boardId', query: {'items': 'auto', 'maxItems': maxItems}));

  /// One page of a board's items, filtered and sorted by the server.
  /// [query] is the `{filters, sort}` body from `serverQueryFor`.
  Future<BoardItemsPage> pageItems(
    String boardId, {
    required Map<String, dynamic> query,
    String? groupId,
    String? cursor,
    int limit = boardPageSize,
  }) async =>
      BoardItemsPage.fromJson(await _api.post('/boards/$boardId/items/query', cacheRead: true, body: {
        ...query,
        'groupId': ?groupId,
        'cursor': ?cursor,
        'limit': limit,
      }));

  Future<void> recordVisit(String boardId) => _api.post('/boards/$boardId/visit');

  Future<bool> toggleFavorite(String boardId) async {
    final json = await _api.post('/boards/$boardId/favorite');
    return json['isFavorite'] as bool? ?? false;
  }

  // ------------------------------------------------------------------- boards

  Future<List<BoardTemplate>> templates() async {
    final list = await _api.getList('/templates');
    return list.map((t) => BoardTemplate.fromJson(t as Map<String, dynamic>)).toList();
  }

  Future<void> deleteTemplate(String templateId) => _api.delete('/templates/$templateId');

  Future<String> createBoard({
    required String name,
    String? workspaceId,
    String? template,
    String? description,
    String? type,
  }) async {
    final json = await _api.post('/boards', body: {
      'name': name,
      'workspaceId': ?workspaceId,
      'template': ?template,
      'description': ?description,
      'type': ?type,
    });
    return json['id'] as String;
  }

  Future<void> renameBoard(String boardId, String name) => _api.patch('/boards/$boardId', body: {'name': name});

  Future<void> updateBoardDescription(String boardId, String description) =>
      _api.patch('/boards/$boardId', body: {'description': description});

  /// Changing visibility takes a board owner or an account admin.
  Future<void> setBoardType(String boardId, String type) => _api.patch('/boards/$boardId', body: {'type': type});

  /// Archive keeps the board (restorable, indefinitely).
  Future<void> archiveBoard(String boardId) => _api.post('/boards/$boardId/archive');

  /// Trash purges after 30 days unless restored.
  Future<void> trashBoard(String boardId) => _api.delete('/boards/$boardId');

  Future<void> restoreBoard(String boardId) => _api.post('/boards/$boardId/restore');

  Future<void> deleteBoardPermanently(String boardId) => _api.delete('/boards/$boardId/permanent');

  /// Duplicates a board. Small boards are copied in the request (201, `id`
  /// set); big ones are copied by a background job (202, `jobId` set, and
  /// the future board's `id`) — follow it with [duplicateStatus].
  Future<({String? id, String? jobId})> duplicateBoard(String boardId, {String? name, required String mode, String? workspaceId}) async {
    final json = await _api.post('/boards/$boardId/duplicate', body: {
      'name': ?name,
      'mode': mode,
      'workspaceId': ?workspaceId,
    });
    final jobId = json['jobId'] as String?;
    return (id: (jobId == null ? json['id'] : json['boardId']) as String?, jobId: jobId);
  }

  /// A background duplication: `{status: queued|running|completed|failed,
  /// boardId, totalItems, copiedItems, failureReason}`.
  Future<Map<String, dynamic>> duplicateStatus(String jobId) => _api.get('/boards/duplications/$jobId');

  Future<BoardTemplate> saveAsTemplate(
    String boardId, {
    required String name,
    String? description,
    required bool includeItems,
  }) async =>
      BoardTemplate.fromJson(await _api.post('/boards/$boardId/save-as-template', body: {
        'name': name,
        'description': ?description,
        'includeItems': includeItems,
      }));

  // -------------------------------------------------------------------- views

  Future<List<BoardView>> views(String boardId) async {
    final list = await _api.getList('/boards/$boardId/views');
    return list.map((v) => BoardView.fromJson(v as Map<String, dynamic>)).toList();
  }

  Future<BoardView> createView(
    String boardId, {
    required String type,
    required String name,
    Map<String, dynamic>? config,
    bool? isDefault,
  }) async =>
      BoardView.fromJson(await _api.post('/boards/$boardId/views', body: {
        'type': type,
        'name': name,
        'config': ?config,
        'isDefault': ?isDefault,
      }));

  Future<BoardView> updateView(String viewId, {String? name, Map<String, dynamic>? config, bool? isDefault}) async =>
      BoardView.fromJson(await _api.patch('/views/$viewId', body: {
        'name': ?name,
        'config': ?config,
        'isDefault': ?isDefault,
      }));

  Future<void> moveView({required String viewId, String? afterViewId}) =>
      _api.post('/views/$viewId/move', body: {'afterViewId': afterViewId});

  Future<BoardView> duplicateView(String viewId) async =>
      BoardView.fromJson(await _api.post('/views/$viewId/duplicate'));

  Future<void> deleteView(String viewId) => _api.delete('/views/$viewId');

  // ------------------------------------------------------------ board members

  Future<BoardMemberList> boardMembers(String boardId) async =>
      BoardMemberList.fromJson(await _api.get('/boards/$boardId/members'));

  Future<BoardMemberList> addBoardMember({
    required String boardId,
    required String userId,
    String role = 'member',
  }) async {
    final json = await _api.post('/boards/$boardId/members', body: {'userId': userId, 'role': role});
    return BoardMemberList.fromJson(json);
  }

  Future<BoardMemberList> changeBoardMemberRole({
    required String boardId,
    required String userId,
    required String role,
  }) async {
    final json = await _api.patch('/boards/$boardId/members/$userId', body: {'role': role});
    return BoardMemberList.fromJson(json);
  }

  Future<BoardMemberList> removeBoardMember({required String boardId, required String userId}) async {
    final json = await _api.delete('/boards/$boardId/members/$userId');
    return BoardMemberList.fromJson(json);
  }

  // ------------------------------------------------- teams and permissions

  /// Adds a team (or changes its role); returns the refreshed member list.
  Future<BoardMemberList> addBoardTeam({required String boardId, required String teamId, String role = 'member'}) async {
    await _api.post('/boards/$boardId/teams', body: {'teamId': teamId, 'role': role});
    return boardMembers(boardId);
  }

  Future<BoardMemberList> changeBoardTeamRole({required String boardId, required String teamId, required String role}) async {
    await _api.patch('/boards/$boardId/teams/$teamId', body: {'role': role});
    return boardMembers(boardId);
  }

  Future<BoardMemberList> removeBoardTeam({required String boardId, required String teamId}) async {
    await _api.delete('/boards/$boardId/teams/$teamId');
    return boardMembers(boardId);
  }

  /// Every team of the account (`GET /teams`; guests see only theirs).
  Future<List<({String id, String name, String? color, int memberCount})>> accountTeams() async => [
        for (final t in await _api.getList('/teams'))
          if (t is Map<String, dynamic> && t['id'] is String)
            (
              id: t['id'] as String,
              name: t['name'] as String? ?? '',
              color: t['color'] as String?,
              memberCount: (t['memberCount'] as num?)?.toInt() ?? 0,
            ),
      ];

  /// Board permission mode (owners/admins); [assignedColumnId] only matters for `edit_assigned_rows`.
  Future<void> setPermissionMode(String boardId, String mode, {String? assignedColumnId}) =>
      _api.patch('/boards/$boardId', body: {'permissionMode': mode, 'assignedColumnId': assignedColumnId});

  /// Column permissions: `{edit?: {userIds, teamIds} | null, view?: … | null}`, or null to lift every restriction.
  Future<void> setColumnPermissions(String columnId, Map<String, dynamic>? permissions) =>
      _api.put('/columns/$columnId/permissions', body: {'permissions': permissions});

  Future<WorkspaceSummary> createWorkspace(String name) async {
    final json = await _api.post('/workspaces', body: {'name': name});
    return WorkspaceSummary.fromJson(json);
  }

  // -------------------------------------------------------------------- items

  /// Creates an item. Offline it is queued under [tempId] (generated when
  /// omitted) and [QueuedOfflineException] carries that id.
  Future<BoardItem> createItem({
    required String boardId,
    required String groupId,
    required String name,
    String? afterItemId,
    bool atTop = false,
    String? tempId,
  }) async {
    final localId = tempId ?? Outbox.newTempId();
    final json = await Outbox.instance.submit(
      kind: OutboxKind.itemCreate,
      method: 'POST',
      path: '/boards/$boardId/items',
      body: {
        'groupId': groupId,
        'name': name,
        // Omitted entirely means "append"; explicit null means "put it first".
        if (atTop || afterItemId != null) 'afterItemId': afterItemId,
      },
      boardId: boardId,
      itemId: localId,
      tempId: localId,
      label: name,
    );
    if (json == null) throw QueuedOfflineException(tempId: localId);
    return BoardItem.fromJson(json);
  }

  Future<BoardItem> createSubitem({required String parentItemId, required String name}) async =>
      BoardItem.fromJson(await _api.post('/items/$parentItemId/subitems', body: {'name': name}));

  /// Renames an item; with [expectedVersion] the server answers 409 if someone
  /// changed it since. Returns the item's new version.
  Future<int?> renameItem(String itemId, String name, {int? expectedVersion}) async {
    final json = await Outbox.instance.submit(
      kind: OutboxKind.itemRename,
      method: 'PATCH',
      path: '/items/$itemId',
      body: {'name': name, 'expectedVersion': ?expectedVersion},
      itemId: itemId,
      label: name,
    );
    // null: queued offline — the optimistic name stays.
    return (json?['version'] as num?)?.toInt();
  }

  Future<void> moveItem({required String itemId, String? groupId, String? afterItemId}) => Outbox.instance.submit(
        kind: OutboxKind.itemMove,
        method: 'POST',
        path: '/items/$itemId/move',
        body: {'groupId': ?groupId, 'afterItemId': afterItemId},
        itemId: itemId,
      );

  Future<BoardItem> duplicateItem(String itemId) async =>
      BoardItem.fromJson(await _api.post('/items/$itemId/duplicate'));

  /// Archive keeps the item (restorable, indefinitely).
  Future<void> archiveItem(String itemId) => _api.post('/items/$itemId/archive');

  /// Trash purges after 30 days unless restored.
  Future<void> trashItem(String itemId) => _api.delete('/items/$itemId');

  Future<BoardItem> restoreItem(String itemId) async => BoardItem.fromJson(await _api.post('/items/$itemId/restore'));

  Future<void> deleteItemPermanently(String itemId) => _api.delete('/items/$itemId/permanent');

  /// Sets or clears one cell. `value == null` clears it.
  Future<Map<String, dynamic>?> setCellValue({
    required String itemId,
    required String columnId,
    required Map<String, dynamic>? value,
  }) async =>
      (await writeCell(itemId: itemId, columnId: columnId, value: value)).value;

  /// Sets one cell and returns the stored (canonical) value with the item's
  /// new version. With [expectedVersion] a concurrent change answers 409.
  Future<({Map<String, dynamic>? value, int? version})> writeCell({
    required String itemId,
    required String columnId,
    required Map<String, dynamic>? value,
    int? expectedVersion,
  }) async {
    final json = await Outbox.instance.submit(
      kind: OutboxKind.cell,
      method: 'PUT',
      path: '/items/$itemId/columns/$columnId',
      body: {'value': value, 'expectedVersion': ?expectedVersion},
      itemId: itemId,
    );
    // Queued offline: keep the value as written, no new version yet.
    if (json == null) return (value: value, version: null);
    return (value: json['value'] as Map<String, dynamic>?, version: (json['version'] as num?)?.toInt());
  }

  /// One transactional action over many items; returns how many were affected.
  Future<int> batch({
    required String boardId,
    required List<String> itemIds,
    required String action,
    String? groupId,
    String? columnId,
    Map<String, dynamic>? value,
  }) async {
    final json = await _api.post('/boards/$boardId/items/batch', body: {
      'itemIds': itemIds,
      'action': action,
      'groupId': ?groupId,
      'columnId': ?columnId,
      if (action == 'set_cell') 'value': value,
    });
    return json['affected'] as int? ?? 0;
  }

  Future<MovePreview> movePreview({required String itemId, required String boardId}) async =>
      MovePreview.fromJson(await _api.get('/items/$itemId/move-preview', query: {'boardId': boardId}));

  Future<void> moveToBoard({required String itemId, required String boardId, required String groupId}) =>
      _api.post('/items/$itemId/move-to-board', body: {'boardId': boardId, 'groupId': groupId});

  // ------------------------------------------------------------------- groups

  Future<BoardGroup> createGroup({required String boardId, required String title, String? color}) async {
    final json = await _api.post('/boards/$boardId/groups', body: {'title': title, 'color': ?color});
    return BoardGroup.fromJson(json);
  }

  Future<void> updateGroup(String groupId, {String? title, String? color, bool? collapsed}) =>
      _api.patch('/groups/$groupId', body: {'title': ?title, 'color': ?color, 'collapsed': ?collapsed});

  Future<void> deleteGroup(String groupId) => _api.delete('/groups/$groupId');

  Future<void> moveGroup({required String groupId, String? afterGroupId}) =>
      _api.post('/groups/$groupId/move', body: {'afterGroupId': afterGroupId});

  // ------------------------------------------------------------------ columns

  Future<BoardColumn> createColumn({
    required String boardId,
    required String type,
    required String title,
    String scope = 'items',
    Map<String, dynamic>? settings,
  }) async {
    final json = await _api.post('/boards/$boardId/columns', body: {
      'type': type,
      'title': title,
      'scope': scope,
      'settings': ?settings,
    });
    return BoardColumn.fromJson(json);
  }

  Future<void> updateColumn(String columnId, {String? title, Map<String, dynamic>? settings, int? width}) =>
      _api.patch('/columns/$columnId', body: {'title': ?title, 'settings': ?settings, 'width': ?width});

  Future<void> moveColumn({required String columnId, String? afterColumnId}) =>
      _api.post('/columns/$columnId/move', body: {'afterColumnId': afterColumnId});

  Future<void> deleteColumn(String columnId) => _api.delete('/columns/$columnId');

  // ---------------------------------------------------------- archive & trash

  Future<ArchiveListing> archive({String? boardId}) async =>
      ArchiveListing.fromJson(await _api.get('/archive', query: {'boardId': ?boardId}));

  Future<ArchiveListing> trash({String? boardId}) async =>
      ArchiveListing.fromJson(await _api.get('/trash', query: {'boardId': ?boardId}));

  // ----------------------------------------------------------------- activity

  Future<ActivityPage> activity(
    String boardId, {
    String? event,
    String? actorId,
    String? itemId,
    String? cursor,
    int limit = 50,
  }) async =>
      ActivityPage.fromJson(await _api.get('/boards/$boardId/activity', query: {
        'event': ?event,
        'actorId': ?actorId,
        'itemId': ?itemId,
        'cursor': ?cursor,
        'limit': limit,
      }));

  Future<void> undoActivity(String entryId) => _api.post('/activity/$entryId/undo');

  /// CSV of the board; pass a view to export only what it shows.
  Future<String> exportCsv(String boardId, {String? viewId}) =>
      _api.getText('/boards/$boardId/export.csv${viewId != null ? '?viewId=$viewId' : ''}');
}
