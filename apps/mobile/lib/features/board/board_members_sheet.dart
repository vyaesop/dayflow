import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_misc.dart';
import '../members/members_providers.dart';
import 'board_controller.dart';
import 'board_permissions.dart' show TeamBadge;

List<({String key, String label, String description})> _boardRoles(AppLocalizations l10n) => [
      (key: 'owner', label: l10n.boardRoleOwner, description: l10n.boardRoleOwnerDescription(l10n.term.board.one, l10n.term.board.oneCap)),
      (key: 'member', label: l10n.boardRoleMember, description: l10n.boardRoleMemberDescription(l10n.term.board.one, l10n.term.board.oneCap)),
      (key: 'viewer', label: l10n.boardRoleViewer, description: l10n.boardRoleViewerDescription(l10n.term.board.one, l10n.term.board.oneCap)),
    ];

/// Board members sheet, monday-style: owners (crowned) and subscribers with a
/// role each. Owners and account admins invite teammates, change roles, and
/// remove people; anyone can leave.
Future<void> showBoardMembersSheet(BuildContext context, WidgetRef ref, {required String boardId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (draggableContext, scrollController) =>
          _BoardMembersSheet(boardId: boardId, scrollController: scrollController),
    ),
  );
}

class _BoardMembersSheet extends ConsumerStatefulWidget {
  const _BoardMembersSheet({required this.boardId, required this.scrollController});

  final String boardId;
  final ScrollController scrollController;

  @override
  ConsumerState<_BoardMembersSheet> createState() => _BoardMembersSheetState();
}

class _BoardMembersSheetState extends ConsumerState<_BoardMembersSheet> {
  BoardMemberList? _list;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await ref.read(boardRepositoryProvider).boardMembers(widget.boardId);
      if (mounted) setState(() => _list = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _run(Future<BoardMemberList> Function() op, {String? leftBoard}) async {
    setState(() => _busy = true);
    try {
      final list = await op();
      if (!mounted) return;
      if (leftBoard != null) {
        Navigator.pop(context);
        showDfToast(context, leftBoard);
        return;
      }
      setState(() => _list = list);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addMember() async {
    final list = _list;
    if (list == null) return;
    final directory = await ref.read(memberDirectoryProvider.future);
    if (!mounted) return;
    final onBoard = list.members.map((m) => m.userId).toSet();
    final candidates = directory.members.where((m) => !onBoard.contains(m.userId)).toList();

    if (candidates.isEmpty) {
      showDfToast(context, context.l10n.boardMembersEveryoneAdded(context.term.board.one, context.term.board.oneCap));
      return;
    }

    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (pickerContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(pickerContext.l10n.boardMembersAddToBoard(pickerContext.term.board.one, pickerContext.term.board.oneCap), style: Theme.of(pickerContext).textTheme.titleMedium),
          ),
          for (final member in candidates)
            ListTile(
              leading: DfAvatar(name: member.fullName, seed: member.userId, imageUrl: member.avatarUrl, size: 36),
              title: Text(member.fullName),
              subtitle: Text(member.email),
              onTap: () => Navigator.pop(pickerContext, member.userId),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    await _run(() => ref
        .read(boardRepositoryProvider)
        .addBoardMember(boardId: widget.boardId, userId: picked));
  }

  Future<void> _editMember(BoardMemberEntry member) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (menuContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(member.fullName, style: Theme.of(menuContext).textTheme.titleMedium),
          ),
          for (final role in _boardRoles(l10n))
            ListTile(
              leading: Icon(
                role.key == 'owner' ? Icons.workspace_premium_rounded : Icons.person_outline_rounded,
                size: 20,
                color: role.key == 'owner' && !member.canBeOwner ? DfColors.textTertiary : DfColors.primary,
              ),
              title: Text(role.label),
              subtitle: Text(
                role.key == 'owner' && !member.canBeOwner
                    ? l10n.boardMembersCannotOwn(context.term.board.many, context.term.board.manyCap)
                    : role.description,
              ),
              trailing: member.role == role.key
                  ? const Icon(Icons.check_rounded, color: DfColors.primary)
                  : null,
              enabled: role.key != 'owner' || member.canBeOwner,
              onTap: () => Navigator.pop(menuContext, role.key),
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.person_remove_outlined, size: 20, color: DfColors.danger),
            title: Text(
              member.isYou ? l10n.boardMembersLeave(context.term.board.one, context.term.board.oneCap) : l10n.boardMembersRemove(context.term.board.one, context.term.board.oneCap),
              style: const TextStyle(color: DfColors.danger),
            ),
            onTap: () => Navigator.pop(menuContext, 'remove'),
          ),
        ]),
      ),
    );
    if (action == null || action == member.role) return;

    if (action == 'remove') {
      await _run(
        () => ref
            .read(boardRepositoryProvider)
            .removeBoardMember(boardId: widget.boardId, userId: member.userId),
        leftBoard: member.isYou ? l10n.boardMembersYouLeft(l10n.term.board.one, l10n.term.board.oneCap) : null,
      );
    } else {
      await _run(() => ref
          .read(boardRepositoryProvider)
          .changeBoardMemberRole(boardId: widget.boardId, userId: member.userId, role: action));
    }
  }

  /// Picks a role for a team (or, with [allowRemove], removal).
  Future<String?> _pickTeamRole(String title, {String? current, bool allowRemove = false}) {
    final l10n = context.l10n;
    return showModalBottomSheet<String>(
      context: context,
      builder: (menuContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xxs),
            child: Text(title, style: Theme.of(menuContext).textTheme.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
            child: Text(l10n.boardTeamsRoleHint, style: Theme.of(menuContext).textTheme.labelSmall),
          ),
          for (final role in _boardRoles(l10n))
            ListTile(
              key: ValueKey('team-role-${role.key}'),
              leading: Icon(
                role.key == 'owner' ? Icons.workspace_premium_rounded : Icons.person_outline_rounded,
                size: 20,
                color: DfColors.primary,
              ),
              title: Text(role.label),
              subtitle: Text(role.description),
              trailing: current == role.key ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
              onTap: () => Navigator.pop(menuContext, role.key),
            ),
          if (allowRemove) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.group_remove_outlined, size: 20, color: DfColors.danger),
              title: Text(l10n.boardTeamsRemove, style: const TextStyle(color: DfColors.danger)),
              onTap: () => Navigator.pop(menuContext, 'remove'),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _addTeam() async {
    final list = _list;
    if (list == null) return;
    final repo = ref.read(boardRepositoryProvider);
    final List<({String id, String name, String? color, int memberCount})> all;
    try {
      all = await repo.accountTeams();
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
      return;
    }
    if (!mounted) return;
    final onBoard = list.teams.map((t) => t.teamId).toSet();
    final candidates = all.where((t) => !onBoard.contains(t.id)).toList();
    if (candidates.isEmpty) {
      showDfToast(context, all.isEmpty ? context.l10n.permNoTeams : context.l10n.boardTeamsAllAdded(context.term.board.one, context.term.board.oneCap));
      return;
    }
    final picked = await showModalBottomSheet<({String id, String name, String? color, int memberCount})>(
      context: context,
      builder: (pickerContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(pickerContext.l10n.boardTeamsAddTitle(pickerContext.term.board.one, pickerContext.term.board.oneCap), style: Theme.of(pickerContext).textTheme.titleMedium),
          ),
          for (final team in candidates)
            ListTile(
              key: ValueKey('add-team-${team.id}'),
              leading: TeamBadge(color: team.color, size: 36),
              title: Text(team.name),
              subtitle: Text(pickerContext.l10n.admTeamMemberCount(team.memberCount)),
              onTap: () => Navigator.pop(pickerContext, team),
            ),
        ]),
      ),
    );
    if (picked == null || !mounted) return;
    final role = await _pickTeamRole(picked.name, current: 'member');
    if (role == null) return;
    await _run(() => repo.addBoardTeam(boardId: widget.boardId, teamId: picked.id, role: role));
  }

  Future<void> _editTeam(BoardTeam team) async {
    final action = await _pickTeamRole(team.name, current: team.role, allowRemove: true);
    if (action == null || action == team.role) return;
    final repo = ref.read(boardRepositoryProvider);
    await _run(() => action == 'remove'
        ? repo.removeBoardTeam(boardId: widget.boardId, teamId: team.teamId)
        : repo.changeBoardTeamRole(boardId: widget.boardId, teamId: team.teamId, role: action));
  }

  Widget _rolePill(String role) {
    final l10n = context.l10n;
    return DfStatusPill(
      label: switch (role) {
        'owner' => l10n.boardRolePillOwner,
        'member' => l10n.boardRolePillMember,
        'viewer' => l10n.boardRolePillViewer,
        final role => role,
      },
      colorToken: switch (role) {
        'owner' => 'amber',
        'viewer' => 'grey',
        _ => 'blue',
      },
      width: 76,
      height: 22,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final list = _list;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
        child: Row(children: [
          Expanded(child: Text(l10n.boardMembersTitle(context.term.board.one, context.term.board.oneCap), style: text.titleLarge)),
          if (_busy)
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          else if (list?.canManage ?? false) ...[
            IconButton(
              key: const ValueKey('board-add-team'),
              icon: const Icon(Icons.group_add_outlined, color: DfColors.primary),
              tooltip: l10n.boardTeamsAdd,
              onPressed: _addTeam,
            ),
            IconButton(
              icon: const Icon(Icons.person_add_alt_rounded, color: DfColors.primary),
              tooltip: l10n.boardMembersAddSomeone,
              onPressed: _addMember,
            ),
          ],
        ]),
      ),
      if (list != null && !list.canManage)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(l10n.boardMembersManageHint(context.term.board.one, context.term.board.oneCap), style: text.labelSmall),
          ),
        ),
      Expanded(
        child: _error != null
            ? Center(child: Text(_error!, style: text.bodySmall))
            : list == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    controller: widget.scrollController,
                    padding: const EdgeInsets.all(DfSpacing.xs),
                    children: [
                      for (final member in list.members)
                        ListTile(
                          leading: DfAvatar(
                            name: member.fullName,
                            seed: member.userId,
                            imageUrl: member.avatarUrl,
                            size: 40,
                          ),
                          title: Row(children: [
                            Flexible(
                              child: Text(
                                member.isYou ? l10n.boardMembersYou(member.fullName) : member.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (member.role == 'owner') ...[
                              const SizedBox(width: DfSpacing.xxs),
                              const Icon(Icons.workspace_premium_rounded,
                                  size: 16, color: DfColors.accentAmber),
                            ],
                          ]),
                          subtitle: Text(member.email),
                          trailing: _rolePill(member.role),
                          onTap: (list.canManage || member.isYou) && !_busy
                              ? () => _editMember(member)
                              : null,
                        ),
                      if (list.teams.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(DfSpacing.sm, DfSpacing.md, DfSpacing.sm, DfSpacing.xxs),
                          child: Text(l10n.boardTeamsTitle, style: text.labelMedium),
                        ),
                        for (final team in list.teams)
                          ListTile(
                            key: ValueKey('board-team-${team.teamId}'),
                            leading: TeamBadge(color: team.color, size: 40),
                            title: Text(team.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(team.isMine
                                ? '${l10n.admTeamMemberCount(team.memberCount)} · ${l10n.boardTeamsYours}'
                                : l10n.admTeamMemberCount(team.memberCount)),
                            trailing: _rolePill(team.role),
                            onTap: list.canManage && !_busy ? () => _editTeam(team) : null,
                          ),
                      ],
                    ],
                  ),
      ),
    ]);
  }
}
