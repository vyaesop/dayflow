import 'dart:async';

import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/admin/admin_common.dart';
import 'package:dayflow/features/documents/document_editor.dart';
import 'package:dayflow/features/documents/document_models.dart';
import 'package:dayflow/features/documents/documents_screen.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeApi implements DocumentsApi {
  _FakeApi({this.canEdit = true, List<DocBlock>? blocks}) : blocks = blocks ?? const [DocBlock(id: 'a', type: 'paragraph', text: 'Hello')];

  final bool canEdit;
  String title = 'Plan';
  String access = 'private';
  int current = 1;
  List<DocBlock> blocks;
  Object? failWith;
  Completer<void>? hold;
  int saves = 0;

  DocumentDetail get doc => DocumentDetail(
        id: 'd1',
        title: title,
        access: access,
        canEdit: canEdit,
        canManage: canEdit,
        version: current,
        blocks: blocks,
        boards: const {'b1': 'Roadmap'},
        updatedByName: 'Sara',
      );

  /// Someone else saves.
  void changeElsewhere(List<DocBlock> next) {
    blocks = next;
    current++;
  }

  @override
  Future<List<DocumentSummary>> list() async =>
      [DocumentSummary(id: 'd1', title: title, access: access, ownerName: 'Sara', updatedAt: DateTime.now())];
  @override
  Future<DocumentDetail> get(String id) async => doc;
  @override
  Future<DocumentDetail> create(String title) async => doc;
  @override
  Future<DocumentDetail> save(String id, {required String title, required List<DocBlock> blocks, required int baseVersion}) async {
    saves++;
    await hold?.future;
    if (failWith != null) throw failWith!;
    if (baseVersion != current) {
      throw ApiException('changed', statusCode: 409, data: {
        'code': 'document_changed',
        'document': {
          'id': id, 'title': this.title, 'access': access, 'canEdit': true, 'canManage': true, 'version': current, //
          'blocks': [for (final b in this.blocks) b.toJson()], 'boards': const <String, dynamic>{}, 'updatedByName': 'Sara',
        },
      });
    }
    this.title = title;
    this.blocks = blocks;
    current++;
    return doc;
  }

  @override
  Future<DocumentDetail> setAccess(String id, String access) async {
    this.access = access;
    return doc;
  }

  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<DocumentVersion>> versions(String id) async => [DocumentVersion(id: 'v1', title: 'Old plan', savedAt: DateTime(2026, 5, 1), authorName: 'Sara')];
  @override
  Future<DocumentVersionContent> version(String id, String versionId) async =>
      (title: 'Old plan', blocks: const [DocBlock(id: 'old', type: 'paragraph', text: 'Old text')], boards: const <String, String>{});
  @override
  Future<DocumentDetail> restore(String id, String versionId) async {
    changeElsewhere(const [DocBlock(id: 'old', type: 'paragraph', text: 'Old text')]);
    return doc;
  }
}

class _NoAuth extends AuthController {
  @override
  AuthState build() => const SignedOut();
}

Future<GoRouter> _pump(WidgetTester tester, _FakeApi api, {String at = '/documents/d1', Size size = const Size(1100, 900), double scale = 1, void Function(String)? onFile}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: '/documents', routes: [
    GoRoute(path: '/documents', builder: (_, _) => const DocumentsScreen(), routes: [
      GoRoute(path: ':id', builder: (_, s) => DocumentScreen(documentId: s.pathParameters['id']!)),
    ]),
    GoRoute(path: '/boards/:id', builder: (_, s) => Text('board ${s.pathParameters['id']}')),
  ]);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      documentsApiProvider.overrideWithValue(api),
      authControllerProvider.overrideWith(_NoAuth.new),
      adminFileSaverProvider.overrideWithValue((name, bytes, {bool isText = false}) async {
        onFile?.call('$name\n${String.fromCharCodes(bytes)}');
        return FileSaveOutcome.saved;
      }),
      workspacesProvider.overrideWith((ref) async => const [
            WorkspaceSummary(id: 'w', name: 'Main', boards: [BoardSummary(id: 'b1', name: 'Roadmap', workspaceName: 'Main', isFavorite: false)]),
          ]),
    ],
    child: MaterialApp.router(
      theme: dayflowLightTheme(),
      routerConfig: router,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
    ),
  ));
  await tester.pumpAndSettle();
  if (at != '/documents') {
    router.go(at);
    await tester.pumpAndSettle();
  }
  return router;
}

Finder _field(int i) => find.descendant(of: find.byType(DocumentEditor), matching: find.byType(TextField)).at(i);
String _status(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('doc-status'))).data!;
List<String> _shape(_FakeApi api) => [for (final b in api.blocks) '${b.type}:${b.text}'];
Future<void> _settleSave(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1100));
  await tester.pumpAndSettle();
}

void main() {
  const everything = [
    DocBlock(id: '1', type: 'heading1', text: 'Goals'),
    DocBlock(id: '2', type: 'heading2', text: 'This year'),
    DocBlock(id: '3', type: 'heading3', text: 'Now'),
    DocBlock(id: '4', type: 'paragraph', text: 'Some **bold** and `code`'),
    DocBlock(id: '5', type: 'numbered', text: 'one'),
    DocBlock(id: '6', type: 'numbered', text: 'two'),
    DocBlock(id: '7', type: 'bullet', text: 'dot'),
    DocBlock(id: '8', type: 'check', text: 'done', checked: true),
    DocBlock(id: '9', type: 'quote', text: 'said'),
    DocBlock(id: '10', type: 'code', text: 'a\nb'),
    DocBlock(id: '11', type: 'divider'),
    DocBlock(id: '12', type: 'board', boardId: 'b1'),
    DocBlock(id: '13', type: 'board', boardId: 'hidden'),
  ];

  testWidgets('shows every block, editing and reading, on phone, desktop and at 200% text', (tester) async {
    for (final canEdit in [true, false]) {
      for (final (size, scale) in [(const Size(1100, 1600), 1.0), (const Size(390, 800), 1.0), (const Size(390, 800), 2.0)]) {
        await _pump(tester, _FakeApi(canEdit: canEdit, blocks: everything), size: size, scale: scale);
        expect(tester.takeException(), isNull);
        expect(find.text('2.'), findsOneWidget);
        expect(find.text('Roadmap'), findsOneWidget);
        expect(find.textContaining('you cannot open'), findsOneWidget);
      }
    }
    // Reading hides the markers and offers no tools.
    expect(find.textContaining('Some bold and code', findRichText: true), findsOneWidget);
    expect(find.byType(DocumentToolbar), findsNothing);
    expect(_status(tester), 'Read only');
  });

  testWidgets('typing saves by itself', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.enterText(_field(0), 'Hello there');
    await tester.pump();
    expect(_status(tester), 'Saving…');
    expect(api.saves, 0);
    await _settleSave(tester);
    expect(_status(tester), 'Saved');
    expect(_shape(api), ['paragraph:Hello there']);
  });

  testWidgets('Enter splits, prefixes set the type, lists continue and end', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.enterText(_field(0), 'Intro\n');
    await tester.pumpAndSettle();
    await tester.enterText(_field(1), '- ');
    await tester.pumpAndSettle();
    await tester.enterText(_field(1), 'milk\n');
    await tester.pumpAndSettle();
    expect(find.text('•'), findsNWidgets(2));
    await tester.enterText(_field(2), '\n');
    await tester.pumpAndSettle();
    expect(find.text('•'), findsOneWidget);
    await _settleSave(tester);
    expect(_shape(api), ['paragraph:Intro', 'bullet:milk', 'paragraph:']);
  });

  testWidgets('pasted markdown becomes blocks', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.enterText(_field(0), '# Title\n- [x] done\n1. first\n> quote\nplain');
    await tester.pumpAndSettle();
    await _settleSave(tester);
    expect(_shape(api), ['heading1:Title', 'check:done', 'numbered:first', 'quote:quote', 'paragraph:plain']);
    expect(api.blocks[1].checked, isTrue);
  });

  testWidgets('Backspace at the start joins blocks', (tester) async {
    final api = _FakeApi(blocks: const [DocBlock(id: 'a', type: 'paragraph', text: 'one'), DocBlock(id: 'b', type: 'bullet', text: 'two')]);
    await _pump(tester, api);
    await tester.tap(_field(1));
    await tester.pump();
    tester.widget<TextField>(_field(1)).controller!.selection = const TextSelection.collapsed(offset: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    await _settleSave(tester);
    expect(_shape(api), ['paragraph:onetwo']);
    expect(tester.widget<TextField>(_field(0)).controller!.selection.extentOffset, 3);
  });

  testWidgets('the toolbar changes type, marks text and links a board', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.tap(_field(0));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('doc-block-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Heading 2'));
    await tester.pumpAndSettle();
    final controller = tester.widget<TextField>(_field(0)).controller!;
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.tap(find.byIcon(Icons.format_bold_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.table_rows_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roadmap'));
    await tester.pumpAndSettle();
    await _settleSave(tester);
    expect(_shape(api), ['heading2:**Hello**', 'board:', 'paragraph:']);
    expect(api.blocks[1].boardId, 'b1');
  });

  testWidgets('a conflict offers both versions', (tester) async {
    for (final keep in [true, false]) {
      final api = _FakeApi();
      await _pump(tester, api);
      api.changeElsewhere(const [DocBlock(id: 'z', type: 'paragraph', text: 'Theirs')]);
      await tester.enterText(_field(0), 'Mine');
      await _settleSave(tester);
      expect(find.textContaining('Sara changed this document'), findsOneWidget);
      expect(_shape(api), ['paragraph:Theirs']);
      await tester.tap(find.text(keep ? 'Keep mine' : 'Use theirs'));
      await tester.pumpAndSettle();
      expect(_shape(api), [keep ? 'paragraph:Mine' : 'paragraph:Theirs']);
      expect(tester.widget<TextField>(_field(0)).controller!.text, keep ? 'Mine' : 'Theirs');
      expect(_status(tester), 'Saved');
    }
  });

  testWidgets('keeps trying while offline and asks before leaving', (tester) async {
    final api = _FakeApi()..failWith = const ApiException('offline', network: true);
    await _pump(tester, api);
    await tester.enterText(_field(0), 'Draft');
    await _settleSave(tester);
    expect(_status(tester), 'Not saved');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    api.failWith = null;
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(_status(tester), 'Saved');
    expect(_shape(api), ['paragraph:Draft']);
  });

  testWidgets('the last words are saved on the way out', (tester) async {
    var api = _FakeApi();
    await _pump(tester, api);
    await tester.enterText(_field(0), 'Back button');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentsScreen), findsOneWidget);
    expect(_shape(api), ['paragraph:Back button']);

    // Leaving through the menu while an earlier save is still on its way.
    api = _FakeApi()..hold = Completer<void>();
    final router = await _pump(tester, api);
    await tester.enterText(_field(0), 'First');
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.enterText(_field(0), 'First and last');
    router.go('/boards/b1');
    await tester.pumpAndSettle();
    api.hold!.complete();
    await tester.pumpAndSettle();
    expect(_shape(api), ['paragraph:First and last']);
  });

  testWidgets('shows what others write while nothing is unsaved', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api);
    await tester.tap(_field(0));
    await tester.pump();
    api.changeElsewhere(const [DocBlock(id: 'n', type: 'paragraph', text: 'New first'), DocBlock(id: 'a', type: 'paragraph', text: 'Hello')]);
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('New first'), findsOneWidget);
    expect(tester.widget<TextField>(_field(1)).focusNode!.hasFocus, isTrue);
    expect(api.saves, 0);
  });

  testWidgets('sharing, history and export', (tester) async {
    final files = <String>[];
    final api = _FakeApi(blocks: everything);
    await _pump(tester, api, onFile: files.add);
    await tester.tap(find.byTooltip('Who can open this'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doc-access-edit')));
    await tester.pumpAndSettle();
    expect(api.access, 'edit');

    await tester.tap(find.byKey(const ValueKey('doc-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export as Markdown'));
    await tester.pumpAndSettle();
    expect(files.single, startsWith('Plan.md\n# Plan\n'));
    expect(files.single, contains('1. one\n2. two\n\n- dot\n\n- [x] done'));
    expect(files.single, contains('[Roadmap]'));

    await tester.tap(find.byKey(const ValueKey('doc-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doc-version-v1')));
    await tester.pumpAndSettle();
    expect(find.text('Old plan'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field(0)).controller!.text, 'Old text');
  });

  testWidgets('the list opens a document', (tester) async {
    await _pump(tester, _FakeApi(), at: '/documents', size: const Size(390, 800), scale: 2);
    expect(tester.takeException(), isNull);
    // Signed-out role: no creating.
    expect(find.byTooltip('New document'), findsNothing);
  });
}
