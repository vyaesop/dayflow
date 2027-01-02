/// Agile columns: `sprint` (`{sprintId}`, empty = backlog) and `item_type`
/// (`{typeId}`, one of the board's item types). Both are created by the
/// board's agile settings, not from the column picker, and are neither
/// filterable nor sortable in views (as on the API).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../agile/agile_models.dart';
import '../../agile/agile_repository.dart';
import '../cell_editors.dart' show CellEditResult;
import 'column_type_definition.dart';

const CellEditResult _dismissed = (changed: false, value: null, refresh: false);

class SprintColumnType extends ColumnTypeDefinition {
  const SprintColumnType() : super('sprint');

  @override
  IconData get icon => Icons.directions_run_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeSprint;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeSprint;
  @override
  double get defaultWidth => 150;

  @override
  Widget? chip(CellChipRequest r) {
    final id = r.value?['sprintId'];
    if (id is! String || id.isEmpty) return null;
    return SprintChip(columnId: r.column.id, sprintId: id);
  }

  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final boardId = AgileColumnDirectory.boardOf(r.column.id);
    if (boardId == null) return _dismissed;
    final repo = ProviderScope.containerOf(r.context, listen: false).read(agileRepositoryProvider);
    final current = r.current?['sprintId'] as String?;
    final picked = await showModalBottomSheet<({String? id})>(
      context: r.context,
      builder: (context) => SafeArea(
        child: FutureBuilder<List<Sprint>>(
          future: repo.sprints(boardId, includeClosed: false),
          builder: (context, snap) {
            final l10n = context.l10n;
            if (!snap.hasData) {
              return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
            }
            return ListView(shrinkWrap: true, children: [
              Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(r.column.title, style: Theme.of(context).textTheme.titleMedium),
              ),
              ListTile(
                leading: const Icon(Icons.inbox_outlined),
                title: Text(l10n.agileBacklog),
                trailing: current == null ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
                onTap: () => Navigator.pop(context, (id: null)),
              ),
              for (final s in snap.data!)
                ListTile(
                  leading: Icon(s.isActive ? Icons.play_circle_outline_rounded : Icons.schedule_rounded),
                  title: Text(s.name),
                  subtitle: Text(s.isActive ? l10n.agileSprintActive : l10n.agileSprintPlanned),
                  trailing: s.id == current ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
                  onTap: () => Navigator.pop(context, (id: s.id)),
                ),
            ]);
          },
        ),
      ),
    );
    if (picked == null || picked.id == current) return _dismissed;
    return (changed: true, value: picked.id == null ? null : {'sprintId': picked.id}, refresh: false);
  }
}

class ItemTypeColumnType extends ColumnTypeDefinition {
  const ItemTypeColumnType() : super('item_type');

  @override
  IconData get icon => Icons.category_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeItemType(l10n.term.item.one, l10n.term.item.oneCap);
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeItemType(l10n.term.item.one, l10n.term.item.oneCap);
  @override
  double get defaultWidth => 130;

  @override
  Widget? chip(CellChipRequest r) {
    final id = r.value?['typeId'];
    if (id is! String || id.isEmpty) return null;
    return ItemTypeChip(columnId: r.column.id, typeId: id);
  }

  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final boardId = AgileColumnDirectory.boardOf(r.column.id);
    if (boardId == null) return _dismissed;
    final repo = ProviderScope.containerOf(r.context, listen: false).read(agileRepositoryProvider);
    final current = r.current?['typeId'] as String?;
    final picked = await showModalBottomSheet<({String? id})>(
      context: r.context,
      builder: (context) => SafeArea(
        child: FutureBuilder<AgileSettings>(
          future: repo.settings(boardId),
          builder: (context, snap) {
            final l10n = context.l10n;
            if (!snap.hasData) {
              return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
            }
            return ListView(shrinkWrap: true, children: [
              Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(r.column.title, style: Theme.of(context).textTheme.titleMedium),
              ),
              for (final t in snap.data!.itemTypes)
                ListTile(
                  leading: Icon(itemTypeIcon(t.icon), color: DfColors.token(t.color)),
                  title: Text(t.name),
                  trailing: t.id == current ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
                  onTap: () => Navigator.pop(context, (id: t.id)),
                ),
              if (current != null)
                ListTile(
                  leading: const Icon(Icons.clear_rounded),
                  title: Text(l10n.agileClearType),
                  onTap: () => Navigator.pop(context, (id: null)),
                ),
            ]);
          },
        ),
      ),
    );
    if (picked == null || picked.id == current) return _dismissed;
    return (changed: true, value: picked.id == null ? null : {'typeId': picked.id}, refresh: false);
  }
}

/// A sprint cell: the sprint's name (resolved through the board's sprints).
class SprintChip extends ConsumerWidget {
  const SprintChip({super.key, required this.columnId, required this.sprintId});

  final String columnId;
  final String sprintId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boardId = AgileColumnDirectory.boardOf(columnId);
    final sprint = boardId == null
        ? null
        : ref.watch(sprintsProvider(boardId)).valueOrNull?.where((s) => s.id == sprintId).firstOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = sprint?.isActive == true ? DfColors.statusGreen : DfColors.statusBlue;
    return _Chip(
      icon: Icons.directions_run_rounded,
      label: sprint?.name ?? context.l10n.colTypeSprint,
      color: sprint?.isClosed == true ? (isDark ? DfColors.textTertiaryDark : DfColors.textTertiary) : color,
    );
  }
}

/// An item type cell: the type's icon, colour and name.
class ItemTypeChip extends ConsumerWidget {
  const ItemTypeChip({super.key, required this.columnId, required this.typeId});

  final String columnId;
  final String typeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boardId = AgileColumnDirectory.boardOf(columnId);
    final type = boardId == null ? null : ref.watch(agileSettingsProvider(boardId)).valueOrNull?.type(typeId);
    return _Chip(
      icon: itemTypeIcon(type?.icon),
      label: type?.name ?? typeId,
      color: DfColors.token(type?.color ?? 'grey'),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(DfRadius.sm),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: DfSpacing.xxs),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      ]),
    );
  }
}
