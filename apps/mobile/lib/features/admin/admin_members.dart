import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../members/members_providers.dart';
import '../members/members_screen.dart';
import 'admin_api.dart';
import 'admin_common.dart';

final adminDirectoryProvider = FutureProvider.autoDispose<AdminDirectory>((ref) => ref.watch(adminApiProvider).directory());
final adminTeamsProvider = FutureProvider.autoDispose<List<TeamSummary>>((ref) => ref.watch(adminApiProvider).teams());
final adminTeamProvider = FutureProvider.autoDispose.family<TeamDetail, String>((ref, id) => ref.watch(adminApiProvider).team(id));

enum _StatusFilter { all, active, deactivated }

enum _MemberAction { role, deactivate, reactivate, revokeSessions, remove }

// ==================================================================== members

/// Members with role, status, last activity and 2FA; invite, change role,
/// deactivate/reactivate, remove and sign out everywhere.
class AdminMembersSection extends ConsumerStatefulWidget {
  const AdminMembersSection({super.key});

  @override
  ConsumerState<AdminMembersSection> createState() => _AdminMembersSectionState();
}

class _AdminMembersSectionState extends ConsumerState<AdminMembersSection> {
  String _query = '';
  _StatusFilter _filter = _StatusFilter.all;

  Future<void> _invite() async {
    await showMemberInviteSheet(context);
    ref.invalidate(adminDirectoryProvider);
    ref.invalidate(memberDirectoryProvider);
  }

  Future<void> _act(AdminMember member, _MemberAction action) async {
    final api = ref.read(adminApiProvider);
    final l10n = context.l10n;
    try {
      switch (action) {
        case _MemberAction.role:
          final role = await pickMemberRole(
            context,
            AccountMember(
              userId: member.userId,
              fullName: member.fullName,
              email: member.email,
              role: member.role,
              status: member.status,
              isYou: member.isYou,
            ),
          );
          if (role == null) return;
          await api.changeRole(member.userId, role);
          if (mounted) showDfToast(context, l10n.membersRoleChanged(member.fullName, memberRoleLabel(l10n, role)));
        case _MemberAction.deactivate:
          if (!await confirmAdmin(context, title: l10n.membersDeactivateTitle(member.fullName), body: l10n.membersDeactivateBody(context.term.item.many, context.term.item.manyCap, context.term.update.many, context.term.update.manyCap), action: l10n.membersDeactivate)) {
            return;
          }
          await api.deactivate(member.userId);
          if (mounted) showDfToast(context, l10n.membersDeactivated(member.fullName));
        case _MemberAction.reactivate:
          await api.reactivate(member.userId);
          if (mounted) showDfToast(context, l10n.membersReactivated(member.fullName));
        case _MemberAction.revokeSessions:
          if (!await confirmAdmin(context,
              title: l10n.admRevokeSessionsTitle(member.fullName), body: l10n.admRevokeSessionsBody, action: l10n.admRevokeSessions)) {
            return;
          }
          final n = await api.revokeMemberSessions(member.userId);
          if (mounted) showDfToast(context, l10n.admSessionsRevoked(n));
        case _MemberAction.remove:
          if (!await confirmAdmin(context, title: l10n.membersRemoveTitle(member.fullName), body: l10n.membersRemoveBody(context.term.item.many, context.term.item.manyCap, context.term.update.many, context.term.update.manyCap), action: l10n.commonRemove)) {
            return;
          }
          await api.removeMember(member.userId);
          if (mounted) showDfToast(context, l10n.membersRemoved(member.fullName));
      }
    } catch (e) {
      if (mounted) showAdminError(context, e);
    }
    ref.invalidate(adminDirectoryProvider);
    ref.invalidate(memberDirectoryProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final directory = ref.watch(adminDirectoryProvider);
    return adminAsync(context, directory, retry: () => ref.invalidate(adminDirectoryProvider), data: (dir) {
      final q = _query.trim().toLowerCase();
      final members = dir.members.where((m) {
        if (_filter == _StatusFilter.active && !m.active) return false;
        if (_filter == _StatusFilter.deactivated && m.active) return false;
        return q.isEmpty || m.fullName.toLowerCase().contains(q) || m.email.toLowerCase().contains(q);
      }).toList();
      final deactivated = dir.members.where((m) => !m.active).length;
      return RefreshIndicator(
        onRefresh: () async => ref.invalidate(adminDirectoryProvider),
        child: ListView(
          key: const ValueKey('admin-members'),
          padding: const EdgeInsets.all(DfSpacing.md),
          children: [
            Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(
                width: 260,
                child: TextField(
                  key: const ValueKey('admin-members-search'),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: l10n.admSearchMembers, isDense: true),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SegmentedButton<_StatusFilter>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: _StatusFilter.all, label: Text(l10n.admFilterAll)),
                  ButtonSegment(value: _StatusFilter.active, label: Text(l10n.admFilterActive)),
                  ButtonSegment(value: _StatusFilter.deactivated, label: Text(l10n.admFilterDeactivated(deactivated))),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
              DfButton(
                key: const ValueKey('admin-invite'),
                label: l10n.membersInvite,
                expand: false,
                height: 40,
                icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                onPressed: _invite,
              ),
            ]),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.membersCount(members.length), style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            for (final m in members) _AdminMemberTile(member: m, onAction: (a) => _act(m, a)),
            if (dir.invitations.isNotEmpty) ...[
              const SizedBox(height: DfSpacing.md),
              Text(l10n.membersPendingInvitations, style: text.labelMedium),
              const SizedBox(height: DfSpacing.xs),
              for (final invite in dir.invitations)
                DfCard(
                  padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: DfSpacing.xs),
                  child: Row(children: [
                    const Icon(Icons.mail_outline_rounded, color: DfColors.textSecondary, size: 20),
                    const SizedBox(width: DfSpacing.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(invite.email, style: text.titleSmall, overflow: TextOverflow.ellipsis),
                        Text(l10n.membersInvitedAs(memberRoleLabel(l10n, invite.role)), style: text.bodySmall),
                      ]),
                    ),
                    IconButton(
                      tooltip: l10n.membersRevoke,
                      icon: const Icon(Icons.close_rounded, color: DfColors.danger, size: 18),
                      onPressed: () async {
                        try {
                          await ref.read(adminApiProvider).revokeInvite(invite.id);
                        } catch (e) {
                          if (context.mounted) showAdminError(context, e);
                        }
                        ref.invalidate(adminDirectoryProvider);
                      },
                    ),
                  ]),
                ),
            ],
          ],
        ),
      );
    });
  }
}

class _AdminMemberTile extends StatelessWidget {
  const _AdminMemberTile({required this.member, required this.onAction});

  final AdminMember member;
  final ValueChanged<_MemberAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final lastActive = member.lastActiveAt == null ? l10n.admNeverActive : DfFormat.relative(context, member.lastActiveAt!);
    return Padding(
      key: ValueKey('admin-member-${member.userId}'),
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.all(DfSpacing.sm),
        child: Row(children: [
          Opacity(
            opacity: member.active ? 1 : 0.5,
            child: DfAvatar(name: member.fullName, seed: member.userId, imageUrl: member.avatarUrl, size: 36),
          ),
          const SizedBox(width: DfSpacing.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.isYou ? '${member.fullName} ${l10n.membersYouSuffix}' : member.fullName,
                  style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(member.email, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: DfSpacing.xxs),
              Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                AdminBadge(label: memberRoleLabel(l10n, member.role), color: member.role == 'admin' ? DfColors.primary : DfColors.accentBlue),
                AdminBadge(
                  label: member.active ? l10n.admStatusActive : l10n.membersDeactivatedBadge,
                  color: member.active ? DfColors.success : DfColors.textSecondary,
                ),
                if (member.twoFactor) AdminBadge(label: l10n.adm2faOn, color: DfColors.accentTeal),
                Text(l10n.admLastActive(lastActive), style: text.labelSmall),
              ]),
            ]),
          ),
          if (!member.isYou)
            PopupMenuButton<_MemberAction>(
              key: ValueKey('admin-member-menu-${member.userId}'),
              tooltip: l10n.membersOptions,
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onSelected: onAction,
              itemBuilder: (context) => [
                PopupMenuItem(value: _MemberAction.role, child: Text(l10n.membersChangeRole)),
                if (member.active)
                  PopupMenuItem(value: _MemberAction.deactivate, child: Text(l10n.membersDeactivate))
                else
                  PopupMenuItem(value: _MemberAction.reactivate, child: Text(l10n.membersReactivate)),
                PopupMenuItem(
                  key: ValueKey('admin-revoke-sessions-${member.userId}'),
                  value: _MemberAction.revokeSessions,
                  child: Text(l10n.admRevokeSessions),
                ),
                PopupMenuItem(
                  value: _MemberAction.remove,
                  child: Text(l10n.membersRemoveFromAccount, style: const TextStyle(color: DfColors.danger)),
                ),
              ],
            ),
        ]),
      ),
    );
  }
}

// ====================================================================== teams

/// Teams: create, rename, delete, members and owners.
class AdminTeamsSection extends ConsumerWidget {
  const AdminTeamsSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final name = TextEditingController();
    final description = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.admTeamCreate),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            DfTextField(key: const ValueKey('team-name'), controller: name, label: l10n.admTeamName, autofocus: true),
            const SizedBox(height: DfSpacing.sm),
            DfTextField(controller: description, label: l10n.admTeamDescription),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(key: const ValueKey('team-create-save'), onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.admCreate)),
        ],
      ),
    );
    // Not disposed here: the dialog may still be animating out with them.
    final teamName = name.text.trim();
    final desc = description.text.trim();
    if (ok != true || teamName.isEmpty) return;
    try {
      await ref.read(adminApiProvider).createTeam(name: teamName, description: desc);
      if (context.mounted) showDfToast(context, l10n.admTeamCreated(teamName));
    } catch (e) {
      if (context.mounted) showAdminError(context, e);
    }
    ref.invalidate(adminTeamsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final teams = ref.watch(adminTeamsProvider);
    return adminAsync(context, teams, retry: () => ref.invalidate(adminTeamsProvider), data: (list) {
      return ListView(
        key: const ValueKey('admin-teams'),
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DfButton(
              key: const ValueKey('admin-team-create'),
              label: l10n.admTeamCreate,
              expand: false,
              height: 40,
              icon: const Icon(Icons.group_add_outlined, size: 18),
              onPressed: () => _create(context, ref),
            ),
          ),
          const SizedBox(height: DfSpacing.sm),
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(l10n.admTeamsEmpty, textAlign: TextAlign.center)),
          for (final team in list)
            Padding(
              padding: const EdgeInsets.only(bottom: DfSpacing.xs),
              child: DfCard(
                key: ValueKey('admin-team-${team.id}'),
                padding: EdgeInsets.zero,
                onTap: () => showDialog<void>(context: context, builder: (_) => _TeamDialog(teamId: team.id)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: DfColors.token(team.color ?? 'indigo').withValues(alpha: 0.18),
                    child: Icon(Icons.groups_2_rounded, color: DfColors.token(team.color ?? 'indigo')),
                  ),
                  title: Text(team.name),
                  subtitle: Text(l10n.admTeamMemberCount(team.memberCount)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _TeamDialog extends ConsumerWidget {
  const _TeamDialog({required this.teamId});

  final String teamId;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(AdminApi api) action) async {
    try {
      await action(ref.read(adminApiProvider));
    } catch (e) {
      if (context.mounted) showAdminError(context, e);
    }
    ref.invalidate(adminTeamProvider(teamId));
    ref.invalidate(adminTeamsProvider);
  }

  Future<void> _addMembers(BuildContext context, WidgetRef ref, TeamDetail team) async {
    final dir = await ref.read(adminDirectoryProvider.future);
    if (!context.mounted) return;
    final existing = team.members.map((m) => m.userId).toSet();
    final candidates = dir.members.where((m) => m.active && !existing.contains(m.userId)).toList();
    final picked = await showDialog<Set<String>>(context: context, builder: (_) => _PickMembersDialog(candidates: candidates));
    if (picked == null || picked.isEmpty || !context.mounted) return;
    await _run(context, ref, (api) => api.addTeamMembers(teamId, picked.toList()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final detail = ref.watch(adminTeamProvider(teamId));
    return AlertDialog(
      key: const ValueKey('admin-team-dialog'),
      titlePadding: const EdgeInsets.fromLTRB(DfSpacing.lg, DfSpacing.lg, DfSpacing.sm, 0),
      title: Row(children: [
        Expanded(child: Text(detail.valueOrNull?.summary.name ?? l10n.admSectionTeams, style: text.titleMedium)),
        if (detail.valueOrNull != null) ...[
          IconButton(
            tooltip: l10n.admRename,
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () async {
              final controller = TextEditingController(text: detail.value!.summary.name);
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(l10n.admRename),
                  content: DfTextField(controller: controller, label: l10n.admTeamName, autofocus: true),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.commonCancel)),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.commonSave)),
                  ],
                ),
              );
              final name = controller.text.trim();
              if (ok == true && name.isNotEmpty && context.mounted) await _run(context, ref, (api) => api.renameTeam(teamId, name));
            },
          ),
          IconButton(
            tooltip: l10n.commonDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: DfColors.danger),
            onPressed: () async {
              final name = detail.value!.summary.name;
              if (!await confirmAdmin(context, title: l10n.admTeamDeleteTitle(name), body: l10n.admTeamDeleteBody(context.term.board.one, context.term.board.oneCap), action: l10n.commonDelete)) return;
              if (!context.mounted) return;
              await _run(context, ref, (api) => api.deleteTeam(teamId));
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ]),
      content: SizedBox(
        width: 480,
        child: adminAsync(context, detail, retry: () => ref.invalidate(adminTeamProvider(teamId)), data: (team) {
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if ((team.summary.description ?? '').isNotEmpty) Text(team.summary.description!, style: text.bodySmall),
            const SizedBox(height: DfSpacing.xs),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final m in team.members)
                  ListTile(
                    key: ValueKey('team-member-${m.userId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: DfAvatar(name: m.fullName, seed: m.userId, imageUrl: m.avatarUrl, size: 32),
                    title: Text(m.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(m.role == 'owner' ? l10n.admTeamOwner : l10n.admTeamMember),
                    trailing: PopupMenuButton<String>(
                      tooltip: l10n.membersOptions,
                      onSelected: (v) => v == 'remove'
                          ? _run(context, ref, (api) => api.removeTeamMember(teamId, m.userId))
                          : _run(context, ref, (api) => api.setTeamRole(teamId, m.userId, v)),
                      itemBuilder: (_) => [
                        if (m.role != 'owner') PopupMenuItem(value: 'owner', child: Text(l10n.admTeamMakeOwner)),
                        if (m.role == 'owner') PopupMenuItem(value: 'member', child: Text(l10n.admTeamMakeMember)),
                        PopupMenuItem(value: 'remove', child: Text(l10n.commonRemove, style: const TextStyle(color: DfColors.danger))),
                      ],
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: DfSpacing.xs),
            DfButton(
              key: const ValueKey('team-add-members'),
              label: l10n.admTeamAddMembers,
              variant: DfButtonVariant.tonal,
              icon: const Icon(Icons.person_add_alt_rounded, size: 18),
              onPressed: () => _addMembers(context, ref, team),
            ),
          ]);
        }),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonClose))],
    );
  }
}

class _PickMembersDialog extends StatefulWidget {
  const _PickMembersDialog({required this.candidates});

  final List<AdminMember> candidates;

  @override
  State<_PickMembersDialog> createState() => _PickMembersDialogState();
}

class _PickMembersDialogState extends State<_PickMembersDialog> {
  final _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.admTeamAddMembers),
      content: SizedBox(
        width: 400,
        child: widget.candidates.isEmpty
            ? Text(l10n.admNobodyToAdd)
            : ListView(shrinkWrap: true, children: [
                for (final m in widget.candidates)
                  CheckboxListTile(
                    key: ValueKey('pick-${m.userId}'),
                    value: _picked.contains(m.userId),
                    title: Text(m.fullName),
                    subtitle: Text(m.email),
                    onChanged: (v) => setState(() => v == true ? _picked.add(m.userId) : _picked.remove(m.userId)),
                  ),
              ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('pick-members-add'),
          onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked),
          child: Text(l10n.admAdd),
        ),
      ],
    );
  }
}
