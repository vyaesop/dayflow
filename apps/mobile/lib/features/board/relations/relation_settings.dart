/// Settings sheets of the relation and computed column types: dependency mode,
/// connected boards, mirror source and aggregation, progress columns.
/// Each returns the settings changes (null values remove keys) or null.
library;

import 'package:flutter/material.dart';

import '../../../core/api/api_errors.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/terminology.dart';
import '../../../ui/widgets/df_button.dart';
import 'relation_cells.dart' show mirrorAggregationLabel;
import 'relations_api.dart';

Future<Map<String, dynamic>?> _sheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => FractionallySizedBox(heightFactor: 0.85, child: builder(sheetContext)),
    );

/// Title, scrollable body and a save button.
class _SettingsScaffold extends StatelessWidget {
  const _SettingsScaffold({required this.title, required this.children, required this.onSave});

  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md), children: children)),
      Padding(
        padding: const EdgeInsets.all(DfSpacing.md),
        child: DfButton(key: const ValueKey('relation-settings-save'), label: context.l10n.commonSave, onPressed: onSave),
      ),
    ]);
  }
}

String _title(BuildContext context, BoardColumn column) =>
    column.title.isEmpty ? context.l10n.colSettingsSection : context.l10n.colSettingsTitle(column.title);

// --------------------------------------------------------------- dependency

Future<Map<String, dynamic>?> editDependencySettings(BuildContext context, BoardColumn column, BoardDetail board) =>
    _sheet(context, (_) => _DependencySettings(column: column, board: board));

class _DependencySettings extends StatefulWidget {
  const _DependencySettings({required this.column, required this.board});

  final BoardColumn column;
  final BoardDetail board;

  @override
  State<_DependencySettings> createState() => _DependencySettingsState();
}

class _DependencySettingsState extends State<_DependencySettings> {
  late String _mode = widget.column.settings['mode'] as String? ?? 'none';
  late String? _dateColumnId = widget.column.settings['dateColumnId'] as String?;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dates = widget.board.itemColumns.where((c) => c.type == 'date' || c.type == 'timeline').toList();
    final modes = [
      ('none', l10n.dependencyColModeNone, l10n.dependencyColModeNoneHint),
      ('flexible', l10n.dependencyColModeFlexible, l10n.dependencyColModeFlexibleHint),
      ('strict', l10n.dependencyColModeStrict, l10n.dependencyColModeStrictHint(context.term.item.many, context.term.item.manyCap)),
    ];
    return _SettingsScaffold(
      title: _title(context, widget.column),
      onSave: () => Navigator.pop(context, <String, dynamic>{'mode': _mode, 'dateColumnId': _mode == 'none' ? null : _dateColumnId}),
      children: [
        Text(l10n.dependencyColMode, style: Theme.of(context).textTheme.labelMedium),
        RadioGroup<String>(
          groupValue: _mode,
          onChanged: (v) => setState(() => _mode = v ?? 'none'),
          child: Column(children: [
            for (final (id, label, hint) in modes)
              RadioListTile<String>(
                key: ValueKey('dependency-mode-$id'),
                value: id,
                title: Text(label),
                subtitle: Text(hint),
                contentPadding: EdgeInsets.zero,
              ),
          ]),
        ),
        if (_mode != 'none' && dates.isNotEmpty)
          DropdownButtonFormField<String?>(
            initialValue: dates.any((c) => c.id == _dateColumnId) ? _dateColumnId : null,
            decoration: InputDecoration(labelText: l10n.dependencyColDateColumn),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.dependencyColDateAuto)),
              for (final c in dates) DropdownMenuItem(value: c.id, child: Text(c.title)),
            ],
            onChanged: (v) => setState(() => _dateColumnId = v),
          ),
      ],
    );
  }
}

// ----------------------------------------------------------- connect boards

Future<Map<String, dynamic>?> editConnectBoardsSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
    _sheet(context, (_) => _ConnectSettings(column: column, board: board));

class _ConnectSettings extends StatefulWidget {
  const _ConnectSettings({required this.column, required this.board});

  final BoardColumn column;
  final BoardDetail board;

  @override
  State<_ConnectSettings> createState() => _ConnectSettingsState();
}

class _ConnectSettingsState extends State<_ConnectSettings> {
  late final Set<String> _boardIds = {...asIds(widget.column.settings['boardIds'])};
  late bool _twoWay = widget.column.settings['twoWay'] == true;
  late bool _allowMultiple = widget.column.settings['allowMultiple'] != false;
  late final Future<List<({String id, String name})>> _boards = RelationsApi.instance.boards();

  bool get _paired => widget.column.settings['pairedColumnId'] is String;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return _SettingsScaffold(
      title: _title(context, widget.column),
      onSave: _boardIds.isEmpty
          ? null
          : () => Navigator.pop(context, <String, dynamic>{
                'boardIds': _boardIds.toList(),
                if (!_paired) 'twoWay': _twoWay ? true : null,
                'allowMultiple': _allowMultiple ? null : false,
              }),
      children: [
        Text(l10n.connectColBoards(context.term.board.many, context.term.board.manyCap), style: text.labelMedium),
        Text(l10n.connectColBoardsHint(context.term.board.many, context.term.board.manyCap, context.term.item.many, context.term.item.manyCap), style: text.bodySmall),
        FutureBuilder(
          future: _boards,
          builder: (context, snap) {
            if (snap.hasError) return Text(context.apiErrorText(snap.error!), style: const TextStyle(color: DfColors.danger));
            if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
            return Column(children: [
              for (final b in snap.data!)
                CheckboxListTile(
                  key: ValueKey('connect-board-${b.id}'),
                  contentPadding: EdgeInsets.zero,
                  value: _boardIds.contains(b.id),
                  title: Text(b.name),
                  onChanged: (v) => setState(() {
                    if (v == true && _boardIds.length < 10) {
                      _boardIds.add(b.id);
                    } else {
                      _boardIds.remove(b.id);
                    }
                  }),
                ),
            ]);
          },
        ),
        const Divider(),
        if (_paired)
          ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.sync_alt_rounded), title: Text(l10n.connectColPaired(context.term.board.one, context.term.board.oneCap)))
        else
          SwitchListTile.adaptive(
            key: const ValueKey('connect-two-way'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.connectColTwoWay),
            subtitle: Text(l10n.connectColTwoWayHint(context.term.board.one, context.term.board.oneCap)),
            value: _twoWay,
            onChanged: (v) => setState(() => _twoWay = v),
          ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.connectColAllowMultiple(context.term.item.many, context.term.item.manyCap)),
          value: _allowMultiple,
          onChanged: (v) => setState(() => _allowMultiple = v),
        ),
      ],
    );
  }
}

List<String> asIds(Object? raw) => [for (final e in (raw is List ? raw : const [])) if (e != null) '$e'];

// ------------------------------------------------------------------- mirror

/// The mirror kind a target column type produces (as the API's `mirror.kind`).
String? mirrorKindOfType(String type) => switch (type) {
      'number' || 'rating' || 'vote' || 'checkbox' || 'currency' || 'formula' || 'progress' || 'time_tracking' => 'number',
      'status' => 'status',
      'date' || 'timeline' => 'date',
      'people' => 'people',
      'text' || 'long_text' || 'email' || 'phone' || 'link' || 'location' || 'dropdown' || 'tags' => 'text',
      _ => null,
    };

const mirrorAggregations = <String, List<String>>{
  'number': ['sum', 'avg', 'min', 'max', 'count'],
  'status': ['list', 'battery'],
  'date': ['earliest', 'latest', 'range'],
  'people': ['union'],
  'text': ['join', 'count'],
};

Future<Map<String, dynamic>?> editMirrorSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
    _sheet(context, (_) => _MirrorSettings(column: column, board: board));

class _MirrorSettings extends StatefulWidget {
  const _MirrorSettings({required this.column, required this.board});

  final BoardColumn column;
  final BoardDetail board;

  @override
  State<_MirrorSettings> createState() => _MirrorSettingsState();
}

class _MirrorSettingsState extends State<_MirrorSettings> {
  late final List<BoardColumn> _connects = widget.board.itemColumns.where((c) => c.type == 'connect_boards').toList();
  late String? _connectId = _connects.any((c) => c.id == widget.column.settings['connectColumnId'])
      ? widget.column.settings['connectColumnId'] as String
      : _connects.firstOrNull?.id;
  late final Map<String, String> _targets = {
    for (final e in ((widget.column.settings['targets'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}',
  };
  late String? _aggregation = widget.column.settings['aggregation'] as String?;
  late bool _showFooter = widget.column.summaryMode != 'none';

  /// boardId → (name, columns), loaded per connected board.
  final Map<String, Future<({String name, List<BoardColumn> columns})>> _boards = {};

  Future<({String name, List<BoardColumn> columns})> _board(String boardId) => _boards.putIfAbsent(boardId, () async {
        if (boardId == widget.board.id) return (name: widget.board.name, columns: widget.board.itemColumns);
        final columns = await RelationsApi.instance.boardColumns(boardId);
        final all = await RelationsApi.instance.boards();
        final name = all.where((b) => b.id == boardId).firstOrNull?.name ?? '';
        return (name: name, columns: columns.where((c) => c.scope != 'subitems').toList());
      });

  List<String> get _connectedBoards {
    final connect = _connects.where((c) => c.id == _connectId).firstOrNull;
    return connect == null ? const [] : asIds(connect.settings['boardIds']);
  }

  /// The kind of the picked targets (all must agree), or null.
  String? _kind(Map<String, List<BoardColumn>> loaded) {
    for (final boardId in _connectedBoards) {
      final target = loaded[boardId]?.where((c) => c.id == _targets[boardId]).firstOrNull;
      if (target != null) return mirrorKindOfType(target.type);
    }
    return null;
  }

  final Map<String, List<BoardColumn>> _loaded = {};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final kind = _kind(_loaded);
    final aggregations = kind == null ? const <String>[] : mirrorAggregations[kind]!;
    return _SettingsScaffold(
      title: _title(context, widget.column),
      onSave: _connectId == null
          ? null
          : () => Navigator.pop(context, <String, dynamic>{
                'connectColumnId': _connectId,
                'targets': {for (final b in _connectedBoards) if (_targets[b] != null) b: _targets[b]},
                'aggregation': aggregations.contains(_aggregation) ? _aggregation : null,
                'summary': _showFooter ? null : 'none',
              }),
      children: [
        if (_connects.isEmpty)
          Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(l10n.mirrorColNoConnect(context.term.board.many, context.term.board.manyCap, context.term.board.one, context.term.board.oneCap)))
        else ...[
          DropdownButtonFormField<String>(
            key: const ValueKey('mirror-connect'),
            initialValue: _connectId,
            decoration: InputDecoration(labelText: l10n.mirrorColConnectColumn),
            items: [for (final c in _connects) DropdownMenuItem(value: c.id, child: Text(c.title))],
            onChanged: (v) => setState(() => _connectId = v),
          ),
          for (final boardId in _connectedBoards)
            FutureBuilder(
              key: ValueKey('mirror-target-$boardId'),
              future: _board(boardId),
              builder: (context, snap) {
                if (snap.hasError) return Text(context.apiErrorText(snap.error!), style: const TextStyle(color: DfColors.danger));
                if (!snap.hasData) return const LinearProgressIndicator(minHeight: 2);
                final data = snap.data!;
                if (_loaded[boardId] == null) {
                  _loaded[boardId] = data.columns;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() {});
                  });
                }
                final options = data.columns.where((c) => mirrorKindOfType(c.type) != null).toList();
                return DropdownButtonFormField<String>(
                  initialValue: options.any((c) => c.id == _targets[boardId]) ? _targets[boardId] : null,
                  decoration: InputDecoration(labelText: l10n.mirrorColTarget(data.name)),
                  items: [for (final c in options) DropdownMenuItem(value: c.id, child: Text(c.title))],
                  onChanged: (v) => setState(() {
                    if (v != null) _targets[boardId] = v;
                  }),
                );
              },
            ),
          if (aggregations.length > 1)
            DropdownButtonFormField<String>(
              key: const ValueKey('mirror-aggregation'),
              initialValue: aggregations.contains(_aggregation) ? _aggregation : aggregations.first,
              decoration: InputDecoration(labelText: l10n.mirrorColAggregation),
              items: [for (final a in aggregations) DropdownMenuItem(value: a, child: Text(mirrorAggregationLabel(l10n, a)))],
              onChanged: (v) => setState(() => _aggregation = v),
            ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.colSettingsShowFooterSummary),
            subtitle: Text(l10n.colSettingsFooterHintMirror(context.term.group.one, context.term.group.oneCap)),
            value: _showFooter,
            onChanged: (v) => setState(() => _showFooter = v),
          ),
        ],
      ],
    );
  }
}

// ----------------------------------------------------------------- progress

Future<Map<String, dynamic>?> editProgressSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
    _sheet(context, (_) => _ProgressSettings(column: column, board: board));

class _ProgressSettings extends StatefulWidget {
  const _ProgressSettings({required this.column, required this.board});

  final BoardColumn column;
  final BoardDetail board;

  @override
  State<_ProgressSettings> createState() => _ProgressSettingsState();
}

class _ProgressSettingsState extends State<_ProgressSettings> {
  late final List<BoardColumn> _statuses =
      widget.board.columns.where((c) => c.type == 'status' && c.scope == widget.column.scope).toList();

  /// columnId → weight, for the chosen columns.
  late final Map<String, num> _weights = {
    for (final e in (widget.column.settings['columns'] as List<dynamic>? ?? const []))
      if (e is Map && e['columnId'] is String) e['columnId'] as String: (e['weight'] as num?) ?? 1,
  };
  late bool _showFooter = widget.column.summaryMode != 'none';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return _SettingsScaffold(
      title: _title(context, widget.column),
      onSave: () => Navigator.pop(context, <String, dynamic>{
        'columns': [
          for (final c in _statuses)
            if (_weights[c.id] != null) {'columnId': c.id, 'weight': _weights[c.id]},
        ],
        'summary': _showFooter ? null : 'none',
      }),
      children: [
        Text(l10n.progressColColumns, style: text.labelMedium),
        Text(l10n.progressColColumnsHint, style: text.bodySmall),
        if (_statuses.isEmpty) Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(l10n.progressColNoStatus)),
        for (final c in _statuses)
          Row(children: [
            Expanded(
              child: CheckboxListTile(
                key: ValueKey('progress-col-${c.id}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _weights.containsKey(c.id),
                title: Text(c.title),
                onChanged: (v) => setState(() => v == true ? _weights[c.id] = 1 : _weights.remove(c.id)),
              ),
            ),
            if (_weights.containsKey(c.id))
              SizedBox(
                width: 80,
                child: TextFormField(
                  key: ValueKey('progress-weight-${c.id}'),
                  initialValue: '${_weights[c.id]}',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l10n.progressColWeight, isDense: true),
                  onChanged: (v) {
                    final w = num.tryParse(v.trim());
                    if (w != null && w > 0 && w <= 1000) _weights[c.id] = w;
                  },
                ),
              ),
          ]),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.colSettingsShowFooterSummary),
          subtitle: Text(l10n.colSettingsFooterHintProgress(context.term.group.one, context.term.group.oneCap)),
          value: _showFooter,
          onChanged: (v) => setState(() => _showFooter = v),
        ),
      ],
    );
  }
}
