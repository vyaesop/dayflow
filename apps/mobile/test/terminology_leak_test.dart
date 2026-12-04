import 'dart:convert';
import 'dart:io';

import 'package:dayflow/core/api/api_errors.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/board/board_filters.dart';
import 'package:dayflow/features/board/board_screen.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/home/home_screen.dart';
import 'package:dayflow/features/more/more_screen.dart';
import 'package:dayflow/features/mywork/my_work_screen.dart';
import 'package:dayflow/features/settings/settings_screen.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// An organisation that renamed every core noun must never see the default
/// ones ("board", "item", …) in English.

/// The default English nouns, as whole words.
final _defaultNoun = RegExp(r'\b(workspaces?|boards?|groups?|items?|subitems?|updates?)\b', caseSensitive: false);

/// English strings that keep a default noun on purpose:
/// * `term*` — the defaults themselves;
/// * `activityEmptyFilteredBody` — "group" is an activity filter category, not a board group;
/// * `supportFaqOfflineAnswer` — "live-updates link" is the realtime connection, not the noun;
/// * `admSsoConnectionBlurb` — "Google Workspace" is a product name;
/// * `admScimBlurb`, `admScimRotateBody`, `admWebhookRotateBody` — "update" is a verb there.
const _intentionallyGeneric = {
  'termWorkspace', 'termWorkspaces', 'termBoard', 'termBoards', 'termGroup', 'termGroups', //
  'termItem', 'termItems', 'termSubitem', 'termSubitems', 'termUpdate', 'termUpdates', //
  'activityEmptyFilteredBody', 'supportFaqOfflineAnswer', 'admSsoConnectionBlurb', //
  'admScimBlurb', 'admScimRotateBody', 'admWebhookRotateBody',
};

final _renamed = OrgSettings.fromJson({
  'account': {'id': 'a1', 'name': 'Planning Commission', 'slug': 'pc'},
  'branding': {'displayName': 'Planning Commission'},
  'terminology': {
    'en': {
      'workspace': {'singular': 'Ministry', 'plural': 'Ministries'},
      'board': {'singular': 'Project', 'plural': 'Projects'},
      'group': {'singular': 'Phase', 'plural': 'Phases'},
      'item': {'singular': 'Task', 'plural': 'Tasks'},
      'subitem': {'singular': 'Step', 'plural': 'Steps'},
      'update': {'singular': 'Note', 'plural': 'Notes'},
    },
  },
  'locale': const <String, dynamic>{},
  'effective': {'language': 'en'},
  'features': const <String, dynamic>{},
  'user': {'language': 'en'},
  'canEdit': true,
});

Me _me() => Me.fromJson({
      'user': {'id': 'u1', 'email': 'abebe@example.gov.et', 'fullName': 'Abebe Kebede', 'language': 'en', 'setupChecklist': const <String>[]},
      'account': {'id': 'a1', 'name': 'Planning Commission', 'slug': 'pc', 'role': 'admin'},
      'accounts': [
        {'id': 'a1', 'name': 'Planning Commission', 'slug': 'pc', 'role': 'admin'},
      ],
    });

class _SignedIn extends AuthController {
  @override
  AuthState build() => SignedIn(_me());
}

Map<String, dynamic> _summary(String id, String name) =>
    {'id': id, 'name': name, 'workspaceName': 'Central office', 'isFavorite': true};

Map<String, dynamic> _work(String id, String name, {String? date}) => {
      'id': id,
      'name': name,
      'boardId': 'b1',
      'boardName': 'Annual plan',
      'groupTitle': 'This week',
      'groupColor': 'blue',
      'date': date,
      'status': {'label': 'Working on it', 'color': 'amber'},
    };

MyWork _myWork({bool empty = false}) => MyWork.fromJson({
      'overdue': empty ? const [] : [_work('i1', 'Finalize the vendor contract', date: '2026-10-01')],
      'today': const [],
      'thisWeek': const [],
      'later': empty ? const [] : [_work('i3', 'Plan offsite', date: '2026-12-10')],
      'noDate': const [],
      'doneCount': empty ? 2 : 0,
    });

List<Override> _overrides({bool emptyWork = false}) => [
      authControllerProvider.overrideWith(_SignedIn.new),
      homeOverviewProvider.overrideWith((ref) async => HomeOverview.fromJson({
            'greetingName': 'Abebe',
            'setupProgress': {
              'percent': 33,
              'steps': [
                {'step': 'create_first_board', 'done': true},
                {'step': 'get_started_basics', 'done': false},
              ],
            },
            'favorites': [_summary('b1', 'Annual plan')],
            'recentlyVisited': const [],
          })),
      workspacesProvider.overrideWith((ref) async => [
            WorkspaceSummary.fromJson({'id': 'w1', 'name': 'Central office', 'boards': [_summary('b1', 'Annual plan')]}),
          ]),
      myWorkProvider.overrideWith((ref) async => _myWork(empty: emptyWork)),
      notificationPrefsProvider.overrideWith((ref) async => NotificationPrefs.fromJson({'emailEnabled': true})),
      accountDeletionProvider.overrideWith((ref) async => (scheduledAt: null, graceDays: 30)),
    ];

BoardDetail _board() => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Annual plan',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Central office'},
      'isFavorite': false,
      'columns': [
        {'id': 'c_text', 'type': 'text', 'title': 'Remarks', 'position': 0, 'scope': 'items', 'settings': const <String, dynamic>{}},
      ],
      'groups': [
        {
          'id': 'g1',
          'title': 'Quarter one',
          'color': 'blue',
          'collapsed': false,
          'items': [
            {'id': 'i1', 'name': 'Budget draft', 'position': 1, 'updatesCount': 2, 'serial': 1, 'values': const <String, dynamic>{}, 'subitems': const []},
          ],
        },
      ],
      'views': const [],
      'members': const [],
      'myRole': 'owner',
    });

class _NoActions implements BoardTableActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

Widget _host(Widget screen, {List<Override> overrides = const []}) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: dayflowLightTheme(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => OrgScope(settings: _renamed, child: child!),
        home: screen,
      ),
    );

/// Every piece of text on screen (labels, hints, tooltips' children…).
List<String> _visibleText(WidgetTester tester) =>
    [for (final w in tester.widgetList<RichText>(find.byType(RichText))) w.text.toPlainText()];

void main() {
  setUp(() => OrgScope.current = _renamed);
  tearDown(() => OrgScope.current = OrgSettings.defaults);

  test('no English string hard-codes a core noun outside the terminology placeholders', () {
    final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
    final leaks = <String>[
      for (final MapEntry(:key, :value) in en.entries)
        if (!key.startsWith('@') && !_intentionallyGeneric.contains(key) && _defaultNoun.hasMatch((value as String).replaceAll(RegExp(r'\{\w+\}'), '')))
          key,
    ];
    expect(leaks, isEmpty);
  });

  final screens = <String, (Widget, List<Override>)>{
    'Home': (const HomeScreen(), _overrides()),
    'My work': (const MyWorkScreen(), _overrides()),
    'My work (empty)': (const MyWorkScreen(), _overrides(emptyWork: true)),
    'More': (const MoreScreen(), _overrides()),
    'Settings': (const SettingsScreen(), _overrides()),
    'Board table': (
      Scaffold(
        body: BoardTableBody(
          board: _board(),
          actions: _NoActions(),
          config: const ViewConfig.empty(),
          quickFilter: const BoardFilter(),
          meUserId: 'u1',
          now: DateTime(2026, 9, 12),
        ),
      ),
      const <Override>[],
    ),
  };

  for (final MapEntry(key: name, value: (screen, overrides)) in screens.entries) {
    testWidgets('$name shows the organisation nouns only', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(screen, overrides: overrides));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final texts = _visibleText(tester);
      expect(texts, isNotEmpty);
      expect(texts.where(_defaultNoun.hasMatch).toList(), isEmpty);
      // …and the renamed ones do show up (Settings has no nouns to show).
      if (name == 'Settings') return;
      expect(texts.any(RegExp(r'\b(Ministr|Project|Phase|Task|Step|Note)', caseSensitive: false).hasMatch), isTrue, reason: '$texts');
    });
  }

  test('context-less helpers (API errors, activity text) use the organisation nouns', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(localizeApiError(l10n, const ApiException('x', code: 'board_viewer')), 'You can only view this project');
    expect(localizeApiError(l10n, const ApiException('x', code: 'workspace_closed')), 'This ministry is closed to non-members');
    expect(l10n.activityItemMovedToBoard('Abebe', l10n.term.board.one, l10n.term.board.oneCap), 'Abebe moved it to another project');
    expect(l10n.boardScreenDeleteGroupBody(3, l10n.term.group.one, l10n.term.item.one, l10n.term.item.many),
        'This deletes the phase and its 3 tasks.');
  });
}
