import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// A widget's stored settings (`docs/api/dashboards.md`).
class DashboardWidgetConfig {
  const DashboardWidgetConfig({
    required this.id,
    required this.type,
    required this.boardIds,
    this.title = '',
    this.metric,
    this.columnIds = const [],
    this.groupBy,
    this.chart,
    this.size = 'half',
  });

  final String id;

  /// `number`, `chart`, `battery` or `upcoming`.
  final String type;
  final String title;
  final List<String> boardIds;

  /// `number`: `count`, `done`, `overdue`, `sum` or `average`.
  final String? metric;

  /// Number columns added up by `sum` and `average`.
  final List<String> columnIds;

  /// `chart`: `status`, `person`, `board` or `group`.
  final String? groupBy;

  /// `bar` or `pie`.
  final String? chart;

  /// `half` or `full` width on wide screens.
  final String size;

  bool get addsColumns => type == 'number' && (metric == 'sum' || metric == 'average');

  factory DashboardWidgetConfig.fromJson(Map<String, dynamic> json) => DashboardWidgetConfig(
        id: json['id'] as String,
        type: json['type'] as String,
        title: json['title'] as String? ?? '',
        boardIds: (json['boardIds'] as List<dynamic>? ?? const []).cast<String>(),
        metric: json['metric'] as String?,
        columnIds: (json['columnIds'] as List<dynamic>? ?? const []).cast<String>(),
        groupBy: json['groupBy'] as String?,
        chart: json['chart'] as String?,
        size: json['size'] as String? ?? 'half',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'boardIds': boardIds,
        if (type == 'number') 'metric': metric ?? 'count',
        if (addsColumns) 'columnIds': columnIds,
        if (type == 'chart') 'groupBy': groupBy ?? 'status',
        if (type == 'chart') 'chart': chart ?? 'bar',
        'size': size,
      };
}

class Dashboard {
  const Dashboard({
    required this.id,
    required this.name,
    required this.isShared,
    required this.canEdit,
    required this.widgets,
  });

  final String id;
  final String name;
  final bool isShared;
  final bool canEdit;
  final List<DashboardWidgetConfig> widgets;

  factory Dashboard.fromJson(Map<String, dynamic> json) => Dashboard(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        isShared: json['isShared'] as bool? ?? false,
        canEdit: json['canEdit'] as bool? ?? false,
        widgets: (json['widgets'] as List<dynamic>? ?? const [])
            .map((w) => DashboardWidgetConfig.fromJson(w as Map<String, dynamic>))
            .toList(),
      );
}

class DashboardSlice {
  const DashboardSlice({required this.count, this.key, this.label, this.color});

  /// Null for the "none" bucket.
  final String? key;
  final String? label;
  final String? color;
  final int count;

  factory DashboardSlice.fromJson(Map<String, dynamic> json) => DashboardSlice(
        key: json['key'] as String?,
        label: json['label'] as String?,
        color: json['color'] as String?,
        count: (json['count'] as num).toInt(),
      );
}

typedef DashboardUpcoming = ({String itemId, String name, DateTime date, String boardName, String color});

/// What a widget draws, computed for this viewer.
class DashboardWidgetData {
  const DashboardWidgetData({
    this.unavailableBoards = 0,
    this.value,
    this.total,
    this.slices = const [],
    this.items = const [],
  });

  final int unavailableBoards;
  final double? value;
  final int? total;
  final List<DashboardSlice> slices;
  final List<DashboardUpcoming> items;

  factory DashboardWidgetData.fromJson(Map<String, dynamic> json) => DashboardWidgetData(
        unavailableBoards: (json['unavailableBoards'] as num?)?.toInt() ?? 0,
        value: (json['value'] as num?)?.toDouble(),
        total: (json['total'] as num?)?.toInt(),
        slices: (json['slices'] as List<dynamic>? ?? const [])
            .map((s) => DashboardSlice.fromJson(s as Map<String, dynamic>))
            .toList(),
        items: [
          for (final i in json['items'] as List<dynamic>? ?? const [])
            (
              itemId: i['itemId'] as String,
              name: i['name'] as String? ?? '',
              date: DateTime.parse(i['date'] as String),
              boardName: i['boardName'] as String? ?? '',
              color: i['color'] as String? ?? '',
            ),
        ],
      );
}

class DashboardsApi {
  const DashboardsApi();

  ApiClient get _api => ApiClient.instance;

  Future<List<Dashboard>> list() async =>
      [for (final d in await _api.getList('/dashboards')) Dashboard.fromJson(d as Map<String, dynamic>)];

  Future<Dashboard> get(String id) async => Dashboard.fromJson(await _api.get('/dashboards/$id'));

  /// Widget data by widget id, for the device's own day.
  Future<Map<String, DashboardWidgetData>> data(String id) async {
    final json = await _api.get('/dashboards/$id/data', query: {'today': _isoDay(DateTime.now())});
    return {
      for (final w in json['widgets'] as List<dynamic>? ?? const [])
        w['id'] as String: DashboardWidgetData.fromJson(w as Map<String, dynamic>),
    };
  }

  Future<Dashboard> create(String name) async => Dashboard.fromJson(await _api.post('/dashboards', body: {'name': name}));

  Future<Dashboard> update(String id, {String? name, bool? isShared, List<DashboardWidgetConfig>? widgets}) async =>
      Dashboard.fromJson(await _api.patch('/dashboards/$id', body: {
        'name': ?name,
        'isShared': ?isShared,
        if (widgets != null) 'widgets': [for (final w in widgets) w.toJson()],
      }));

  Future<void> delete(String id) => _api.delete('/dashboards/$id');
}

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final dashboardsApiProvider = Provider<DashboardsApi>((ref) => const DashboardsApi());

final dashboardsProvider =
    FutureProvider.autoDispose<List<Dashboard>>((ref) => ref.watch(dashboardsApiProvider).list());

final dashboardProvider =
    FutureProvider.autoDispose.family<Dashboard, String>((ref, id) => ref.watch(dashboardsApiProvider).get(id));

final dashboardDataProvider = FutureProvider.autoDispose
    .family<Map<String, DashboardWidgetData>, String>((ref, id) => ref.watch(dashboardsApiProvider).data(id));
