/// Workspace management UI: create / settings / delete dialogs, the members
/// sheet, folder dialogs, the "move board" sheet and the menus that open them
/// from the sidebar and Home.
library;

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
import '../home/home_providers.dart';
import '../members/members_providers.dart';
import 'workspace_api.dart';

void _refresh(WidgetRef ref) {
  ref.invalidate(workspacesProvider);
  ref.invalidate(homeOverviewProvider);
}

void _toastError(BuildContext context, Object error) {
  if (context.mounted) showDfToast(context, context.apiErrorText(error), icon: Icons.error_outline_rounded);
}

/// Sheets are capped in width so they read well in a wide window.
Future<T?> _showSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85),
          child: builder(sheetContext),
        ),
      ),
    );

String workspaceRoleLabel(AppLocalizations l10n, String role) => role == 'owner' ? l10n.wsRoleOwner : l10n.wsRoleMember;

// ------------------------------------------------------- create / settings

typedef _WorkspaceForm = ({String name, String description, String kind});

class _WorkspaceFormDialog extends StatefulWidget {
  const _WorkspaceFormDialog({required this.title, required this.submitLabel, this.initial});

  final String title;
  final String submitLabel;
  final WorkspaceSummary? initial;

  @override
  State<_WorkspaceFormDialog> createState() => _WorkspaceFormDialogState();
}

class _WorkspaceFormDialogState extends State<_WorkspaceFormDialog> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _description = TextEditingController(text: widget.initial?.description ?? '');
  late String _kind = widget.initial?.kind ?? 'open';

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop<_WorkspaceForm>(context, (name: name, description: _description.text.trim(), kind: _kind));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final boards = context.term.board.many;
    Widget kindOption(String kind, String title, String blurb, IconData icon) => Semantics(
          inMutuallyExclusiveGroup: true,
          checked: _kind == kind,
          child: ListTile(
            key: ValueKey('ws-kind-$kind'),
            onTap: () => setState(() => _kind = kind),
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: DfColors.textSecondary),
            title: Text(title),
            subtitle: Text(blurb),
            trailing: Icon(
              _kind == kind ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              color: _kind == kind ? DfColors.primary : DfColors.textTertiary,
            ),
          ),
        );
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('ws-name-field'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.wsNameLabel),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: DfSpacing.sm),
            TextField(
              controller: _description,
              decoration: InputDecoration(labelText: l10n.wsDescriptionLabel),
              maxLines: 2,
              minLines: 1,
            ),
            const SizedBox(height: DfSpacing.sm),
            kindOption('open', l10n.wsKindOpen, l10n.wsKindOpenBlurb(boards), Icons.public_rounded),
            kindOption('closed', l10n.wsKindClosed, l10n.wsKindClosedBlurb(boards), Icons.lock_outline_rounded),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        ValueListenableBuilder(
          valueListenable: _name,
          builder: (context, value, _) => FilledButton(
            key: const ValueKey('ws-form-submit'),
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: Text(widget.submitLabel),
          ),
        ),
      ],
    );
  }
}

/// Creates a workspace (you become its owner).
Future<void> showCreateWorkspaceDialog(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final form = await showDialog<_WorkspaceForm>(
    context: context,
    builder: (_) => _WorkspaceFormDialog(title: l10n.wsCreateTitle(context.term.workspace.one), submitLabel: l10n.commonCreate),
  );
  if (form == null || !context.mounted) return;
  try {
    await ref.read(workspaceApiProvider).create(name: form.name, description: form.description, kind: form.kind);
    _refresh(ref);
  } catch (e) {
    if (context.mounted) _toastError(context, e);
  }
}

Future<void> showWorkspaceSettingsDialog(BuildContext context, WidgetRef ref, WorkspaceSummary workspace) async {
  final l10n = context.l10n;
  final form = await showDialog<_WorkspaceForm>(
    context: context,
    builder: (_) => _WorkspaceFormDialog(
      title: l10n.wsSettingsTitle(context.term.workspace.oneCap),
      submitLabel: l10n.commonSave,
      initial: workspace,
    ),
  );
  if (form == null || !context.mounted) return;
  try {
    await ref.read(workspaceApiProvider).update(
          workspace.id,
          name: form.name == workspace.name ? null : form.name,
          description: form.description == (workspace.description ?? '') ? null : form.description,
          kind: form.kind == workspace.kind ? null : form.kind,
        );
    _refresh(ref);
  } catch (e) {
    if (context.mounted) _toastError(context, e);
  }
}

// ------------------------------------------------------------------ delete

/// Confirms and deletes [workspace]. When it still holds boards (known from
/// the list, or from a 409 `workspace_not_empty`), asks where to move them.
Future<void> showDeleteWorkspaceDialog(BuildContext context, WidgetRef ref, WorkspaceSummary workspace) async {
  final all = await ref.read(workspacesProvider.future).catchError((Object _) => const <WorkspaceSummary>[]);
  if (!context.mounted) return;
  final deleted = await showDialog<bool>(
    context: context,
    builder: (_) => _DeleteWorkspaceDialog(
      workspace: workspace,
      targets: [for (final w in all) if (w.id != workspace.id && w.canAddBoards) w],
    ),
  );
  if (deleted != true || !context.mounted) return;
  _refresh(ref);
  showDfToast(context, context.l10n.wsDeleted(workspace.name), icon: Icons.delete_outline_rounded);
}

class _DeleteWorkspaceDialog extends ConsumerStatefulWidget {
  const _DeleteWorkspaceDialog({required this.workspace, required this.targets});

  final WorkspaceSummary workspace;
  final List<WorkspaceSummary> targets;

  @override
  ConsumerState<_DeleteWorkspaceDialog> createState() => _DeleteWorkspaceDialogState();
}

class _DeleteWorkspaceDialogState extends ConsumerState<_DeleteWorkspaceDialog> {
  late int _boardCount = widget.workspace.boards.length;
  String? _target;
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workspaceApiProvider).delete(widget.workspace.id, moveBoardsTo: _boardCount > 0 ? _target : null);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final ex = ApiException.from(e);
      setState(() {
        _busy = false;
        if (ex.code == 'workspace_not_empty') {
          // Boards this viewer could not see in the list still count.
          _boardCount = (ex.data?['boardCount'] as num?)?.toInt() ?? (_boardCount > 0 ? _boardCount : 1);
        } else {
          _error = context.apiErrorText(e);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final term = context.term;
    final text = Theme.of(context).textTheme;
    final needsTarget = _boardCount > 0;
    return AlertDialog(
      title: Text(l10n.wsDeleteTitle(widget.workspace.name)),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.wsDeleteBody(term.workspace.one), style: text.bodyMedium),
          if (needsTarget) ...[
            const SizedBox(height: DfSpacing.md),
            Text(
              l10n.wsDeleteHasBoards(_boardCount, term.board.many, term.board.one),
              key: const ValueKey('ws-delete-has-boards'),
              style: text.bodyMedium,
            ),
            const SizedBox(height: DfSpacing.xs),
            if (widget.targets.isEmpty)
              Text(l10n.wsDeleteNoTarget(term.workspace.one, term.board.many), style: text.bodySmall?.copyWith(color: DfColors.danger))
            else
              DropdownButtonFormField<String>(
                key: const ValueKey('ws-delete-target'),
                initialValue: _target,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.wsDeleteMoveTo(term.board.many)),
                items: [
                  for (final w in widget.targets)
                    DropdownMenuItem(value: w.id, child: Text(w.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _target = v),
              ),
          ],
          if (_error != null) ...[
            const SizedBox(height: DfSpacing.sm),
            Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('ws-delete-confirm'),
          onPressed: _busy || (needsTarget && _target == null) ? null : _delete,
          child: Text(l10n.commonDelete, style: TextStyle(color: _busy || (needsTarget && _target == null) ? null : DfColors.danger)),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- members

Future<void> showWorkspaceMembersSheet(BuildContext context, WorkspaceSummary workspace) =>
    _showSheet<void>(context, (_) => _WorkspaceMembersSheet(workspace: workspace));

class _WorkspaceMembersSheet extends ConsumerStatefulWidget {
  const _WorkspaceMembersSheet({required this.workspace});

  final WorkspaceSummary workspace;

  @override
  ConsumerState<_WorkspaceMembersSheet> createState() => _WorkspaceMembersSheetState();
}

class _WorkspaceMembersSheetState extends ConsumerState<_WorkspaceMembersSheet> {
  WorkspaceMemberList? _list;
  String? _error;

  WorkspaceApi get _api => ref.read(workspaceApiProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _api.members(widget.workspace.id);
      if (mounted) {
        setState(() {
          _list = list;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e));
    }
  }

  Future<void> _run(Future<void> Function() op, {bool closeAfter = false}) async {
    try {
      await op();
      _refresh(ref);
      if (closeAfter) {
        if (mounted) Navigator.pop(context);
        return;
      }
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e));
    }
  }

  Future<void> _add() async {
    final list = _list;
    if (list == null) return;
    final MemberDirectory directory;
    try {
      directory = await ref.read(memberDirectoryProvider.future);
    } catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e));
      return;
    }
    if (!mounted) return;
    final present = {for (final m in list.members) m.userId};
    final candidates = [
      for (final m in directory.members)
        if (!present.contains(m.userId) && m.status == 'active' && m.role != 'guest') m,
    ];
    if (candidates.isEmpty) {
      setState(() => _error = context.l10n.wsEveryoneAdded);
      return;
    }
    final picked = await showDialog<({List<String> userIds, String role})>(
      context: context,
      builder: (_) => _AddMembersDialog(candidates: candidates),
    );
    if (picked == null || picked.userIds.isEmpty) return;
    await _run(() => _api.addMembers(widget.workspace.id, picked.userIds, role: picked.role));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final term = context.term;
    final text = Theme.of(context).textTheme;
    final list = _list;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.xs, DfSpacing.xs),
          child: Row(children: [
            Expanded(child: Text(l10n.wsMembersTitle(widget.workspace.name), style: text.titleMedium)),
            if (list?.canManage ?? false)
              IconButton(
                key: const ValueKey('ws-members-add'),
                icon: const Icon(Icons.person_add_alt_rounded, color: DfColors.primary),
                tooltip: l10n.wsMembersAdd,
                onPressed: _add,
              ),
          ]),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
            child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
          ),
        if (list == null && _error == null)
          const Padding(padding: EdgeInsets.all(DfSpacing.lg), child: Center(child: CircularProgressIndicator()))
        else if (list != null && list.members.isEmpty)
          Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(l10n.wsMembersEmpty, style: text.bodySmall))
        else if (list != null)
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final m in list.members)
                ListTile(
                  key: ValueKey('ws-member-${m.userId}'),
                  leading: DfAvatar(name: m.fullName, seed: m.userId, imageUrl: m.avatarUrl, size: 36),
                  title: Text(m.isYou ? l10n.wsYouSuffix(m.fullName) : m.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(m.email, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(workspaceRoleLabel(l10n, m.role), style: text.labelMedium),
                    if (list.canManage || m.isYou)
                      PopupMenuButton<String>(
                        key: ValueKey('ws-member-menu-${m.userId}'),
                        tooltip: l10n.commonMore,
                        onSelected: (action) => switch (action) {
                          'owner' || 'member' => _run(() => _api.setMemberRole(widget.workspace.id, m.userId, action)),
                          _ => _run(() => _api.removeMember(widget.workspace.id, m.userId), closeAfter: m.isYou && !list.canManage),
                        },
                        itemBuilder: (_) => [
                          if (list.canManage && m.role != 'owner') PopupMenuItem(value: 'owner', child: Text(l10n.wsMakeOwner)),
                          if (list.canManage && m.role == 'owner') PopupMenuItem(value: 'member', child: Text(l10n.wsMakeMember)),
                          PopupMenuItem(
                            value: 'remove',
                            child: Text(
                              m.isYou ? l10n.wsLeave(term.workspace.one) : l10n.wsRemoveMember(term.workspace.one),
                              style: const TextStyle(color: DfColors.danger),
                            ),
                          ),
                        ],
                      ),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: DfSpacing.sm),
      ]),
    );
  }
}

class _AddMembersDialog extends StatefulWidget {
  const _AddMembersDialog({required this.candidates});

  final List<AccountMember> candidates;

  @override
  State<_AddMembersDialog> createState() => _AddMembersDialogState();
}

class _AddMembersDialogState extends State<_AddMembersDialog> {
  final _selected = <String>{};
  String _role = 'member';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.wsMembersAdd),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final m in widget.candidates)
                CheckboxListTile(
                  key: ValueKey('ws-add-${m.userId}'),
                  value: _selected.contains(m.userId),
                  onChanged: (v) => setState(() => v == true ? _selected.add(m.userId) : _selected.remove(m.userId)),
                  secondary: DfAvatar(name: m.fullName, seed: m.userId, imageUrl: m.avatarUrl, size: 32),
                  title: Text(m.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(m.email, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
            ]),
          ),
          const SizedBox(height: DfSpacing.xs),
          Row(children: [
            Text(l10n.wsAddAs),
            const SizedBox(width: DfSpacing.sm),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'member', label: Text(l10n.wsRoleMember)),
                // Viewer accounts cannot own a workspace; the server refuses with a message.
                ButtonSegment(value: 'owner', label: Text(l10n.wsRoleOwner)),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          key: const ValueKey('ws-add-submit'),
          onPressed: _selected.isEmpty ? null : () => Navigator.pop(context, (userIds: _selected.toList(), role: _role)),
          child: Text(l10n.commonAdd),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- folders

/// Creates a folder in [workspace] (inside [parent] when given) or renames [folder].
Future<void> showFolderDialog(
  BuildContext context,
  WidgetRef ref,
  WorkspaceSummary workspace, {
  WorkspaceFolder? folder,
  WorkspaceFolder? parent,
}) async {
  final l10n = context.l10n;
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: folder != null ? l10n.wsFolderRename : (parent != null ? l10n.wsFolderNewSub : l10n.wsFolderNew),
      label: l10n.wsFolderName,
      initial: folder?.name ?? '',
      submitLabel: folder != null ? l10n.commonSave : l10n.commonCreate,
    ),
  );
  if (name == null || name.isEmpty || name == folder?.name || !context.mounted) return;
  final api = ref.read(workspaceApiProvider);
  try {
    if (folder != null) {
      await api.renameFolder(folder.id, name);
    } else {
      await api.createFolder(workspace.id, name: name, parentFolderId: parent?.id);
    }
    _refresh(ref);
  } catch (e) {
    if (context.mounted) _toastError(context, e);
  }
}

Future<void> _confirmDeleteFolder(BuildContext context, WidgetRef ref, WorkspaceFolder folder) async {
  final l10n = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.wsFolderDeleteTitle(folder.name)),
      content: Text(l10n.wsFolderDeleteBody(dialogContext.term.board.many)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
        TextButton(
          key: const ValueKey('ws-folder-delete-confirm'),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(workspaceApiProvider).deleteFolder(folder.id);
    _refresh(ref);
  } catch (e) {
    if (context.mounted) _toastError(context, e);
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.label, required this.initial, required this.submitLabel});

  final String title;
  final String label;
  final String initial;
  final String submitLabel;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void submit() {
      final value = _controller.text.trim();
      if (value.isNotEmpty) Navigator.pop(context, value);
    }

    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('ws-folder-name'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (_) => submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.commonCancel)),
        FilledButton(key: const ValueKey('ws-folder-submit'), onPressed: submit, child: Text(widget.submitLabel)),
      ],
    );
  }
}

// ------------------------------------------------------------- move board

/// Moves a board to another workspace and/or folder.
Future<void> showMoveBoardSheet(BuildContext context, {required String boardId, required String boardName}) =>
    _showSheet<void>(context, (_) => _MoveBoardSheet(boardId: boardId, boardName: boardName));

typedef _Destination = ({String workspaceId, String? folderId});

class _MoveBoardSheet extends ConsumerStatefulWidget {
  const _MoveBoardSheet({required this.boardId, required this.boardName});

  final String boardId;
  final String boardName;

  @override
  ConsumerState<_MoveBoardSheet> createState() => _MoveBoardSheetState();
}

class _MoveBoardSheetState extends ConsumerState<_MoveBoardSheet> {
  _Destination? _current;
  _Destination? _picked;
  bool _busy = false;
  String? _error;

  _Destination? _locate(List<WorkspaceSummary> all) {
    for (final w in all) {
      final board = w.boards.where((b) => b.id == widget.boardId).firstOrNull;
      if (board != null) {
        final folderKnown = w.folders.any((f) => f.id == board.folderId);
        return (workspaceId: w.id, folderId: folderKnown ? board.folderId : null);
      }
    }
    return null;
  }

  Future<void> _move() async {
    final picked = _picked;
    if (picked == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workspaceApiProvider).moveBoard(
            widget.boardId,
            workspaceId: picked.workspaceId == _current?.workspaceId ? null : picked.workspaceId,
            folderId: picked.folderId,
          );
      _refresh(ref);
      if (!mounted) return;
      final message = context.l10n.wsMovedToast(widget.boardName);
      Navigator.pop(context);
      showDfToast(context, message, icon: Icons.drive_file_move_outline);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.apiErrorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final all = ref.watch(workspacesProvider);

    Widget option(_Destination dest, String label, IconData icon, {double indent = 0}) {
      final selected = (_picked ?? _current) == dest;
      final isCurrent = _current == dest;
      return ListTile(
        key: ValueKey('move-dest-${dest.workspaceId}${dest.folderId == null ? '' : '-${dest.folderId}'}'),
        dense: true,
        contentPadding: EdgeInsetsDirectional.only(start: DfSpacing.md + indent, end: DfSpacing.md),
        leading: Icon(icon, size: 20, color: selected ? DfColors.primary : DfColors.textSecondary),
        title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: isCurrent ? Text(l10n.wsMoveBoardCurrent) : null,
        trailing: selected ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
        selected: selected,
        onTap: _busy ? null : () => setState(() => _picked = dest),
      );
    }

    return SafeArea(
      child: all.when(
        loading: () => const Padding(padding: EdgeInsets.all(DfSpacing.lg), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(context.apiErrorText(e))),
        data: (list) {
          _current ??= _locate(list);
          final targets = [for (final w in list) if (w.canAddBoards || w.id == _current?.workspaceId) w];
          final picked = _picked;
          final canMove = !_busy && picked != null && picked != _current;
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.xxs),
              child: Text(l10n.wsMoveBoardTitle(widget.boardName), style: text.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
              child: Text(l10n.wsMoveBoardHint(context.term.workspace.one), style: text.bodySmall),
            ),
            const SizedBox(height: DfSpacing.xs),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final w in targets) ...[
                  option((workspaceId: w.id, folderId: null), w.name, w.isClosed ? Icons.lock_outline_rounded : Icons.workspaces_outlined),
                  for (final f in w.topFolders) ...[
                    option((workspaceId: w.id, folderId: f.id), f.name, Icons.folder_outlined, indent: DfSpacing.lg),
                    for (final sub in w.subfolders(f.id))
                      option((workspaceId: w.id, folderId: sub.id), sub.name, Icons.folder_outlined, indent: DfSpacing.lg * 2),
                  ],
                ],
              ]),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
                child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, DfSpacing.sm),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
                const SizedBox(width: DfSpacing.xs),
                FilledButton(
                  key: const ValueKey('move-board-submit'),
                  onPressed: canMove ? _move : null,
                  child: Text(l10n.wsMoveBoardSubmit),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

// ------------------------------------------------------------------- menus

/// ⋮ menu of a workspace row (sidebar and Home): new folder, settings,
/// members, delete — whatever the viewer may do.
class WorkspaceMenuButton extends ConsumerWidget {
  const WorkspaceMenuButton({super.key, required this.workspace, this.iconSize = 18});

  final WorkspaceSummary workspace;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final term = context.term;
    final entries = <PopupMenuEntry<String>>[
      if (workspace.canAddBoards && workspace.isMember) PopupMenuItem(value: 'folder', child: Text(l10n.wsMenuNewFolder)),
      if (workspace.canManage) PopupMenuItem(value: 'settings', child: Text(l10n.wsMenuSettings)),
      if (workspace.isMember || workspace.canManage) PopupMenuItem(value: 'members', child: Text(l10n.wsMenuMembers)),
      if (workspace.canManage)
        PopupMenuItem(
          value: 'delete',
          child: Text(l10n.wsMenuDelete(term.workspace.one), style: const TextStyle(color: DfColors.danger)),
        ),
    ];
    if (entries.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      key: ValueKey('ws-menu-${workspace.id}'),
      tooltip: l10n.wsMenuOptions(term.workspace.oneCap),
      icon: Icon(Icons.more_horiz_rounded, size: iconSize, color: DfColors.textSecondary),
      padding: EdgeInsets.zero,
      itemBuilder: (_) => entries,
      onSelected: (action) => switch (action) {
        'folder' => showFolderDialog(context, ref, workspace),
        'settings' => showWorkspaceSettingsDialog(context, ref, workspace),
        'members' => showWorkspaceMembersSheet(context, workspace),
        _ => showDeleteWorkspaceDialog(context, ref, workspace),
      },
    );
  }
}

/// ⋮ menu of a folder row: sub-folder (top-level folders only), rename, delete.
class FolderMenuButton extends ConsumerWidget {
  const FolderMenuButton({super.key, required this.workspace, required this.folder});

  final WorkspaceSummary workspace;
  final WorkspaceFolder folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!workspace.canAddBoards) return const SizedBox.shrink();
    final l10n = context.l10n;
    final isTop = workspace.topFolders.any((f) => f.id == folder.id);
    return PopupMenuButton<String>(
      key: ValueKey('ws-folder-menu-${folder.id}'),
      tooltip: l10n.wsFolderOptions,
      icon: const Icon(Icons.more_horiz_rounded, size: 16, color: DfColors.textSecondary),
      padding: EdgeInsets.zero,
      itemBuilder: (_) => [
        if (isTop) PopupMenuItem(value: 'sub', child: Text(l10n.wsFolderNewSub)),
        PopupMenuItem(value: 'rename', child: Text(l10n.wsFolderRename)),
        PopupMenuItem(value: 'delete', child: Text(l10n.wsFolderDelete, style: const TextStyle(color: DfColors.danger))),
      ],
      onSelected: (action) => switch (action) {
        'sub' => showFolderDialog(context, ref, workspace, parent: folder),
        'rename' => showFolderDialog(context, ref, workspace, folder: folder),
        _ => _confirmDeleteFolder(context, ref, folder),
      },
    );
  }
}

/// ⋮ menu of a board row in the sidebar: "Move to…".
class BoardRowMenuButton extends StatelessWidget {
  const BoardRowMenuButton({super.key, required this.board, this.keyPrefix = 'ws'});

  final BoardSummary board;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<String>(
      key: ValueKey('sidebar-$keyPrefix-board-menu-${board.id}'),
      tooltip: l10n.wsBoardOptions(context.term.board.oneCap),
      icon: const Icon(Icons.more_horiz_rounded, size: 16, color: DfColors.textSecondary),
      padding: EdgeInsets.zero,
      itemBuilder: (_) => [PopupMenuItem(value: 'move', child: Text(l10n.wsMoveBoardMenu))],
      onSelected: (_) => showMoveBoardSheet(context, boardId: board.id, boardName: board.name),
    );
  }
}

/// Lock badge for a closed workspace.
class ClosedWorkspaceBadge extends StatelessWidget {
  const ClosedWorkspaceBadge({super.key, required this.workspace, this.size = 14});

  final WorkspaceSummary workspace;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!workspace.isClosed) return const SizedBox.shrink();
    final label = context.l10n.wsClosedBadge(context.term.workspace.oneCap);
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Icon(Icons.lock_outline_rounded, key: ValueKey('ws-closed-${workspace.id}'), size: size, color: DfColors.textTertiary),
      ),
    );
  }
}

/// "+" next to the Workspaces heading: creates a workspace.
class CreateWorkspaceButton extends ConsumerWidget {
  const CreateWorkspaceButton({super.key, this.iconSize = 18});

  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
        tooltip: context.l10n.wsNew(context.term.workspace.one),
        icon: Icon(Icons.add_rounded, size: iconSize, color: DfColors.textSecondary),
        visualDensity: VisualDensity.compact,
        onPressed: () => showCreateWorkspaceDialog(context, ref),
      );
}
