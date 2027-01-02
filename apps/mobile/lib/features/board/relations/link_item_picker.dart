/// Multi-select item picker for dependency and connect boards cells: search
/// items on some boards (`POST /items/query`), keep the current links on top.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/api_errors.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/terminology.dart';
import '../../../ui/widgets/df_button.dart';
import '../../../ui/widgets/df_misc.dart';
import 'relations_api.dart';

/// Returns the picked ids, or null when dismissed.
Future<List<String>?> showLinkItemPicker(
  BuildContext context, {
  required String title,
  required List<String> boardIds,
  required List<({String id, String name})> selected,
  String? excludeItemId,
  bool multiple = true,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.85,
      child: LinkItemPicker(
        title: title,
        boardIds: boardIds,
        selected: selected,
        excludeItemId: excludeItemId,
        multiple: multiple,
      ),
    ),
  );
}

class LinkItemPicker extends StatefulWidget {
  const LinkItemPicker({
    super.key,
    required this.title,
    required this.boardIds,
    required this.selected,
    this.excludeItemId,
    this.multiple = true,
  });

  final String title;
  final List<String> boardIds;
  final List<({String id, String name})> selected;
  final String? excludeItemId;
  final bool multiple;

  @override
  State<LinkItemPicker> createState() => _LinkItemPickerState();
}

class _LinkItemPickerState extends State<LinkItemPicker> {
  late final Set<String> _picked = {for (final s in widget.selected) s.id};
  late final Map<String, String> _names = {for (final s in widget.selected) s.id: s.name};
  final _query = TextEditingController();
  Timer? _debounce;
  List<ItemRef> _results = const [];
  bool _loading = true;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final generation = ++_generation;
    setState(() => _loading = true);
    try {
      final found = await RelationsApi.instance.searchItems(widget.boardIds, _query.text);
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = found.where((i) => i.id != widget.excludeItemId).toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = context.apiErrorText(e);
      });
    }
  }

  void _toggle(String id, String name) => setState(() {
        _names[id] = name;
        if (_picked.contains(id)) {
          _picked.remove(id);
        } else {
          if (!widget.multiple) _picked.clear();
          _picked.add(id);
        }
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final resultIds = {for (final r in _results) r.id};
    final pinned = [for (final id in _picked) if (!resultIds.contains(id)) id];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
          child: Text(widget.title, style: text.titleMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: TextField(
            key: const ValueKey('link-picker-search'),
            controller: _query,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: l10n.connectColSearchHint(context.term.item.many, context.term.item.manyCap)),
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 300), _search);
            },
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final id in pinned)
              CheckboxListTile(
                value: true,
                onChanged: (_) => _toggle(id, _names[id] ?? ''),
                title: Text(_names[id] ?? '…'),
              ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(_error!, style: const TextStyle(color: DfColors.danger))),
            if (!_loading && _error == null && _results.isEmpty)
              Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(l10n.connectColNoResults(context.term.item.many, context.term.item.manyCap), style: text.bodySmall)),
            for (final item in _results)
              CheckboxListTile(
                key: ValueKey('link-picker-${item.id}'),
                value: _picked.contains(item.id),
                onChanged: (_) => _toggle(item.id, item.name),
                title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: item.boardName.isEmpty ? null : Text(item.boardName, style: text.bodySmall),
                secondary: item.status == null
                    ? null
                    : DfStatusPill(label: item.status!.label, colorToken: item.status!.color, height: 22, width: 80),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: DfButton(
            key: const ValueKey('link-picker-done'),
            label: l10n.commonDone,
            onPressed: () => Navigator.pop(context, _picked.toList()),
          ),
        ),
      ]),
    );
  }
}
