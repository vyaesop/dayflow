/// Status workflow editor (column settings → Workflow): which labels may
/// follow which, start and done labels, and per-transition conditions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../automations/automation_pickers.dart' show showMultiOptionSheet;
import '../automations/recipe_form.dart' show FormErrorBanner;
import 'workflow_models.dart';

Future<void> openWorkflowEditor(BuildContext context, {required BoardDetail board, required BoardColumn column}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => WorkflowEditorScreen(board: board, column: column),
  ));
}

class WorkflowEditorScreen extends ConsumerStatefulWidget {
  const WorkflowEditorScreen({super.key, required this.board, required this.column, this.initial, this.preloaded = false});

  final BoardDetail board;
  final BoardColumn column;

  /// With [preloaded], skip the fetch and edit [initial] (null = none yet).
  final StatusWorkflow? initial;
  final bool preloaded;

  @override
  ConsumerState<WorkflowEditorScreen> createState() => _WorkflowEditorScreenState();
}

/// A new workflow allows every move; the owner narrows it down.
const _openWorkflow = StatusWorkflow(transitions: [WorkflowTransition(from: workflowAny, to: [workflowAny])]);

class _WorkflowEditorScreenState extends ConsumerState<WorkflowEditorScreen> {
  StatusWorkflow? _wf;
  bool _exists = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  BoardColumn get column => widget.column;
  List<StatusLabel> get labels => column.statusLabels;
  List<String> get labelIds => [for (final l in labels) l.id];
  bool get canEdit => widget.board.canManage;

  @override
  void initState() {
    super.initState();
    if (widget.preloaded) {
      _wf = widget.initial ?? _openWorkflow;
      _exists = widget.initial != null;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final wf = await ref.read(workflowRepositoryProvider).fetch(column.id);
      if (!mounted) return;
      setState(() {
        _wf = wf ?? _openWorkflow;
        _exists = wf != null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = context.apiErrorText(e, columns: widget.board.columns);
          _loading = false;
        });
      }
    }
  }

  void _set(StatusWorkflow next) => setState(() {
        _wf = next;
        _error = null;
      });

  Future<void> _save() async {
    final wf = _wf;
    if (wf == null) return;
    final l10n = context.l10n;
    if (wf.transitions.any((t) => t.to.isEmpty)) {
      setState(() => _error = l10n.wfErrEmptyTargets);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(workflowRepositoryProvider).save(column.id, wf);
      if (!mounted) return;
      setState(() {
        _wf = saved;
        _exists = true;
      });
      showDfToast(context, l10n.wfSaved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e, columns: widget.board.columns));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l10n.wfRemoveTitle),
        content: Text(l10n.wfRemoveBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(l10n.commonRemove, style: const TextStyle(color: DfColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(workflowRepositoryProvider).remove(column.id);
      if (mounted) Navigator.of(context).maybePop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.apiErrorText(e));
    }
  }

  Future<void> _editTransition(int? index) async {
    final wf = _wf!;
    final initial = index == null ? WorkflowTransition(from: labelIds.firstOrNull ?? workflowAny, to: const []) : wf.transitions[index];
    final edited = await showModalBottomSheet<WorkflowTransition>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TransitionSheet(board: widget.board, column: column, initial: initial),
    );
    if (edited == null) return;
    final next = [...wf.transitions];
    index == null ? next.add(edited) : next[index] = edited;
    _set(wf.copyWith(transitions: next));
  }

  String _labelName(String id) =>
      id == workflowAny ? context.l10n.wfAny : (labels.where((l) => l.id == id).firstOrNull?.label ?? id);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final wf = _wf;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.wfTitle(column.title)),
        actions: [
          if (canEdit && wf != null)
            Padding(
              padding: const EdgeInsets.only(right: DfSpacing.xs),
              child: TextButton(key: const ValueKey('wf-save'), onPressed: _saving ? null : _save, child: Text(l10n.commonSave)),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : wf == null
              ? Center(child: Text(_error ?? ''))
              : DfMaxWidth(
                  maxWidth: 1000,
                  child: ListView(padding: const EdgeInsets.all(DfSpacing.md), children: [
                    if (!canEdit)
                      Padding(
                        padding: const EdgeInsets.only(bottom: DfSpacing.sm),
                        child: Text(l10n.errBoardOwnerRequired(context.term.board.one, context.term.board.oneCap), style: text.bodySmall),
                      ),
                    Text(l10n.wfIntro(context.term.item.many), style: text.bodyMedium),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: wf.enabled,
                      title: Text(l10n.wfEnforce),
                      onChanged: canEdit ? (on) => _set(wf.copyWith(enabled: on)) : null,
                    ),
                    _LabelChips(
                      title: l10n.wfStartLabels,
                      hint: l10n.wfStartHint(context.term.item.many),
                      labels: labels,
                      selected: wf.initialLabelIds,
                      onChanged: canEdit ? (ids) => _set(wf.copyWith(initialLabelIds: ids)) : null,
                    ),
                    const SizedBox(height: DfSpacing.sm),
                    _LabelChips(
                      title: l10n.wfDoneLabels,
                      hint: l10n.wfDoneHint,
                      labels: labels,
                      selected: wf.doneLabelIds,
                      onChanged: canEdit ? (ids) => _set(wf.copyWith(doneLabelIds: ids)) : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: wf.allowClear,
                      title: Text(l10n.wfAllowClear),
                      onChanged: canEdit ? (on) => _set(wf.copyWith(allowClear: on)) : null,
                    ),
                    const Divider(),
                    Text(l10n.wfTransitions, style: text.titleMedium),
                    const SizedBox(height: DfSpacing.xs),
                    DfAdaptiveBuilder(
                      compact: (_) => const SizedBox.shrink(),
                      medium: (_) => Padding(
                        padding: const EdgeInsets.only(bottom: DfSpacing.md),
                        child: TransitionMatrix(
                          workflow: wf,
                          labels: labels,
                          onToggle: canEdit ? (from, to, on) => _set(wf.toggle(from, to, on: on, labelIds: labelIds)) : null,
                        ),
                      ),
                    ),
                    for (final (i, t) in wf.transitions.indexed)
                      _TransitionTile(
                        key: ValueKey('wf-rule-$i'),
                        transition: t,
                        labelName: _labelName,
                        labels: labels,
                        conditionText: conditionsSummary(context, widget.board, t.conditions),
                        onTap: canEdit ? () => _editTransition(i) : null,
                        onDelete: canEdit ? () => _set(wf.copyWith(transitions: [...wf.transitions]..removeAt(i))) : null,
                      ),
                    if (wf.transitions.isEmpty) Text(l10n.wfNoTransitions, style: text.bodySmall),
                    if (canEdit)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: const ValueKey('wf-add'),
                          onPressed: () => _editTransition(null),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(l10n.wfAddTransition),
                        ),
                      ),
                    if (_error != null) ...[const SizedBox(height: DfSpacing.sm), FormErrorBanner(message: _error!)],
                    const SizedBox(height: DfSpacing.md),
                    if (canEdit) DfButton(label: l10n.commonSave, loading: _saving, onPressed: _save),
                    if (canEdit && _exists)
                      DfButton(label: l10n.wfRemove, variant: DfButtonVariant.text, onPressed: _remove),
                  ]),
                ),
    );
  }
}

/// "Only assignees · Story points filled · …".
String conditionsSummary(BuildContext context, BoardDetail board, TransitionConditions c) {
  final l10n = context.l10n;
  String cols(List<String> ids) => ids.map((id) => board.columns.where((col) => col.id == id).firstOrNull?.title ?? '?').join(', ');
  return [
    if (c.onlyAssignees)
      c.assigneeColumnId == null ? l10n.wfOnlyAssignees : l10n.wfOnlyAssigneesIn(cols([c.assigneeColumnId!])),
    if (c.onlyBoardOwners) l10n.wfOnlyOwners(context.term.board.one, context.term.board.oneCap),
    if (c.requiredColumnIds.isNotEmpty) l10n.wfRequiredFilled(cols(c.requiredColumnIds)),
    if (c.approvedColumnIds.isNotEmpty) l10n.wfApprovedFirst(cols(c.approvedColumnIds)),
    if (c.notBlocked) l10n.wfNotBlocked,
  ].join(' · ');
}

// ------------------------------------------------------------- matrix

/// Rows = from (Any + labels), columns = to; a check means a rule allows
/// that move directly. Conditional rules show as checked with a dot.
class TransitionMatrix extends StatelessWidget {
  const TransitionMatrix({super.key, required this.workflow, required this.labels, this.onToggle});

  final StatusWorkflow workflow;
  final List<StatusLabel> labels;
  final void Function(String from, String to, bool on)? onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final rows = [workflowAny, for (final l in labels) l.id];
    Widget header(StatusLabel l) => Padding(
          padding: const EdgeInsets.all(4),
          child: DfStatusPill(label: l.label, colorToken: l.color, height: 26),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const FixedColumnWidth(104),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder.all(color: Theme.of(context).dividerColor),
        children: [
          TableRow(children: [
            Padding(padding: const EdgeInsets.all(6), child: Text(l10n.wfFromTo, style: text.labelSmall)),
            for (final l in labels) header(l),
          ]),
          for (final from in rows)
            TableRow(children: [
              from == workflowAny
                  ? Padding(padding: const EdgeInsets.all(6), child: Text(l10n.wfAny, style: text.labelMedium))
                  : header(labels.firstWhere((l) => l.id == from)),
              for (final to in labels)
                if (from == to.id)
                  const Center(child: Text('—'))
                else
                  Center(
                    child: Checkbox(
                      key: ValueKey('wf-cell-$from-${to.id}'),
                      value: workflow.hasDirect(from, to.id),
                      onChanged: onToggle == null ? null : (on) => onToggle!(from, to.id, on == true),
                    ),
                  ),
            ]),
        ],
      ),
    );
  }
}

class _TransitionTile extends StatelessWidget {
  const _TransitionTile({
    super.key,
    required this.transition,
    required this.labelName,
    required this.labels,
    required this.conditionText,
    this.onTap,
    this.onDelete,
  });

  final WorkflowTransition transition;
  final String Function(String id) labelName;
  final List<StatusLabel> labels;
  final String conditionText;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  Widget _pill(BuildContext context, String id) {
    final label = labels.where((l) => l.id == id).firstOrNull;
    return label == null
        ? Chip(label: Text(labelName(id)), visualDensity: VisualDensity.compact)
        : DfStatusPill(label: label.label, colorToken: label.color, height: 26, width: 110);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.sm, DfSpacing.xs, DfSpacing.xxs, DfSpacing.xs),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _pill(context, transition.from),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                  for (final to in (transition.toAny ? const [workflowAny] : transition.to)) _pill(context, to),
                ]),
                if (conditionText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      const Icon(Icons.rule_rounded, size: 14, color: DfColors.textSecondary),
                      const SizedBox(width: 4),
                      Expanded(child: Text(conditionText, style: text.bodySmall)),
                    ]),
                  ),
              ]),
            ),
            if (onDelete != null)
              IconButton(icon: const Icon(Icons.delete_outline_rounded), tooltip: context.l10n.commonRemove, onPressed: onDelete),
          ]),
        ),
      ),
    );
  }
}

class _LabelChips extends StatelessWidget {
  const _LabelChips({required this.title, required this.hint, required this.labels, required this.selected, this.onChanged});

  final String title;
  final String hint;
  final List<StatusLabel> labels;
  final List<String> selected;
  final ValueChanged<List<String>>? onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: text.titleSmall),
      Text(hint, style: text.bodySmall),
      const SizedBox(height: 4),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final l in labels)
          FilterChip(
            label: Text(l.label),
            avatar: CircleAvatar(backgroundColor: DfColors.token(l.color), radius: 6),
            selected: selected.contains(l.id),
            onSelected: onChanged == null
                ? null
                : (on) => onChanged!([for (final x in labels) if (x.id == l.id ? on : selected.contains(x.id)) x.id]),
          ),
      ]),
    ]);
  }
}

// ---------------------------------------------------------- rule sheet

/// Edits one transition: from, to, and who may take it.
class TransitionSheet extends StatefulWidget {
  const TransitionSheet({super.key, required this.board, required this.column, required this.initial});

  final BoardDetail board;
  final BoardColumn column;
  final WorkflowTransition initial;

  @override
  State<TransitionSheet> createState() => _TransitionSheetState();
}

class _TransitionSheetState extends State<TransitionSheet> {
  late String _from = widget.initial.from;
  late List<String> _to = [...widget.initial.to];
  late TransitionConditions _c = widget.initial.conditions;
  String? _error;

  List<StatusLabel> get labels => widget.column.statusLabels;
  List<BoardColumn> get _scoped => widget.board.columns.where((c) => c.scope == widget.column.scope).toList();

  Future<void> _pickColumns(String title, List<BoardColumn> options, List<String> selected, ValueChanged<List<String>> done) async {
    final picked = await showMultiOptionSheet<String>(
      context,
      title: title,
      selected: selected,
      options: [for (final c in options) (value: c.id, label: c.title, leading: null, subtitle: null)],
    );
    if (picked != null) setState(() => done(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final people = _scoped.where((c) => c.type == 'people').toList();
    final approvals = _scoped.where((c) => c.type == 'approval').toList();
    final fillable = _scoped.where((c) => !readOnlyColumnTypes.contains(c.type) && c.id != widget.column.id).toList();
    String names(List<String> ids) => ids.isEmpty
        ? l10n.wfNone
        : ids.map((id) => widget.board.columns.where((c) => c.id == id).firstOrNull?.title ?? '?').join(', ');

    return ListView(shrinkWrap: true, padding: const EdgeInsets.all(DfSpacing.md), children: [
      Text(l10n.wfTransition, style: text.titleLarge),
      const SizedBox(height: DfSpacing.sm),
      Text(l10n.wfFrom, style: text.titleSmall),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final id in [workflowAny, ...labels.map((l) => l.id)])
          ChoiceChip(
            key: ValueKey('wf-from-$id'),
            label: Text(id == workflowAny ? l10n.wfAnyIncludingEmpty : labels.firstWhere((l) => l.id == id).label),
            selected: _from == id,
            onSelected: (_) => setState(() => _from = id),
          ),
      ]),
      const SizedBox(height: DfSpacing.sm),
      Text(l10n.wfTo, style: text.titleSmall),
      Wrap(spacing: 6, runSpacing: 6, children: [
        FilterChip(
          key: const ValueKey('wf-to-*'),
          label: Text(l10n.wfAny),
          selected: _to.contains(workflowAny),
          onSelected: (on) => setState(() => _to = on ? [workflowAny] : []),
        ),
        for (final l in labels)
          FilterChip(
            key: ValueKey('wf-to-${l.id}'),
            label: Text(l.label),
            avatar: CircleAvatar(backgroundColor: DfColors.token(l.color), radius: 6),
            selected: _to.contains(l.id),
            onSelected: (on) => setState(() {
              _to = [for (final x in labels) if (x.id == l.id ? on : _to.contains(x.id)) x.id];
            }),
          ),
      ]),
      const Divider(height: DfSpacing.xl),
      Text(l10n.wfConditions, style: text.titleSmall),
      SwitchListTile(
        key: const ValueKey('wf-only-assignees'),
        contentPadding: EdgeInsets.zero,
        value: _c.onlyAssignees,
        title: Text(l10n.wfOnlyAssignees),
        onChanged: (on) => setState(() => _c = _c.copyWith(onlyAssignees: on, assigneeColumnId: on ? null : () => null)),
      ),
      if (_c.onlyAssignees && people.isNotEmpty)
        DropdownButtonFormField<String?>(
          initialValue: _c.assigneeColumnId,
          decoration: InputDecoration(labelText: l10n.wfAssigneeColumn, isDense: true),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.wfAnyPeopleColumn)),
            for (final c in people) DropdownMenuItem(value: c.id, child: Text(c.title)),
          ],
          onChanged: (v) => setState(() => _c = _c.copyWith(assigneeColumnId: () => v)),
        ),
      SwitchListTile(
        key: const ValueKey('wf-only-owners'),
        contentPadding: EdgeInsets.zero,
        value: _c.onlyBoardOwners,
        title: Text(l10n.wfOnlyOwners(context.term.board.one, context.term.board.oneCap)),
        onChanged: (on) => setState(() => _c = _c.copyWith(onlyBoardOwners: on)),
      ),
      ListTile(
        key: const ValueKey('wf-required'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.wfRequiredColumns),
        subtitle: Text(names(_c.requiredColumnIds)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _pickColumns(l10n.wfRequiredColumns, fillable, _c.requiredColumnIds, (ids) => _c = _c.copyWith(requiredColumnIds: ids)),
      ),
      if (approvals.isNotEmpty)
        ListTile(
          key: const ValueKey('wf-approvals'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.wfRequiresApproval),
          subtitle: Text(names(_c.approvedColumnIds)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _pickColumns(l10n.wfRequiresApproval, approvals, _c.approvedColumnIds, (ids) => _c = _c.copyWith(approvedColumnIds: ids)),
        ),
      SwitchListTile(
        key: const ValueKey('wf-not-blocked'),
        contentPadding: EdgeInsets.zero,
        value: _c.notBlocked,
        title: Text(l10n.wfNotBlocked),
        subtitle: Text(l10n.wfNotBlockedHint(context.term.item.one)),
        onChanged: (on) => setState(() => _c = _c.copyWith(notBlocked: on)),
      ),
      if (_error != null) Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
      const SizedBox(height: DfSpacing.sm),
      DfButton(
        key: const ValueKey('wf-transition-done'),
        label: l10n.commonDone,
        onPressed: () {
          if (_to.isEmpty) {
            setState(() => _error = l10n.wfErrEmptyTargets);
            return;
          }
          Navigator.pop(context, WorkflowTransition(from: _from, to: _to, conditions: _c));
        },
      ),
    ]);
  }
}
