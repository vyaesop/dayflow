/// Workspaces, their members and folders, and moving boards between them
/// (docs/api/teams-permissions.md, "Workspaces and folders").
///
/// Screens reach the API through [workspaceApiProvider], which widget tests
/// replace with a fake.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';

/// A row of `GET /workspaces/:id/members`.
class WorkspaceMember {
  const WorkspaceMember({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.isYou = false,
  });

  final String userId;
  final String fullName;
  final String email;

  /// owner | member
  final String role;
  final String? avatarUrl;
  final bool isYou;

  factory WorkspaceMember.fromJson(Map<String, dynamic> json) => WorkspaceMember(
        userId: json['userId'] as String,
        fullName: json['fullName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? 'member',
        avatarUrl: resolveMediaUrl(json['avatarUrl'] as String?),
        isYou: json['isYou'] as bool? ?? false,
      );
}

class WorkspaceMemberList {
  const WorkspaceMemberList({required this.members, required this.canManage});

  final List<WorkspaceMember> members;
  final bool canManage;

  factory WorkspaceMemberList.fromJson(Map<String, dynamic> json) => WorkspaceMemberList(
        members: [
          for (final m in json['members'] as List<dynamic>? ?? const []) WorkspaceMember.fromJson(m as Map<String, dynamic>),
        ],
        canManage: json['canManage'] as bool? ?? false,
      );
}

class WorkspaceApi {
  const WorkspaceApi();

  ApiClient get _api => ApiClient.instance;

  Future<WorkspaceSummary> create({required String name, String? description, String kind = 'open'}) async =>
      WorkspaceSummary.fromJson(await _api.post('/workspaces', body: {
        'name': name,
        if (description != null && description.isNotEmpty) 'description': description,
        'kind': kind,
      }));

  Future<void> update(String id, {String? name, String? description, String? kind}) => _api.patch('/workspaces/$id', body: {
        'name': ?name,
        'description': ?description,
        'kind': ?kind,
      });

  /// 409 `workspace_not_empty` (with `boardCount`) when it still holds boards
  /// and [moveBoardsTo] is null.
  Future<void> delete(String id, {String? moveBoardsTo}) =>
      _api.delete(moveBoardsTo == null ? '/workspaces/$id' : '/workspaces/$id?moveBoardsTo=$moveBoardsTo');

  Future<WorkspaceMemberList> members(String id) async => WorkspaceMemberList.fromJson(await _api.get('/workspaces/$id/members'));

  Future<void> addMembers(String id, List<String> userIds, {String role = 'member'}) =>
      _api.post('/workspaces/$id/members', body: {'userIds': userIds, 'role': role});

  Future<void> setMemberRole(String id, String userId, String role) =>
      _api.patch('/workspaces/$id/members/$userId', body: {'role': role});

  Future<void> removeMember(String id, String userId) => _api.delete('/workspaces/$id/members/$userId');

  Future<void> createFolder(String workspaceId, {required String name, String? parentFolderId}) =>
      _api.post('/workspaces/$workspaceId/folders', body: {'name': name, 'parentFolderId': ?parentFolderId});

  Future<void> renameFolder(String folderId, String name) => _api.patch('/folders/$folderId', body: {'name': name});

  /// Its boards and sub-folders move up one level.
  Future<void> deleteFolder(String folderId) => _api.delete('/folders/$folderId');

  /// Moves a board to [workspaceId] (when it changes) and into [folderId]
  /// (null = the workspace's top level).
  Future<void> moveBoard(String boardId, {String? workspaceId, String? folderId}) =>
      _api.post('/boards/$boardId/move', body: moveBoardBody(workspaceId: workspaceId, folderId: folderId));
}

/// Body of `POST /boards/:id/move`: `folderId` is always sent (null = top level).
Map<String, dynamic> moveBoardBody({String? workspaceId, String? folderId}) => {
      'workspaceId': ?workspaceId,
      'folderId': folderId,
    };

final workspaceApiProvider = Provider<WorkspaceApi>((ref) => const WorkspaceApi());

/// Folder tree helpers (folders nest one level deep).
extension WorkspaceTree on WorkspaceSummary {
  Set<String> get _folderIds => {for (final f in folders) f.id};

  List<WorkspaceFolder> _sorted(Iterable<WorkspaceFolder> list) => list.toList()..sort((a, b) => a.position.compareTo(b.position));

  /// Folders at the top level (a parent that no longer exists counts as top level).
  List<WorkspaceFolder> get topFolders =>
      _sorted(folders.where((f) => f.parentFolderId == null || !_folderIds.contains(f.parentFolderId)));

  List<WorkspaceFolder> subfolders(String folderId) => _sorted(folders.where((f) => f.parentFolderId == folderId));

  /// Boards in [folderId]; null = boards at the top level (or in folders this
  /// viewer cannot see).
  List<BoardSummary> boardsIn(String? folderId) => folderId == null
      ? boards.where((b) => b.folderId == null || !_folderIds.contains(b.folderId)).toList()
      : boards.where((b) => b.folderId == folderId).toList();
}
