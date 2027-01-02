import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import 'approvals.dart';

/// The account's teams for the approver picker (`GET /v1/teams`); a provider so tests can stub it.
final approvalTeamsProvider = FutureProvider<List<({String id, String name})>>((ref) async {
  final list = await ApiClient.instance.getList('/teams');
  return [
    for (final t in list)
      if (t is Map<String, dynamic> && t['id'] is String) (id: t['id'] as String, name: t['name'] as String? ?? ''),
  ];
});

/// Edits an approval column's settings: ordered steps (name, approvers,
/// rule, due days), what a rejection does, locked columns, the reject
/// comment and self-approval rules. Returns the settings changes to merge,
/// or null when cancelled.
Future<Map<String, dynamic>?> editApprovalSettings(BuildContext context, BoardColumn column, BoardDetail board) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ApprovalSettingsSheet(column: column, board: board),
  );
}

class ApprovalSettingsSheet extends ConsumerStatefulWidget {
  const ApprovalSettingsSheet({super.key, required this.column, required this.board});

  final BoardColumn column;
  final BoardDetail board;

  @override
  ConsumerState<ApprovalSettingsSheet> createState() => _ApprovalSettingsSheetState();
}

class _ApprovalSettingsSheetState extends ConsumerState<ApprovalSettingsSheet> {
  late final List<ApprovalStepConfig> _steps = approvalStepsOf(widget.column);
  late String _onReject = widget.column.settings['onReject'] == 'restart' ? 'restart' : 'stop';
  late final Set<String> _locked = {
    for (final id in widget.column.settings['lockColumnIds'] as List<dynamic>? ?? const []) if (id is String) id,
  };
  late bool _requireComment = widget.column.settings['requireRejectComment'] == true;
  late bool _allowSelf = widget.column.settings['allowSelfApproval'] == true;

  List<BoardColumn> get _sameScope =>
      widget.board.columns.where((c) => c.scope == widget.column.scope && c.id != widget.column.id).toList();

  Future<void> _editStep(int? index) async {
    final edited = await showModalBottomSheet<ApprovalStepConfig>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StepEditor(
        step: index == null ? const ApprovalStepConfig(id: '', name: '') : _steps[index],
        board: widget.board,
        peopleColumns: _sameScope.where((c) => c.type == 'people').toList(),
      ),
    );
    if (edited == null) return;
    setState(() => index == null ? _steps.add(edited) : _steps[index] = edited);
  }

  void _save() {
    if (_steps.any((s) => s.name.trim().isEmpty || !s.hasApprovers)) {
      showDfToast(context, context.l10n.approvalSettingsNeedApprover, icon: Icons.info_outline_rounded);
      return;
    }
    Navigator.pop(context, {
      'steps': [for (final s in _steps) s.toJson()],
      'onReject': _onReject,
      'lockColumnIds': _locked.toList(),
      'requireRejectComment': _requireComment,
      'allowSelfApproval': _allowSelf,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.md + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(alignment: Alignment.centerLeft, child: Text(l10n.colSettingsTitle(widget.column.title), style: text.titleMedium)),
          const SizedBox(height: DfSpacing.sm),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              Text(l10n.approvalSettingsSteps, style: text.labelMedium),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (from, to) => setState(() => _steps.insert(to, _steps.removeAt(from))),
                children: [
                  for (final (i, step) in _steps.indexed)
                    ListTile(
                      key: ValueKey('step-$i-${step.id}-${step.name}'),
                      contentPadding: EdgeInsets.zero,
                      leading: ReorderableDragStartListener(index: i, child: CircleAvatar(radius: 12, child: Text('${i + 1}'))),
                      title: Text(step.name),
                      subtitle: Text(step.rule == 'all' ? l10n.approvalRuleAll : l10n.approvalRuleAny),
                      onTap: () => _editStep(i),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: l10n.commonRemove,
                        onPressed: () => setState(() => _steps.removeAt(i)),
                      ),
                    ),
                ],
              ),
              DfButton(
                label: l10n.approvalSettingsAddStep,
                variant: DfButtonVariant.tonal,
                icon: const Icon(Icons.add_rounded, size: 20),
                onPressed: () => _editStep(null),
              ),
              const SizedBox(height: DfSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _onReject,
                decoration: InputDecoration(labelText: l10n.approvalSettingsOnReject),
                items: [
                  DropdownMenuItem(value: 'stop', child: Text(l10n.approvalSettingsOnRejectStop)),
                  DropdownMenuItem(value: 'restart', child: Text(l10n.approvalSettingsOnRejectRestart)),
                ],
                onChanged: (v) => setState(() => _onReject = v ?? 'stop'),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.approvalSettingsRequireComment),
                value: _requireComment,
                onChanged: (v) => setState(() => _requireComment = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.approvalSettingsAllowSelf),
                value: _allowSelf,
                onChanged: (v) => setState(() => _allowSelf = v),
              ),
              const SizedBox(height: DfSpacing.xs),
              Text(l10n.approvalSettingsLockColumns, style: text.labelMedium),
              Wrap(spacing: DfSpacing.xs, children: [
                for (final c in _sameScope.where((c) => c.type != 'approval' && !c.isReadOnly))
                  FilterChip(
                    label: Text(c.title),
                    selected: _locked.contains(c.id),
                    onSelected: (v) => setState(() => v ? _locked.add(c.id) : _locked.remove(c.id)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: DfSpacing.sm),
          DfButton(label: l10n.commonSave, onPressed: _save),
        ]),
      ),
    );
  }
}

class _StepEditor extends ConsumerStatefulWidget {
  const _StepEditor({required this.step, required this.board, required this.peopleColumns});

  final ApprovalStepConfig step;
  final BoardDetail board;
  final List<BoardColumn> peopleColumns;

  @override
  ConsumerState<_StepEditor> createState() => _StepEditorState();
}

class _StepEditorState extends ConsumerState<_StepEditor> {
  late final TextEditingController _name = TextEditingController(text: widget.step.name);
  late final TextEditingController _due = TextEditingController(text: widget.step.dueInDays?.toString() ?? '');
  late String _rule = widget.step.rule;
  late final Set<String> _users = {...widget.step.userIds};
  late final Set<String> _teams = {...widget.step.teamIds};
  late final Set<String> _columns = {...widget.step.peopleColumnIds};
  late final Set<String> _roles = {...widget.step.boardRoles};

  @override
  void dispose() {
    _name.dispose();
    _due.dispose();
    super.dispose();
  }

  void _done() {
    final due = int.tryParse(_due.text.trim());
    Navigator.pop(
      context,
      widget.step.copyWith(
        name: _name.text.trim(),
        rule: _rule,
        dueInDays: () => due != null && due >= 1 && due <= 365 ? due : null,
        userIds: _users.toList(),
        teamIds: _teams.toList(),
        peopleColumnIds: _columns.toList(),
        boardRoles: _roles.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final teams = ref.watch(approvalTeamsProvider).valueOrNull ?? const [];
    Widget chips(String label, List<({String id, String name})> options, Set<String> selected) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: DfSpacing.xs),
            Text(label, style: text.labelMedium),
            Wrap(spacing: DfSpacing.xs, children: [
              for (final o in options)
                FilterChip(
                  label: Text(o.name),
                  selected: selected.contains(o.id),
                  onSelected: (v) => setState(() => v ? selected.add(o.id) : selected.remove(o.id)),
                ),
            ]),
          ],
        );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.md + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            DfTextField(controller: _name, label: l10n.approvalSettingsStepName),
            const SizedBox(height: DfSpacing.sm),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'any', label: Text(l10n.approvalRuleAny)),
                ButtonSegment(value: 'all', label: Text(l10n.approvalRuleAll)),
              ],
              selected: {_rule},
              onSelectionChanged: (s) => setState(() => _rule = s.first),
            ),
            const SizedBox(height: DfSpacing.sm),
            DfTextField(controller: _due, label: l10n.approvalSettingsDueDays, keyboardType: TextInputType.number),
            Text(l10n.approvalSettingsApprovers, style: text.titleSmall),
            chips(l10n.approvalSettingsApprovers, [for (final m in widget.board.members) (id: m.userId, name: m.fullName)], _users),
            if (teams.isNotEmpty) chips(l10n.approvalSettingsTeams, teams, _teams),
            if (widget.peopleColumns.isNotEmpty)
              chips(l10n.approvalSettingsPeopleColumns(context.term.item.one), [for (final c in widget.peopleColumns) (id: c.id, name: c.title)], _columns),
            chips(l10n.approvalSettingsRoles(context.term.board.one, context.term.board.oneCap), [
              (id: 'owner', name: l10n.approvalSettingsRoleOwners(context.term.board.one, context.term.board.oneCap)),
              (id: 'member', name: l10n.approvalSettingsRoleMembers(context.term.board.one, context.term.board.oneCap)),
            ], _roles),
            const SizedBox(height: DfSpacing.md),
            DfButton(label: l10n.commonSave, onPressed: _done),
          ]),
        ),
      ),
    );
  }
}
