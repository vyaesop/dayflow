/// Dry run: pick an item, see what a rule would do to it. Nothing is written.
library;

import 'package:flutter/material.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../board/view_engine.dart' show operatorLabel;
import 'automation_logic.dart';
import 'automation_models.dart';

Future<void> showDryRunSheet(
  BuildContext context, {
  required BoardDetail board,
  required AutomationNames names,
  required Future<DryRunResult> Function(String itemId) run,
  void Function(ApiException error)? onError,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, controller) => DryRunPanel(board: board, names: names, run: run, onError: onError, controller: controller),
    ),
  );
}

class DryRunPanel extends StatefulWidget {
  const DryRunPanel({super.key, required this.board, required this.names, required this.run, this.onError, this.controller});

  final BoardDetail board;
  final AutomationNames names;
  final Future<DryRunResult> Function(String itemId) run;
  final void Function(ApiException error)? onError;
  final ScrollController? controller;

  @override
  State<DryRunPanel> createState() => _DryRunPanelState();
}

class _DryRunPanelState extends State<DryRunPanel> {
  String _query = '';
  BoardItem? _item;
  DryRunResult? _result;
  String? _error;
  bool _running = false;

  Future<void> _test(BoardItem item) async {
    setState(() {
      _item = item;
      _running = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.run(item.id);
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = context.apiErrorText(e, columns: widget.board.columns));
      widget.onError?.call(e);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final terms = context.term;
    final items = widget.board.allItems
        .where((i) => _query.isEmpty || i.name.toLowerCase().contains(_query.toLowerCase()))
        .take(50)
        .toList();

    if (_item == null) {
      return ListView(controller: widget.controller, padding: const EdgeInsets.all(DfSpacing.md), children: [
        Text(l10n.autoDryRunTitle, style: text.titleLarge),
        const SizedBox(height: DfSpacing.xxs),
        Text(l10n.autoDryRunPick(terms.item.one), style: text.bodySmall),
        const SizedBox(height: DfSpacing.sm),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: l10n.commonSearch, isDense: true),
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        if (items.isEmpty)
          Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(l10n.autoPickerEmpty, textAlign: TextAlign.center)),
        for (final item in items)
          ListTile(
            key: ValueKey('dry-item-${item.id}'),
            title: Text(item.name),
            subtitle: item.serial > 0 ? Text('#${item.serial}') : null,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _test(item),
          ),
      ]);
    }

    final r = _result;
    return ListView(controller: widget.controller, padding: const EdgeInsets.all(DfSpacing.md), children: [
      Row(children: [
        IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => setState(() => _item = null), tooltip: l10n.commonBack),
        Expanded(child: Text(l10n.autoDryRunFor(_item!.name), style: text.titleMedium)),
      ]),
      Text(l10n.autoDryRunNothingWritten, style: text.bodySmall),
      const SizedBox(height: DfSpacing.sm),
      if (_running) const Center(child: Padding(padding: EdgeInsets.all(DfSpacing.lg), child: CircularProgressIndicator())),
      if (_error != null) Text(_error!, style: text.bodyMedium?.copyWith(color: DfColors.danger)),
      if (r != null) ...[
        _Verdict(ok: r.conditionsMet, label: r.conditionsMet ? l10n.autoDryRunWouldRun : l10n.autoDryRunWouldSkip),
        if (r.fireAt != null)
          Padding(
            padding: const EdgeInsets.only(top: DfSpacing.xs),
            child: Text(l10n.autoDryRunFireAt(DfFormat.date(context, r.fireAt!), DfFormat.time(context, r.fireAt!)), style: text.bodyMedium),
          ),
        if (r.conditions.isNotEmpty) ...[
          const SizedBox(height: DfSpacing.md),
          Text(l10n.autoIf, style: text.titleSmall),
          for (final c in r.conditions)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                c['matched'] == true ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: c['matched'] == true ? DfColors.success : DfColors.danger,
              ),
              title: Text('${_fieldTitle(l10n, terms, c['field'])} ${operatorLabel('${c['operator']}', l10n: l10n)}'),
            ),
        ],
        const SizedBox(height: DfSpacing.md),
        Text(l10n.autoThen, style: text.titleSmall),
        for (final a in r.actions)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 11, child: Text('${(a['index'] as num? ?? 0) + 1}', style: text.labelSmall)),
            title: Text('${a['summary'] ?? a['type']}'),
            subtitle: _preview(l10n, a['preview']),
          ),
        for (final w in r.warnings)
          Padding(
            padding: const EdgeInsets.only(top: DfSpacing.xs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.warning_amber_rounded, size: 18, color: DfColors.statusAmber),
              const SizedBox(width: DfSpacing.xs),
              Expanded(child: Text(w, style: text.bodySmall)),
            ]),
          ),
      ],
    ]);
  }

  String _fieldTitle(AppLocalizations l10n, Terms terms, Object? field) => switch (field) {
        'name' => l10n.ruleFieldName,
        'group' => terms.group.oneCap,
        _ => widget.names.column(l10n, field),
      };

  Widget? _preview(AppLocalizations l10n, Object? preview) {
    if (preview is! Map || preview.isEmpty) return null;
    final lines = <String>[
      if (preview['recipients'] is List)
        l10n.autoDryRunRecipients(joinAnd(l10n, [for (final id in preview['recipients'] as List) widget.names.user(l10n, id)])),
      if (preview['message'] is String) '“${preview['message']}”',
      if (preview['name'] is String) '“${preview['name']}”',
      if (preview['body'] is String) '“${preview['body']}”',
    ];
    return lines.isEmpty ? null : Text(lines.join('\n'));
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.ok, required this.label});

  final bool ok;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = ok ? DfColors.success : DfColors.statusAmber;
    return Container(
      padding: const EdgeInsets.all(DfSpacing.sm),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(DfRadius.sm)),
      child: Row(children: [
        Icon(ok ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded, color: color),
        const SizedBox(width: DfSpacing.xs),
        Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
      ]),
    );
  }
}
