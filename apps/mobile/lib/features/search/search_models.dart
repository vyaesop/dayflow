/// Typed results of `GET /search/full`: boards, items (by name or by a text
/// cell), updates, files and people, each with highlight ranges.
library;

/// Text with the matched spans as `[start, end)` UTF-16 offsets.
class Highlight {
  const Highlight({required this.text, this.ranges = const []});

  final String text;
  final List<(int, int)> ranges;

  factory Highlight.fromJson(Object? json, {String fallback = ''}) {
    if (json is! Map<String, dynamic>) return Highlight(text: fallback);
    final text = json['text'] as String? ?? fallback;
    final ranges = <(int, int)>[];
    for (final r in json['ranges'] as List<dynamic>? ?? const []) {
      if (r is List && r.length == 2 && r[0] is int && r[1] is int) {
        final start = (r[0] as int).clamp(0, text.length);
        final end = (r[1] as int).clamp(start, text.length);
        if (end > start) ranges.add((start, end));
      }
    }
    return Highlight(text: text, ranges: ranges);
  }

  /// Splits [text] into (segment, isMatch) runs, in order.
  List<(String, bool)> get segments {
    final out = <(String, bool)>[];
    var at = 0;
    for (final (start, end) in [...ranges]..sort((a, b) => a.$1.compareTo(b.$1))) {
      if (start < at) continue;
      if (start > at) out.add((text.substring(at, start), false));
      out.add((text.substring(start, end), true));
      at = end;
    }
    if (at < text.length) out.add((text.substring(at), false));
    return out;
  }
}

class BoardHit {
  const BoardHit({required this.id, required this.name, required this.workspaceName, required this.highlight, this.snippet, this.archived = false});

  final String id;
  final String name;
  final String workspaceName;
  final Highlight highlight;
  final Highlight? snippet;
  final bool archived;

  factory BoardHit.fromJson(Map<String, dynamic> json) => BoardHit(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        workspaceName: json['workspaceName'] as String? ?? '',
        highlight: Highlight.fromJson(json['highlight'], fallback: json['name'] as String? ?? ''),
        snippet: json['snippet'] == null ? null : Highlight.fromJson(json['snippet']),
        archived: json['archived'] as bool? ?? false,
      );
}

class ItemHit {
  const ItemHit({
    required this.id,
    required this.name,
    required this.boardId,
    required this.boardName,
    required this.groupTitle,
    required this.groupColor,
    required this.highlight,
    this.cellTitle,
    this.cellSnippet,
    this.archived = false,
  });

  final String id;
  final String name;
  final String boardId;
  final String boardName;
  final String groupTitle;
  final String groupColor;
  final Highlight highlight;

  /// Set when the match is in a text cell rather than the name.
  final String? cellTitle;
  final Highlight? cellSnippet;
  final bool archived;

  factory ItemHit.fromJson(Map<String, dynamic> json) {
    final cell = json['cell'] as Map<String, dynamic>?;
    return ItemHit(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      boardId: json['boardId'] as String? ?? '',
      boardName: json['boardName'] as String? ?? '',
      groupTitle: json['groupTitle'] as String? ?? '',
      groupColor: json['groupColor'] as String? ?? 'blue',
      highlight: Highlight.fromJson(json['highlight'], fallback: json['name'] as String? ?? ''),
      cellTitle: cell?['columnTitle'] as String?,
      cellSnippet: cell == null ? null : Highlight.fromJson(cell['snippet']),
      archived: json['archived'] as bool? ?? false,
    );
  }
}

class UpdateHit {
  const UpdateHit({
    required this.id,
    required this.boardId,
    required this.boardName,
    required this.snippet,
    this.itemId,
    this.itemName,
    this.authorName,
  });

  final String id;
  final String? itemId;
  final String? itemName;
  final String boardId;
  final String boardName;
  final String? authorName;
  final Highlight snippet;

  factory UpdateHit.fromJson(Map<String, dynamic> json) => UpdateHit(
        id: json['id'] as String,
        itemId: json['itemId'] as String?,
        itemName: json['itemName'] as String?,
        boardId: json['boardId'] as String? ?? '',
        boardName: json['boardName'] as String? ?? '',
        authorName: json['authorName'] as String?,
        snippet: Highlight.fromJson(json['snippet']),
      );
}

class FileHit {
  const FileHit({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.boardId,
    required this.boardName,
    required this.highlight,
    this.itemId,
    this.itemName,
  });

  final String id;
  final String fileName;
  final String mimeType;
  final String? itemId;
  final String? itemName;
  final String boardId;
  final String boardName;
  final Highlight highlight;

  factory FileHit.fromJson(Map<String, dynamic> json) => FileHit(
        id: json['id'] as String,
        fileName: json['fileName'] as String? ?? '',
        mimeType: json['mimeType'] as String? ?? '',
        itemId: json['itemId'] as String?,
        itemName: json['itemName'] as String?,
        boardId: json['boardId'] as String? ?? '',
        boardName: json['boardName'] as String? ?? '',
        highlight: Highlight.fromJson(json['highlight'], fallback: json['fileName'] as String? ?? ''),
      );
}

class PersonHit {
  const PersonHit({required this.userId, required this.fullName, required this.email, required this.highlight, this.avatarUrl});

  final String userId;
  final String fullName;
  final String email;
  final String? avatarUrl;
  final Highlight highlight;

  factory PersonHit.fromJson(Map<String, dynamic> json) => PersonHit(
        userId: json['userId'] as String,
        fullName: json['fullName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        avatarUrl: json['avatarUrl'] as String?,
        highlight: Highlight.fromJson(json['highlight'], fallback: json['fullName'] as String? ?? ''),
      );
}

class FullSearchResults {
  const FullSearchResults({
    this.boards = const [],
    this.items = const [],
    this.updates = const [],
    this.files = const [],
    this.people = const [],
  });

  final List<BoardHit> boards;
  final List<ItemHit> items;
  final List<UpdateHit> updates;
  final List<FileHit> files;
  final List<PersonHit> people;

  bool get isEmpty => boards.isEmpty && items.isEmpty && updates.isEmpty && files.isEmpty && people.isEmpty;

  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) =>
      (raw as List<dynamic>? ?? const []).map((e) => parse(e as Map<String, dynamic>)).toList();

  factory FullSearchResults.fromJson(Map<String, dynamic> json) => FullSearchResults(
        boards: _list(json['boards'], BoardHit.fromJson),
        items: _list(json['items'], ItemHit.fromJson),
        updates: _list(json['updates'], UpdateHit.fromJson),
        files: _list(json['files'], FileHit.fromJson),
        people: _list(json['people'], PersonHit.fromJson),
      );
}
