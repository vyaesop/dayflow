import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/settings/org_settings.dart' show OrgFeature;
import '../../l10n/terminology.dart';
import '../workflows/workflow_editor.dart';
import '../../core/theme/tokens.dart';
import '../../ui/widgets/df_button.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_misc.dart';
import '../../core/api/api_errors.dart';
import 'board_controller.dart';
import 'board_permissions.dart';
import 'cell_editors.dart';
import 'column_settings_sheet.dart';
import 'column_types/column_type_registry.dart';
import 'view_engine.dart';

/// One entry of the "Add column" picker.
class ColumnTypeEntry {
  const ColumnTypeEntry({required this.type, required this.icon, this.boardInfo = false});

  final String type;
  final IconData icon;

  /// True for the read-only "Board info" types.
  final bool boardInfo;

  /// Localized display name of [type].
  String label(AppLocalizations l10n) => columnTypeLabel(type, l10n: l10n);
}

/// Column types in the order the contract's picker lists them (§1), taken
/// from the column type registry.
final columnTypeCatalog = <ColumnTypeEntry>[
  for (final type in ColumnTypes.pickable)
    ColumnTypeEntry(type: type.id, icon: type.pickerIcon!, boardInfo: type.boardInfo),
];

IconData columnTypeIcon(String type) => ColumnTypes.of(type).icon;

/// Display name of a column type ("long_text" -> "Long text"). Pass [l10n]
/// from widgets; without it the English name is returned.
String columnTypeLabel(String type, {AppLocalizations? l10n}) {
  return ColumnTypes.of(type).label(l10nOrEnglish(l10n));
}

/// Type picker followed by a name prompt — and, for types with their own
/// settings sheet (formula, mirror, …) and a known [board], that sheet.
/// Returns null when dismissed.
Future<({String type, String title, Map<String, dynamic>? settings})?> showAddColumnSheet(
  BuildContext context, {
  String scope = 'items',
  BoardDetail? board,
}) async {
  final l10n = context.l10n;
  final picked = await showModalBottomSheet<ColumnTypeEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (draggableContext, scrollController) => ListView(
        controller: scrollController,
        children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(
              scope == 'subitems' ? l10n.colTypePickerTitleSubitem(context.term.subitem.one, context.term.subitem.oneCap) : l10n.colTypePickerTitle,
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
          ),
          for (final (index, entry) in columnTypeCatalog.indexed)
            if (scope != 'subitems' || ColumnTypes.of(entry.type).allowedOnSubitems) ...[
            if (entry.boardInfo && (index == 0 || !columnTypeCatalog[index - 1].boardInfo))
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, DfSpacing.xxs),
                child: Text(
                  l10n.colTypeSectionBoardInfo(context.term.board.one, context.term.board.oneCap).toUpperCase(),
                  style: Theme.of(sheetContext).textTheme.labelSmall,
                ),
              ),
            ListTile(
              leading: Icon(entry.icon, color: DfColors.primary),
              title: Text(entry.label(l10n)),
              subtitle: entry.boardInfo ? Text(l10n.colTypeReadOnlyHint) : null,
              onTap: () => Navigator.pop(sheetContext, entry),
            ),
          ],
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return null;

  final title = await promptForText(context, title: l10n.colTypeColumnName, initial: picked.label(l10n));
  if (title == null || title.isEmpty) return null;
  final definition = ColumnTypes.of(picked.type);
  if (!definition.hasSettingsSheet || board == null || !context.mounted) {
    return (type: picked.type, title: title, settings: null);
  }
  final draft = BoardColumn(id: '', type: picked.type, title: title, settings: const {}, position: 0, scope: scope);
  final changes = await definition.editSettings(context, draft, board);
  if (changes == null) return null;
  return (type: picked.type, title: title, settings: {
    for (final e in changes.entries)
      if (e.value != null) e.key: e.value,
  });
}

/// Columns sheet: reorder (board-level, via `moveColumn`), show/hide (view
/// level, via [onConfigChanged]), rename, settings, delete, add — for item
/// columns and, in a second segment, subitem columns.
Future<void> showColumnsSheet(
  BuildContext context, {
  required String boardId,
  required ViewConfig config,
  required ValueChanged<ViewConfig> onConfigChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (draggableContext, scrollController) => _ColumnsSheet(
        boardId: boardId,
        initial: config,
        onConfigChanged: onConfigChanged,
        scrollController: scrollController,
      ),
    ),
  );
}

class _ColumnsSheet extends ConsumerStatefulWidget {
  const _ColumnsSheet({
    required this.boardId,
    required this.initial,
    required this.onConfigChanged,
    required this.scrollController,
  });

  final String boardId;
  final ViewConfig initial;
  final ValueChanged<ViewConfig> onConfigChanged;
  final ScrollController scrollController;

  @override
  ConsumerState<_ColumnsSheet> createState() => _ColumnsSheetState();
}

class _ColumnsSheetState extends ConsumerState<_ColumnsSheet> {
  late ViewConfig _config = widget.initial;
  String _scope = 'items';

  BoardController get _controller => ref.read(boardControllerProvider(widget.boardId).notifier);

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    }
  }

  void _setHidden(String columnId, bool hidden) {
    final next = [..._config.hiddenColumnIds.where((id) => id != columnId), if (hidden) columnId];
    setState(() => _config = _config.copyWith(hiddenColumnIds: next));
    widget.onConfigChanged(_config);
  }

  Future<void> _reorder(List<BoardColumn> columns, int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final remaining = [...columns]..removeAt(oldIndex);
    final moved = columns[oldIndex];
    final afterColumnId = newIndex == 0 ? null : remaining[newIndex - 1].id;
    await _guard(() => _controller.moveColumn(columnId: moved.id, afterColumnId: afterColumnId));
  }

  Future<void> _rename(BoardColumn column) async {
    final title = await promptForText(context, title: context.l10n.columnsSheetRenameColumn, initial: column.title);
    if (title == null || title.isEmpty || title == column.title) return;
    await _guard(() => _controller.renameColumn(column.id, title));
  }

  Future<void> _settings(BoardColumn column) async {
    final settings = await editColumnSettings(context, column, board: ref.read(boardControllerProvider(widget.boardId)).value);
    if (settings == null) return;
    await _guard(() => _controller.updateColumnSettings(column.id, settings));
  }

  Future<void> _delete(BoardColumn column) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.columnsSheetDeleteTitle(column.title), style: Theme.of(dialogContext).textTheme.titleMedium),
        content: Text(
          column.isSubitemColumn ? l10n.columnsSheetDeleteBodySubitems(context.term.subitem.one, context.term.subitem.oneCap, context.term.board.one, context.term.board.oneCap) : l10n.columnsSheetDeleteBodyItems(context.term.item.one, context.term.item.oneCap, context.term.board.one, context.term.board.oneCap),
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _guard(() => _controller.deleteColumn(column.id));
  }

  Future<void> _add() async {
    final picked = await showAddColumnSheet(context, scope: _scope, board: ref.read(boardControllerProvider(widget.boardId)).value);
    if (picked == null) return;
    await _guard(() => _controller.addColumn(type: picked.type, title: picked.title, scope: _scope, settings: picked.settings));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final board = ref.watch(boardControllerProvider(widget.boardId)).value;
    if (board == null) return const Center(child: CircularProgressIndicator());

    final columns = _scope == 'subitems' ? board.subitemColumns : board.itemColumns;
    final hidden = _config.hiddenColumnIds.toSet();
    final canEdit = board.canEditStructure;
    final canManage = board.canManage;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
        child: Row(children: [
          Expanded(child: Text(l10n.columnsSheetTitle, style: text.titleLarge)),
          if (canEdit)
            IconButton(
              icon: const Icon(Icons.add_rounded, color: DfColors.primary),
              tooltip: _scope == 'subitems' ? l10n.columnsSheetAddSubitemColumn(context.term.subitem.one, context.term.subitem.oneCap) : l10n.columnsSheetAddColumn,
              onPressed: _add,
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'items', label: Text(l10n.columnsSheetItemColumns(context.term.item.one, context.term.item.oneCap))),
            ButtonSegment(value: 'subitems', label: Text(l10n.columnsSheetSubitemColumns(context.term.subitem.one, context.term.subitem.oneCap))),
          ],
          selected: {_scope},
          onSelectionChanged: (selection) => setState(() => _scope = selection.first),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            canEdit ? l10n.columnsSheetHintEditable(context.term.board.one, context.term.board.oneCap) : l10n.columnsSheetHintReadOnly,
            style: text.labelSmall,
          ),
        ),
      ),
      Expanded(
        child: columns.isEmpty
            ? Center(
                child: Text(
                  _scope == 'subitems' ? l10n.columnsSheetEmptySubitems(context.term.subitem.one, context.term.subitem.oneCap) : l10n.columnsSheetEmpty,
                  style: text.bodySmall,
                ),
              )
            : ReorderableListView.builder(
                scrollController: widget.scrollController,
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
                itemCount: columns.length,
                onReorderItem: canEdit ? (oldIndex, newIndex) => _reorder(columns, oldIndex, newIndex) : (_, _) {},
                itemBuilder: (context, i) {
                  final column = columns[i];
                  final isHidden = hidden.contains(column.id);
                  return ListTile(
                    key: ValueKey(column.id),
                    leading: canEdit
                        ? ReorderableDragStartListener(
                            index: i,
                            child: const Icon(Icons.drag_handle_rounded, color: DfColors.textTertiary),
                          )
                        : Icon(columnTypeIcon(column.type), color: DfColors.primary, size: 20),
                    title: Text(
                      column.title,
                      style: isHidden ? text.bodyMedium?.copyWith(color: DfColors.textTertiary) : null,
                    ),
                    subtitle: Text(column.hasEditRestriction || column.hasViewRestriction
                        ? '${columnTypeLabel(column.type, l10n: l10n)} · ${l10n.permRestricted}'
                        : columnTypeLabel(column.type, l10n: l10n)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: Icon(
                          isHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 20,
                          color: isHidden ? DfColors.textTertiary : DfColors.textSecondary,
                        ),
                        tooltip: isHidden ? l10n.columnsSheetShowInView : l10n.columnsSheetHideInView,
                        onPressed: () => _setHidden(column.id, !isHidden),
                      ),
                      if (canEdit || canManage)
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded, size: 20),
                          onSelected: (action) => switch (action) {
                            'rename' => _rename(column),
                            'settings' => _settings(column),
                            'workflow' => openWorkflowEditor(context, board: board, column: column),
                            'delete' => _delete(column),
                            'permissions' => showColumnPermissionsSheet(context, board: board, column: column),
                            _ => null,
                          },
                          itemBuilder: (context) => [
                            if (canEdit) ...[
                              PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
                              PopupMenuItem(value: 'settings', child: Text(l10n.columnsSheetSettings)),
                              if (column.type == 'status' && context.featureOn(OrgFeature.agile))
                                PopupMenuItem(value: 'workflow', child: Text(l10n.wfMenu)),
                            ],
                            if (canManage)
                              PopupMenuItem(value: 'permissions', child: Text(l10n.permColumnMenu)),
                            if (canEdit)
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
                              ),
                          ],
                        ),
                    ]),
                  );
                },
              ),
      ),
      if (canEdit)
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: DfButton(
            label: _scope == 'subitems' ? l10n.columnsSheetAddSubitemColumn(context.term.subitem.one, context.term.subitem.oneCap) : l10n.columnsSheetAddColumn,
            variant: DfButtonVariant.tonal,
            icon: const Icon(Icons.add_rounded, size: 20),
            onPressed: _add,
          ),
        ),
    ]);
  }
}
