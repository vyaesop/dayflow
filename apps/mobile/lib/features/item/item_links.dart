/// Item links in the item card: blockers, related work, duplicates, clones and
/// the parent/children hierarchy (docs/api/relations.md "Item links").
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/breakpoints.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/relations/relations_api.dart' show ItemRef;

/// Link types seen from this item, in the order the card groups them.
const itemLinkTypes = [
  'is_blocked_by',
  'blocks',
  'parent',
  'child',
  'relates_to',
  'duplicates',
  'is_duplicated_by',
  'clones',
  'is_cloned_by',
];

/// Types offered when adding a link (`is_*` reverse types included: the
/// server stores them the other way round).
const addableLinkTypes = itemLinkTypes;

String itemLinkTypeLabel(AppLocalizations l10n, String type, {bool heading = false}) => switch (type) {
      'blocks' => l10n.linksTypeBlocks,
      'is_blocked_by' => l10n.linksTypeBlockedBy,
      'relates_to' => l10n.linksTypeRelates,
      'duplicates' => l10n.linksTypeDuplicates,
      'is_duplicated_by' => l10n.linksTypeDuplicatedBy,
      'clones' => l10n.linksTypeClones,
      'is_cloned_by' => l10n.linksTypeClonedBy,
      'parent' => l10n.linksTypeParent,
      'child' => heading ? l10n.linksTypeChildren : l10n.linksTypeChild,
      _ => type,
    };

IconData itemLinkTypeIcon(String type) => switch (type) {
      'blocks' => Icons.block_rounded,
      'is_blocked_by' => Icons.do_not_disturb_on_outlined,
      'parent' => Icons.account_tree_outlined,
      'child' => Icons.subdirectory_arrow_right_rounded,
      'duplicates' || 'is_duplicated_by' => Icons.copy_all_outlined,
      'clones' || 'is_cloned_by' => Icons.content_copy_rounded,
      _ => Icons.link_rounded,
    };

/// One link from `GET /items/:id/links`. [item] is null when restricted.
class ItemLink {
  const ItemLink({required this.id, required this.type, this.item, this.restricted = false, this.columnId});

  final String id;
  final String type;
  final ItemRef? item;
  final bool restricted;
  final String? columnId;

  factory ItemLink.fromJson(Map<String, dynamic> json) {
    final restricted = json['restricted'] as bool? ?? false;
    final item = json['item'];
    return ItemLink(
      id: json['id'] as String,
      type: json['type'] as String? ?? 'relates_to',
      restricted: restricted,
      columnId: json['columnId'] as String?,
      item: !restricted && item is Map<String, dynamic> ? ItemRef.fromJson(item) : null,
    );
  }
}

class ItemLinks {
  const ItemLinks({required this.links, this.childDone, this.childTotal});

  final List<ItemLink> links;
  final int? childDone;
  final int? childTotal;

  factory ItemLinks.fromJson(Map<String, dynamic> json) {
    final progress = json['childProgress'];
    return ItemLinks(
      links: [
        for (final l in (json['links'] as List<dynamic>? ?? const []))
          if (l is Map<String, dynamic>) ItemLink.fromJson(l),
      ],
      childDone: progress is Map ? (progress['done'] as num?)?.toInt() : null,
      childTotal: progress is Map ? (progress['total'] as num?)?.toInt() : null,
    );
  }

  /// Links of [type], in server order.
  List<ItemLink> ofType(String type) => links.where((l) => l.type == type).toList();
}

/// Link endpoints; widget tests override [itemLinksApiProvider].
class ItemLinksApi {
  const ItemLinksApi();

  ApiClient get _api => ApiClient.instance;

  Future<ItemLinks> fetch(String itemId) async => ItemLinks.fromJson(await _api.get('/items/$itemId/links'));

  Future<ItemLinks> add(String itemId, {required String type, required String otherItemId}) async =>
      ItemLinks.fromJson(await _api.post('/items/$itemId/links', body: {'type': type, 'itemId': otherItemId}));

  Future<void> remove(String linkId) => _api.delete('/item-links/$linkId');

  /// Items on every board the caller can see whose name contains [query].
  Future<List<ItemRef>> search(String query) async {
    final json = await _api.post('/items/query', body: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      'sort': 'name',
      'limit': 30,
    });
    return [
      for (final i in (json['items'] as List<dynamic>? ?? const []))
        if (i is Map<String, dynamic>) ItemRef.fromJson(i),
    ];
  }
}

final itemLinksApiProvider = Provider<ItemLinksApi>((ref) => const ItemLinksApi());

// -------------------------------------------------------------------- panel

/// The "Links" card of the item card.
class ItemLinksPanel extends ConsumerStatefulWidget {
  const ItemLinksPanel({super.key, required this.itemId, required this.canEdit, this.onChanged});

  final String itemId;
  final bool canEdit;

  /// Called after a link was added or removed (dependency cells may change).
  final VoidCallback? onChanged;

  @override
  ConsumerState<ItemLinksPanel> createState() => _ItemLinksPanelState();
}

class _ItemLinksPanelState extends ConsumerState<ItemLinksPanel> {
  ItemLinks? _links;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ItemLinksPanel old) {
    super.didUpdateWidget(old);
    if (old.itemId != widget.itemId) _load();
  }

  Future<void> _load() async {
    try {
      final links = await ref.read(itemLinksApiProvider).fetch(widget.itemId);
      if (mounted) {
        setState(() {
          _links = links;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _add() async {
    final links = await showAddItemLinkDialog(context, itemId: widget.itemId);
    if (links == null || !mounted) return;
    setState(() => _links = links);
    showDfToast(context, context.l10n.linksAdded, icon: Icons.link_rounded);
    widget.onChanged?.call();
  }

  Future<void> _remove(ItemLink link) async {
    setState(() => _busy = true);
    try {
      await ref.read(itemLinksApiProvider).remove(link.id);
      if (!mounted) return;
      setState(() => _links = ItemLinks(
            links: _links!.links.where((l) => l.id != link.id).toList(),
            childDone: _links!.childDone,
            childTotal: _links!.childTotal,
          ));
      showDfToast(context, context.l10n.linksRemoved, icon: Icons.link_off_rounded);
      widget.onChanged?.call();
      unawaited(_load()); // child roll-up may have changed
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final links = _links;
    final total = links?.childTotal;

    return DfCard(
      key: const ValueKey('item-links-panel'),
      padding: const EdgeInsets.all(DfSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.link_rounded, size: 18, color: DfColors.textSecondary),
          const SizedBox(width: DfSpacing.xs),
          Expanded(
            child: Text(
              links == null || links.links.isEmpty ? l10n.linksTitle : '${l10n.linksTitle} · ${links.links.length}',
              style: text.titleSmall,
            ),
          ),
          if (_busy) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          if (widget.canEdit)
            TextButton.icon(
              key: const ValueKey('item-links-add'),
              onPressed: _add,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.linksAdd),
            ),
        ]),
        if (total != null && total > 0) ...[
          const SizedBox(height: DfSpacing.xxs),
          Text(l10n.linksChildProgress(links!.childDone ?? 0, total), key: const ValueKey('item-links-progress'), style: text.labelSmall),
          const SizedBox(height: DfSpacing.xxs),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : (links.childDone ?? 0) / total,
              minHeight: 6,
              color: DfColors.success,
              backgroundColor: DfColors.success.withValues(alpha: 0.15),
            ),
          ),
        ],
        if (_error != null && links == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
            child: Row(children: [
              Expanded(child: Text(l10n.linksLoadFailed, style: text.bodySmall)),
              TextButton(onPressed: _load, child: Text(l10n.commonTryAgain)),
            ]),
          )
        else if (links == null)
          const Padding(
            padding: EdgeInsets.all(DfSpacing.sm),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (links.links.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
            child: Text(l10n.linksEmpty, style: text.bodySmall?.copyWith(color: DfColors.textTertiary)),
          )
        else
          for (final type in [
            ...itemLinkTypes,
            ...{for (final l in links.links) l.type}.where((t) => !itemLinkTypes.contains(t)),
          ])
            if (links.ofType(type).isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: DfSpacing.sm, bottom: DfSpacing.xxs),
                child: Row(children: [
                  Icon(itemLinkTypeIcon(type), size: 14, color: DfColors.textTertiary),
                  const SizedBox(width: DfSpacing.xxs),
                  Text(itemLinkTypeLabel(l10n, type, heading: true), style: text.labelMedium),
                ]),
              ),
              for (final link in links.ofType(type))
                _LinkRow(link: link, canEdit: widget.canEdit && !_busy, onRemove: () => _remove(link)),
            ],
      ]),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.link, required this.canEdit, required this.onRemove});

  final ItemLink link;
  final bool canEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final item = link.item;
    final status = item?.status;
    return InkWell(
      key: ValueKey('item-link-${link.id}'),
      borderRadius: BorderRadius.circular(DfRadius.sm),
      onTap: item == null ? null : () => context.push('/items/${item.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xxs, vertical: DfSpacing.xxs),
        child: Row(children: [
          Expanded(
            child: item == null
                ? Row(children: [
                    const Icon(Icons.lock_outline_rounded, size: 14, color: DfColors.textTertiary),
                    const SizedBox(width: DfSpacing.xxs),
                    Flexible(
                      child: Text(
                        l10n.linksRestricted(context.term.item.one, context.term.item.oneCap),
                        style: text.bodyMedium?.copyWith(color: DfColors.textTertiary, fontStyle: FontStyle.italic),
                      ),
                    ),
                    const SizedBox(width: DfSpacing.xs),
                    Flexible(child: Text(l10n.linksRestrictedHint(context.term.board.one, context.term.board.oneCap), style: text.labelSmall, overflow: TextOverflow.ellipsis)),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                    if (item.boardName.isNotEmpty)
                      Text(item.boardName, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelSmall),
                  ]),
          ),
          if (status != null) ...[
            const SizedBox(width: DfSpacing.xs),
            DfStatusPill(label: status.label, colorToken: status.color, width: 110, height: 22),
          ],
          // Connect links are edited through their column.
          if (canEdit && link.columnId == null)
            IconButton(
              key: ValueKey('item-link-remove-${link.id}'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 18),
              tooltip: l10n.linksRemove,
              onPressed: onRemove,
            ),
        ]),
      ),
    );
  }
}

// --------------------------------------------------------------- add dialog

/// Picks a link type and an item; returns the item's links after adding, or
/// null when dismissed. Refusals (cycles, depth, duplicates) show inline.
Future<ItemLinks?> showAddItemLinkDialog(BuildContext context, {required String itemId}) {
  final body = _AddLinkSheet(itemId: itemId);
  if (DfWindowSize.of(context).isExpanded) {
    return showDialog<ItemLinks>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.8),
          child: body,
        ),
      ),
    );
  }
  return showModalBottomSheet<ItemLinks>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
      child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * 0.8, child: body),
    ),
  );
}

class _AddLinkSheet extends ConsumerStatefulWidget {
  const _AddLinkSheet({required this.itemId});

  final String itemId;

  @override
  ConsumerState<_AddLinkSheet> createState() => _AddLinkSheetState();
}

class _AddLinkSheetState extends ConsumerState<_AddLinkSheet> {
  String _type = 'relates_to';
  String _query = '';
  List<ItemRef>? _results;
  String? _error;
  bool _saving = false;
  Timer? _debounce;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onQuery(String value) {
    _query = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  Future<void> _search() async {
    final generation = ++_generation;
    try {
      final results = await ref.read(itemLinksApiProvider).search(_query);
      if (!mounted || generation != _generation) return;
      setState(() => _results = results.where((r) => r.id != widget.itemId).toList());
    } on ApiException catch (e) {
      if (mounted && generation == _generation) setState(() => _error = context.apiErrorText(e));
    }
  }

  Future<void> _pick(ItemRef target) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final links = await ref.read(itemLinksApiProvider).add(widget.itemId, type: _type, otherItemId: target.id);
      if (mounted) Navigator.of(context).pop(links);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final results = _results;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
        child: Text(l10n.linksAdd, style: text.titleLarge),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: DropdownButtonFormField<String>(
          key: const ValueKey('add-link-type'),
          initialValue: _type,
          decoration: InputDecoration(labelText: l10n.linksType),
          items: [
            for (final type in addableLinkTypes)
              DropdownMenuItem(value: type, child: Text(itemLinkTypeLabel(l10n, type))),
          ],
          onChanged: (type) => setState(() => _type = type ?? _type),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, DfSpacing.xs),
        child: TextField(
          key: const ValueKey('add-link-search'),
          autofocus: true,
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: l10n.linksSearchHint(context.term.board.many, context.term.board.manyCap)),
          onChanged: _onQuery,
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
          child: Text(_error!, key: const ValueKey('add-link-error'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
        ),
      if (_saving) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: results == null
            ? const Center(child: CircularProgressIndicator())
            : results.isEmpty
                ? Center(child: Text(l10n.linksNoResults(context.term.item.many, context.term.item.manyCap), style: text.bodySmall))
                : ListView(children: [
                    for (final r in results)
                      ListTile(
                        key: ValueKey('add-link-result-${r.id}'),
                        enabled: !_saving,
                        title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: r.boardName.isEmpty ? null : Text(r.boardName, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: r.status == null ? null : DfStatusPill(label: r.status!.label, colorToken: r.status!.color, width: 110, height: 22),
                        onTap: () => _pick(r),
                      ),
                  ]),
      ),
    ]);
  }
}
