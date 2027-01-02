/// Agile setup for a board (owners only, hidden when the organisation turned
/// the `agile` feature off): sprints on/off, the estimate (story points)
/// column, the report status column, item types with icon, colour and
/// required columns, the default type, and the grandfathered items that miss
/// a required cell.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/settings/org_settings.dart' show OrgFeature;
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart';
import 'agile_models.dart';
import 'agile_repository.dart';

class AgileSetupScreen extends ConsumerWidget {
  const AgileSetupScreen({super.key, required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final board = ref.watch(boardControllerProvider(boardId));
    final settings = ref.watch(agileSettingsProvider(boardId));
    Widget body;
    if (!context.featureOn(OrgFeature.agile)) {
      body = _Message(icon: Icons.block_rounded, text: l10n.agileFeatureOff);
    } else if (board.value != null && !board.value!.canManage) {
      body = _Message(icon: Icons.lock_outline_rounded, text: l10n.agileOwnersOnly(context.term.board.one));
    } else if (board.hasError || settings.hasError) {
      body = _Message(icon: Icons.error_outline_rounded, text: '${board.error ?? settings.error}');
    } else if (board.value == null || settings.value == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = AgileSetupForm(
        key: ValueKey('setup-$boardId'),
        board: board.value!,
        settings: settings.value!,
        flagged: (ref.watch(agileItemsProvider(boardId)).valueOrNull ?? const <AgileItem>[]).where((i) => i.flagged).toList(),
        onSave: (patch) async {
          await ref.read(agileRepositoryProvider).updateSettings(boardId, patch);
          refreshAgile(ref, boardId);
        },
        onBackfill: () async {
          final added = await ref.read(agileRepositoryProvider).backfillHistory(boardId);
          refreshAgile(ref, boardId);
          return added;
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.agileSetupTitle), centerTitle: false),
      body: body,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(DfSpacing.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 40, color: DfColors.textTertiary),
            const SizedBox(height: DfSpacing.sm),
            Text(text, textAlign: TextAlign.center),
          ]),
        ),
      );
}

/// The editable form; [onSave] sends the PATCH body.
class AgileSetupForm extends StatefulWidget {
  const AgileSetupForm({super.key, required this.board, required this.settings, required this.flagged, required this.onSave, this.onBackfill});

  final BoardDetail board;
  final AgileSettings settings;
  final List<AgileItem> flagged;
  final Future<void> Function(Map<String, dynamic> patch) onSave;

  /// Imports status changes made before history was recorded; returns the number added.
  final Future<int> Function()? onBackfill;

  @override
  State<AgileSetupForm> createState() => _AgileSetupFormState();
}

class _AgileSetupFormState extends State<AgileSetupForm> {
  late bool _sprints = widget.settings.sprintsEnabled;
  late String? _estimate = widget.settings.estimateColumnId;
  late String? _status = widget.settings.statusColumnId;
  late final List<ItemTypeDef> _types = [...widget.settings.itemTypes];
  late String? _defaultType = widget.settings.defaultItemTypeId;
  bool _saving = false;

  List<BoardColumn> get _columns => widget.board.itemColumns;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave({
        'sprintsEnabled': _sprints,
        'estimateColumnId': _estimate,
        'statusColumnId': _status,
        'itemTypes': [for (final t in _types) t.toJson()],
        'defaultItemTypeId': _types.any((t) => t.id == _defaultType) ? _defaultType : null,
      });
      if (mounted) showDfToast(context, context.l10n.agileSettingsSaved);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _backfill() async {
    setState(() => _saving = true);
    try {
      final added = await widget.onBackfill!();
      if (mounted) showDfToast(context, context.l10n.agileBackfillDone(added));
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editType([ItemTypeDef? type]) async {
    final result = await showDialog<ItemTypeDef>(
      context: context,
      builder: (_) => ItemTypeDialog(
        type: type,
        columns: _columns.where((c) => !const {'sprint', 'item_type'}.contains(c.type) && !c.isReadOnly).toList(),
        takenIds: _types.map((t) => t.id),
      ),
    );
    if (result == null) return;
    setState(() {
      final i = _types.indexWhere((t) => t.id == result.id);
      if (i >= 0) {
        _types[i] = result;
      } else {
        _types.add(result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final numberColumns = _columns.where((c) => c.type == 'number').toList();
    final statusColumns = _columns.where((c) => c.type == 'status').toList();
    final titles = {for (final c in widget.board.columns) c.id: c.title};

    return DfMaxWidth(
      child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Text(l10n.agileSprintsSection, style: text.titleMedium),
          SwitchListTile(
            key: const ValueKey('sprints-enabled'),
            contentPadding: EdgeInsets.zero,
            value: _sprints,
            title: Text(l10n.agileEnableSprints),
            subtitle: Text(l10n.agileEnableSprintsHint),
            onChanged: (v) => setState(() => _sprints = v),
          ),
          const SizedBox(height: DfSpacing.xs),
          DropdownButtonFormField<String?>(
            key: const ValueKey('estimate-column'),
            initialValue: numberColumns.any((c) => c.id == _estimate) ? _estimate : null,
            decoration: InputDecoration(labelText: l10n.agileEstimateColumn, helperText: l10n.agileEstimateColumnHint),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.commonNone)),
              for (final c in numberColumns) DropdownMenuItem(value: c.id, child: Text(c.title)),
            ],
            onChanged: (v) => setState(() => _estimate = v),
          ),
          const SizedBox(height: DfSpacing.md),
          DropdownButtonFormField<String?>(
            initialValue: statusColumns.any((c) => c.id == _status) ? _status : null,
            decoration: InputDecoration(labelText: l10n.agileStatusColumn, helperText: l10n.agileStatusColumnHint),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.agileFirstStatusColumn)),
              for (final c in statusColumns) DropdownMenuItem(value: c.id, child: Text(c.title)),
            ],
            onChanged: (v) => setState(() => _status = v),
          ),
          if (widget.onBackfill != null)
            ListTile(
              key: const ValueKey('agile-backfill'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded),
              title: Text(l10n.agileBackfill),
              subtitle: Text(l10n.agileBackfillHint),
              enabled: !_saving,
              onTap: _backfill,
            ),
          const SizedBox(height: DfSpacing.xl),
          Row(children: [
            Expanded(child: Text(l10n.agileItemTypes(context.term.item.one, context.term.item.oneCap), style: text.titleMedium)),
            TextButton.icon(
              key: const ValueKey('add-item-type'),
              onPressed: _types.length >= 30 ? null : () => _editType(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.agileAddItemType),
            ),
          ]),
          Text(l10n.agileItemTypesHint(context.term.item.many), style: text.bodySmall),
          const SizedBox(height: DfSpacing.xs),
          if (_types.isEmpty) Text(l10n.agileNoItemTypes(context.term.item.one, context.term.item.oneCap), style: text.bodySmall),
          RadioGroup<String>(
            groupValue: _defaultType,
            onChanged: (v) => setState(() => _defaultType = v),
            child: Column(children: [
              for (final t in _types)
                ListTile(
                  key: ValueKey('type-${t.id}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(itemTypeIcon(t.icon), color: DfColors.token(t.color)),
                  title: Text(t.name),
                  subtitle: t.requiredColumnIds.isEmpty
                      ? null
                      : Text(l10n.agileRequires(t.requiredColumnIds.map((id) => titles[id] ?? id).join(', '))),
                  onTap: () => _editType(t),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Tooltip(message: l10n.agileDefaultType(context.term.item.many, context.term.item.manyCap), child: Radio<String>(value: t.id)),
                    IconButton(
                      tooltip: l10n.commonRemove,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => setState(() => _types.removeWhere((x) => x.id == t.id)),
                    ),
                  ]),
                ),
            ]),
          ),
          if (widget.flagged.isNotEmpty) ...[
            const SizedBox(height: DfSpacing.lg),
            Row(children: [
              const Icon(Icons.warning_amber_rounded, color: DfColors.accentAmber),
              const SizedBox(width: DfSpacing.xs),
              Expanded(child: Text(l10n.agileFlaggedTitle(widget.flagged.length, context.term.item.one, context.term.item.many), style: text.titleMedium)),
            ]),
            Text(l10n.agileFlaggedHint, style: text.bodySmall),
            for (final item in widget.flagged)
              ListTile(
                key: ValueKey('flagged-${item.itemId}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(itemTypeIcon(widget.settings.type(item.typeId)?.icon), color: DfColors.token(widget.settings.type(item.typeId)?.color ?? 'grey')),
                title: Text('${item.name} (#${item.serial})'),
                subtitle: Text(l10n.agileMissing(item.missingRequiredColumnIds.map((id) => titles[id] ?? id).join(', '))),
                onTap: () => context.push('/items/${item.itemId}'),
              ),
          ],
          const SizedBox(height: DfSpacing.xl),
          FilledButton(
            key: const ValueKey('save-agile'),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.commonSave),
          ),
        ],
      ),
    );
  }
}

/// Create or edit one item type.
class ItemTypeDialog extends StatefulWidget {
  const ItemTypeDialog({super.key, this.type, required this.columns, required this.takenIds});

  final ItemTypeDef? type;

  /// Columns that may be required.
  final List<BoardColumn> columns;
  final Iterable<String> takenIds;

  @override
  State<ItemTypeDialog> createState() => _ItemTypeDialogState();
}

class _ItemTypeDialogState extends State<ItemTypeDialog> {
  late final _name = TextEditingController(text: widget.type?.name ?? '');
  late String _icon = widget.type?.icon ?? 'task';
  late String _color = widget.type?.color ?? 'blue';
  late final Set<String> _required = {...?widget.type?.requiredColumnIds};
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(widget.type == null ? l10n.agileAddItemType : l10n.agileEditItemType),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              key: const ValueKey('item-type-name'),
              controller: _name,
              autofocus: widget.type == null,
              maxLength: 60,
              decoration: InputDecoration(labelText: l10n.agileItemTypeName, errorText: _error),
            ),
            Text(l10n.agileItemTypeIcon, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xxs),
            Wrap(spacing: DfSpacing.xxs, runSpacing: DfSpacing.xxs, children: [
              for (final e in itemTypeIcons.entries)
                IconButton(
                  tooltip: e.key,
                  isSelected: _icon == e.key,
                  style: IconButton.styleFrom(
                    backgroundColor: _icon == e.key ? DfColors.token(_color).withValues(alpha: 0.18) : null,
                  ),
                  icon: Icon(e.value, color: DfColors.token(_color)),
                  onPressed: () => setState(() => _icon = e.key),
                ),
            ]),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.agileItemTypeColor, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xxs),
            Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
              for (final c in itemTypeColors)
                Semantics(
                  button: true,
                  selected: _color == c,
                  label: c,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: DfColors.token(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: _color == c ? Theme.of(context).colorScheme.onSurface : Colors.transparent, width: 2),
                      ),
                      child: _color == c ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: DfSpacing.md),
            Text(l10n.agileRequiredColumns, style: text.labelMedium),
            Text(l10n.agileRequiredColumnsHint, style: text.bodySmall),
            const SizedBox(height: DfSpacing.xxs),
            Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xxs, children: [
              for (final c in widget.columns)
                FilterChip(
                  label: Text(c.title),
                  selected: _required.contains(c.id),
                  onSelected: (on) => setState(() => on ? _required.add(c.id) : _required.remove(c.id)),
                ),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const ValueKey('item-type-save'),
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              setState(() => _error = l10n.agileItemTypeNameRequired);
              return;
            }
            Navigator.pop(
              context,
              ItemTypeDef(
                id: widget.type?.id ?? itemTypeSlug(name, widget.takenIds),
                name: name,
                icon: _icon,
                color: _color,
                requiredColumnIds: [for (final c in widget.columns) if (_required.contains(c.id)) c.id],
              ),
            );
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
