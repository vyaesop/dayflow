import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/settings/solution_packs.dart';
import 'package:dayflow/features/settings/solution_packs_screen.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

OrgSettings _settings({bool admin = true, Map<String, dynamic> terminology = const {}}) => OrgSettings.fromJson({
      'account': {'id': 'acc-1', 'name': 'Org', 'slug': 'org'},
      'branding': const <String, dynamic>{},
      'terminology': terminology,
      'locale': const <String, dynamic>{},
      'effective': const {'language': 'en'},
      'features': const <String, dynamic>{},
      'user': const <String, dynamic>{},
      'canEdit': admin,
    });

final _pmo = PackSummary.fromJson({
  'id': 'dayflow.government-pmo',
  'name': 'Government programme / PMO',
  'version': '1.0.0',
  'description': 'Programmes, projects, deliverables.',
  'author': 'Dayflow',
  'kind': 'solution',
  'requiredFeatures': ['automations'],
  'contents': {'boards': 6, 'automations': 6, 'workspaces': 1},
  'boardNames': ['Programmes', 'Projects'],
});

Map<String, dynamic> _plan({List<String> missing = const [], bool installed = false, String mode = 'install'}) => {
      'packId': 'dayflow.government-pmo',
      'name': 'Government programme / PMO',
      'version': '1.0.0',
      'mode': mode,
      'installedVersion': mode == 'upgrade' ? '0.9.0' : null,
      'missingFeatures': missing,
      'conflicts': const [],
      'create': {
        'workspaces': [
          {'key': 'po', 'name': 'Programme office'},
        ],
        'boards': [
          {'key': 'programmes', 'name': 'Programmes'},
          {'key': 'projects', 'name': 'Projects'},
        ],
        'teams': const [],
        'columns': 12,
        'automations': 2,
        'items': 1,
        'settings': const [],
      },
      'skipped': const [],
      'installed': installed,
    };

class _FakeApi extends PacksApi {
  _FakeApi({this.missing = const []});

  final List<String> missing;
  final calls = <String, Map<String, dynamic>>{};

  @override
  Future<List<PackSummary>> gallery() async => [_pmo];

  @override
  Future<List<InstalledPack>> installed() async => [
        InstalledPack.fromJson({
          'packId': 'dayflow.government-pmo',
          'name': 'Government programme / PMO',
          'version': '0.9.0',
          'installedAt': '2026-10-01T10:00:00Z',
          'latestVersion': '1.0.0',
          'upgradeAvailable': true,
        }),
      ];

  @override
  Future<PackPlan> preview(Map<String, dynamic> body) async {
    calls['preview'] = body;
    return PackPlan.fromJson(_plan(missing: missing));
  }

  @override
  Future<PackPlan> install(Map<String, dynamic> body) async {
    calls['install'] = body;
    return PackPlan.fromJson(_plan(installed: true));
  }

  @override
  Future<Map<String, dynamic>> export(Map<String, dynamic> body) async {
    calls['export'] = body;
    return {
      'format': 'dayflow.pack',
      'manifest': {'id': 'custom.x', 'version': '1.0.0'},
      'boards': [{}, {}],
    };
  }
}

Widget _host(_FakeApi api, {bool admin = true, Map<String, dynamic> terminology = const {}}) {
  final settings = _settings(admin: admin, terminology: terminology);
  return ProviderScope(
    overrides: [
      orgSettingsProvider.overrideWith((ref) async => settings),
      packsApiProvider.overrideWithValue(api),
      packFileSaverProvider.overrideWithValue((fileName, json) async {
        api.calls['saved'] = {'fileName': fileName};
        return PackSaveOutcome.saved;
      }),
      workspacesProvider.overrideWith((ref) async => [
            WorkspaceSummary.fromJson({
              'id': 'ws-1',
              'name': 'Programme office',
              'boards': [
                {'id': 'b-1', 'name': 'Projects', 'workspaceId': 'ws-1'},
              ],
            }),
          ]),
    ],
    child: MaterialApp(
      theme: dayflowLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => OrgScope(settings: settings, child: child!),
      home: const SolutionPacksScreen(),
    ),
  );
}

void main() {
  testWidgets('members see that packs are admin-only', (tester) async {
    await tester.pumpWidget(_host(_FakeApi(), admin: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('packs-admin-only')), findsOneWidget);
    expect(find.byKey(const ValueKey('packs-tab-gallery')), findsNothing);
  });

  testWidgets('gallery → preview (dry run) → install', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(_host(api, terminology: {
      'en': {
        'board': {'singular': 'Register', 'plural': 'Registers'},
      },
    }));
    await tester.pumpAndSettle();
    expect(find.text('Government programme / PMO'), findsOneWidget);
    // Counts use the organisation's nouns.
    expect(find.textContaining('6 registers'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pack-preview-dayflow.government-pmo')));
    await tester.pumpAndSettle();
    expect(api.calls['preview'], {'packId': 'dayflow.government-pmo'});
    expect(find.text('Registers: Programmes, Projects'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pack-sample-items')));
    await tester.pumpAndSettle();
    expect(api.calls['preview'], {'packId': 'dayflow.government-pmo', 'includeSampleItems': false});

    await tester.tap(find.byKey(const ValueKey('pack-install')));
    await tester.pumpAndSettle();
    expect(api.calls['install'], {'packId': 'dayflow.government-pmo', 'includeSampleItems': false});
    expect(find.byKey(const ValueKey('pack-install-sheet')), findsNothing);
    expect(find.text('Government programme / PMO installed'), findsOneWidget);
  });

  testWidgets('a pack needing switched-off features cannot be installed', (tester) async {
    final api = _FakeApi(missing: ['automations']);
    await tester.pumpWidget(_host(api));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pack-preview-dayflow.government-pmo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pack-missing-features')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pack-install')));
    await tester.pumpAndSettle();
    expect(api.calls.containsKey('install'), isFalse);
  });

  testWidgets('installed packs offer upgrades; export sends the selection', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(_host(api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('packs-tab-installed')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('upgrade-dayflow.government-pmo')), findsOneWidget);
    expect(find.text('Upgrade to 1.0.0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('packs-tab-export')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-ws-ws-1')));
    await tester.enterText(find.byKey(const ValueKey('export-name')), 'Agency setup');
    await tester.tap(find.byKey(const ValueKey('export-items')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('export-run')));
    await tester.tap(find.byKey(const ValueKey('export-run')));
    await tester.pumpAndSettle();
    expect(api.calls['export'], {
      'workspaceIds': ['ws-1'],
      'boardIds': <String>[],
      'includeItems': true,
      'includeSettings': false,
      'manifest': {'name': 'Agency setup', 'version': '1.0.0'},
    });
    expect(api.calls['saved'], {'fileName': 'custom.x-1.0.0.json'});
    expect(find.text('Pack saved'), findsOneWidget);
  });
}
