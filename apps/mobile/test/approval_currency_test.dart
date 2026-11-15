import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/features/approvals/approvals.dart';
import 'package:dayflow/features/board/budget_card.dart';
import 'package:dayflow/features/board/column_types/column_type_registry.dart';
import 'package:dayflow/features/board/column_types/money_types.dart';
import 'package:dayflow/features/board/summary_footer.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = '11111111-1111-4111-8111-111111111111';
const _ann = '22222222-2222-4222-8222-222222222222';

BoardColumn _col(String id, String type, [Map<String, dynamic> settings = const {}]) =>
    BoardColumn(id: id, type: type, title: id, settings: settings, position: 0);

BoardItem _item(String id, Map<String, dynamic> values) =>
    BoardItem(id: id, name: id, position: 0, updatesCount: 0, values: values);

final _approvalColumn = _col('appr', 'approval', {
  'steps': [
    {'id': 's1', 'name': 'Manager', 'rule': 'any', 'approvers': {'userIds': [_ann]}},
    {'id': 's2', 'name': 'Finance', 'rule': 'all', 'approvers': {'boardRoles': ['owner']}},
  ],
  'requireRejectComment': true,
});

Map<String, dynamic> _pending({int step = 0, List<String> awaiting = const [_me]}) => {
      'state': 'pending',
      'step': step,
      'round': 1,
      'awaitingUserIds': awaiting,
      'awaitingTeamIds': <String>[],
      'rounds': [
        {
          'round': 1,
          'submittedBy': _ann,
          'outcome': null,
          'decisions': step > 0
              ? [
                  {'step': 0, 'userId': _ann, 'decision': 'approved', 'at': '2026-11-15T10:00:00Z', 'comment': 'Fine'},
                ]
              : <Map<String, dynamic>>[],
        },
      ],
    };

Widget _host(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

class _FakeApprovals extends ApprovalRepository {
  _FakeApprovals(this.viewer) : super(null);

  ApprovalViewer viewer;
  final calls = <String>[];

  @override
  Future<ApprovalSnapshot> fetch(String itemId, String columnId) async =>
      (value: ApprovalValue.fromCell(_pending()), viewer: viewer, cell: _pending());

  @override
  Future<ApprovalSnapshot> act(String itemId, String columnId, String action, {String? comment, List<String>? userIds, List<String>? teamIds}) async {
    calls.add('$action:${comment ?? ''}');
    final cell = _pending(step: 1, awaiting: const [_ann]);
    return (value: ApprovalValue.fromCell(cell), viewer: const ApprovalViewer(), cell: cell);
  }
}

void main() {
  group('money arithmetic', () {
    test('rounds half away from zero and sums exactly', () {
      expect(canonicalMoney('2.675', 2), '2.68');
      expect(canonicalMoney('-0.005', 2), '-0.01');
      expect(canonicalMoney('1 250,5', 2), isNull);
      expect(canonicalMoney('1250.5', 0), '1251');
      final total = ['0.10', '0.20', '0.30'].map(parseMoneyUnits).fold(BigInt.zero, (a, b) => a + b!);
      expect(formatMoneyUnits(total, 2), '0.60');
    });

    test('formats with the organisation number format and currency display', () {
      expect(formatMoney('1234567.5', 'ETB', display: 'code', numberFormat: '1,234.56'), 'ETB 1,234,567.50');
      expect(formatMoney('1234567.5', 'EUR', display: 'code', numberFormat: '1.234,56'), 'EUR 1.234.567,50');
      expect(formatMoney('-1234.5', 'USD', numberFormat: '1234.56', locale: 'en'), r'-$1234.50');
      expect(formatMoney('0.129', 'JPY', decimals: 0, display: 'code', numberFormat: '1,234.56'), 'JPY 0');
    });

    test('footer totals per currency, never mixing currencies', () {
      final column = _col('budget', 'currency', {'currency': 'ETB', 'decimals': 2});
      final summary = ColumnTypes.of('currency').summarize(column, [
        _item('a', {'budget': {'amount': '100.10', 'currency': 'ETB'}}),
        _item('b', {'budget': {'amount': '5.00', 'currency': 'USD'}}),
        _item('c', {'budget': {'amount': '0.20'}}),
        _item('d', {}),
      ]) as CurrencySummary;
      expect([for (final t in summary.totals) '${t.currency} ${t.amount}'], ['ETB 100.30', 'USD 5.00']);
    });

    test('filters and sorts as a number', () {
      final column = _col('budget', 'currency', {'currency': 'ETB'});
      final ctx = ViewContext(now: DateTime(2026, 11, 15));
      final item = _item('a', {'budget': {'amount': '1250.50', 'currency': 'ETB'}});
      expect(ColumnTypes.of('currency').fieldKind, FieldKind.number);
      expect(ColumnTypes.of('currency').numberOf(item, column, ctx), 1250.5);
      expect(matchesRule(item, const FilterRule(id: 'r', field: 'budget', operator: 'gt', value: 1000), [column], ctx), isTrue);
    });
  });

  group('approval column', () {
    test('filter ids, "me" and sort keys mirror the API', () {
      final def = ColumnTypes.of('approval');
      expect(def.choiceIdsOf(_item('x', {}), _approvalColumn), ['not_started']);
      expect(def.choiceIdsOf(_item('x', {'appr': _pending(step: 1)}), _approvalColumn), ['pending', 'step:1', _me]);
      final ctx = ViewContext(now: DateTime(2026, 11, 15), meUserId: _me);
      final mine = _item('mine', {'appr': _pending()});
      final other = _item('other', {'appr': _pending(awaiting: const [_ann])});
      const rule = FilterRule(id: 'r', field: 'appr', operator: 'is_any_of', value: ['me']);
      expect(matchesRule(mine, rule, [_approvalColumn], ctx), isTrue);
      expect(matchesRule(other, rule, [_approvalColumn], ctx), isFalse);
      expect(ApprovalValue.fromCell(null).sortKey, 0);
      expect(ApprovalValue.fromCell(_pending(step: 1)).sortKey, 2);
      expect(ApprovalValue.fromCell({'state': 'approved'}).sortKey, 10000);
    });

    testWidgets('chip shows the state and current step', (tester) async {
      await tester.pumpWidget(_host(Builder(
        builder: (context) => approvalCellChip(context, _approvalColumn, _pending(step: 1)) ?? const Text('none'),
      )));
      expect(find.text('Pending · 2/2 · Finance'), findsOneWidget);
      await tester.pumpWidget(_host(Builder(
        builder: (context) => approvalCellChip(context, _approvalColumn, null) ?? const Text('none'),
      )));
      expect(find.text('none'), findsOneWidget);
    });

    testWidgets('panel shows steps and only the actions the viewer may take', (tester) async {
      final repo = _FakeApprovals(const ApprovalViewer(canApprove: true));
      var changed = 0;
      await tester.pumpWidget(_host(
        ApprovalPanel(
          itemId: 'i1',
          column: _approvalColumn,
          initialCell: _pending(),
          members: const [
            BoardMember(userId: _me, fullName: 'Me Myself', role: 'member'),
            BoardMember(userId: _ann, fullName: 'Ann Lee', role: 'member'),
          ],
          onChanged: () => changed++,
        ),
        overrides: [approvalRepositoryProvider.overrideWithValue(repo)],
      ));
      await tester.pumpAndSettle();
      expect(find.text('Manager'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Withdraw'), findsNothing);
      expect(find.text('Submit for approval'), findsNothing);

      // Rejecting needs a comment on this column.
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Add a comment to reject'), findsWidgets);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Looks right');
      await tester.tap(find.text('Save').last);
      await tester.pumpAndSettle();
      expect(repo.calls, ['approve:Looks right']);
      expect(changed, 1);
      expect(find.text('Approve'), findsNothing);
      expect(find.textContaining('Ann Lee approved'), findsOneWidget);
    });

    testWidgets('My Work lists approvals awaiting me', (tester) async {
      await tester.pumpWidget(_host(AwaitingApprovalSection(items: [
        AwaitingApproval.fromJson({
          'itemId': 'i1',
          'itemName': 'Road resurfacing',
          'boardName': 'Programme',
          'columnTitle': 'Sign-off',
          'step': 1,
          'stepName': 'Finance',
          'stepCount': 2,
          'overdue': true,
        }),
      ])));
      expect(find.text('Awaiting my approval'), findsOneWidget);
      expect(find.text('Road resurfacing'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
    });
  });

  testWidgets('footer shows one total per currency', (tester) async {
    final column = _col('budget', 'currency', {'currency': 'ETB', 'display': 'code'});
    await tester.pumpWidget(_host(SummaryValue(
      column: column,
      summary: const CurrencySummary(display: 'code', totals: [
        MoneyTotal(currency: 'ETB', amount: '1250.50', decimals: 2),
        MoneyTotal(currency: 'USD', amount: '10.00', decimals: 2),
      ]),
    )));
    expect(find.textContaining('ETB 1,250.50'), findsOneWidget);
    expect(find.textContaining('USD 10.00'), findsOneWidget);
  });

  testWidgets('budget widget shows budget vs committed vs actual per currency', (tester) async {
    await tester.pumpWidget(_host(
      const BudgetCard(boardId: 'b1'),
      overrides: [
        budgetSummaryLoaderProvider.overrideWithValue((_) async => BudgetSummary.fromJson({
              'columns': [{}, {}],
              'totals': [
                {'currency': 'ETB', 'budget': '1000.00', 'committed': '250.00', 'actual': '900.00', 'available': '-150.00'},
              ],
              'groups': [],
            })),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Available'), findsOneWidget);
    expect(find.textContaining('Committed'), findsOneWidget);
    expect(find.textContaining('-'), findsWidgets);
    expect(BudgetTotals.fromJson({'budget': '1000.00', 'committed': '250.00', 'actual': '900.00', 'available': '-150.00'}).overBudget, isTrue);
  });
}
