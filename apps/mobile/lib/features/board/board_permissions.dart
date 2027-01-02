/// Board permission modes, column permissions and the client-side checks that
/// keep editing affordances in step with what the server allows
/// (docs/api/teams-permissions.md).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/breakpoints.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../members/members_providers.dart';
import 'board_controller.dart';

/// Why the caller may not edit [column] on [item], in their language.
String boardEditRefusal(AppLocalizations l10n, BoardDetail board, BoardItem item, BoardColumn column) {
  if (!board.canEdit) return board.permissionMode == 'view_only' ? l10n.errBoardViewOnly(l10n.term.board.one, l10n.term.board.oneCap) : l10n.errBoardViewer(l10n.term.board.one, l10n.term.board.oneCap);
  if (!board.canEditItem(item)) return l10n.errBoardAssignedRowsOnly;
  if (!column.canEdit) return l10n.errColumnEditRestricted;
  return l10n.cellReadOnly(column.title);
}

String permissionModeLabel(AppLocalizations l10n, String mode) => switch (mode) {
      'edit_content' => l10n.permModeEditContent,
      'edit_assigned_rows' => l10n.permModeAssigned,
      'view_only' => l10n.permModeViewOnly,
      _ => l10n.permModeEditEverything,
    };

String permissionModeBody(AppLocalizations l10n, String mode) => switch (mode) {
      'edit_content' => l10n.permModeEditContentBody(l10n.term.item.many, l10n.term.item.manyCap, l10n.term.group.many, l10n.term.group.manyCap, l10n.term.board.one, l10n.term.board.oneCap),
      'edit_assigned_rows' => l10n.permModeAssignedBody,
      'view_only' => l10n.permModeViewOnlyBody(l10n.term.update.many, l10n.term.update.manyCap),
      _ => l10n.permModeEditEverythingBody(l10n.term.item.many, l10n.term.item.manyCap, l10n.term.group.many, l10n.term.group.manyCap, l10n.term.board.one, l10n.term.board.oneCap),
    };

IconData permissionModeIcon(String mode) => switch (mode) {
      'edit_content' => Icons.edit_note_rounded,
      'edit_assigned_rows' => Icons.assignment_ind_outlined,
      'view_only' => Icons.visibility_outlined,
      _ => Icons.edit_rounded,
    };

/// A one-line notice for members restricted by the board's mode, or null
/// (owners/admins, or nothing restricted).
String? boardPermissionNotice(AppLocalizations l10n, BoardDetail board) {
  if (board.canManage) return null;
  if (board.permissionMode == 'view_only' && !board.canEdit) return l10n.permBannerViewOnly(l10n.term.board.one, l10n.term.board.oneCap);
  if (!board.canEdit) return null; // a viewer: nothing about the mode applies
  if (board.permissionMode == 'edit_assigned_rows' && !board.canEditAllItems) return l10n.permBannerAssigned;
  if (board.permissionMode == 'edit_content' && !board.canEditStructure) return l10n.permBannerContent(l10n.term.item.many, l10n.term.item.manyCap, l10n.term.group.many, l10n.term.group.manyCap);
  return null;
}

/// The restriction notice shown above the board, or nothing.
class BoardPermissionBanner extends StatelessWidget {
  const BoardPermissionBanner({super.key, required this.board});

  final BoardDetail board;

  @override
  Widget build(BuildContext context) {
    final notice = boardPermissionNotice(context.l10n, board);
    if (notice == null) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('board-permission-banner'),
      width: double.infinity,
      color: DfColors.accentAmber.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
      child: Row(children: [
        Icon(permissionModeIcon(board.permissionMode), size: 16, color: DfColors.textSecondary),
        const SizedBox(width: DfSpacing.xs),
        Expanded(child: Text(notice, style: Theme.of(context).textTheme.bodySmall)),
      ]),
    );
  }
}

/// A sheet on phones, a centered dialog on wide windows.
Future<T?> _showAdaptive<T>(BuildContext context, WidgetBuilder builder) {
  if (DfWindowSize.of(context).isExpanded) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85),
          child: builder(dialogContext),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.9),
      child: builder(sheetContext),
    ),
  );
}

// ------------------------------------------------------- board permission mode

/// Board settings → permission mode (owners and admins).
Future<void> showBoardPermissionsSheet(BuildContext context, {required BoardDetail board}) =>
    _showAdaptive<void>(context, (_) => BoardPermissionsSheet(board: board));

class BoardPermissionsSheet extends ConsumerStatefulWidget {
  const BoardPermissionsSheet({super.key, required this.board});

  final BoardDetail board;

  @override
  ConsumerState<BoardPermissionsSheet> createState() => _BoardPermissionsSheetState();
}

class _BoardPermissionsSheetState extends ConsumerState<BoardPermissionsSheet> {
  late String _mode = widget.board.permissionMode;
  late String? _assignedColumnId = widget.board.access.assignedColumnId;
  bool _saving = false;
  String? _error;

  List<BoardColumn> get _peopleColumns => widget.board.itemColumns.where((c) => c.type == 'people').toList();

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(boardRepositoryProvider).setPermissionMode(
            widget.board.id,
            _mode,
            assignedColumnId: _mode == 'edit_assigned_rows' ? _assignedColumnId : null,
          );
      ref.invalidate(boardControllerProvider(widget.board.id));
      if (!mounted) return;
      Navigator.of(context).pop();
      showDfToast(context, context.l10n.permSaved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e, columns: widget.board.columns));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final people = _peopleColumns;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xxs),
        child: Text(l10n.permTitle(context.term.board.one, context.term.board.oneCap), style: text.titleLarge),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: Text(l10n.permIntro, style: text.bodySmall),
      ),
      Flexible(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(DfSpacing.xs), children: [
          RadioGroup<String>(
            groupValue: _mode,
            onChanged: (mode) => setState(() => _mode = mode ?? _mode),
            child: Column(children: [
              for (final mode in boardPermissionModes)
                RadioListTile<String>(
                  key: ValueKey('perm-mode-$mode'),
                  value: mode,
                  secondary: Icon(permissionModeIcon(mode), color: DfColors.primary),
                  title: Text(permissionModeLabel(l10n, mode)),
                  subtitle: Text(permissionModeBody(l10n, mode)),
                ),
            ]),
          ),
          if (_mode == 'edit_assigned_rows')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
              child: people.isEmpty
                  ? Text(l10n.permAssignedNoPeople, style: text.bodySmall?.copyWith(color: DfColors.danger))
                  : DropdownButtonFormField<String?>(
                      key: const ValueKey('perm-assigned-column'),
                      initialValue: people.any((c) => c.id == _assignedColumnId) ? _assignedColumnId : null,
                      decoration: InputDecoration(labelText: l10n.permAssignedColumn),
                      items: [
                        DropdownMenuItem<String?>(value: null, child: Text(l10n.permAssignedAnyPeople)),
                        for (final c in people) DropdownMenuItem<String?>(value: c.id, child: Text(c.title)),
                      ],
                      onChanged: (id) => setState(() => _assignedColumnId = id),
                    ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
              child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(DfSpacing.md),
        child: DfButton(
          key: const ValueKey('perm-save'),
          label: l10n.commonSave,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------- column permissions

/// Column ⋮ → Column permissions: restrict editing and/or viewing to people and teams.
Future<void> showColumnPermissionsSheet(BuildContext context, {required BoardDetail board, required BoardColumn column}) =>
    _showAdaptive<void>(context, (_) => ColumnPermissionsSheet(board: board, column: column));

/// `{userIds, teamIds}` of one permission side, or null (everyone).
class _Audience {
  _Audience.from(Object? raw)
      : restricted = raw is Map,
        userIds = {for (final id in (raw is Map ? raw['userIds'] as List<dynamic>? ?? const [] : const [])) '$id'},
        teamIds = {for (final id in (raw is Map ? raw['teamIds'] as List<dynamic>? ?? const [] : const [])) '$id'};

  bool restricted;
  final Set<String> userIds;
  final Set<String> teamIds;

  bool get empty => userIds.isEmpty && teamIds.isEmpty;

  Map<String, dynamic>? toJson() =>
      restricted ? {'userIds': userIds.toList(), 'teamIds': teamIds.toList()} : null;
}

class ColumnPermissionsSheet extends ConsumerStatefulWidget {
  const ColumnPermissionsSheet({super.key, required this.board, required this.column});

  final BoardDetail board;
  final BoardColumn column;

  @override
  ConsumerState<ColumnPermissionsSheet> createState() => _ColumnPermissionsSheetState();
}

class _ColumnPermissionsSheetState extends ConsumerState<ColumnPermissionsSheet> {
  late final _edit = _Audience.from(widget.column.permissions?['edit']);
  late final _view = _Audience.from(widget.column.permissions?['view']);
  late final Future<List<({String id, String name, String? color, int memberCount})>> _teams =
      ref.read(boardRepositoryProvider).accountTeams().catchError((Object _) => <({String id, String name, String? color, int memberCount})>[]);
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final l10n = context.l10n;
    if ((_edit.restricted && _edit.empty) || (_view.restricted && _view.empty)) {
      setState(() => _error = l10n.permPickSomeone);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final edit = _edit.toJson();
    final view = _view.toJson();
    try {
      await ref
          .read(boardRepositoryProvider)
          .setColumnPermissions(widget.column.id, edit == null && view == null ? null : {'edit': edit, 'view': view});
      ref.invalidate(boardControllerProvider(widget.board.id));
      if (!mounted) return;
      Navigator.of(context).pop();
      showDfToast(context, l10n.permColumnSaved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e, columns: widget.board.columns));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final members = ref.watch(assignableMembersProvider).valueOrNull ?? widget.board.members;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xxs),
        child: Text(l10n.permColumnTitle(widget.column.title), style: text.titleLarge),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: Text(l10n.permColumnHint(context.term.board.one, context.term.board.oneCap), style: text.bodySmall),
      ),
      Flexible(
        child: FutureBuilder(
          future: _teams,
          builder: (context, snapshot) {
            final teams = snapshot.data ?? const [];
            return ListView(shrinkWrap: true, padding: const EdgeInsets.all(DfSpacing.xs), children: [
              _AudienceSection(
                key: const ValueKey('perm-edit'),
                title: l10n.permColumnEdit,
                audience: _edit,
                members: members,
                teams: teams,
                onChanged: () => setState(() {}),
              ),
              const Divider(),
              _AudienceSection(
                key: const ValueKey('perm-view'),
                title: l10n.permColumnView,
                hint: l10n.permColumnViewHint(context.term.board.one, context.term.board.oneCap),
                audience: _view,
                members: members,
                teams: teams,
                onChanged: () => setState(() {}),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
                  child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
                ),
            ]);
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(DfSpacing.md),
        child: DfButton(
          key: const ValueKey('perm-column-save'),
          label: l10n.commonSave,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
    ]);
  }
}

class _AudienceSection extends StatelessWidget {
  const _AudienceSection({
    super.key,
    required this.title,
    required this.audience,
    required this.members,
    required this.teams,
    required this.onChanged,
    this.hint,
  });

  final String title;
  final String? hint;
  final _Audience audience;
  final List<BoardMember> members;
  final List<({String id, String name, String? color, int memberCount})> teams;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    void toggle(Set<String> set, String id, bool? on) {
      on == true ? set.add(id) : set.remove(id);
      onChanged();
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.sm, DfSpacing.xs, DfSpacing.sm, 0),
        child: Text(title, style: text.titleSmall),
      ),
      if (hint != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm),
          child: Text(hint!, style: text.labelSmall),
        ),
      RadioGroup<bool>(
        groupValue: audience.restricted,
        onChanged: (v) {
          audience.restricted = v ?? false;
          onChanged();
        },
        child: Column(children: [
          RadioListTile<bool>(value: false, dense: true, title: Text(l10n.permEveryone(context.term.board.one, context.term.board.oneCap))),
          RadioListTile<bool>(value: true, dense: true, title: Text(l10n.permOnlySelected)),
        ]),
      ),
      if (audience.restricted) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
          child: Text(l10n.permTeams, style: text.labelMedium),
        ),
        if (teams.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
            child: Text(l10n.permNoTeams, style: text.bodySmall),
          ),
        for (final team in teams)
          CheckboxListTile(
            dense: true,
            value: audience.teamIds.contains(team.id),
            onChanged: (on) => toggle(audience.teamIds, team.id, on),
            secondary: TeamBadge(color: team.color),
            title: Text(team.name),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
          child: Text(l10n.permPeople, style: text.labelMedium),
        ),
        for (final member in members)
          CheckboxListTile(
            dense: true,
            value: audience.userIds.contains(member.userId),
            onChanged: (on) => toggle(audience.userIds, member.userId, on),
            secondary: DfAvatar(name: member.fullName, seed: member.userId, imageUrl: member.avatarUrl, size: 28),
            title: Text(member.fullName),
          ),
      ],
    ]);
  }
}

/// A team's round glyph in its colour.
class TeamBadge extends StatelessWidget {
  const TeamBadge({super.key, this.color, this.size = 32});

  final String? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = DfColors.token(color ?? 'indigo');
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: tone.withValues(alpha: 0.18),
      child: Icon(Icons.groups_2_rounded, size: size * 0.55, color: tone),
    );
  }
}
