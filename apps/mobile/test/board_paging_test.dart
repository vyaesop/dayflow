import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/features/board/board_filters.dart';
import 'package:dayflow/features/board/board_paging.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

BoardColumn _column(String id, String type) =>
    BoardColumn.fromJson({'id': id, 'type': type, 'title': type, 'position': 1, 'settings': <String, dynamic>{}});

void main() {
  final people = _column('c-people', 'people');
  final status = _column('c-status', 'status');

  group('serverQueryFor', () {
    test('sends the view filters and sort as-is', () {
      const config = ViewConfig(
        filters: FilterGroup(conjunction: 'or', rules: [FilterRule(id: 'r1', field: 'c-status', operator: 'is_empty')]),
        sort: [SortRule(field: 'name', direction: 'desc')],
      );
      final q = serverQueryFor(config, const BoardFilter(), [people, status]);
      expect(q.inMemory, isFalse);
      expect(q.body, {
        'filters': {
          'conjunction': 'or',
          'rules': [
            {'id': 'r1', 'field': 'c-status', 'operator': 'is_empty'},
          ],
        },
        'sort': [
          {'field': 'name', 'direction': 'desc'},
        ],
      });
    });

    test('folds quick filters into an and-view as extra rules', () {
      const quick = BoardFilter(query: 'launch', personId: 'u1', statusLabelId: 'done', statusColumnId: 'c-status');
      final q = serverQueryFor(const ViewConfig.empty(), quick, [people, status]);
      expect(q.inMemory, isFalse);
      final filters = q.body['filters'] as Map<String, dynamic>;
      expect(filters['conjunction'], 'and');
      expect(filters['rules'], [
        {'id': 'quick-name', 'field': 'name', 'operator': 'contains', 'value': 'launch'},
        {'id': 'quick-person', 'field': 'c-people', 'operator': 'is_any_of', 'value': ['u1']},
        {'id': 'quick-status', 'field': 'c-status', 'operator': 'is_any_of', 'value': ['done']},
      ]);
    });

    test('leaves quick filters in memory when the server cannot express them', () {
      const orView = ViewConfig(
        filters: FilterGroup(conjunction: 'or', rules: [FilterRule(id: 'r1', field: 'name', operator: 'is_empty')]),
      );
      final onOr = serverQueryFor(orView, const BoardFilter(query: 'x'), [people]);
      expect(onOr.inMemory, isTrue);
      expect((onOr.body['filters'] as Map)['rules'], hasLength(1));

      final twoPeopleColumns = serverQueryFor(
        const ViewConfig.empty(),
        const BoardFilter(personId: 'u1'),
        [people, _column('c-people-2', 'people')],
      );
      expect(twoPeopleColumns.inMemory, isTrue);
      expect((twoPeopleColumns.body['filters'] as Map)['rules'], isEmpty);
    });
  });

  group('parsing', () {
    test('BoardLoad reads counts and treats old servers as fully loaded', () {
      final base = {
        'id': 'b1',
        'name': 'Board',
        'groups': [
          {'id': 'g1', 'title': 'G', 'color': 'blue', 'position': 1, 'collapsed': false, 'items': []},
        ],
      };
      final paged = BoardLoad.fromJson({...base, 'itemsIncluded': false, 'itemCount': 5000, 'groupItemCounts': {'g1': 5000}});
      expect(paged.itemsIncluded, isFalse);
      expect(paged.itemCount, 5000);
      expect(paged.groupItemCounts, {'g1': 5000});
      expect(BoardLoad.fromJson(base).itemsIncluded, isTrue);
    });

    test('BoardItemsPage reads items, cursor and totals', () {
      final page = BoardItemsPage.fromJson({
        'items': [
          {'id': 'i1', 'name': 'One', 'position': 1, 'updatesCount': 0, 'values': <String, dynamic>{}, 'subitems': []},
        ],
        'nextCursor': 'abc',
        'totals': {
          'total': 7,
          'groups': {'g1': 7},
        },
      });
      expect(page.items.single.id, 'i1');
      expect(page.nextCursor, 'abc');
      expect(page.total, 7);
      expect(page.groupTotals, {'g1': 7});
      final later = BoardItemsPage.fromJson({'items': [], 'nextCursor': null, 'totals': null});
      expect(later.total, isNull);
      expect(later.nextCursor, isNull);
    });
  });

  testWidgets('the paging footer is invisible on fully loaded boards and counts on paged ones', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: PagedGroupFooter(boardId: 'b1', groupId: 'g1'))),
    ));
    expect(find.textContaining('Showing'), findsNothing);

    container.read(boardPagingProvider('b1').notifier).state = const BoardPaging(
      paged: true,
      totalItems: 5000,
      groups: {'g1': GroupPaging(loaded: 50, total: 1200)},
    );
    await tester.pump();
    expect(find.text('Showing 50 of 1200'), findsOneWidget);
    expect(find.text('Load more'), findsNothing); // no cursor: exhausted
  });
}
