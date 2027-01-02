import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/core/theme/tokens.dart';
import 'package:dayflow/features/board/cell_editors.dart' show CellChipRequest;
import 'package:dayflow/features/board/column_types/column_type_registry.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/board/view_sheets.dart';
import 'package:dayflow/features/forms/form_builder_screen.dart';
import 'package:dayflow/features/forms/form_models.dart';
import 'package:dayflow/features/maps/geo_editor.dart';
import 'package:dayflow/features/maps/geo_value.dart';
import 'package:dayflow/features/maps/map_screen.dart';
import 'package:dayflow/features/maps/map_tiles.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/ui/widgets/df_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:qr_flutter/qr_flutter.dart';

// ---------- Fixture ----------

Map<String, dynamic> _col(String id, String type, String title, {Map<String, dynamic> settings = const {}}) =>
    {'id': id, 'type': type, 'title': title, 'position': 0, 'scope': 'items', 'settings': settings};

Map<String, dynamic> _item(String id, String name, Map<String, dynamic> values) =>
    {'id': id, 'name': name, 'position': 1, 'updatesCount': 0, 'serial': 1, 'values': values, 'subitems': const []};

const _point = {
  'geometry': {
    'type': 'Point',
    'coordinates': [38.74, 9.03],
  },
};

const _polygon = {
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        [38.7, 9.0],
        [38.8, 9.0],
        [38.8, 9.1],
        [38.7, 9.1],
        [38.7, 9.0],
      ],
    ],
  },
  'label': 'Plot 7',
};

BoardDetail _board({bool withGeo = true}) => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Master plan',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Main'},
      'isFavorite': false,
      'columns': [
        _col('s', 'status', 'Status', settings: {
          'labels': [
            {'id': 'todo', 'label': 'To do', 'color': 'amber', 'isDone': false},
            {'id': 'done', 'label': 'Done', 'color': 'green', 'isDone': true},
          ],
        }),
        if (withGeo) _col('g', 'geo', 'Site'),
        _col('loc', 'location', 'Address'),
      ],
      'groups': [
        {
          'id': 'grp1',
          'title': 'Sites',
          'color': 'blue',
          'collapsed': false,
          'items': [
            _item('i1', 'Clinic', {
              's': {'labelId': 'done'},
              'g': _point,
            }),
            _item('i2', 'Park', {
              's': {'labelId': 'todo'},
              'g': _polygon,
            }),
            _item('i3', 'Office', {
              'loc': {'address': 'Bole Road', 'lat': 8.99, 'lng': 38.79},
            }),
            _item('i4', 'Unplaced', const {}),
          ],
        },
      ],
      'members': const [],
    });

Widget _app(Widget child) => MaterialApp(theme: dayflowLightTheme(), home: Scaffold(body: child));

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() => debugDisableMapTiles = true);
  tearDown(() => debugDisableMapTiles = false);

  group('geo values', () {
    test('a point draft writes [lng, lat] and a trimmed label', () {
      final draft = GeoDraft()..tap(const LatLng(9.03, 38.74));
      expect(draft.toCell(label: '  Clinic '), {
        'geometry': {
          'type': 'Point',
          'coordinates': [38.74, 9.03],
        },
        'label': 'Clinic',
      });
      // A second tap moves the point.
      draft.tap(const LatLng(1, 2));
      expect(draft.vertices, [const LatLng(1, 2)]);
    });

    test('a polygon closes its ring; undo and minimum vertices', () {
      final draft = GeoDraft(mode: GeoDrawMode.polygon)
        ..tap(const LatLng(0, 0))
        ..tap(const LatLng(0, 1));
      expect(draft.isComplete, isFalse);
      expect(draft.toCell(), isNull);
      draft
        ..tap(const LatLng(1, 1))
        ..tap(const LatLng(5, 5))
        ..undo();
      final ring = (draft.toGeometry()!['coordinates'] as List).first as List;
      expect(draft.toGeometry()!['type'], 'Polygon');
      expect(ring, [
        [0.0, 0.0],
        [1.0, 0.0],
        [1.0, 1.0],
        [0.0, 0.0],
      ]);
    });

    test('a line needs two points; longitudes wrap into range', () {
      final draft = GeoDraft(mode: GeoDrawMode.line)..tap(const LatLng(10, 190));
      expect(draft.vertices.single.longitude, closeTo(-170, 1e-9));
      draft.tap(const LatLng(11, 20));
      expect(draft.toGeometry(), {
        'type': 'LineString',
        'coordinates': [
          [-170.0, 10.0],
          [20.0, 11.0],
        ],
      });
    });

    test('an existing cell seeds the draft without the closing position', () {
      final draft = GeoDraft.fromCell(_polygon);
      expect(draft.mode, GeoDrawMode.polygon);
      expect(draft.vertices, hasLength(4));
    });

    test('summaries: label first, then point / polygon / line', () {
      expect(geoSummary(en, _polygon), 'Plot 7');
      expect(geoSummary(en, _point), 'Point 9.03, 38.74');
      expect(geoSummary(en, {..._polygon}..remove('label')), 'Polygon · 4 points');
      expect(geoSummary(en, null), isNull);
      expect(geoShapesOfCell({'address': 'x', 'lat': 8.99, 'lng': 38.79})!.points.single, const LatLng(8.99, 38.79));
      expect(geoShapesOfCell({'address': 'x'}), isNull);
    });

    test('geo filters by emptiness and is not sortable', () {
      final def = ColumnTypes.of('geo');
      expect(def.fieldKind, FieldKind.files);
      expect(def.sortable, isFalse);
      final board = _board();
      final config = ViewConfig.fromJson({
        'filters': {
          'conjunction': 'and',
          'rules': [
            {'id': 'r1', 'field': 'g', 'operator': 'is_not_empty'},
          ],
        },
      });
      final groups = applyView(board, config, ViewContext.forBoard(board));
      expect(groups.expand((g) => g.items).map((i) => i.id), ['i1', 'i2']);
    });
  });

  group('geo editor', () {
    testWidgets('chip shows the summary', (tester) async {
      await tester.pumpWidget(_app(Builder(builder: (context) {
        final board = _board();
        return geoCellChip(CellChipRequest(
              context: context,
              column: board.columns[1],
              item: board.groups.first.items.first,
              value: _point,
              members: const [],
            )) ??
            const SizedBox();
      })));
      expect(find.text('Point 9.03, 38.74'), findsOneWidget);
    });

    testWidgets('placing polygon vertices and saving returns the closed polygon', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ({Map<String, dynamic>? value})? result;
      await tester.pumpWidget(_app(Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showGeoEditor(context, title: 'Site'),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byKey(const ValueKey('map-attribution')), findsOneWidget);

      await tester.tap(find.text('Polygon'));
      await tester.pump();
      final state = tester.state<GeoEditorSheetState>(find.byType(GeoEditorSheet));
      state.placeAt(const LatLng(9, 38.7));
      state.placeAt(const LatLng(9, 38.8));
      await tester.pump();
      expect(tester.widget<DfButton>(find.byKey(const ValueKey('geo-save'))).onPressed, isNull);
      state.placeAt(const LatLng(9.1, 38.8));
      await tester.pump();
      expect(find.textContaining('3 corners'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('geo-label')), 'Plot');
      await tester.tap(find.byKey(const ValueKey('geo-save')));
      await tester.pumpAndSettle();

      final geometry = result!.value!['geometry'] as Map<String, dynamic>;
      expect(geometry['type'], 'Polygon');
      final ring = (geometry['coordinates'] as List).first as List;
      expect(ring, hasLength(4));
      expect(ring.first, ring.last);
      expect(result!.value!['label'], 'Plot');
    });
  });

  group('map view', () {
    Future<void> pumpMap(
      WidgetTester tester, {
      Map<String, dynamic> config = const {'colorColumnId': 's'},
      List<Map<String, dynamic>>? saved,
      List<String>? opened,
      BoardDetail? board,
    }) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(BoardMapView(
        board: board ?? _board(),
        config: config,
        onOpenItem: (item) => opened?.add(item.id),
        onConfigChanged: saved?.add,
      )));
      await tester.pumpAndSettle();
    }

    Color markerColor(WidgetTester tester, String key) => tester
        .widget<Icon>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Icon)))
        .color!;

    test('features carry the status colour, grey without one', () {
      final board = _board();
      final items = board.groups.first.items;
      final features = mapFeatures(items, mapLayerColumns(board, const {}), mapColorColumn(board, const {'colorColumnId': 's'}));
      expect(features.map((f) => '${f.item.id}:${f.column.id}'), ['i1:g', 'i2:g', 'i3:loc']);
      expect(features.first.color, DfColors.token('green'));
      expect(features[1].color, DfColors.token('amber'));
      expect(features.last.color, DfColors.statusGrey);
      expect(mapLayerColumns(board, const {'geoColumnIds': ['loc']}).map((c) => c.id), ['loc']);
    });

    testWidgets('renders markers coloured by status and opens the item on tap', (tester) async {
      final opened = <String>[];
      await pumpMap(tester, opened: opened);
      expect(find.byKey(const ValueKey('map-marker-i1-g-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('map-marker-i3-loc-0')), findsOneWidget);
      expect(find.byType(PolygonLayer<String>), findsOneWidget);
      expect(markerColor(tester, 'map-marker-i1-g-0'), DfColors.token('green'));
      expect(find.byKey(const ValueKey('map-legend')), findsOneWidget);
      expect(find.byKey(const ValueKey('map-attribution')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('map-marker-i1-g-0')));
      expect(opened, ['i1']);
    });

    testWidgets('the layer toggle hides a layer and persists the selection', (tester) async {
      final saved = <Map<String, dynamic>>[];
      await pumpMap(tester, saved: saved);
      await tester.tap(find.byKey(const ValueKey('map-layer-loc')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('map-marker-i3-loc-0')), findsNothing);
      expect(find.byKey(const ValueKey('map-marker-i1-g-0')), findsOneWidget);
      expect(saved.last['geoColumnIds'], ['g']);
      expect(saved.last['colorColumnId'], 's');
    });

    testWidgets('colour-by picker switches to none (grey) and persists', (tester) async {
      final saved = <Map<String, dynamic>>[];
      await pumpMap(tester, saved: saved);
      await tester.tap(find.byKey(const ValueKey('map-color-by')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      expect(markerColor(tester, 'map-marker-i1-g-0'), DfColors.statusGrey);
      expect(saved.last.containsKey('colorColumnId'), isFalse);
    });

    testWidgets('a board without geo columns offers to add one', (tester) async {
      final board = BoardDetail.fromJson({
        'id': 'b2',
        'name': 'Plain',
        'type': 'main',
        'workspace': {'id': 'w1', 'name': 'Main'},
        'isFavorite': false,
        'columns': [_col('t', 'text', 'Notes')],
        'groups': const [],
        'members': const [],
      });
      var added = 0;
      await tester.pumpWidget(_app(BoardMapView(board: board, config: const {}, onOpenItem: (_) {}, onAddGeoColumn: () => added++)));
      await tester.tap(find.byKey(const ValueKey('map-add-geo-column')));
      expect(added, 1);
    });
  });

  group('forms', () {
    BoardForm form() => BoardForm.fromJson({
          'id': 'f1',
          'viewId': 'v1',
          'boardId': 'b1',
          'token': 'tok',
          'url': 'https://api.example/f/tok',
          'title': 'Master plan consultation',
          'questions': [
            {'field': 'name', 'label': 'Your name', 'help': null, 'required': true},
            {'field': 'g', 'label': 'Location', 'help': 'Tap the map', 'required': false},
          ],
          'isOpen': true,
          'submissionCount': 12,
          'acceptingSubmissions': true,
          'questionableColumnIds': ['s', 'g', 'loc'],
        });

    Future<FormBuilderBodyState> pumpForm(WidgetTester tester, List<Map<String, dynamic>> saved) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(FormBuilderBody(
        board: _board(),
        viewName: 'Consultation',
        form: form(),
        onSave: (patch) async {
          saved.add(patch);
          return form();
        },
        onRotate: () async => form(),
      )));
      await tester.pumpAndSettle();
      return tester.state<FormBuilderBodyState>(find.byType(FormBuilderBody));
    }

    testWidgets('questions render; required toggle and reorder change the patch', (tester) async {
      final saved = <Map<String, dynamic>>[];
      final state = await pumpForm(tester, saved);
      expect(find.text('Your name *'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('12 responses'), findsOneWidget);
      expect(state.availableFields, ['s', 'loc']);

      await tester.tap(find.byKey(const ValueKey('form-q-required-g')));
      await tester.pump();
      state.reorder(1, 0);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('form-save')));
      await tester.pumpAndSettle();

      final questions = saved.single['questions'] as List;
      expect(questions.map((q) => q['field']), ['g', 'name']);
      expect(questions.first['required'], isTrue);
      expect(questions.first['help'], 'Tap the map');
      expect(saved.single['title'], 'Master plan consultation');
    });

    testWidgets('adding a question offers the remaining fields', (tester) async {
      final saved = <Map<String, dynamic>>[];
      final state = await pumpForm(tester, saved);
      await tester.tap(find.byKey(const ValueKey('form-add-question')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('form-field-s')));
      await tester.pumpAndSettle();
      expect(state.questions.map((q) => q.field), ['name', 'g', 's']);
      expect(state.buildPatch()['questions'].last, {'field': 's', 'label': 'Status', 'help': null, 'required': false});
    });

    testWidgets('the share sheet shows the link and the QR code', (tester) async {
      await pumpForm(tester, []);
      await tester.tap(find.byKey(const ValueKey('form-share')));
      await tester.pumpAndSettle();
      expect(find.text('https://api.example/f/tok'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const ValueKey('form-rotate')), findsOneWidget);
    });
  });

  group('settings and views', () {
    test('maps settings tolerate absence and fill defaults', () {
      final none = OrgSettings.fromJson(const {});
      expect(none.maps.tileUrl, MapSettings.defaultTileUrl);
      expect(none.maps.hasWms, isFalse);
      expect(none.enabled(OrgFeature.maps), isTrue);
      expect(none.enabled(OrgFeature.forms), isTrue);
      final custom = OrgSettings.fromJson(const {
        'maps': {'tileUrl': 'https://tiles.gov.et/{z}/{x}/{y}.png', 'maxZoom': 17, 'wmsUrl': 'https://gis/wms', 'wmsLayers': 'roads, parcels'},
        'features': {'maps': false},
      });
      expect(custom.maps.maxZoom, 17);
      expect(custom.maps.wmsLayerList, ['roads', 'parcels']);
      expect(custom.enabled(OrgFeature.maps), isFalse);
    });

    test('map and form views have labels and routes', () {
      final view = BoardView.fromJson(const {'id': 'v9', 'type': 'map', 'name': 'Sites'});
      expect(routeForView('b1', view), '/boards/b1/map?viewId=v9');
      expect(routeForView('b1', BoardView.fromJson(const {'id': 'v8', 'type': 'form'})), '/boards/b1/form?viewId=v8');
      expect(viewTypeLabel(en, 'map'), 'Map');
      expect(viewTypeLabel(en, 'form'), 'Form');
      expect(viewTypeFeature('form'), OrgFeature.forms);
      expect(viewTypeFeature('table'), isNull);
    });
  });
}
