import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../board/board_controller.dart' show boardRepositoryProvider;
import '../home/home_providers.dart';
import 'dashboard_models.dart';
import 'dashboard_widgets.dart';

/// Most boards one widget may read (the server's limit).
const _maxBoards = 20;

/// A board's number columns, for the "sum" and "average" widgets.
final boardNumberColumnsProvider = FutureProvider.autoDispose.family<List<BoardColumn>, String>((ref, boardId) async {
  // `maxItems: 0` asks for the structure without the items.
  final load = await ref.watch(boardRepositoryProvider).fetchAuto(boardId, maxItems: 0);
  return load.board.itemColumns.where((c) => c.type == 'number').toList();
});

/// Adds or edits a widget; null when dismissed.
Future<DashboardWidgetConfig?> showWidgetEditor(BuildContext context, {DashboardWidgetConfig? current}) =>
    showModalBottomSheet<DashboardWidgetConfig>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => WidgetEditorSheet(current: current),
    );

class WidgetEditorSheet extends ConsumerStatefulWidget {
  const WidgetEditorSheet({super.key, this.current});

  final DashboardWidgetConfig? current;

  @override
  ConsumerState<WidgetEditorSheet> createState() => _WidgetEditorSheetState();
}

class _WidgetEditorSheetState extends ConsumerState<WidgetEditorSheet> {
  late final _title = TextEditingController(text: widget.current?.title);
  late var _type = widget.current?.type ?? 'number';
  late var _metric = widget.current?.metric ?? 'count';
  late var _groupBy = widget.current?.groupBy ?? 'status';
  late var _chart = widget.current?.chart ?? 'bar';
  late var _wide = widget.current?.size == 'full';
  late final _boards = {...?widget.current?.boardIds};
  late final _columns = {...?widget.current?.columnIds};

  bool get _addsColumns => _type == 'number' && (_metric == 'sum' || _metric == 'average');

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(
      context,
      DashboardWidgetConfig(
        id: widget.current?.id ?? 'w${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random().nextInt(1296).toRadixString(36)}',
        type: _type,
        title: _title.text.trim(),
        boardIds: _boards.toList(),
        metric: _metric,
        columnIds: _columns.toList(),
        groupBy: _groupBy,
        chart: _groupBy == 'status' ? _chart : 'bar',
        size: _wide ? 'full' : 'half',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final workspaces = ref.watch(workspacesProvider);

    Widget choices(List<(String, String)> options, String selected, ValueChanged<String> onSelect) =>
        Wrap(spacing: DfSpacing.xs, children: [
          for (final (value, label) in options)
            ChoiceChip(label: Text(label), selected: value == selected, onSelected: (_) => setState(() => onSelect(value))),
        ]);
    Widget heading(String label) =>
        Padding(padding: const EdgeInsets.only(top: DfSpacing.md, bottom: DfSpacing.xs), child: Text(label, style: text.labelMedium));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(DfSpacing.md), children: [
            Text(widget.current == null ? l10n.dashAddWidget : l10n.dashEditWidget, style: text.titleLarge),
            const SizedBox(height: DfSpacing.sm),
            choices([
              ('number', l10n.dashTypeNumber),
              ('chart', l10n.dashTypeChart),
              ('battery', l10n.dashTypeBattery),
              ('upcoming', l10n.boardDashboardComingUp),
            ], _type, (v) => _type = v),
            if (_type == 'number') ...[
              heading(l10n.dashShow),
              choices(
                [for (final m in ['count', 'done', 'overdue', 'sum', 'average']) (m, dashboardMetricLabel(context, m))],
                _metric,
                (v) => _metric = v,
              ),
            ],
            if (_type == 'chart') ...[
              heading(l10n.dashGroupBy),
              choices(
                [for (final g in ['status', 'person', 'board', 'group']) (g, dashboardGroupLabel(context, g))],
                _groupBy,
                (v) => _groupBy = v,
              ),
              // Shares of a whole only read well with the few colours people chose themselves.
              if (_groupBy == 'status') ...[
                const SizedBox(height: DfSpacing.xs),
                choices([('bar', l10n.dashChartBar), ('pie', l10n.dashChartPie)], _chart, (v) => _chart = v),
              ],
            ],
            const SizedBox(height: DfSpacing.md),
            TextField(
              controller: _title,
              maxLength: 120,
              decoration: InputDecoration(labelText: l10n.dashWidgetTitle, hintText: l10n.dashWidgetTitleHint, counterText: ''),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _wide,
              onChanged: (v) => setState(() => _wide = v),
              title: Text(l10n.dashFullWidth, style: text.bodyMedium),
            ),
            heading(context.term.board.manyCap),
            ...workspaces.when(
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (e, _) => [Text(context.apiErrorText(e), style: text.bodySmall)],
              data: (list) => [
                for (final workspace in list)
                  for (final board in workspace.boards)
                    CheckboxListTile(
                      key: Key('widget-board-${board.id}'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _boards.contains(board.id),
                      onChanged: _boards.length >= _maxBoards && !_boards.contains(board.id)
                          ? null
                          : (on) => setState(() => on == true ? _boards.add(board.id) : _boards.remove(board.id)),
                      title: Text(board.name, style: text.bodyMedium),
                      subtitle: Text(workspace.name, style: text.labelSmall),
                    ),
              ],
            ),
            if (_addsColumns && _boards.isNotEmpty) ...[
              heading(l10n.dashNumberColumns),
              for (final boardId in _boards)
                ...ref.watch(boardNumberColumnsProvider(boardId)).when(
                      data: (columns) => [
                        for (final c in columns)
                          CheckboxListTile(
                            key: Key('widget-column-${c.id}'),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _columns.contains(c.id),
                            onChanged: (on) => setState(() => on == true ? _columns.add(c.id) : _columns.remove(c.id)),
                            title: Text(c.title, style: text.bodyMedium),
                            subtitle: Text(_boardName(workspaces.value, boardId), style: text.labelSmall),
                          ),
                      ],
                      loading: () => const [Padding(padding: EdgeInsets.all(DfSpacing.xs), child: LinearProgressIndicator())],
                      error: (e, _) => [Text(context.apiErrorText(e), style: text.bodySmall)],
                    ),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: DfButton(
            label: l10n.commonSave,
            onPressed: _boards.isEmpty || (_addsColumns && _columns.isEmpty) ? null : _submit,
          ),
        ),
      ]),
    );
  }
}

String _boardName(List<WorkspaceSummary>? workspaces, String boardId) => [
      for (final w in workspaces ?? const <WorkspaceSummary>[])
        for (final b in w.boards)
          if (b.id == boardId) b.name,
    ].firstOrNull ?? '';
