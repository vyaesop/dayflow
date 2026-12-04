import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/settings/org_settings_screen.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

OrgSettings _settings({bool canEdit = true, Map<String, dynamic> terminology = const {}, Map<String, bool> features = const {}}) =>
    OrgSettings.fromJson({
      'account': {'id': 'acc-1', 'name': 'Planning Commission', 'slug': 'pc'},
      'branding': {'displayName': 'Planning Commission', 'primaryColor': null},
      'terminology': terminology,
      'locale': {'timezone': 'Africa/Addis_Ababa', 'calendar': 'both', 'currency': 'ETB'},
      'effective': {'timezone': 'Africa/Addis_Ababa', 'calendar': 'both', 'currency': 'ETB', 'language': 'en'},
      'features': features,
      'user': {'language': 'en', 'timezone': null, 'calendarDisplay': null},
      'canEdit': canEdit,
    });

/// Renders [builder] under the real localizations and an [OrgScope].
Widget _scoped(OrgSettings settings, WidgetBuilder builder, {Locale locale = const Locale('en')}) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: OrgScope(settings: settings, child: Scaffold(body: Builder(builder: builder))),
    );

void main() {
  group('terminology layer', () {
    final projects = _settings(terminology: {
      'en': {
        'board': {'singular': 'Project', 'plural': 'Projects'},
        'item': {'singular': 'Task'},
        'group': {'singular': 'KPI'},
      },
    });

    testWidgets('l10n strings with nouns take the organisation overrides', (tester) async {
      await tester.pumpWidget(_scoped(projects, (context) {
        final l10n = context.l10n;
        final t = context.term;
        return Column(children: [
          Text(l10n.shellNewBoard(t.board.one)),
          Text(l10n.navWorkspaces(t.workspace.manyCap)),
          Text(l10n.boardScreenItemCount(3, t.item.one, t.item.many)),
          Text(l10n.boardScreenItemName(t.item.one, t.item.oneCap)),
          Text(l10n.boardMenuAddGroup(t.group.one)),
          Text(l10n.shellNoBoards(t.board.many)),
        ]);
      }));
      expect(find.text('New project'), findsOneWidget);
      expect(find.text('Workspaces'), findsOneWidget); // not overridden: l10n default
      expect(find.text('3 tasks'), findsOneWidget); // plural derived from the singular
      expect(find.text('Task name'), findsOneWidget);
      expect(find.text('Add KPI'), findsOneWidget); // acronyms keep their case
      expect(find.text('No projects yet'), findsOneWidget);
    });

    testWidgets('overrides are per language; other languages keep their defaults', (tester) async {
      await tester.pumpWidget(_scoped(projects, (context) => Text(context.l10n.shellNewBoard(context.term.board.one)), locale: const Locale('es')));
      expect(find.text('Nuevo tablero'), findsOneWidget);
    });

    testWidgets('defaults apply without any OrgScope', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => Text(context.l10n.boardScreenNewItem(context.term.item.one)))));
      expect(find.text('New item'), findsOneWidget);
    });

    testWidgets('feature flags are read from the scope', (tester) async {
      await tester.pumpWidget(_scoped(_settings(features: {'automations': false}), (context) => Column(children: [
            if (context.featureOn(OrgFeature.automations)) const Text('automations'),
            if (context.featureOn(OrgFeature.agile)) const Text('agile'),
          ])));
      expect(find.text('automations'), findsNothing);
      expect(find.text('agile'), findsOneWidget);
    });
  });

  group('OrgSettingsScreen', () {
    Widget host(OrgSettings settings, {List<Map<String, dynamic>>? saved}) => ProviderScope(
          overrides: [
            orgSettingsProvider.overrideWith((ref) async => settings),
            orgSettingsSaverProvider.overrideWithValue((patch) async {
              saved?.add(patch);
              return settings;
            }),
          ],
          child: MaterialApp(theme: dayflowLightTheme(), home: const OrgSettingsScreen()),
        );

    testWidgets('admin edits branding, terminology and features, and saves one patch', (tester) async {
      final saved = <Map<String, dynamic>>[];
      await tester.pumpWidget(host(_settings(), saved: saved));
      await tester.pumpAndSettle();

      expect(find.text('Organisation settings'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Planning Commission'), findsOneWidget);

      // A primary colour white labels cannot sit on is flagged and blocks saving.
      await tester.enterText(find.byKey(const ValueKey('org-primary')), '#FFD400');
      await tester.pump();
      expect(find.textContaining('needs 4.5:1'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('org-primary')), '#0A7C3E');
      await tester.pump();
      expect(find.textContaining('needs 4.5:1'), findsNothing);

      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-term-en-board-singular')), 300, scrollable: find.byType(Scrollable).first);
      await tester.enterText(find.byKey(const ValueKey('org-term-en-board-singular')), 'Project');

      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-maps-wmsUrl')), 300, scrollable: find.byType(Scrollable).first);
      await tester.enterText(find.byKey(const ValueKey('org-maps-wmsUrl')), 'https://gis.example/wms');
      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-feature-automations')), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('org-feature-automations')));
      await tester.pump();

      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-save')), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('org-save')));
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      final patch = saved.single;
      expect(patch['branding']['primaryColor'], '#0A7C3E');
      expect(patch['terminology']['en']['board'], {'singular': 'Project'});
      expect(patch['terminology']['es'], isNull);
      expect(patch['features']['automations'], isFalse);
      expect(patch['features']['agile'], isTrue);
      expect(patch['features']['maps'], isTrue);
      expect(patch['maps'], {'tileUrl': MapSettings.defaultTileUrl, 'tileAttribution': MapSettings.defaultAttribution, 'wmsUrl': 'https://gis.example/wms', 'wmsLayers': null});
      expect(patch['locale'], containsPair('timezone', 'Africa/Addis_Ababa'));
      expect(patch['locale'], containsPair('currency', 'ETB'));
      expect(find.text('Organisation settings saved'), findsOneWidget);
    });

    testWidgets('a colour failing the contrast check blocks saving', (tester) async {
      final saved = <Map<String, dynamic>>[];
      await tester.pumpWidget(host(_settings(), saved: saved));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('org-accent')), '#FFFFF0');
      await tester.pump();
      expect(find.textContaining('needs 3.0:1'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-save')), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('org-save')));
      await tester.pumpAndSettle();
      expect(saved, isEmpty);
    });

    testWidgets('members see the settings read-only', (tester) async {
      await tester.pumpWidget(host(_settings(canEdit: false)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('org-read-only')), findsOneWidget);
      final name = tester.widget<TextField>(find.byKey(const ValueKey('org-displayName')));
      expect(name.enabled, isFalse);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('org-feature-sso')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey('org-save')), findsNothing);
    });
  });
}
