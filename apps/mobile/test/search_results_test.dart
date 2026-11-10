import 'package:dayflow/features/search/search_models.dart';
import 'package:dayflow/features/search/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Highlight', () {
    test('splits text into matched and plain runs', () {
      const h = Highlight(text: 'Launch the espresso menu', ranges: [(11, 19), (0, 6)]);
      expect(h.segments, [('Launch', true), (' the ', false), ('espresso', true), (' menu', false)]);
    });

    test('clamps and drops bad ranges from JSON', () {
      final h = Highlight.fromJson({
        'text': 'abc',
        'ranges': [
          [1, 99],
          [2, 1],
          'junk',
        ],
      });
      expect(h.ranges, [(1, 3)]);
      expect(Highlight.fromJson(null, fallback: 'x').text, 'x');
    });
  });

  test('FullSearchResults parses every result type', () {
    final results = FullSearchResults.fromJson({
      'boards': [
        {'id': 'b1', 'name': 'Café ops', 'workspaceName': 'Main', 'highlight': {'text': 'Café ops', 'ranges': [[0, 4]]}, 'snippet': null},
      ],
      'items': [
        {
          'id': 'i1',
          'name': 'Order beans',
          'boardId': 'b1',
          'boardName': 'Café ops',
          'groupTitle': 'Todo',
          'groupColor': 'green',
          'highlight': {'text': 'Order beans', 'ranges': []},
          'cell': {'columnId': 'c1', 'columnTitle': 'Notes', 'snippet': {'text': 'ask the roaster', 'ranges': [[8, 15]]}},
        },
      ],
      'updates': [
        {'id': 'u1', 'itemId': 'i1', 'itemName': 'Order beans', 'boardId': 'b1', 'boardName': 'Café ops', 'snippet': {'text': 'scaffolding', 'ranges': [[0, 11]]}},
      ],
      'files': [
        {'id': 'f1', 'fileName': 'report.pdf', 'mimeType': 'application/pdf', 'boardId': 'b1', 'boardName': 'Café ops', 'highlight': {'text': 'report.pdf', 'ranges': [[0, 6]]}},
      ],
      'people': [
        {'userId': 'p1', 'fullName': 'Zoë', 'email': 'zoe@example.test', 'highlight': {'text': 'Zoë', 'ranges': [[0, 3]]}},
      ],
    });
    expect(results.isEmpty, isFalse);
    expect(results.items.single.cellTitle, 'Notes');
    expect(results.items.single.cellSnippet!.segments[1], ('roaster', true));
    expect(results.updates.single.itemId, 'i1');
    expect(results.files.single.fileName, 'report.pdf');
    expect(results.people.single.email, 'zoe@example.test');
    expect(FullSearchResults.fromJson(const {}).isEmpty, isTrue);
  });

  testWidgets('renders grouped results with highlighted spans', (tester) async {
    const results = FullSearchResults(
      items: [
        ItemHit(
          id: 'i1',
          name: 'Launch plan',
          boardId: 'b1',
          boardName: 'Roadmap',
          groupTitle: 'Now',
          groupColor: 'blue',
          highlight: Highlight(text: 'Launch plan', ranges: [(0, 6)]),
        ),
      ],
      updates: [
        UpdateHit(id: 'u1', boardId: 'b1', boardName: 'Roadmap', snippet: Highlight(text: 'launch moved', ranges: [(0, 6)])),
      ],
      people: [
        PersonHit(userId: 'p1', fullName: 'Ann', email: 'ann@example.test', highlight: Highlight(text: 'Ann')),
      ],
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SearchResultsList(results: results))));

    expect(find.text('Items'), findsOneWidget);
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('People'), findsOneWidget);
    expect(find.text('Boards'), findsNothing);
    expect(find.text('Roadmap · Now'), findsOneWidget);

    final rich = tester.widgetList<RichText>(find.byType(RichText)).firstWhere(
          (r) => r.text.toPlainText() == 'Launch plan',
        );
    final spans = <TextSpan>[];
    rich.text.visitChildren((span) {
      if (span is TextSpan && span.text != null) spans.add(span);
      return true;
    });
    final launch = spans.firstWhere((s) => s.text == 'Launch');
    expect(launch.style?.fontWeight, FontWeight.w700);
    expect(spans.firstWhere((s) => s.text == ' plan').style?.fontWeight, isNot(FontWeight.w700));
  });
}
