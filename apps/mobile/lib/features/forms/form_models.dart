/// A board's public form (`form` views): `GET/PATCH /v1/views/:viewId/form`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// One question: the item name (`field: 'name'`) or a column id.
class FormQuestion {
  const FormQuestion({required this.field, this.label = '', this.help, this.required = false});

  /// `name` or a column id.
  final String field;
  final String label;
  final String? help;
  final bool required;

  bool get isName => field == 'name';

  factory FormQuestion.fromJson(Map<String, dynamic> json) => FormQuestion(
        field: json['field'] as String? ?? '',
        label: json['label'] as String? ?? '',
        help: json['help'] as String?,
        required: json['required'] == true,
      );

  Map<String, dynamic> toJson() => {
        'field': field,
        'label': label,
        'help': (help ?? '').trim().isEmpty ? null : help!.trim(),
        'required': required,
      };

  FormQuestion copyWith({String? label, String? Function()? help, bool? required}) => FormQuestion(
        field: field,
        label: label ?? this.label,
        help: help != null ? help() : this.help,
        required: required ?? this.required,
      );
}

/// The FormPayload of the API.
class BoardForm {
  const BoardForm({
    required this.id,
    required this.viewId,
    required this.boardId,
    required this.token,
    required this.url,
    this.title,
    this.description,
    this.questions = const [],
    this.groupId,
    this.thankYouMessage,
    this.isOpen = true,
    this.closesAt,
    this.requireSignIn = false,
    this.allowFiles = false,
    this.maxUploadMb = 5,
    this.showLogo = true,
    this.submissionCount = 0,
    this.lastSubmittedAt,
    this.acceptingSubmissions = true,
    this.questionableColumnIds = const [],
  });

  final String id;
  final String viewId;
  final String boardId;
  final String token;

  /// The public page (server-rendered HTML; no app needed).
  final String url;

  /// Null → the view's name.
  final String? title;
  final String? description;
  final List<FormQuestion> questions;

  /// Null → the board's first group.
  final String? groupId;
  final String? thankYouMessage;
  final bool isOpen;
  final DateTime? closesAt;
  final bool requireSignIn;
  final bool allowFiles;
  final int maxUploadMb;
  final bool showLogo;
  final int submissionCount;
  final DateTime? lastSubmittedAt;

  /// Open and not past [closesAt] (server-computed).
  final bool acceptingSubmissions;

  /// Board item columns that can become questions.
  final List<String> questionableColumnIds;

  factory BoardForm.fromJson(Map<String, dynamic> json) => BoardForm(
        id: json['id'] as String? ?? '',
        viewId: json['viewId'] as String? ?? '',
        boardId: json['boardId'] as String? ?? '',
        token: json['token'] as String? ?? '',
        url: json['url'] as String? ?? '',
        title: json['title'] as String?,
        description: json['description'] as String?,
        questions: [
          for (final q in json['questions'] as List<dynamic>? ?? const [])
            if (q is Map<String, dynamic>) FormQuestion.fromJson(q),
        ],
        groupId: json['groupId'] as String?,
        thankYouMessage: json['thankYouMessage'] as String?,
        isOpen: json['isOpen'] as bool? ?? true,
        closesAt: DateTime.tryParse(json['closesAt'] as String? ?? ''),
        requireSignIn: json['requireSignIn'] == true,
        allowFiles: json['allowFiles'] == true,
        maxUploadMb: (json['maxUploadMb'] as num?)?.toInt() ?? 5,
        showLogo: json['showLogo'] as bool? ?? true,
        submissionCount: (json['submissionCount'] as num?)?.toInt() ?? 0,
        lastSubmittedAt: DateTime.tryParse(json['lastSubmittedAt'] as String? ?? ''),
        acceptingSubmissions: json['acceptingSubmissions'] as bool? ?? true,
        questionableColumnIds: [for (final id in json['questionableColumnIds'] as List<dynamic>? ?? const []) '$id'],
      );
}

/// The form endpoints; a provider so tests can stub the network.
class FormRepository {
  const FormRepository(this._api);

  final ApiClient _api;

  Future<BoardForm> fetch(String viewId) async => BoardForm.fromJson(await _api.get('/views/$viewId/form'));

  Future<BoardForm> update(String viewId, Map<String, dynamic> patch) async =>
      BoardForm.fromJson(await _api.patch('/views/$viewId/form', body: patch));

  Future<BoardForm> rotateToken(String viewId) async =>
      BoardForm.fromJson(await _api.post('/views/$viewId/form/rotate-token'));
}

final formRepositoryProvider = Provider<FormRepository>((ref) => FormRepository(ApiClient.instance));
