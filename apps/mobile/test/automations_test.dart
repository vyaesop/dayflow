import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/api/api_errors.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/automations/automation_builder.dart';
import 'package:dayflow/features/automations/automation_logic.dart';
import 'package:dayflow/features/automations/automation_models.dart';
import 'package:dayflow/features/automations/automations_screen.dart';
import 'package:dayflow/features/automations/recipe_form.dart';
import 'package:dayflow/features/board/cell_editors.dart';
import 'package:dayflow/features/members/members_providers.dart';
import 'package:dayflow/features/workflows/workflow_editor.dart';
import 'package:dayflow/features/workflows/workflow_models.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// ------------------------------------------------------------------ fixtures

const _phone = Size(390, 844);
const _desktop = Size(1440, 900);
const _sizes = {'phone': _phone, 'desktop': _desktop};

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

BoardDetail _board({bool canManage = true}) => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Launch',
      'me': {'canEdit': true, 'canManage': canManage},
      'columns': [
        {
          'id': 'c-status',
          'type': 'status',
          'title': 'Status',
          'settings': {
            'labels': [
              {'id': 'todo', 'label': 'To do', 'color': 'grey'},
              {'id': 'doing', 'label': 'Doing', 'color': 'amber'},
              {'id': 'done', 'label': 'Done', 'color': 'green', 'isDone': true},
            ],
          },
        },
        {'id': 'c-owner', 'type': 'people', 'title': 'Owner'},
        {'id': 'c-points', 'type': 'number', 'title': 'Story points'},
        {'id': 'c-due', 'type': 'date', 'title': 'Due'},
      ],
      'groups': [
        {
          'id': 'g1',
          'title': 'Doing',
          'color': 'blue',
          'items': [
            {'id': 'i1', 'name': 'Ship it', 'position': 1, 'values': <String, dynamic>{}},
          ],
        },
        {'id': 'g2', 'title': 'Done group', 'color': 'green', 'items': []},
      ],
      'members': [
        {'userId': 'u1', 'fullName': 'Ada Lovelace', 'role': 'owner'},
      ],
    });

const _recipe = Recipe(
  key: 'status_change_notify',
  category: 'notifications',
  sentence: 'When {status} changes to {label}, notify {people}',
  fields: [
    RecipeField(key: 'status', type: 'column', columnTypes: ['status'], placeholder: 'status'),
    RecipeField(key: 'label', type: 'status_label', dependsOn: 'status', placeholder: 'something'),
    RecipeField(key: 'people', type: 'users', placeholder: 'someone'),
    RecipeField(key: 'message', type: 'text', placeholder: 'message', optional: true, defaultValue: '…'),
  ],
);

Widget _app(Widget child, {Locale locale = const Locale('en'), List<Override> overrides = const []}) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: dayflowLightTheme(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );

AppLocalizations get _en => lookupAppLocalizations(const Locale('en'));
AppLocalizations get _es => lookupAppLocalizations(const Locale('es'));
Terms get _terms => Terms.resolve(_en, 'en', null);

ApiException _apiError(Map<String, dynamic> data, {int status = 422}) =>
    ApiException(data['message'] as String? ?? 'server says no', statusCode: status, data: data);

class _FakeAutomations extends AutomationRepository {
  _FakeAutomations({this.error, this.rules = const []}) : super(ApiClient.instance);

  final ApiException? error;
  final List<AutomationRule> rules;
  Map<String, dynamic>? lastBody;

  @override
  Future<List<AutomationRule>> list(String boardId) async => rules;

  @override
  Future<AutomationRule> create(String boardId, Map<String, dynamic> body) async {
    lastBody = body;
    if (error != null) throw error!;
    return AutomationRule.fromJson({'id': 'r-new', 'boardId': boardId, ...body});
  }

  @override
  Future<AutomationRule> update(String ruleId, Map<String, dynamic> body) async {
    lastBody = body;
    if (error != null) throw error!;
    return AutomationRule.fromJson({'id': ruleId, 'boardId': 'b1', ...body});
  }
}

class _FakeWorkflows extends WorkflowRepository {
  _FakeWorkflows() : super(ApiClient.instance);

  StatusWorkflow? saved;

  @override
  Future<StatusWorkflow> save(String columnId, StatusWorkflow workflow) async => saved = workflow;
}

AutomationRule _validRule() => AutomationRule.fromJson({
      'id': 'r1',
      'boardId': 'b1',
      'name': 'Move done',
      'trigger': {
        'type': 'status_changed',
        'config': {'columnId': 'c-status', 'toLabelId': 'done'},
      },
      'conditions': null,
      'actions': [
        {'type': 'move_to_group', 'groupId': 'g2'},
      ],
      'runCount': 3,
    });

void main() {
  // ---------------------------------------------------------------- errors
  group('error localization', () {
    final names = ApiErrorNames(columns: _board().columns);

    test('workflow refusals name the labels and columns', () {
      final refused = _apiError({'code': 'workflow_transition_not_allowed', 'columnId': 'c-status', 'fromLabelId': 'todo', 'toLabelId': 'done'});
      expect(localizeApiError(_en, refused, names: names), "The workflow doesn't allow moving from To do to Done");
      expect(localizeApiError(_es, refused, names: names), 'El flujo de trabajo no permite pasar de To do a Done');

      final failed = _apiError({
        'code': 'workflow_condition_failed',
        'failures': [
          {'kind': 'required_columns', 'columnIds': ['c-points']},
          {'kind': 'only_assignees'},
        ],
      });
      expect(localizeApiError(_en, failed, names: names), 'Fill in Story points first. Only the assignees can make this change.');
    });

    test('known codes are localized; unknown codes fall back to the server message', () {
      expect(localizeApiError(_es, _apiError({'code': 'feature_disabled', 'feature': 'automations'}, status: 403)),
          'Esta función está desactivada en tu organización');
      expect(localizeApiError(_en, _apiError({'code': 'board_viewer'}, status: 403)), 'You can only view this board');
      expect(localizeApiError(_en, _apiError({'code': 'file_locked'}, status: 423)), 'This file is checked out by someone else');
      expect(localizeApiError(_en, _apiError({'code': 'approval_self_approval'}, status: 403)), "You can't approve your own request");
      expect(localizeApiError(_en, _apiError({'code': 'something_new', 'message': 'Raw server text'})), 'Raw server text');
      expect(localizeApiError(_en, const ApiException('plain')), 'plain');
    });

    test('the board conflict carries stale_version and localizes', () {
      final conflict = _apiError({'code': 'stale_version'}, status: 409);
      expect(localizeApiError(_es, conflict), 'Otra persona cambió esto; se ha recargado');
      expect(localizeApiError(_zh, conflict), '其他人已更改此内容，已重新加载');
    });
  });

  // --------------------------------------------------------------- recipes
  group('recipe sentence renderer', () {
    test('parses text and blanks', () {
      final parts = parseSentence('When {status} changes to {label}', fields: {'status', 'label'});
      expect(parts.map((p) => p.field ?? p.text).toList(), ['When ', 'status', ' changes to ', 'label']);
      // Tokens that are not fields stay text.
      expect(parseSentence('a {x} b', fields: {'y'}).single.text, 'a {x} b');
    });

    test('recipe templates are localized and keep the blanks', () {
      final es = recipeTemplate(_es, Terms.resolve(_es, 'es', null), _recipe);
      expect(es, 'Cuando {status} cambie a {label}, notificar a {people}');
      expect(sentenceFields(es), {'status', 'label', 'people'});
    });

    for (final entry in _sizes.entries) {
      testWidgets('blanks are chips: placeholder, filled, tappable (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final tapped = <String>[];
        await tester.pumpWidget(_app(Builder(
          builder: (context) => RecipeSentence(
            recipe: _recipe,
            template: recipeTemplate(context.l10n, context.term, _recipe),
            valueLabel: (f) => f.key == 'label' ? 'Done' : null,
            onTapField: (f) => tapped.add(f.key),
            errors: const {'people': 'Choose a value'},
          ),
        )));
        expect(find.byKey(const ValueKey('blank-status')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('blank-status')), matching: find.text('status')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('blank-label')), matching: find.text('Done')), findsOneWidget);
        expect(find.byKey(const ValueKey('blank-message')), findsNothing); // not in the sentence
        await tester.tap(find.byKey(const ValueKey('blank-people')));
        expect(tapped, ['people']);
      });
    }

    test('recipe params validation', () {
      expect(validateRecipeParams(_en, _recipe, {}).keys.toSet(), {'status', 'label', 'people'});
      expect(validateRecipeParams(_en, _recipe, {'status': 'c-status', 'label': 'done', 'people': ['u1']}), isEmpty);
    });
  });

  // ------------------------------------------------------- builder validation
  group('builder validation', () {
    final board = _board();

    test('mirrors the server rules', () {
      final terminal = RuleDraft(
        triggerConfig: {'columnId': 'c-status'},
        actions: [
          {'type': 'archive_item'},
          {'type': 'duplicate_item'},
        ],
      );
      expect(validateRuleDraft(_en, _terms, terminal, board), contains('actions.1'));

      final recurring = RuleDraft(
        triggerType: 'recurring',
        triggerConfig: {'frequency': 'weekly', 'time': '25:00'},
        actions: [
          {'type': 'duplicate_item'},
          {'type': 'notify', 'recipients': {'triggerUser': true}, 'message': 'Hi'},
        ],
      );
      final errors = validateRuleDraft(_en, _terms, recurring, board);
      expect(errors.keys, containsAll(['trigger.time', 'trigger.weekdays', 'actions.0', 'actions.1.recipients']));

      final wrongColumn = RuleDraft(
        triggerType: 'date_arrives',
        triggerConfig: {'columnId': 'c-status', 'offsetDays': 400},
        actions: [
          {'type': 'notify', 'recipients': <String, dynamic>{}, 'message': ''},
        ],
      );
      expect(validateRuleDraft(_en, _terms, wrongColumn, board).keys,
          containsAll(['trigger.columnId', 'trigger.offsetDays', 'actions.0.recipients', 'actions.0.message']));

      expect(validateRuleDraft(_en, _terms, RuleDraft.fromRule(_validRule()), board), isEmpty);
    });

    test('server paths map onto builder fields', () {
      expect(builderFieldFor('trigger.config.toLabelId'), 'trigger.toLabelId');
      expect(builderFieldFor('trigger.toLabelId'), 'trigger.toLabelId');
      expect(builderFieldFor('actions.1.recipients.userIds.0'), 'actions.1.recipients');
      expect(builderFieldFor('actions.2.values.c-x'), 'actions.2');
      expect(builderFieldFor('conditions'), 'conditions');
      expect(builderFieldFor(null), 'form');
    });

    for (final entry in _sizes.entries) {
      testWidgets('save shows client errors on the failing fields (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final repo = _FakeAutomations();
        await tester.pumpWidget(_app(
          AutomationBuilder(board: board, members: board.members, onSaved: (_) {}),
          overrides: [automationRepositoryProvider.overrideWithValue(repo)],
        ));
        await tester.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Fix the highlighted fields to continue'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('field-trigger.columnId')));
        expect(find.text('Choose a column of the right type'), findsWidgets);
        expect(repo.lastBody, isNull);
      });

      testWidgets('a server 400 lands on the field it names (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final repo = _FakeAutomations(
          error: _apiError({'code': 'invalid_automation', 'path': 'trigger.toLabelId', 'message': 'trigger.toLabelId: unknown label "done"'}, status: 400),
        );
        await tester.pumpWidget(_app(
          AutomationBuilder(board: board, members: board.members, rule: _validRule(), onSaved: (_) {}),
          overrides: [automationRepositoryProvider.overrideWithValue(repo)],
        ));
        expect(find.byKey(const ValueKey('rule-sentence')), findsOneWidget);
        expect(find.text('When Status changes to Done, move the item to Done group'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Save'), 300, scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(repo.lastBody?['trigger'], {'type': 'status_changed', 'config': {'columnId': 'c-status', 'toLabelId': 'done'}});
        expect(find.text('unknown label "done"'), findsOneWidget); // under the "To" chip
        expect(find.byKey(const ValueKey('form-error')), findsOneWidget);
      });
    }
  });

  // ------------------------------------------------------------ the center
  group('automations center', () {
    for (final entry in _sizes.entries) {
      testWidgets('rules list opens the editor in a side panel or a page (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final board = _board();
        await tester.pumpWidget(_app(
          AutomationsCenter(board: board),
          overrides: [
            automationRepositoryProvider.overrideWithValue(_FakeAutomations(rules: [_validRule()])),
            assignableMembersProvider.overrideWith((ref) async => board.members),
          ],
        ));
        await tester.pumpAndSettle();
        expect(find.text('When Status changes to Done, move the item to Done group'), findsOneWidget);
        expect(find.text('Ran 3 times'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('rule-r1')));
        await tester.pumpAndSettle();
        expect(find.byType(AutomationBuilder), findsOneWidget);
        // Desktop keeps the list beside the panel; the phone pushes a page.
        expect(find.byKey(const ValueKey('rule-r1')), entry.value == _desktop ? findsOneWidget : findsNothing);
      });
    }
  });

  // -------------------------------------------------------------- workflows
  group('workflow editor', () {
    test('matrix toggles expand "any" and drop empty rules', () {
      const wf = StatusWorkflow(transitions: [WorkflowTransition(from: 'todo', to: [workflowAny])]);
      final off = wf.toggle('todo', 'done', on: false, labelIds: ['todo', 'doing', 'done']);
      expect(off.transitions.single.to, ['todo', 'doing']);
      final on = off.toggle('doing', 'done', on: true, labelIds: const []);
      expect(on.hasDirect('doing', 'done'), isTrue);
      final none = const StatusWorkflow(transitions: [WorkflowTransition(from: 'a', to: ['b'])])
          .toggle('a', 'b', on: false, labelIds: const []);
      expect(none.transitions, isEmpty);
    });

    for (final entry in _sizes.entries) {
      testWidgets('edits the matrix and transitions and saves (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final board = _board();
        final repo = _FakeWorkflows();
        await tester.pumpWidget(_app(
          WorkflowEditorScreen(
            board: board,
            column: board.columns.first,
            preloaded: true,
            initial: const StatusWorkflow(
              initialLabelIds: ['todo'],
              transitions: [WorkflowTransition(from: 'todo', to: ['doing'])],
            ),
          ),
          overrides: [workflowRepositoryProvider.overrideWithValue(repo)],
        ));
        await tester.pumpAndSettle();

        final matrix = find.byType(TransitionMatrix);
        if (entry.value == _desktop) {
          expect(matrix, findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('wf-cell-doing-done')));
          await tester.pump();
        } else {
          expect(matrix, findsNothing); // phone: list only
        }

        // Add a guarded move through the sheet.
        await tester.ensureVisible(find.byKey(const ValueKey('wf-add')));
        await tester.tap(find.byKey(const ValueKey('wf-add')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('wf-from-doing')));
        await tester.tap(find.byKey(const ValueKey('wf-to-todo')));
        await tester.ensureVisible(find.byKey(const ValueKey('wf-only-owners')));
        await tester.tap(find.byKey(const ValueKey('wf-only-owners')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const ValueKey('wf-transition-done')));
        await tester.tap(find.byKey(const ValueKey('wf-transition-done')));
        await tester.pumpAndSettle();
        expect(find.text('Only board owners'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('wf-save')));
        await tester.pumpAndSettle();
        final saved = repo.saved!;
        expect(saved.initialLabelIds, ['todo']);
        final guarded = saved.transitions.last;
        expect(guarded.from, 'doing');
        expect(guarded.to, ['todo']);
        expect(guarded.conditions.toJson(), {'onlyBoardOwners': true});
        expect(saved.hasDirect('doing', 'done'), entry.value == _desktop);
      });
    }
  });

  // ------------------------------------------------- allowed-transitions picker
  group('status picker with a workflow', () {
    tearDown(() => itemTransitionsLoader = null);

    for (final entry in _sizes.entries) {
      testWidgets('offers only allowed labels and explains blocked ones (${entry.key})', (tester) async {
        _setSize(tester, entry.value);
        final board = _board();
        itemTransitionsLoader = (itemId, columnId) async => ItemTransitions.fromJson({
              'columnId': columnId,
              'hasWorkflow': true,
              'currentLabelId': 'todo',
              'allowedLabelIds': ['doing'],
              'blocked': [
                {
                  'labelId': 'done',
                  'failures': [
                    {'kind': 'required_columns', 'columnIds': ['c-points']},
                  ],
                },
              ],
              'canClear': false,
            });
        CellEditResult? result;
        final item = BoardItem(id: 'i1', name: 'Ship it', position: 1, updatesCount: 0, values: const {
          'c-status': {'labelId': 'todo'},
        });
        await tester.pumpWidget(_app(Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await editCell(
              context: context,
              column: board.columns.first,
              item: item,
              members: const [],
              boardColumns: board.columns,
            ),
            child: const Text('Edit'),
          ),
        )));
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        expect(find.text('Only the moves this workflow allows are shown'), findsOneWidget);
        expect(find.byKey(const ValueKey('status-blocked-done')), findsOneWidget);
        expect(find.text('Fill in Story points first.'), findsOneWidget);
        expect(find.text('Clear'), findsNothing);

        await tester.tap(find.text('Doing'));
        await tester.pumpAndSettle();
        expect(result?.value, {'labelId': 'doing'});
      });
    }

    testWidgets('without a workflow every label is offered', (tester) async {
      final board = _board();
      itemTransitionsLoader = (itemId, columnId) async => ItemTransitions.fromJson({'columnId': columnId, 'hasWorkflow': false});
      await tester.pumpWidget(_app(Builder(
        builder: (context) => TextButton(
          onPressed: () => editCell(
            context: context,
            column: board.columns.first,
            item: const BoardItem(id: 'i1', name: 'x', position: 1, updatesCount: 0, values: {}),
            members: const [],
          ),
          child: const Text('Edit'),
        ),
      )));
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      expect(find.byKey(const ValueKey('status-blocked-done')), findsNothing);
    });
  });
}

AppLocalizations get _zh => lookupAppLocalizations(const Locale('zh'));
