import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/offline/outbox.dart';

final itemRepositoryProvider = Provider<ItemRepository>((ref) => ItemRepository(ApiClient.instance));

/// Updates, interactions, and attachments on items.
class ItemRepository {
  ItemRepository(this._api);

  final ApiClient _api;

  Future<ItemDetail> fetch(String itemId) async =>
      ItemDetail.fromJson(await _api.get('/items/$itemId'));

  /// Posts an update. Offline it is queued under [tempId] (attachments can
  /// reference that id) and [QueuedOfflineException] is thrown.
  Future<ItemUpdate> postUpdate({required String itemId, required String body, String? parentId, String? tempId}) async {
    final localId = tempId ?? Outbox.newTempId();
    final json = await Outbox.instance.submit(
      kind: OutboxKind.update,
      method: 'POST',
      path: '/items/$itemId/updates',
      body: {'body': body, 'parentId': ?parentId},
      itemId: itemId,
      tempId: localId,
      label: body.length > 60 ? '${body.substring(0, 60)}…' : body,
    );
    if (json == null) throw QueuedOfflineException(tempId: localId);
    return ItemUpdate.fromJson(json);
  }

  Future<void> editUpdate(String updateId, String body) => _api.patch('/updates/$updateId', body: {'body': body});

  Future<void> deleteUpdate(String updateId) => _api.delete('/updates/$updateId');

  Future<({bool liked, int likesCount})> toggleLike(String updateId) async {
    final json = await _api.post('/updates/$updateId/like');
    return (liked: json['liked'] as bool? ?? false, likesCount: json['likesCount'] as int? ?? 0);
  }

  /// Toggles one emoji reaction; returns the update's full reaction list.
  Future<List<Reaction>> toggleReaction(String updateId, String emoji) async {
    final json = await _api.post('/updates/$updateId/reactions', body: {'emoji': emoji});
    return (json['reactions'] as List<dynamic>? ?? const [])
        .map((r) => Reaction.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  // --------------------------------------------------------- board discussion

  Future<List<ItemUpdate>> boardUpdates(String boardId) async {
    final list = await _api.getList('/boards/$boardId/updates');
    return list.map((u) => ItemUpdate.fromJson(u as Map<String, dynamic>)).toList();
  }

  Future<ItemUpdate> postBoardUpdate({required String boardId, required String body, String? parentId}) async =>
      ItemUpdate.fromJson(await _api.post('/boards/$boardId/updates', body: {
        'body': body,
        'parentId': ?parentId,
      }));

  Future<bool> toggleBookmark(String updateId) async {
    final json = await _api.post('/updates/$updateId/bookmark');
    return json['bookmarked'] as bool? ?? false;
  }

  Future<List<FeedEntry>> feed({String? boardId, bool bookmarkedOnly = false}) async {
    final list = await _api.getList('/updates/feed', query: {
      'boardId': ?boardId,
      if (bookmarkedOnly) 'bookmarked': 'true',
    });
    return list.map((e) => FeedEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  // -------------------------------------------------------------------- files

  Future<List<AppFile>> filesForItem(String itemId) async {
    final list = await _api.getList('/items/$itemId/files');
    return list.map((f) => AppFile.fromJson(f as Map<String, dynamic>)).toList();
  }

  /// Uploads a file to an item, an update, or (with [columnId]) a Files column cell.
  /// With [queueOffline] files up to [Outbox.maxUploadBytes] are queued when
  /// offline ([QueuedOfflineException]) and uploaded when the link returns.
  Future<AppFile> uploadFile({
    required List<int> bytes,
    required String filename,
    String? itemId,
    String? updateId,
    String? columnId,
    bool queueOffline = false,
  }) async {
    final fields = {'itemId': ?itemId, 'updateId': ?updateId, 'columnId': ?columnId};
    if (!queueOffline) {
      return AppFile.fromJson(await _api.postMultipart('/files', bytes: bytes, filename: filename, fields: fields));
    }
    final json = await Outbox.instance.submit(
      kind: OutboxKind.upload,
      method: 'POST',
      path: '/files',
      upload: OutboxUpload(filename: filename, bytes: bytes, fields: fields),
      itemId: itemId,
      label: filename,
    );
    if (json == null) throw const QueuedOfflineException();
    return AppFile.fromJson(json);
  }

  Future<void> deleteFile(String fileId) => _api.delete('/files/$fileId');

  // ------------------------------------------------------------ file versions

  Future<FileHistory> fileHistory(String fileId) async => FileHistory.fromJson(await _api.get('/files/$fileId/versions'));

  /// Uploads a new current version of [fileId] (blocked while someone else has it checked out).
  Future<FileHistory> uploadFileVersion({
    required String fileId,
    required List<int> bytes,
    required String filename,
    String? changeNote,
  }) async =>
      FileHistory.fromJson(await _api.postMultipart('/files/$fileId/versions', bytes: bytes, filename: filename, fields: {
        if (changeNote != null && changeNote.trim().isNotEmpty) 'changeNote': changeNote.trim(),
      }));

  /// Restores [versionId] as a new current version.
  Future<FileHistory> restoreFileVersion(String fileId, String versionId, {String? changeNote}) async =>
      FileHistory.fromJson(await _api.post('/files/$fileId/versions/$versionId/restore', body: {
        'changeNote': ?changeNote,
      }));

  Future<void> deleteFileVersion(String fileId, String versionId) => _api.delete('/files/$fileId/versions/$versionId');

  Future<FileVersion> updateFileVersionNote(String fileId, String versionId, String? changeNote) async =>
      FileVersion.fromJson(await _api.patch('/files/$fileId/versions/$versionId', body: {'changeNote': changeNote}));

  /// Checks the file out (others cannot add versions until released or expired).
  Future<AppFile> checkOutFile(String fileId) async => AppFile.fromJson(await _api.post('/files/$fileId/lock'));

  /// Releases the check-out (or, for board owners and admins, breaks someone else's).
  Future<AppFile> releaseFile(String fileId) async => AppFile.fromJson(await _api.delete('/files/$fileId/lock'));
}
