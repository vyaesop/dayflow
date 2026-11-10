import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import 'board_controller.dart';
import 'board_filters.dart';
import 'view_engine.dart';

/// Boards with more live items than this load structure first and page their
/// items from the server (`GET /boards/:id?items=auto` decides in one round
/// trip); smaller boards keep the single full payload and in-memory views.
const pagedBoardThreshold = 1000;

/// Items fetched per group per request on a paged board.
const boardPageSize = 50;

/// The board payload as `items=auto` returns it: structure plus, for small
/// boards, every item.
class BoardLoad {
  const BoardLoad({
    required this.board,
    required this.itemsIncluded,
    required this.itemCount,
    required this.groupItemCounts,
  });

  final BoardDetail board;
  final bool itemsIncluded;
  final int itemCount;
  final Map<String, int> groupItemCounts;

  factory BoardLoad.fromJson(Map<String, dynamic> json) {
    final counts = json['groupItemCounts'] as Map<String, dynamic>? ?? const {};
    return BoardLoad(
      board: BoardDetail.fromJson(json),
      // Servers that predate paging always include items.
      itemsIncluded: json['itemsIncluded'] as bool? ?? true,
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      groupItemCounts: {for (final e in counts.entries) e.key: (e.value as num).toInt()},
    );
  }
}

/// One page of `POST /boards/:id/items/query`.
class BoardItemsPage {
  const BoardItemsPage({required this.items, this.nextCursor, this.total, this.groupTotals = const {}});

  final List<BoardItem> items;
  final String? nextCursor;

  /// Filtered totals; only on the first page of a query.
  final int? total;
  final Map<String, int> groupTotals;

  factory BoardItemsPage.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'] as Map<String, dynamic>?;
    final groups = totals?['groups'] as Map<String, dynamic>? ?? const {};
    return BoardItemsPage(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((i) => BoardItem.fromJson(i as Map<String, dynamic>))
          .toList(),
      nextCursor: json['nextCursor'] as String?,
      total: (totals?['total'] as num?)?.toInt(),
      groupTotals: {for (final e in groups.entries) e.key: (e.value as num).toInt()},
    );
  }
}

/// What the server should filter and sort by, as the request body fragment.
///
/// The saved view's filters and sort always go to the server. Quick filters
/// (Quick Find, person, status chips) are folded in as extra rules when that
/// keeps the meaning — an `and` view, or no view filters at all. They cannot
/// be ANDed onto an `or` view (filters are one level deep), and a person
/// chip spans every people column, which one rule cannot express when there
/// are several; those cases stay in-memory refinements of the loaded pages.
/// Returns `inMemory` true when anything was left to the client.
({Map<String, dynamic> body, bool inMemory}) serverQueryFor(
  ViewConfig config,
  BoardFilter quick,
  List<BoardColumn> columns,
) {
  final viewRules = config.filters?.rules ?? const <FilterRule>[];
  final conjunction = config.filters?.conjunction ?? 'and';
  final extra = <FilterRule>[];
  var inMemory = false;

  if (quick.isActive) {
    final canAnd = viewRules.isEmpty || conjunction == 'and';
    final quickRules = <FilterRule>[];
    if (quick.query.isNotEmpty) {
      quickRules.add(FilterRule(id: 'quick-name', field: 'name', operator: 'contains', value: quick.query));
    }
    if (quick.personId != null) {
      final people = columns.where((c) => c.type == 'people' && c.scope != 'subitems').toList();
      if (people.length == 1) {
        quickRules.add(FilterRule(
          id: 'quick-person',
          field: people.single.id,
          operator: 'is_any_of',
          value: [quick.personId],
        ));
      } else if (people.isNotEmpty) {
        inMemory = true;
      }
    }
    if (quick.statusLabelId != null && quick.statusColumnId != null) {
      quickRules.add(FilterRule(
        id: 'quick-status',
        field: quick.statusColumnId!,
        operator: 'is_any_of',
        value: [quick.statusLabelId],
      ));
    }
    if (canAnd) {
      extra.addAll(quickRules);
    } else if (quickRules.isNotEmpty) {
      inMemory = true;
    }
  }

  final rules = [...viewRules, ...extra];
  return (
    body: {
      'filters': {
        'conjunction': extra.isNotEmpty && viewRules.isEmpty ? 'and' : conjunction,
        'rules': [for (final r in rules) r.toJson()],
      },
      'sort': [for (final s in config.sort) s.toJson()],
    },
    inMemory: inMemory,
  );
}

/// Paging state of one group on a paged board.
class GroupPaging {
  const GroupPaging({this.loaded = 0, this.total, this.cursor, this.loading = false, this.error});

  final int loaded;

  /// Matching items in the group for the current filters; null until known.
  final int? total;

  /// Where the next page starts; null once the group is exhausted.
  final String? cursor;
  final bool loading;
  final String? error;

  bool get hasMore => cursor != null;

  GroupPaging copyWith({int? loaded, int? total, String? Function()? cursor, bool? loading, String? Function()? error}) =>
      GroupPaging(
        loaded: loaded ?? this.loaded,
        total: total ?? this.total,
        cursor: cursor != null ? cursor() : this.cursor,
        loading: loading ?? this.loading,
        error: error != null ? error() : this.error,
      );
}

/// Paging state of a board. `paged == false` means the board is small and
/// fully loaded, and nothing here applies.
class BoardPaging {
  const BoardPaging({this.paged = false, this.totalItems = 0, this.groups = const {}, this.inMemoryRefinement = false});

  final bool paged;

  /// Live top-level items on the board, unfiltered.
  final int totalItems;
  final Map<String, GroupPaging> groups;

  /// Some quick filters could not be sent to the server and only narrow the
  /// pages already loaded.
  final bool inMemoryRefinement;

  GroupPaging group(String groupId) => groups[groupId] ?? const GroupPaging();

  BoardPaging withGroup(String groupId, GroupPaging page) =>
      BoardPaging(paged: paged, totalItems: totalItems, groups: {...groups, groupId: page}, inMemoryRefinement: inMemoryRefinement);
}

final boardPagingProvider = StateProvider.autoDispose.family<BoardPaging, String>((ref, boardId) => const BoardPaging());

/// Footer under a group on a paged board: shows how much of the group is
/// loaded and fetches the next page when it scrolls into view (or on tap).
/// Renders nothing on small boards.
class PagedGroupFooter extends ConsumerStatefulWidget {
  const PagedGroupFooter({super.key, required this.boardId, required this.groupId});

  final String boardId;
  final String groupId;

  @override
  ConsumerState<PagedGroupFooter> createState() => _PagedGroupFooterState();
}

class _PagedGroupFooterState extends ConsumerState<PagedGroupFooter> {
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_maybeLoad);
      _position = position;
      _position?.addListener(_maybeLoad);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_maybeLoad);
    super.dispose();
  }

  /// Loads the next page once the footer is within a screen of the viewport.
  void _maybeLoad() {
    if (!mounted) return;
    final paging = ref.read(boardPagingProvider(widget.boardId));
    final page = paging.group(widget.groupId);
    if (!paging.paged || !page.hasMore || page.loading || page.error != null) return;
    final box = context.findRenderObject() as RenderBox?;
    final viewport = _position?.viewportDimension;
    if (box == null || !box.attached || viewport == null) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top < viewport * 2) {
      ref.read(boardControllerProvider(widget.boardId).notifier).loadMore(widget.groupId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paging = ref.watch(boardPagingProvider(widget.boardId));
    if (!paging.paged) return const SizedBox.shrink();
    final page = paging.group(widget.groupId);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoad());
    final text = Theme.of(context).textTheme;
    final total = page.total;
    final label = total == null ? '${page.loaded} loaded' : 'Showing ${page.loaded} of $total';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
      child: Row(children: [
        Expanded(child: Text(label, style: text.labelSmall)),
        if (page.loading)
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
        else if (page.error != null)
          TextButton(
            onPressed: () => ref.read(boardControllerProvider(widget.boardId).notifier).loadMore(widget.groupId),
            child: const Text('Retry'),
          )
        else if (page.hasMore)
          TextButton(
            onPressed: () => ref.read(boardControllerProvider(widget.boardId).notifier).loadMore(widget.groupId),
            child: const Text('Load more'),
          ),
      ]),
    );
  }
}
