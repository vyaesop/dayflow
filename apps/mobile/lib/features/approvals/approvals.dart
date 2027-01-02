/// Approval columns on the client: the cell model, the action API, the
/// approval panel (item card and grid sheet) and My Work's "Awaiting my
/// approval" list. See docs/api/approvals.md for the rules — the server
/// decides who may act; the panel only shows what `viewer` allows.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/offline/outbox.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/cell_editors.dart' show promptForText;

// ------------------------------------------------------------------ model

class ApprovalDecisionEntry {
  const ApprovalDecisionEntry({required this.step, required this.userId, required this.decision, required this.at, this.comment});

  final int step;
  final String userId;
  final String decision;
  final DateTime? at;
  final String? comment;

  factory ApprovalDecisionEntry.fromJson(Map<String, dynamic> json) => ApprovalDecisionEntry(
        step: (json['step'] as num?)?.toInt() ?? 0,
        userId: json['userId'] as String? ?? '',
        decision: json['decision'] as String? ?? '',
        at: DateTime.tryParse(json['at'] as String? ?? ''),
        comment: json['comment'] as String?,
      );
}

class ApprovalRoundEntry {
  const ApprovalRoundEntry({required this.round, required this.submittedBy, required this.outcome, required this.decisions});

  final int round;
  final String? submittedBy;

  /// `approved` | `rejected` | `withdrawn`, null while the round is open.
  final String? outcome;
  final List<ApprovalDecisionEntry> decisions;

  factory ApprovalRoundEntry.fromJson(Map<String, dynamic> json) => ApprovalRoundEntry(
        round: (json['round'] as num?)?.toInt() ?? 0,
        submittedBy: json['submittedBy'] as String?,
        outcome: json['outcome'] as String?,
        decisions: [
          for (final d in json['decisions'] as List<dynamic>? ?? const [])
            if (d is Map<String, dynamic>) ApprovalDecisionEntry.fromJson(d),
        ],
      );
}

/// A stored approval cell. An empty cell is "not started".
class ApprovalValue {
  const ApprovalValue({
    this.state = 'not_started',
    this.step,
    this.round = 0,
    this.dueAt,
    this.awaitingUserIds = const [],
    this.awaitingTeamIds = const [],
    this.rounds = const [],
  });

  final String state;
  final int? step;
  final int round;
  final DateTime? dueAt;
  final List<String> awaitingUserIds;
  final List<String> awaitingTeamIds;
  final List<ApprovalRoundEntry> rounds;

  ApprovalRoundEntry? get currentRound => rounds.isEmpty ? null : rounds.last;
  bool get isPending => state == 'pending';

  factory ApprovalValue.fromCell(Map<String, dynamic>? cell) {
    if (cell == null) return const ApprovalValue();
    List<String> ids(Object? v) => v is List ? [for (final e in v) if (e is String) e] : const [];
    return ApprovalValue(
      state: cell['state'] as String? ?? 'not_started',
      step: (cell['step'] as num?)?.toInt(),
      round: (cell['round'] as num?)?.toInt() ?? 0,
      dueAt: DateTime.tryParse(cell['dueAt'] as String? ?? ''),
      awaitingUserIds: ids(cell['awaitingUserIds']),
      awaitingTeamIds: ids(cell['awaitingTeamIds']),
      rounds: [
        for (final r in cell['rounds'] as List<dynamic>? ?? const [])
          if (r is Map<String, dynamic>) ApprovalRoundEntry.fromJson(r),
      ],
    );
  }

  /// The ids the filter engine compares (mirrors the API): state, `step:N`
  /// while pending, and the approvers still awaited.
  List<String> get filterIds => [
        state,
        if (isPending && step != null && step! >= 0 && step! <= 9999) 'step:$step',
        ...awaitingUserIds,
        ...awaitingTeamIds,
      ];

  /// Not started, pending by step, approved, rejected.
  int get sortKey => switch (state) {
        'not_started' => 0,
        'pending' => 1 + (step != null && step! >= 0 && step! <= 9999 ? step! : 0),
        'approved' => 10000,
        'rejected' => 10001,
        _ => 10002,
      };
}

/// One step of the column's settings.
class ApprovalStepConfig {
  const ApprovalStepConfig({
    required this.id,
    required this.name,
    this.rule = 'any',
    this.dueInDays,
    this.userIds = const [],
    this.teamIds = const [],
    this.peopleColumnIds = const [],
    this.boardRoles = const [],
  });

  final String id;
  final String name;
  final String rule;
  final int? dueInDays;
  final List<String> userIds;
  final List<String> teamIds;
  final List<String> peopleColumnIds;
  final List<String> boardRoles;

  bool get hasApprovers => userIds.isNotEmpty || teamIds.isNotEmpty || peopleColumnIds.isNotEmpty || boardRoles.isNotEmpty;

  factory ApprovalStepConfig.fromJson(Map<String, dynamic> json) {
    final a = json['approvers'] as Map<String, dynamic>? ?? const {};
    List<String> ids(Object? v) => v is List ? [for (final e in v) if (e is String) e] : const [];
    return ApprovalStepConfig(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      rule: json['rule'] == 'all' ? 'all' : 'any',
      dueInDays: (json['dueInDays'] as num?)?.toInt(),
      userIds: ids(a['userIds']),
      teamIds: ids(a['teamIds']),
      peopleColumnIds: ids(a['peopleColumnIds']),
      boardRoles: ids(a['boardRoles']),
    );
  }

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'name': name,
        'rule': rule,
        'dueInDays': ?dueInDays,
        'approvers': {
          'userIds': userIds,
          'teamIds': teamIds,
          'peopleColumnIds': peopleColumnIds,
          'boardRoles': boardRoles,
        },
      };

  ApprovalStepConfig copyWith({
    String? name,
    String? rule,
    int? Function()? dueInDays,
    List<String>? userIds,
    List<String>? teamIds,
    List<String>? peopleColumnIds,
    List<String>? boardRoles,
  }) =>
      ApprovalStepConfig(
        id: id,
        name: name ?? this.name,
        rule: rule ?? this.rule,
        dueInDays: dueInDays != null ? dueInDays() : this.dueInDays,
        userIds: userIds ?? this.userIds,
        teamIds: teamIds ?? this.teamIds,
        peopleColumnIds: peopleColumnIds ?? this.peopleColumnIds,
        boardRoles: boardRoles ?? this.boardRoles,
      );
}

List<ApprovalStepConfig> approvalStepsOf(BoardColumn column) => [
      for (final s in column.settings['steps'] as List<dynamic>? ?? const [])
        if (s is Map<String, dynamic>) ApprovalStepConfig.fromJson(s),
    ];

/// What the caller may do (from the server).
class ApprovalViewer {
  const ApprovalViewer({
    this.canSubmit = false,
    this.canResubmit = false,
    this.canApprove = false,
    this.canWithdraw = false,
    this.canReassign = false,
  });

  final bool canSubmit;
  final bool canResubmit;
  final bool canApprove;
  final bool canWithdraw;
  final bool canReassign;

  factory ApprovalViewer.fromJson(Map<String, dynamic>? json) => ApprovalViewer(
        canSubmit: json?['canSubmit'] == true,
        canResubmit: json?['canResubmit'] == true,
        canApprove: json?['canApprove'] == true,
        canWithdraw: json?['canWithdraw'] == true,
        canReassign: json?['canReassign'] == true,
      );
}

typedef ApprovalSnapshot = ({ApprovalValue value, ApprovalViewer viewer, Map<String, dynamic>? cell});

/// `POST /v1/items/:itemId/approvals/:columnId/<action>` and its read.
class ApprovalRepository {
  ApprovalRepository(this._api);

  final ApiClient? _api;

  ApprovalSnapshot _parse(Map<String, dynamic> json) {
    final cell = json['value'] as Map<String, dynamic>?;
    return (value: ApprovalValue.fromCell(cell), viewer: ApprovalViewer.fromJson(json['viewer'] as Map<String, dynamic>?), cell: cell);
  }

  Future<ApprovalSnapshot> fetch(String itemId, String columnId) async =>
      _parse(await _api!.get('/items/$itemId/approvals/$columnId'));

  /// [action]: submit | resubmit | approve | reject | withdraw | reassign.
  Future<ApprovalSnapshot> act(
    String itemId,
    String columnId,
    String action, {
    String? comment,
    List<String>? userIds,
    List<String>? teamIds,
  }) async {
    // Offline the action is queued ([QueuedOfflineException]); a server
    // rejection on replay (approval lock, state changed) shows in Pending changes.
    final json = await Outbox.instance.submit(
      kind: OutboxKind.approval,
      method: 'POST',
      path: '/items/$itemId/approvals/$columnId/$action',
      body: {
        if (comment != null && comment.isNotEmpty) 'comment': comment,
        'userIds': ?userIds,
        'teamIds': ?teamIds,
      },
      itemId: itemId,
      label: action,
    );
    if (json == null) throw const QueuedOfflineException();
    return _parse(json);
  }

  Future<List<AwaitingApproval>> awaitingMe() async {
    final json = await _api!.get('/my-work');
    return [
      for (final a in json['awaitingApproval'] as List<dynamic>? ?? const [])
        if (a is Map<String, dynamic>) AwaitingApproval.fromJson(a),
    ];
  }
}

final approvalRepositoryProvider = Provider<ApprovalRepository>((ref) => ApprovalRepository(ApiClient.instance));

// ------------------------------------------------------------- presentation

/// Pill colour of a state.
String approvalColorToken(String state) => switch (state) {
      'pending' => 'amber',
      'approved' => 'green',
      'rejected' => 'red',
      _ => 'grey',
    };

String approvalStateLabel(AppLocalizations l10n, String state) => switch (state) {
      'pending' => l10n.approvalStatePending,
      'approved' => l10n.approvalStateApproved,
      'rejected' => l10n.approvalStateRejected,
      'withdrawn' => l10n.approvalStateWithdrawn,
      _ => l10n.approvalStateNotStarted,
    };

/// Grid/item chip: "Pending · 1/2 · Manager", "Approved", "Rejected"; nothing when not started.
Widget? approvalCellChip(BuildContext context, BoardColumn column, Map<String, dynamic>? cell) {
  final value = ApprovalValue.fromCell(cell);
  if (value.state == 'not_started') return null;
  final l10n = context.l10n;
  final steps = approvalStepsOf(column);
  final step = value.step ?? 0;
  final label = value.isPending
      ? '${l10n.approvalStatePending} · ${l10n.approvalChipPending(step + 1, steps.length < step + 1 ? step + 1 : steps.length, step < steps.length ? steps[step].name : '')}'
      : approvalStateLabel(l10n, value.state);
  return DfStatusPill(label: label, colorToken: approvalColorToken(value.state), height: 24);
}

/// Opens the approval panel for one item (grid tap). Returns true when an action changed it.
Future<bool> showApprovalSheet(
  BuildContext context, {
  required String itemId,
  required BoardColumn column,
  required Map<String, dynamic>? cell,
  required List<BoardMember> members,
}) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.md + MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: SingleChildScrollView(
          child: ApprovalPanel(
            itemId: itemId,
            column: column,
            initialCell: cell,
            members: members,
            onChanged: () => changed = true,
          ),
        ),
      ),
    ),
  );
  return changed;
}

/// The approval in the item card: steps with their decisions and comments,
/// earlier rounds, and the actions the viewer may take.
class ApprovalPanel extends ConsumerStatefulWidget {
  const ApprovalPanel({
    super.key,
    required this.itemId,
    required this.column,
    required this.members,
    this.initialCell,
    this.onChanged,
  });

  final String itemId;
  final BoardColumn column;
  final List<BoardMember> members;
  final Map<String, dynamic>? initialCell;
  final VoidCallback? onChanged;

  @override
  ConsumerState<ApprovalPanel> createState() => _ApprovalPanelState();
}

class _ApprovalPanelState extends ConsumerState<ApprovalPanel> {
  late ApprovalValue _value = ApprovalValue.fromCell(widget.initialCell);
  ApprovalViewer _viewer = const ApprovalViewer();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final snap = await ref.read(approvalRepositoryProvider).fetch(widget.itemId, widget.column.id);
      if (mounted) setState(() => _apply(snap));
    } catch (_) {
      // Offline: keep showing the cell as the board has it, without actions.
    }
  }

  void _apply(ApprovalSnapshot snap) {
    _value = snap.value;
    _viewer = snap.viewer;
  }

  String _name(String userId) =>
      widget.members.where((m) => m.userId == userId).firstOrNull?.fullName ?? context.l10n.commonSomeone;

  Future<void> _act(String action, {String? comment, List<String>? userIds}) async {
    setState(() => _busy = true);
    try {
      final snap = await ref
          .read(approvalRepositoryProvider)
          .act(widget.itemId, widget.column.id, action, comment: comment, userIds: userIds);
      if (!mounted) return;
      setState(() => _apply(snap));
      widget.onChanged?.call();
    } on QueuedOfflineException {
      if (mounted) showDfToast(context, context.l10n.offlineSavedToast, icon: Icons.cloud_upload_outlined);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(bool approve) async {
    final l10n = context.l10n;
    final required = !approve && widget.column.settings['requireRejectComment'] == true;
    final comment = await promptForText(
      context,
      title: approve ? l10n.approvalApprove : l10n.approvalReject,
      hint: required ? l10n.approvalCommentRequired : l10n.approvalCommentHint,
      validator: (raw) => required && raw.trim().isEmpty ? l10n.approvalCommentRequired : null,
    );
    if (comment == null) return;
    await _act(approve ? 'approve' : 'reject', comment: comment.trim());
  }

  Future<void> _reassign() async {
    final l10n = context.l10n;
    final picked = <String>{..._value.awaitingUserIds};
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocal) => AlertDialog(
          title: Text(l10n.approvalReassignTitle, style: Theme.of(dialogContext).textTheme.titleMedium),
          content: SizedBox(
            width: 320,
            child: ListView(shrinkWrap: true, children: [
              for (final m in widget.members)
                CheckboxListTile(
                  dense: true,
                  value: picked.contains(m.userId),
                  title: Text(m.fullName),
                  onChanged: (v) => setLocal(() => v == true ? picked.add(m.userId) : picked.remove(m.userId)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.commonCancel)),
            TextButton(onPressed: picked.isEmpty ? null : () => Navigator.pop(dialogContext, picked), child: Text(l10n.commonSave)),
          ],
        ),
      ),
    );
    if (result == null || result.isEmpty) return;
    await _act('reassign', userIds: result.toList());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final steps = approvalStepsOf(widget.column);
    final value = _value;
    final current = value.currentRound;
    final decisions = current?.decisions ?? const <ApprovalDecisionEntry>[];
    final previous = value.rounds.length > 1 ? value.rounds.sublist(0, value.rounds.length - 1).reversed.toList() : const <ApprovalRoundEntry>[];

    Widget stepRow(int index, ApprovalStepConfig step) {
      final reached = value.state != 'not_started' && value.step != null;
      final done = value.state == 'approved' || (reached && index < value.step!);
      final isCurrent = reached && index == value.step;
      final rejectedHere = value.state == 'rejected' && isCurrent;
      final icon = rejectedHere
          ? Icons.cancel_rounded
          : done
              ? Icons.check_circle_rounded
              : isCurrent && value.isPending
                  ? Icons.hourglass_top_rounded
                  : Icons.radio_button_unchecked_rounded;
      final color = rejectedHere
          ? DfColors.danger
          : done
              ? DfColors.success
              : isCurrent
                  ? DfColors.token('amber')
                  : DfColors.textTertiary;
      final here = decisions.where((d) => d.step == index).toList();
      return Padding(
        padding: const EdgeInsets.only(bottom: DfSpacing.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: DfSpacing.xs),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(step.name, style: text.bodyMedium?.copyWith(fontWeight: isCurrent ? FontWeight.w600 : null)),
              Text(step.rule == 'all' ? l10n.approvalRuleAll : l10n.approvalRuleAny, style: text.labelSmall),
              for (final d in here)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '${d.decision == 'approved' ? l10n.approvalDecisionApproved(_name(d.userId)) : l10n.approvalDecisionRejected(_name(d.userId))}'
                    '${d.at != null ? ' · ${DfFormat.monthDay(context, d.at!.toLocal())}' : ''}'
                    '${d.comment != null ? ' — “${d.comment}”' : ''}',
                    style: text.bodySmall,
                  ),
                ),
              if (isCurrent && value.isPending && (value.awaitingUserIds.isNotEmpty || value.awaitingTeamIds.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.approvalWaitingFor([
                      ...value.awaitingUserIds.map(_name),
                      if (value.awaitingTeamIds.isNotEmpty) '${l10n.approvalSettingsTeams} (${value.awaitingTeamIds.length})',
                    ].join(', ')),
                    style: text.bodySmall?.copyWith(color: DfColors.textSecondary),
                  ),
                ),
            ]),
          ),
        ]),
      );
    }

    final actions = <Widget>[
      if (_viewer.canSubmit)
        DfButton(label: l10n.approvalSubmit, expand: false, loading: _busy, onPressed: _busy ? null : () => _act('submit')),
      if (_viewer.canResubmit)
        DfButton(label: l10n.approvalResubmit, expand: false, loading: _busy, onPressed: _busy ? null : () => _act('resubmit')),
      if (_viewer.canApprove) ...[
        DfButton(label: l10n.approvalApprove, expand: false, onPressed: _busy ? null : () => _decide(true)),
        DfButton(label: l10n.approvalReject, expand: false, variant: DfButtonVariant.danger, onPressed: _busy ? null : () => _decide(false)),
      ],
      if (_viewer.canWithdraw)
        DfButton(label: l10n.approvalWithdraw, expand: false, variant: DfButtonVariant.outline, onPressed: _busy ? null : () => _act('withdraw')),
      if (_viewer.canReassign)
        DfButton(label: l10n.approvalReassign, expand: false, variant: DfButtonVariant.text, onPressed: _busy ? null : _reassign),
    ];

    return DfCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(Icons.verified_outlined, size: 18, color: DfColors.textSecondary),
          const SizedBox(width: DfSpacing.xs),
          Expanded(child: Text(widget.column.title, style: text.titleSmall)),
          DfStatusPill(label: approvalStateLabel(l10n, value.state), colorToken: approvalColorToken(value.state), height: 24),
        ]),
        if (value.round > 0) ...[
          const SizedBox(height: DfSpacing.xxs),
          Text(
            [
              l10n.approvalRound(value.round),
              if (value.isPending && value.step != null) l10n.approvalStepOf(value.step! + 1, steps.length),
              if (current?.submittedBy != null) l10n.approvalSubmittedBy(_name(current!.submittedBy!)),
              if (value.isPending && value.dueAt != null)
                value.dueAt!.isBefore(DateTime.now()) ? l10n.approvalOverdue : l10n.approvalDue(DfFormat.monthDay(context, value.dueAt!.toLocal())),
            ].join(' · '),
            style: text.labelSmall,
          ),
        ],
        const SizedBox(height: DfSpacing.sm),
        if (steps.isEmpty)
          Text(l10n.approvalNoSteps, style: text.bodySmall)
        else
          for (final (index, step) in steps.indexed) stepRow(index, step),
        if (previous.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(l10n.approvalHistory, style: text.labelMedium),
            children: [
              for (final round in previous)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${l10n.approvalRound(round.round)} · ${approvalStateLabel(l10n, round.outcome ?? 'pending')}'),
                  subtitle: Text([
                    for (final d in round.decisions)
                      '${d.decision == 'approved' ? l10n.approvalDecisionApproved(_name(d.userId)) : l10n.approvalDecisionRejected(_name(d.userId))}${d.comment != null ? ' — “${d.comment}”' : ''}',
                  ].join('\n')),
                ),
            ],
          ),
        if (value.state == 'not_started' && _viewer.canSubmit) ...[
          Text(l10n.approvalSubmitHint(context.term.item.one), style: text.bodySmall),
          const SizedBox(height: DfSpacing.xs),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: DfSpacing.xs),
          Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: actions),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------------ My Work

/// One row of My Work's "Awaiting my approval".
class AwaitingApproval {
  const AwaitingApproval({
    required this.itemId,
    required this.itemName,
    this.boardId = '',
    required this.boardName,
    required this.columnTitle,
    required this.step,
    required this.stepName,
    required this.stepCount,
    this.dueAt,
    this.overdue = false,
  });

  final String itemId;
  final String itemName;
  final String boardId;
  final String boardName;
  final String columnTitle;
  final int step;
  final String stepName;
  final int stepCount;
  final DateTime? dueAt;
  final bool overdue;

  factory AwaitingApproval.fromJson(Map<String, dynamic> json) => AwaitingApproval(
        itemId: json['itemId'] as String,
        itemName: json['itemName'] as String? ?? '',
        boardId: json['boardId'] as String? ?? '',
        boardName: json['boardName'] as String? ?? '',
        columnTitle: json['columnTitle'] as String? ?? '',
        step: (json['step'] as num?)?.toInt() ?? 0,
        stepName: json['stepName'] as String? ?? '',
        stepCount: (json['stepCount'] as num?)?.toInt() ?? 0,
        dueAt: DateTime.tryParse(json['dueAt'] as String? ?? ''),
        overdue: json['overdue'] == true,
      );
}

/// "Awaiting my approval" — shown above the date buckets when non-empty.
class AwaitingApprovalSection extends StatelessWidget {
  const AwaitingApprovalSection({super.key, required this.items});

  final List<AwaitingApproval> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.verified_outlined, size: 16, color: DfColors.textSecondary),
          const SizedBox(width: DfSpacing.xs),
          Text(l10n.myWorkAwaitingApproval, style: text.titleMedium),
          const SizedBox(width: DfSpacing.xs),
          Text('${items.length}', style: text.labelSmall),
        ]),
        const SizedBox(height: DfSpacing.xs),
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
            child: DfCard(
              padding: const EdgeInsets.all(DfSpacing.sm),
              onTap: () => context.push('/items/${a.itemId}'),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.itemName, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                    const SizedBox(height: 2),
                    Text('${a.boardName} · ${a.columnTitle} · ${l10n.approvalStepOf(a.step + 1, a.stepCount)} ${a.stepName}', style: text.labelSmall),
                  ]),
                ),
                if (a.overdue)
                  DfStatusPill(label: l10n.approvalOverdue, colorToken: 'red', height: 22)
                else if (a.dueAt != null)
                  Text(l10n.approvalDue(DfFormat.monthDay(context, a.dueAt!.toLocal())), style: text.labelSmall),
              ]),
            ),
          ),
      ]),
    );
  }
}
