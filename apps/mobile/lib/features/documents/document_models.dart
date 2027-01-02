import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// One block of a document (`docs/api/documents.md`).
class DocBlock {
  const DocBlock({required this.id, required this.type, this.text = '', this.checked = false, this.boardId});

  final String id;

  /// `paragraph`, `heading1`–`heading3`, `bullet`, `numbered`, `check`,
  /// `quote`, `code`, `divider` or `board`.
  final String type;
  final String text;
  final bool checked;
  final String? boardId;

  factory DocBlock.fromJson(Map<String, dynamic> json) => DocBlock(
        id: json['id'] as String,
        type: json['type'] as String,
        text: json['text'] as String? ?? '',
        checked: json['checked'] as bool? ?? false,
        boardId: json['boardId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'text': text,
        if (type == 'check') 'checked': checked,
        'boardId': ?boardId,
      };
}

List<DocBlock> _blocks(Map<String, dynamic> json) =>
    [for (final b in json['blocks'] as List<dynamic>? ?? const []) DocBlock.fromJson(b as Map<String, dynamic>)];

/// Names of the linked boards this person can open.
Map<String, String> _boards(Map<String, dynamic> json) => (json['boards'] as Map<String, dynamic>? ?? const {}).cast<String, String>();

class DocumentSummary {
  const DocumentSummary({required this.id, required this.title, required this.access, this.ownerName, required this.updatedAt});

  final String id;
  final String title;
  final String access;
  final String? ownerName;
  final DateTime updatedAt;

  factory DocumentSummary.fromJson(Map<String, dynamic> json) => DocumentSummary(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        access: json['access'] as String? ?? 'private',
        ownerName: json['ownerName'] as String?,
        updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
      );
}

class DocumentDetail {
  const DocumentDetail({
    required this.id,
    required this.title,
    required this.access,
    required this.canEdit,
    required this.canManage,
    required this.version,
    required this.blocks,
    this.boards = const {},
    this.updatedByName,
  });

  final String id;
  final String title;

  /// What other members may do: `private`, `view` or `edit`.
  final String access;
  final bool canEdit;

  /// May share and delete.
  final bool canManage;
  final int version;
  final List<DocBlock> blocks;
  final Map<String, String> boards;
  final String? updatedByName;

  factory DocumentDetail.fromJson(Map<String, dynamic> json) => DocumentDetail(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        access: json['access'] as String? ?? 'private',
        canEdit: json['canEdit'] as bool? ?? false,
        canManage: json['canManage'] as bool? ?? false,
        version: (json['version'] as num?)?.toInt() ?? 1,
        blocks: _blocks(json),
        boards: _boards(json),
        updatedByName: json['updatedByName'] as String?,
      );
}

class DocumentVersion {
  const DocumentVersion({required this.id, required this.title, required this.savedAt, this.authorName});

  final String id;
  final String title;
  final DateTime savedAt;
  final String? authorName;

  factory DocumentVersion.fromJson(Map<String, dynamic> json) => DocumentVersion(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        savedAt: DateTime.parse(json['savedAt'] as String).toLocal(),
        authorName: json['authorName'] as String?,
      );
}

typedef DocumentVersionContent = ({String title, List<DocBlock> blocks, Map<String, String> boards});

class DocumentsApi {
  const DocumentsApi();

  ApiClient get _api => ApiClient.instance;

  Future<List<DocumentSummary>> list() async =>
      [for (final d in await _api.getList('/documents')) DocumentSummary.fromJson(d as Map<String, dynamic>)];

  Future<DocumentDetail> get(String id) async => DocumentDetail.fromJson(await _api.get('/documents/$id'));

  Future<DocumentDetail> create(String title) async => DocumentDetail.fromJson(await _api.post('/documents', body: {'title': title}));

  /// Fails with 409 `document_changed` when [baseVersion] is not current.
  Future<DocumentDetail> save(String id, {required String title, required List<DocBlock> blocks, required int baseVersion}) async =>
      DocumentDetail.fromJson(await _api.patch('/documents/$id', body: {
        'title': title,
        'blocks': [for (final b in blocks) b.toJson()],
        'baseVersion': baseVersion,
      }));

  Future<DocumentDetail> setAccess(String id, String access) async =>
      DocumentDetail.fromJson(await _api.patch('/documents/$id', body: {'access': access}));

  Future<void> delete(String id) => _api.delete('/documents/$id');

  Future<List<DocumentVersion>> versions(String id) async =>
      [for (final v in await _api.getList('/documents/$id/versions')) DocumentVersion.fromJson(v as Map<String, dynamic>)];

  Future<DocumentVersionContent> version(String id, String versionId) async {
    final json = await _api.get('/documents/$id/versions/$versionId');
    return (title: json['title'] as String? ?? '', blocks: _blocks(json), boards: _boards(json));
  }

  Future<DocumentDetail> restore(String id, String versionId) async =>
      DocumentDetail.fromJson(await _api.post('/documents/$id/versions/$versionId/restore'));
}

final documentsApiProvider = Provider<DocumentsApi>((ref) => const DocumentsApi());

final documentsProvider = FutureProvider.autoDispose<List<DocumentSummary>>((ref) => ref.watch(documentsApiProvider).list());

/// Position of each numbered block in its run (1, 2, 3 …).
Map<String, int> numberedPositions(Iterable<({String id, String type})> blocks) {
  final out = <String, int>{};
  var n = 0;
  for (final b in blocks) {
    n = b.type == 'numbered' ? n + 1 : 0;
    if (n > 0) out[b.id] = n;
  }
  return out;
}

String documentToMarkdown(String title, List<DocBlock> blocks, Map<String, String> boards) {
  final numbers = numberedPositions(blocks.map((b) => (id: b.id, type: b.type)));
  const lists = {'bullet', 'numbered', 'check'};
  final out = StringBuffer('# $title\n');
  String? previous;
  for (final b in blocks) {
    // Items of one list stay together; everything else is a paragraph apart.
    if (previous == null || !lists.contains(b.type) || b.type != previous) out.writeln();
    out.writeln(switch (b.type) {
      'heading1' => '## ${b.text}',
      'heading2' => '### ${b.text}',
      'heading3' => '#### ${b.text}',
      'bullet' => '- ${b.text}',
      'numbered' => '${numbers[b.id]}. ${b.text}',
      'check' => '- [${b.checked ? 'x' : ' '}] ${b.text}',
      'quote' => '> ${b.text}',
      'code' => '```\n${b.text}\n```',
      'divider' => '---',
      'board' => '[${boards[b.boardId] ?? '?'}]',
      _ => b.text,
    });
    previous = b.type;
  }
  return out.toString();
}
