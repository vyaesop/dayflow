/// Pickers behind the blanks of recipe sentences and the custom builder:
/// columns, status labels, groups, people and teams, boards, times, numbers.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart' show boardRepositoryProvider;
import '../board/cell_editors.dart' show promptForText;
import '../board/columns_sheet.dart' show columnTypeIcon, columnTypeLabel;
import '../home/home_providers.dart';
import 'automation_logic.dart' show weekdayName;

// ------------------------------------------------------------------ teams

typedef TeamRef = ({String id, String name, String color});

/// Teams on a board (`GET /boards/:id/members` → `teams`).
final boardTeamsProvider = FutureProvider.autoDispose.family<List<TeamRef>, String>((ref, boardId) async {
  final json = await ApiClient.instance.get('/boards/$boardId/members');
  return [
    for (final t in (json['teams'] as List<dynamic>? ?? const []))
      if (t is Map<String, dynamic>)
        (id: t['teamId'] as String, name: t['name'] as String? ?? '', color: t['color'] as String? ?? 'indigo'),
  ];
});

/// Active member ids of a team (`GET /teams/:id`).
final teamMemberIdsProvider = FutureProvider.autoDispose.family<List<String>, String>((ref, teamId) async {
  final json = await ApiClient.instance.get('/teams/$teamId');
  return [
    for (final m in (json['members'] as List<dynamic>? ?? const []))
      if (m is Map<String, dynamic> && m['status'] != 'deactivated' && m['userId'] is String) m['userId'] as String,
  ];
});

/// Groups of another board, for move-to-board.
final boardGroupsProvider = FutureProvider.autoDispose.family<List<BoardGroup>, String>((ref, boardId) async {
  return (await ref.watch(boardRepositoryProvider).fetch(boardId)).groups;
});

// --------------------------------------------------------------- generic

typedef PickOption<T> = ({T value, String label, Widget? leading, String? subtitle});

/// A titled list of choices in a bottom sheet; returns the tapped value.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<PickOption<T>> options,
  T? selected,
  String? empty,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView(controller: controller, children: [
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: Text(title, style: Theme.of(sheetContext).textTheme.titleMedium),
        ),
        if (options.isEmpty)
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(empty ?? context.l10n.autoPickerEmpty, style: Theme.of(sheetContext).textTheme.bodySmall),
          ),
        for (final o in options)
          ListTile(
            leading: o.leading,
            title: Text(o.label),
            subtitle: o.subtitle == null ? null : Text(o.subtitle!),
            trailing: o.value == selected ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
            onTap: () => Navigator.pop(sheetContext, o.value),
          ),
      ]),
    ),
  );
}

/// Several choices with checkboxes and a Done button.
Future<List<T>?> showMultiOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<PickOption<T>> options,
  List<T> selected = const [],
}) {
  return showModalBottomSheet<List<T>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _MultiSheet<T>(title: title, options: options, selected: selected),
  );
}

class _MultiSheet<T> extends StatefulWidget {
  const _MultiSheet({required this.title, required this.options, required this.selected});

  final String title;
  final List<PickOption<T>> options;
  final List<T> selected;

  @override
  State<_MultiSheet<T>> createState() => _MultiSheetState<T>();
}

class _MultiSheetState<T> extends State<_MultiSheet<T>> {
  late final List<T> _selected = [...widget.selected];

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (_, controller) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: Row(children: [
            Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
            TextButton(
              onPressed: () {
                // Keep the options' order, not the tapping order.
                final ordered = [for (final o in widget.options) if (_selected.contains(o.value)) o.value];
                Navigator.pop(context, ordered);
              },
              child: Text(context.l10n.commonDone),
            ),
          ]),
        ),
        Expanded(
          child: ListView(controller: controller, children: [
            for (final o in widget.options)
              CheckboxListTile(
                value: _selected.contains(o.value),
                secondary: o.leading,
                title: Text(o.label),
                subtitle: o.subtitle == null ? null : Text(o.subtitle!),
                onChanged: (on) => setState(() => on == true ? _selected.add(o.value) : _selected.remove(o.value)),
              ),
          ]),
        ),
      ]),
    );
  }
}

// --------------------------------------------------------------- specific

Future<String?> pickColumn(
  BuildContext context,
  BoardDetail board, {
  List<String>? types,
  String scope = 'items',
  String? current,
  bool Function(BoardColumn)? where,
}) {
  final l10n = context.l10n;
  final columns = board.columns
      .where((c) => c.scope == scope && (types == null || types.contains(c.type)) && (where == null || where(c)))
      .toList();
  return showOptionSheet<String>(
    context,
    title: l10n.autoPickColumn,
    selected: current,
    empty: l10n.autoPickColumnNone(context.term.board.one, context.term.board.oneCap),
    options: [
      for (final c in columns)
        (
          value: c.id,
          label: c.title,
          leading: Icon(columnTypeIcon(c.type), size: 20, color: DfColors.primary),
          subtitle: columnTypeLabel(c.type, l10n: l10n),
        ),
    ],
  );
}

Future<String?> pickStatusLabel(BuildContext context, BoardColumn? column, {String? current}) {
  final labels = column?.statusLabels ?? const <StatusLabel>[];
  return showOptionSheet<String>(
    context,
    title: context.l10n.autoPickLabel,
    selected: current,
    empty: context.l10n.autoPickLabelFirst,
    options: [
      for (final l in labels)
        (
          value: l.id,
          label: l.label,
          leading: SizedBox(width: 18, height: 18, child: DecoratedBox(decoration: BoxDecoration(color: DfColors.token(l.color), shape: BoxShape.circle))),
          subtitle: null,
        ),
    ],
  );
}

Future<String?> pickGroup(BuildContext context, List<BoardGroup> groups, {String? current}) {
  return showOptionSheet<String>(
    context,
    title: context.l10n.autoPickGroup(context.term.group.one),
    selected: current,
    options: [
      for (final g in groups)
        (
          value: g.id,
          label: g.title,
          leading: Container(width: 4, height: 24, color: DfColors.token(g.color)),
          subtitle: null,
        ),
    ],
  );
}

/// People and teams; picking a team adds its members.
Future<List<String>?> pickUsers(
  BuildContext context, {
  required String boardId,
  required List<BoardMember> members,
  List<String> selected = const [],
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _UsersSheet(boardId: boardId, members: members, selected: selected),
  );
}

class _UsersSheet extends ConsumerStatefulWidget {
  const _UsersSheet({required this.boardId, required this.members, required this.selected});

  final String boardId;
  final List<BoardMember> members;
  final List<String> selected;

  @override
  ConsumerState<_UsersSheet> createState() => _UsersSheetState();
}

class _UsersSheetState extends ConsumerState<_UsersSheet> {
  late final Set<String> _selected = {...widget.selected};
  String? _loadingTeam;

  Future<void> _addTeam(TeamRef team) async {
    setState(() => _loadingTeam = team.id);
    try {
      final ids = await ref.read(teamMemberIdsProvider(team.id).future);
      if (mounted) setState(() => _selected.addAll(ids));
    } catch (_) {
      if (mounted) showDfToast(context, context.l10n.autoTeamLoadFailed, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _loadingTeam = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final teams = ref.watch(boardTeamsProvider(widget.boardId)).valueOrNull ?? const <TeamRef>[];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, controller) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: Row(children: [
            Expanded(child: Text(l10n.autoPickPeople, style: text.titleMedium)),
            TextButton(
              onPressed: () => Navigator.pop(context, [
                for (final m in widget.members) if (_selected.contains(m.userId)) m.userId,
                // Keep selected ids that are not in the list (left the account) out.
              ]),
              child: Text(l10n.commonDone),
            ),
          ]),
        ),
        Expanded(
          child: ListView(controller: controller, children: [
            if (teams.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
                child: Text(l10n.autoPickTeams, style: text.labelMedium),
              ),
              for (final team in teams)
                ListTile(
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: DfColors.token(team.color),
                    child: const Icon(Icons.groups_rounded, size: 16, color: DfColors.textOnColor),
                  ),
                  title: Text(team.name),
                  subtitle: Text(l10n.autoPickTeamHint),
                  trailing: _loadingTeam == team.id
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.add_rounded),
                  onTap: _loadingTeam == null ? () => _addTeam(team) : null,
                ),
              const Divider(),
            ],
            for (final m in widget.members)
              CheckboxListTile(
                value: _selected.contains(m.userId),
                secondary: DfAvatar(name: m.fullName, seed: m.userId, imageUrl: m.avatarUrl, size: 28),
                title: Text(m.fullName),
                onChanged: (on) => setState(() => on == true ? _selected.add(m.userId) : _selected.remove(m.userId)),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// `HH:MM`, or null when dismissed.
Future<String?> pickTime(BuildContext context, {String? current}) async {
  final parts = (current ?? '09:00').split(':');
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 9, minute: int.tryParse(parts.last) ?? 0),
  );
  if (picked == null) return null;
  return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
}

/// A whole number in [min]…[max].
Future<int?> pickInt(BuildContext context, {required String title, int? current, required int min, required int max}) async {
  final l10n = context.l10n;
  final raw = await promptForText(
    context,
    title: title,
    initial: current?.toString() ?? '',
    keyboardType: const TextInputType.numberWithOptions(signed: true),
    validator: (v) {
      final n = int.tryParse(v.trim());
      return n == null || n < min || n > max ? l10n.autoErrRange(min, max) : null;
    },
  );
  return raw == null ? null : int.tryParse(raw.trim());
}

Future<String?> pickText(BuildContext context, {required String title, String? current, String? hint}) =>
    promptForText(context, title: title, initial: current ?? '', hint: hint);

/// 0 = Sunday … 6 = Saturday, in the order of the week.
Future<List<int>?> pickWeekdays(BuildContext context, {List<int> current = const []}) {
  final l10n = context.l10n;
  return showMultiOptionSheet<int>(
    context,
    title: l10n.autoPickWeekdays,
    selected: current,
    options: [for (final d in const [1, 2, 3, 4, 5, 6, 0]) (value: d, label: weekdayName(l10n, d), leading: null, subtitle: null)],
  );
}

Future<String?> pickFrequency(BuildContext context, {String? current}) {
  final l10n = context.l10n;
  return showOptionSheet<String>(
    context,
    title: l10n.autoPickFrequency,
    selected: current,
    options: [
      (value: 'daily', label: l10n.autoFreqDaily, leading: null, subtitle: null),
      (value: 'weekly', label: l10n.autoFreqWeekly, leading: null, subtitle: null),
      (value: 'monthly', label: l10n.autoFreqMonthly, leading: null, subtitle: null),
    ],
  );
}

/// Another board and one of its groups.
Future<({String boardId, String boardName, String groupId, String groupName})?> pickBoardGroup(
  BuildContext context,
  WidgetRef ref, {
  required String currentBoardId,
}) async {
  final l10n = context.l10n;
  final terms = context.term;
  final workspaces = await ref.read(workspacesProvider.future).catchError((Object _) => const <WorkspaceSummary>[]);
  if (!context.mounted) return null;
  final boards = [for (final w in workspaces) for (final b in w.boards) if (b.id != currentBoardId) (b, w.name)];
  final boardId = await showOptionSheet<String>(
    context,
    title: l10n.autoPickBoard(terms.board.one),
    options: [for (final (b, ws) in boards) (value: b.id, label: b.name, leading: const DfBoardGlyph(size: 28), subtitle: ws)],
  );
  if (boardId == null || !context.mounted) return null;
  final boardName = boards.firstWhere((e) => e.$1.id == boardId).$1.name;
  List<BoardGroup> groups;
  try {
    groups = await ref.read(boardGroupsProvider(boardId).future);
  } catch (_) {
    groups = const [];
  }
  if (!context.mounted) return null;
  final groupId = await pickGroup(context, groups);
  if (groupId == null) return null;
  return (
    boardId: boardId,
    boardName: boardName,
    groupId: groupId,
    groupName: groups.firstWhere((g) => g.id == groupId).title,
  );
}

// ---------------------------------------------------------------- chips

/// A fill-in-the-blank chip: the chosen value, or the placeholder in a
/// dashed-looking outline; red when the field has an error.
class BlankChip extends StatelessWidget {
  const BlankChip({super.key, required this.label, required this.filled, this.onTap, this.error = false, this.icon});

  final String label;
  final bool filled;
  final bool error;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final color = error ? DfColors.danger : DfColors.primary;
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DfRadius.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 30),
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: 4),
          decoration: BoxDecoration(
            color: filled
                ? (isDark ? DfColors.primary.withValues(alpha: 0.22) : DfColors.primarySubtle)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(DfRadius.pill),
            border: Border.all(color: error ? DfColors.danger : (filled ? DfColors.primaryBorder : color), width: filled ? 1 : 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontStyle: filled ? FontStyle.normal : FontStyle.italic,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A button-styled row used for adding things in the builder.
class AddRowButton extends StatelessWidget {
  const AddRowButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: DfButton(
          label: label,
          variant: DfButtonVariant.text,
          expand: false,
          icon: const Icon(Icons.add_rounded, size: 18),
          onPressed: onPressed,
        ),
      );
}
