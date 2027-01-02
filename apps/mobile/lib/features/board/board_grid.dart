part of 'board_screen.dart';

// ------------------------------------------------------------------ desktop grid
//
// The expanded-window board table: a spreadsheet-like grid with
//  - a sticky header row and a sticky item-name column, the other columns
//    scrolling horizontally underneath one shared offset;
//  - resizable columns (persisted through `PATCH /columns/:id {width}`);
//  - virtualized rows — every group, item, subitem, footer and add row is one
//    entry of a single lazily-built list, so thousands of items scroll at 60fps;
//  - keyboard navigation (arrows, Enter, Shift+Enter, Ctrl/Cmd+Enter), hover
//    states, right-click menus and mouse-drag reordering (also across groups).

typedef _GridGroup = ({BoardGroup original, List<BoardItem> visible});

sealed class _GridRow {
  const _GridRow(this.group);

  final BoardGroup group;
}

class _GroupGridRow extends _GridRow {
  const _GroupGridRow(super.group, this.visible);

  final List<BoardItem> visible;
}

class _ItemGridRow extends _GridRow {
  const _ItemGridRow(super.group, this.item);

  final BoardItem item;
}

class _SubitemGridRow extends _GridRow {
  const _SubitemGridRow(super.group, this.parent, this.sub);

  final BoardItem parent;
  final BoardItem sub;
}

class _FooterGridRow extends _GridRow {
  const _FooterGridRow(super.group, this.visible);

  final List<BoardItem> visible;
}

class _AddGridRow extends _GridRow {
  const _AddGridRow(super.group);
}

class _GapGridRow extends _GridRow {
  const _GapGridRow(super.group);
}

/// Default column widths by type, before the user resizes anything.
double _defaultColumnWidth(String type) => ColumnTypes.of(type).defaultWidth;

const _minColumnWidth = 60.0;
const _maxColumnWidth = 800.0;

class _BoardGrid extends ConsumerStatefulWidget {
  const _BoardGrid({
    required this.board,
    required this.groups,
    required this.columns,
    required this.config,
    required this.ctx,
    required this.autoNumbers,
    required this.actions,
    required this.canReorder,
    required this.meUserId,
    required this.expanded,
    required this.onToggleExpanded,
    required this.selectedIds,
    required this.onToggleSelected,
    required this.onOpenItem,
    required this.openItemId,
  });

  final BoardDetail board;
  final List<_GridGroup> groups;
  final List<BoardColumn> columns;
  final ViewConfig config;
  final ViewContext ctx;
  final Map<String, int> autoNumbers;
  final BoardTableActions actions;
  final bool canReorder;
  final String? meUserId;
  final Set<String> expanded;
  final ValueChanged<String> onToggleExpanded;
  final Set<String>? selectedIds;
  final ValueChanged<String>? onToggleSelected;
  final ValueChanged<BoardItem>? onOpenItem;
  final String? openItemId;

  @override
  ConsumerState<_BoardGrid> createState() => _BoardGridState();
}

class _BoardGridState extends ConsumerState<_BoardGrid> {
  final _h = ScrollController(debugLabel: 'grid-h');
  final _v = ScrollController(debugLabel: 'grid-v');
  final _focus = FocusNode(debugLabel: 'board-grid');

  /// Widths dragged this session; win over the server's until it catches up.
  final _widths = <String, double>{};
  double _nameWidth = 300;

  /// Keyboard cursor: an item row and a column (0 = name, 1.. = [columns]).
  String? _cursorItemId;
  int _cursorCol = 0;

  // Rebuilt every build: the flattened rows and their vertical offsets.
  List<_GridRow> _rows = const [];
  List<double> _offsets = const [];

  @override
  void dispose() {
    _h.dispose();
    _v.dispose();
    _focus.dispose();
    super.dispose();
  }

  BoardDetail get board => widget.board;

  double _widthOf(BoardColumn column) => _widths[column.id] ?? column.width ?? _defaultColumnWidth(column.type);

  List<_GridRow> _buildRows() {
    final rows = <_GridRow>[];
    final canAdd = board.canCreateItems && widget.selectedIds == null;
    for (final (:original, :visible) in widget.groups) {
      rows.add(_GroupGridRow(original, visible));
      if (!original.collapsed) {
        for (final item in visible) {
          rows.add(_ItemGridRow(original, item));
          if (widget.expanded.contains(item.id) && item.id != pendingItemId) {
            for (final sub in item.subitems) {
              rows.add(_SubitemGridRow(original, item, sub));
            }
          }
        }
        if (visible.isNotEmpty) rows.add(_FooterGridRow(original, visible));
        if (canAdd) rows.add(_AddGridRow(original));
      }
      rows.add(_GapGridRow(original));
    }
    return rows;
  }

  double _extentOf(_GridRow row, double rowHeight) => switch (row) {
        _GroupGridRow() => rowHeight + 8,
        _GapGridRow() => DfSpacing.md,
        _ => rowHeight,
      };

  // ------------------------------------------------------------- keyboard

  List<_ItemGridRow> get _itemRows => [
        for (final r in _rows)
          if (r is _ItemGridRow && r.item.id != pendingItemId) r,
      ];

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final items = _itemRows;
    if (items.isEmpty) return KeyEventResult.ignored;
    final key = event.logicalKey;
    var index = items.indexWhere((r) => r.item.id == _cursorItemId);

    void moveTo(int row, int col) {
      final target = items[row.clamp(0, items.length - 1)];
      setState(() {
        _cursorItemId = target.item.id;
        _cursorCol = col.clamp(0, widget.columns.length);
      });
      _revealCursor();
    }

    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        moveTo(index < 0 ? 0 : index + 1, _cursorCol);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        moveTo(index < 0 ? 0 : index - 1, _cursorCol);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        moveTo(index < 0 ? 0 : index, index < 0 ? 0 : _cursorCol + 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        moveTo(index < 0 ? 0 : index, index < 0 ? 0 : _cursorCol - 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        if (index < 0) {
          moveTo(0, 0);
          return KeyEventResult.handled;
        }
        final row = items[index];
        if (isPrimaryModifierPressed) {
          if (board.canCreateItems) _addBelow(row);
        } else if (HardwareKeyboard.instance.isShiftPressed) {
          _openItem(context, row.item, widget.onOpenItem);
        } else {
          _editAt(row, _cursorCol);
        }
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _setCursor(String itemId, int col) {
    if (!_focus.hasFocus) _focus.requestFocus();
    if (_cursorItemId == itemId && _cursorCol == col) return;
    setState(() {
      _cursorItemId = itemId;
      _cursorCol = col;
    });
  }

  /// Scrolls the cursor cell into view, both ways.
  void _revealCursor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final rowIndex = _rows.indexWhere((r) => r is _ItemGridRow && r.item.id == _cursorItemId);
      if (rowIndex < 0 || !_v.hasClients) return;
      final top = _offsets[rowIndex];
      final bottom = rowIndex + 1 < _offsets.length ? _offsets[rowIndex + 1] : top + 40;
      final viewport = _v.position.viewportDimension;
      if (top < _v.offset) {
        _v.jumpTo(top);
      } else if (bottom > _v.offset + viewport) {
        _v.jumpTo((bottom - viewport).clamp(0, _v.position.maxScrollExtent));
      }

      if (_cursorCol == 0 || !_h.hasClients) return;
      var left = 0.0;
      for (var i = 0; i < _cursorCol - 1; i++) {
        left += _widthOf(widget.columns[i]);
      }
      final right = left + _widthOf(widget.columns[_cursorCol - 1]);
      final width = _h.position.viewportDimension;
      if (left < _h.offset) {
        _h.jumpTo(left);
      } else if (right > _h.offset + width) {
        _h.jumpTo((right - width).clamp(0, _h.position.maxScrollExtent));
      }
    });
  }

  Future<void> _editAt(_ItemGridRow row, int col) async {
    if (!board.canEditItem(row.item) || widget.selectedIds != null) return;
    if (col == 0) {
      await _promptRenameItem(context, widget.actions, row.item);
      return;
    }
    final column = widget.columns[col - 1];
    if (column.isReadOnly || !column.canEdit) return;
    await _editBoardCell(
      context,
      ref,
      board: board,
      actions: widget.actions,
      meUserId: widget.meUserId,
      column: column,
      target: row.item,
    );
  }

  Future<void> _addBelow(_ItemGridRow row) async {
    final l10n = context.l10n;
    final name = await promptForText(context, title: l10n.boardScreenNewItem(context.term.item.one), hint: l10n.boardScreenItemName(context.term.item.one, context.term.item.oneCap));
    if (name == null || name.isEmpty || !mounted) return;
    await _guard(
      context,
      () => widget.actions.addItemAfter(groupId: row.group.id, afterItemId: row.item.id, name: name),
    );
  }

  // ------------------------------------------------------------- reorder

  /// Maps a drop in the flattened list onto the API's "group + after item".
  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (!widget.canReorder || oldIndex == newIndex) return;
    final moved = _rows[oldIndex];
    if (moved is! _ItemGridRow) return;
    final remaining = [..._rows]..removeAt(oldIndex);

    // Above the first group header there is nowhere to drop.
    if (newIndex <= 0) return;
    // The row the dragged item now sits under decides group and position.
    final above = remaining[newIndex - 1];
    final group = above.group;
    final String? after;
    switch (above) {
      case _ItemGridRow(:final item):
        after = item.id;
      case _SubitemGridRow(:final parent):
        after = parent.id;
      case _GroupGridRow():
        after = null;
      case _FooterGridRow() || _AddGridRow() || _GapGridRow():
        // Dropped past a group's last row: append to that group.
        final items = group.items.where((i) => i.id != moved.item.id).toList();
        after = items.isEmpty ? null : items.last.id;
    }
    if (group.id == moved.group.id) {
      final items = moved.group.items;
      final at = items.indexWhere((i) => i.id == moved.item.id);
      final previous = at > 0 ? items[at - 1].id : null;
      if (previous == after) return;
    }
    await _guard(context, () => widget.actions.moveItem(itemId: moved.item.id, groupId: group.id, afterItemId: after));
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? DfColors.borderDark : DfColors.border;
    final scaler = MediaQuery.textScalerOf(context);
    // Rows grow with the text scale so 200% text never clips.
    final rowHeight = (scaler.scale(14) * 1.45 + 18).clamp(40.0, 140.0);

    _rows = _buildRows();
    final offsets = List<double>.filled(_rows.length + 1, 0);
    for (var i = 0; i < _rows.length; i++) {
      offsets[i + 1] = offsets[i] + _extentOf(_rows[i], rowHeight);
    }
    _offsets = offsets;
    final cellsWidth = widget.columns.fold<double>(0, (sum, c) => sum + _widthOf(c));
    final itemCount = widget.groups.fold<int>(0, (sum, g) => sum + g.visible.length);

    Widget header = _GridHeader(
      columns: widget.columns,
      widthOf: _widthOf,
      nameWidth: _nameWidth,
      height: rowHeight,
      horizontal: _h,
      cellsWidth: cellsWidth,
      canResize: board.canEditStructure,
      onResizeName: (w) => setState(() => _nameWidth = w.clamp(160.0, 640.0)),
      onResize: (column, w) => setState(() => _widths[column.id] = w.clamp(_minColumnWidth, _maxColumnWidth)),
      onResizeEnd: (column) => _guard(context, () => widget.actions.resizeColumn(column.id, _widthOf(column))),
    );

    final list = ReorderableListView.builder(
      scrollController: _v,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: DfSpacing.xxl),
      itemCount: _rows.length,
      itemExtentBuilder: (index, _) => index < _rows.length ? _extentOf(_rows[index], rowHeight) : rowHeight,
      onReorderItem: (oldIndex, newIndex) => _reorder(oldIndex, newIndex),
      proxyDecorator: (child, index, animation) => Material(
        elevation: 6,
        color: isDark ? DfColors.surfaceAltDark : DfColors.surface,
        shadowColor: Colors.black26,
        child: child,
      ),
      itemBuilder: (context, index) => KeyedSubtree(
        key: _rowKey(_rows[index]),
        child: _buildRow(context, index, rowHeight, cellsWidth),
      ),
    );

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        label: l10n.gridLabel(itemCount, context.term.board.one, context.term.board.oneCap, context.term.item.one, context.term.item.many),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          header,
          Divider(height: 1, color: border),
          Expanded(
            child: _HorizontalScrollInput(
              controller: _h,
              child: Scrollbar(controller: _v, child: list),
            ),
          ),
          // Horizontal scrollbar under the scrolling columns.
          Row(children: [
            SizedBox(width: _nameWidth),
            Expanded(
              child: Scrollbar(
                controller: _h,
                thumbVisibility: cellsWidth > 0,
                child: SingleChildScrollView(
                  controller: _h,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: cellsWidth, height: 10),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Key _rowKey(_GridRow row) => switch (row) {
        _GroupGridRow(:final group) => ValueKey('grid-group:${group.id}'),
        _ItemGridRow(:final item) => ValueKey('grid-item:${item.id}'),
        _SubitemGridRow(:final sub) => ValueKey('grid-sub:${sub.id}'),
        _FooterGridRow(:final group) => ValueKey('grid-footer:${group.id}'),
        _AddGridRow(:final group) => ValueKey('grid-add:${group.id}'),
        _GapGridRow(:final group) => ValueKey('grid-gap:${group.id}'),
      };

  Widget _buildRow(BuildContext context, int index, double rowHeight, double cellsWidth) {
    final row = _rows[index];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? DfColors.borderDark : DfColors.border;

    switch (row) {
      case _GapGridRow():
        return const SizedBox.shrink();
      case _GroupGridRow(:final group, :final visible):
        return Align(
          alignment: Alignment.bottomLeft,
          child: _GroupHeader(board: board, group: group, visibleItems: visible, actions: widget.actions),
        );
      case _AddGridRow(:final group):
        return _GridRowFrame(
          nameWidth: _nameWidth,
          accent: DfColors.token(group.color),
          border: border,
          name: _AddItemRow(groupId: group.id, actions: widget.actions),
          cells: const SizedBox.shrink(),
          horizontal: _h,
          cellsWidth: cellsWidth,
        );
      case _FooterGridRow(:final group, :final visible):
        final locale = context.localeTag;
        return _GridRowFrame(
          nameWidth: _nameWidth,
          accent: DfColors.token(group.color),
          border: border,
          background: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
          name: const SizedBox.shrink(),
          horizontal: _h,
          cellsWidth: cellsWidth,
          cells: Row(children: [
            for (final column in widget.columns)
              _GridCell(
                width: _widthOf(column),
                border: border,
                child: switch (summarize(column, visible, locale: locale)) {
                  null => const SizedBox.shrink(),
                  final summary => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
                      child: SummaryValue(column: column, summary: summary),
                    ),
                },
              ),
          ]),
        );
      case _SubitemGridRow(:final group, :final sub):
        return _GridRowFrame(
          nameWidth: _nameWidth,
          accent: DfColors.token(group.color),
          border: border,
          horizontal: _h,
          cellsWidth: cellsWidth,
          onSecondaryTap: board.canEditItem(sub)
              ? (position) => _showActionContextMenu(
                    context,
                    position,
                    _subitemActions(context, sub: sub, actions: widget.actions),
                  )
              : null,
          name: InkWell(
            onTap: () => _openItem(context, sub, widget.onOpenItem),
            child: Padding(
              padding: const EdgeInsets.only(left: DfSpacing.xl, right: DfSpacing.xs),
              child: Row(children: [
                const Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: DfColors.textTertiary),
                const SizedBox(width: DfSpacing.xxs),
                Expanded(
                  child: Text(
                    sub.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ]),
            ),
          ),
          // Subitems have their own column set; show it as a strip of cells.
          cells: Row(children: [
            for (final column in board.subitemColumns)
              _GridCell(
                width: _defaultColumnWidth(column.type),
                border: border,
                onTap: board.canEditCell(sub, column) && widget.selectedIds == null
                    ? () => _editBoardCell(
                          context,
                          ref,
                          board: board,
                          actions: widget.actions,
                          meUserId: widget.meUserId,
                          column: column,
                          target: sub,
                        )
                    : null,
                child: _chip(column, sub, autoNumber: null),
              ),
          ]),
        );
      case _ItemGridRow(:final group, :final item):
        return _buildItemRow(context, index, row, group, item, rowHeight, cellsWidth, border);
    }
  }

  Widget _chip(BoardColumn column, BoardItem item, {required int? autoNumber}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xxs),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DfCellChip(
          column: column,
          item: item,
          members: board.members,
          // The whole cell is the tap target; the chip only renders.
          enabled: false,
          autoNumber: autoNumber,
          tint: cellColorFor(item, column, widget.config, board.columns, widget.ctx),
          onEdit: () {},
        ),
      ),
    );
  }

  Widget _buildItemRow(
    BuildContext context,
    int index,
    _ItemGridRow row,
    BoardGroup group,
    BoardItem item,
    double rowHeight,
    double cellsWidth,
    Color border,
  ) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final isPending = item.id == pendingItemId;
    final selecting = widget.selectedIds != null;
    final selected = widget.selectedIds?.contains(item.id) ?? false;
    final canEdit = board.canEditItem(item) && !isPending && !selecting;
    final accent = DfColors.token(group.color);
    final rowTint = rowColorFor(item, widget.config, board.columns, widget.ctx);
    final isCursorRow = _cursorItemId == item.id && _focus.hasFocus;
    final isOpen = widget.openItemId == item.id;
    final subitemCount = item.subitems.length;

    Color? background;
    if (rowTint != null) background = DfColors.token(rowTint).withValues(alpha: 0.12);
    if (selected || isOpen) background = DfColors.primary.withValues(alpha: 0.08);

    List<_ItemAction> menu() => _itemActions(
          context,
          ref,
          board: board,
          group: group,
          item: item,
          actions: widget.actions,
          onOpen: () => _openItem(context, item, widget.onOpenItem),
          onAddSubitem: () async {
            await _promptAddSubitem(context, widget.actions, item);
            if (!widget.expanded.contains(item.id)) widget.onToggleExpanded(item.id);
          },
        );

    final name = InkWell(
      key: ValueKey('grid-name:${item.id}'),
      onTap: isPending
          ? null
          : () {
              _setCursor(item.id, 0);
              if (selecting) {
                widget.onToggleSelected?.call(item.id);
              } else {
                _openItem(context, item, widget.onOpenItem);
              }
            },
      child: _CursorOutline(
        active: isCursorRow && _cursorCol == 0,
        child: Row(children: [
          if (selecting)
            Checkbox(
              value: selected,
              visualDensity: VisualDensity.compact,
              semanticLabel: l10n.gridSelectRow(item.name),
              onChanged: isPending ? null : (_) => widget.onToggleSelected?.call(item.id),
            )
          else if (widget.canReorder && !isPending)
            ReorderableDragStartListener(
              index: index,
              child: const MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: SizedBox(
                  width: 28,
                  height: 40,
                  child: Icon(Icons.drag_indicator_rounded, size: 18, color: DfColors.textTertiary),
                ),
              ),
            )
          else
            const SizedBox(width: DfSpacing.xs),
          if (subitemCount > 0)
            IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              tooltip: SubitemToggleChip.label(subitemCount, item.subitemsDone(board.columns), l10n),
              icon: AnimatedRotation(
                turns: widget.expanded.contains(item.id) ? 0 : -0.25,
                duration: DfMotion.productiveLong,
                child: const Icon(Icons.expand_more_rounded),
              ),
              onPressed: () => widget.onToggleExpanded(item.id),
            ),
          Expanded(
            child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
          ),
          PendingSyncMark(itemId: item.id),
          if (item.updatesCount > 0) _UpdatesBadge(count: item.updatesCount),
          const SizedBox(width: DfSpacing.xs),
        ]),
      ),
    );

    final cells = Row(children: [
      for (var c = 0; c < widget.columns.length; c++)
        _GridCell(
          key: ValueKey('grid-cell:${item.id}:${widget.columns[c].id}'),
          width: _widthOf(widget.columns[c]),
          border: border,
          active: isCursorRow && _cursorCol == c + 1,
          onPointerDown: isPending ? null : () => _setCursor(item.id, c + 1),
          onTap: canEdit && widget.columns[c].canEdit && !widget.columns[c].isReadOnly ? () => _editAt(row, c + 1) : null,
          child: _chip(widget.columns[c], item, autoNumber: widget.autoNumbers[item.id]),
        ),
    ]);

    return Opacity(
      opacity: isPending ? 0.5 : 1,
      child: _GridRowFrame(
        nameWidth: _nameWidth,
        accent: accent,
        border: border,
        background: background,
        hoverable: !isPending,
        horizontal: _h,
        cellsWidth: cellsWidth,
        onSecondaryTap: isPending || selecting || !board.canEditItem(item)
            ? null
            : (position) => _showActionContextMenu(context, position, menu()),
        name: name,
        cells: cells,
      ),
    );
  }
}

/// A focused-cell ring for keyboard navigation.
class _CursorOutline extends StatelessWidget {
  const _CursorOutline({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: DfMotion.productiveShort,
      decoration: BoxDecoration(
        border: Border.all(color: active ? DfColors.primary : Colors.transparent, width: 2),
      ),
      child: child,
    );
  }
}

/// One fixed-width cell with a right divider.
class _GridCell extends StatelessWidget {
  const _GridCell({
    super.key,
    required this.width,
    required this.border,
    required this.child,
    this.onTap,
    this.onPointerDown,
    this.active = false,
  });

  final double width;
  final Color border;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onPointerDown;
  final bool active;

  @override
  Widget build(BuildContext context) {
    Widget cell = Container(
      width: width,
      decoration: BoxDecoration(border: Border(right: BorderSide(color: border))),
      child: _CursorOutline(
        active: active,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: Center(child: child)),
        ),
      ),
    );
    if (onPointerDown != null) {
      cell = Listener(onPointerDown: (_) => onPointerDown!(), child: cell);
    }
    return cell;
  }
}

/// Lays out one grid row: the sticky name area on the left (with the group's
/// accent bar), then the horizontally scrolling cells clipped to the rest.
class _GridRowFrame extends StatefulWidget {
  const _GridRowFrame({
    required this.nameWidth,
    required this.accent,
    required this.border,
    required this.name,
    required this.cells,
    required this.horizontal,
    required this.cellsWidth,
    this.background,
    this.hoverable = false,
    this.onSecondaryTap,
  });

  final double nameWidth;
  final Color accent;
  final Color border;
  final Widget name;
  final Widget cells;
  final ScrollController horizontal;
  final double cellsWidth;
  final Color? background;
  final bool hoverable;
  final ValueChanged<Offset>? onSecondaryTap;

  @override
  State<_GridRowFrame> createState() => _GridRowFrameState();
}

class _GridRowFrameState extends State<_GridRowFrame> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? DfColors.surfaceDark : DfColors.surface;
    final hoverColor = isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt;
    final background = widget.background ?? (_hover ? hoverColor : surface);

    Widget row = Container(
      decoration: BoxDecoration(
        color: _hover && widget.background == null ? hoverColor : background,
        border: Border(bottom: BorderSide(color: widget.border)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 4, color: widget.accent),
        SizedBox(
          width: widget.nameWidth - 4,
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(right: BorderSide(color: widget.border))),
            child: Material(type: MaterialType.transparency, child: widget.name),
          ),
        ),
        Expanded(
          child: _HorizontalViewport(
            controller: widget.horizontal,
            contentWidth: widget.cellsWidth,
            child: widget.cells,
          ),
        ),
      ]),
    );

    if (widget.hoverable) {
      row = MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: row,
      );
    }
    if (widget.onSecondaryTap != null) {
      row = GestureDetector(
        onSecondaryTapUp: (details) => widget.onSecondaryTap!(details.globalPosition),
        child: row,
      );
    }
    return row;
  }
}

/// Shows [child] (exactly [contentWidth] wide) shifted left by the shared
/// horizontal offset and clipped to the available width — every row and the
/// header use one, so all columns move together while only one scrollable
/// (the bottom scrollbar) owns the offset.
class _HorizontalViewport extends StatelessWidget {
  const _HorizontalViewport({required this.controller, required this.contentWidth, required this.child});

  final ScrollController controller;
  final double contentWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) => Transform.translate(
          offset: Offset(controller.hasClients ? -controller.offset : 0, 0),
          child: child,
        ),
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: contentWidth,
          maxWidth: contentWidth,
          child: child,
        ),
      ),
    );
  }
}

/// Routes horizontal wheel/trackpad input over the grid body to the shared
/// horizontal offset (vertical input keeps scrolling the rows): shift+wheel,
/// horizontal wheel deltas, and touch/trackpad horizontal drags.
class _HorizontalScrollInput extends StatelessWidget {
  const _HorizontalScrollInput({required this.controller, required this.child});

  final ScrollController controller;
  final Widget child;

  void _scrollBy(double delta) {
    if (!controller.hasClients || delta == 0) return;
    final position = controller.position;
    controller.jumpTo((controller.offset + delta).clamp(position.minScrollExtent, position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent) return;
        final shift = HardwareKeyboard.instance.isShiftPressed && event.kind == PointerDeviceKind.mouse;
        _scrollBy(shift ? event.scrollDelta.dy : event.scrollDelta.dx);
      },
      child: GestureDetector(
        supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.trackpad, PointerDeviceKind.stylus},
        onHorizontalDragUpdate: (details) => _scrollBy(-details.delta.dx),
        child: child,
      ),
    );
  }
}

/// The sticky header: "Item" over the name column, then each column title
/// with a drag handle on its right edge to resize it.
class _GridHeader extends StatelessWidget {
  const _GridHeader({
    required this.columns,
    required this.widthOf,
    required this.nameWidth,
    required this.height,
    required this.horizontal,
    required this.cellsWidth,
    required this.canResize,
    required this.onResizeName,
    required this.onResize,
    required this.onResizeEnd,
  });

  final List<BoardColumn> columns;
  final double Function(BoardColumn) widthOf;
  final double nameWidth;
  final double height;
  final ScrollController horizontal;
  final double cellsWidth;
  final bool canResize;
  final ValueChanged<double> onResizeName;
  final void Function(BoardColumn column, double width) onResize;
  final ValueChanged<BoardColumn> onResizeEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? DfColors.borderDark : DfColors.border;
    final style = Theme.of(context).textTheme.labelMedium;

    Widget title(String text) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm),
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        );

    return Container(
      key: const ValueKey('grid-header'),
      height: height,
      color: isDark ? DfColors.surfaceDark : DfColors.surface,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: nameWidth,
          child: Semantics(
            header: true,
            child: Stack(children: [
              Positioned.fill(child: Align(alignment: Alignment.centerLeft, child: title(l10n.gridItemColumn(context.term.item.one, context.term.item.oneCap)))),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: _ResizeHandle(
                  label: l10n.gridResizeColumn(l10n.gridItemColumn(context.term.item.one, context.term.item.oneCap)),
                  width: nameWidth,
                  border: border,
                  onResize: onResizeName,
                ),
              ),
            ]),
          ),
        ),
        Expanded(
          child: _HorizontalViewport(
            controller: horizontal,
            contentWidth: cellsWidth,
            child: Row(children: [
              for (final column in columns)
                SizedBox(
                  key: ValueKey('grid-header:${column.id}'),
                  width: widthOf(column),
                  child: Semantics(
                    header: true,
                    child: Stack(children: [
                      Positioned.fill(
                        child: Tooltip(
                          message: column.description?.isNotEmpty == true ? column.description! : column.title,
                          waitDuration: DfMotion.expressiveLong,
                          child: Center(child: title(column.title)),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: canResize
                            ? _ResizeHandle(
                                key: ValueKey('grid-resize:${column.id}'),
                                label: l10n.gridResizeColumn(column.title),
                                width: widthOf(column),
                                border: border,
                                onResize: (w) => onResize(column, w),
                                onResizeEnd: () => onResizeEnd(column),
                              )
                            : VerticalDivider(width: 1, color: border),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Column-edge drag handle: resize cursor on hover, drag to resize, and
/// increase/decrease semantics actions for assistive tech.
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    super.key,
    required this.label,
    required this.width,
    required this.border,
    required this.onResize,
    this.onResizeEnd,
  });

  final String label;
  final double width;
  final Color border;
  final ValueChanged<double> onResize;
  final VoidCallback? onResizeEnd;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  // Width at drag start plus the total drag, so several pointer updates
  // within one frame never lose distance.
  double _start = 0;
  double _dx = 0;
  bool _hover = false;

  void _nudge(double by) {
    widget.onResize(widget.width + by);
    widget.onResizeEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      value: '${widget.width.round()}',
      increasedValue: '${widget.width.round() + 20}',
      decreasedValue: '${widget.width.round() - 20}',
      onIncrease: () => _nudge(20),
      onDecrease: () => _nudge(-20),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _start = widget.width;
            _dx = 0;
          },
          onHorizontalDragUpdate: (details) {
            _dx += details.delta.dx;
            widget.onResize(_start + _dx);
          },
          onHorizontalDragEnd: (_) => widget.onResizeEnd?.call(),
          child: SizedBox(
            width: 9,
            child: Align(
              alignment: Alignment.centerRight,
              child: AnimatedContainer(
                duration: DfMotion.productiveMedium,
                width: _hover ? 3 : 1,
                color: _hover ? DfColors.primary : widget.border,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
