import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/home/home_screen.dart';
import 'package:dayflow/features/more/more_screen.dart';
import 'package:dayflow/features/mywork/my_work_screen.dart';
import 'package:dayflow/features/settings/settings_screen.dart';
import 'package:dayflow/features/welcome/welcome_screen.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Key screens at 200% text, in every shipped language, at phone and desktop
/// widths: nothing may overflow.

Me _me() => Me.fromJson({
      'user': {
        'id': 'u1',
        'email': 'alex.smith@example.com',
        'fullName': 'Alexandra Smithson-Whitaker',
        'language': 'en',
        'setupChecklist': ['create_first_board'],
      },
      'account': {'id': 'a1', 'name': "Alex's team", 'slug': 'alex-team', 'role': 'admin'},
      'accounts': [
        {'id': 'a1', 'name': "Alex's team", 'slug': 'alex-team', 'role': 'admin'},
        {'id': 'a2', 'name': 'Side project', 'slug': 'side', 'role': 'member'},
      ],
    });

class _SignedIn extends AuthController {
  @override
  AuthState build() => SignedIn(_me());
}

Map<String, dynamic> _board(String id, String name) =>
    {'id': id, 'name': name, 'workspaceName': 'Main workspace', 'isFavorite': true};

Map<String, dynamic> _work(String id, String name, {String? date}) => {
      'id': id,
      'name': name,
      'boardId': 'b1',
      'boardName': 'Quarterly launch plan',
      'groupTitle': 'This week',
      'groupColor': 'blue',
      'date': date,
      'status': {'label': 'Working on it', 'color': 'amber'},
    };

final _overrides = [
  authControllerProvider.overrideWith(_SignedIn.new),
  homeOverviewProvider.overrideWith((ref) async => HomeOverview.fromJson({
        'greetingName': 'Alexandra',
        'setupProgress': {
          'percent': 33,
          'steps': [
            {'step': 'create_first_board', 'done': true},
            {'step': 'get_started_basics', 'done': false},
            {'step': 'unlock_full_experience', 'done': false},
          ],
        },
        'favorites': [_board('b1', 'Quarterly launch plan with a long name'), _board('b2', 'Hiring')],
        'recentlyVisited': [_board('b1', 'Quarterly launch plan with a long name')],
      })),
  workspacesProvider.overrideWith((ref) async => [
        WorkspaceSummary.fromJson({
          'id': 'w1',
          'name': 'Main workspace',
          'boards': [_board('b1', 'Quarterly launch plan with a long name'), _board('b2', 'Hiring')],
        }),
      ]),
  myWorkProvider.overrideWith((ref) async => MyWork.fromJson({
        'overdue': [_work('i1', 'Finalize the vendor contract and send it out', date: '2026-10-01')],
        'today': [_work('i2', 'Review budget', date: '2026-11-01')],
        'thisWeek': const [],
        'later': [_work('i3', 'Plan offsite', date: '2026-12-10')],
        'noDate': [_work('i4', 'Brainstorm names')],
        'doneCount': 3,
      })),
  notificationPrefsProvider.overrideWith((ref) async => NotificationPrefs.fromJson({'emailEnabled': true})),
  accountDeletionProvider.overrideWith((ref) async => (scheduledAt: null, graceDays: 30)),
];

Widget _host(Widget screen, Locale locale) => ProviderScope(
      overrides: _overrides,
      child: MaterialApp(
        theme: dayflowLightTheme(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: screen,
      ),
    );

void main() {
  final screens = <String, Widget>{
    'Welcome': const WelcomeScreen(),
    'Home': const HomeScreen(),
    'My work': const MyWorkScreen(),
    'More': const MoreScreen(),
    'Settings': const SettingsScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final size in const [Size(390, 844), Size(1280, 800)]) {
      for (final code in supportedLanguageCodes) {
        testWidgets('$name at 200% text, ${size.width.toInt()}px, $code', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(_host(screen, Locale(code)));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
