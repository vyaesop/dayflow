/// Releases (fix versions): the list, create/edit, releasing with a choice
/// for unresolved items, release notes (grouped by item type, copyable as
/// text or Markdown) and the per-item fix-version picker.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_date_picker.dart';
import '../../ui/widgets/df_misc.dart';
import 'agile_models.dart';
import 'agile_repository.dart';

class ReleasesView extends ConsumerWidget {
  const ReleasesView({super.key, required this.boardId, required this.canEdit});

  final String boardId;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(releasesProvider(boardId));
    final repo = ref.read(agileRepositoryProvider);

    Future<void> guard(Future<void> Function() action) async {
      try {
        await action();
      } on ApiException catch (e) {
        if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
      } finally {
        refreshAgile(ref, boardId);
      }
    }

    Future<void> onAction(Release r, String action, List<Release> all) async {
      switch (action) {
        case 'notes':
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReleaseNotesScreen(releaseId: r.id)));
        case 'edit':
          final body = await showReleaseEditor(context, release: r);
          if (body != null) await guard(() => repo.updateRelease(r.id, body));
        case 'release':
          await guard(() async {
            final done = await releaseWithChoice(context, repo, r, all);
            if (done && context.mounted) showDfToast(context, l10n.agileReleaseDone(r.name));
          });
        case 'unrelease':
          await guard(() => repo.unrelease(r.id));
        case 'delete':
          final ok = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l10n.agileDeleteReleaseTitle(r.name)),
              content: Text(l10n.agileDeleteReleaseBody(context.term.item.many, context.term.item.manyCap)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: DfColors.danger),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l10n.commonDelete),
                ),
              ],
            ),
          );
          if (ok == true) await guard(() => repo.deleteRelease(r.id));
      }
    }

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (releases) => DfMaxWidth(
        maxWidth: 1000,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, DfSpacing.xxl),
          children: [
            Row(children: [
              Expanded(child: Text(l10n.agileReleases, style: Theme.of(context).textTheme.titleMedium)),
              if (canEdit)
                FilledButton.tonalIcon(
                  key: const ValueKey('new-release'),
                  onPressed: () async {
                    final body = await showReleaseEditor(context);
                    if (body != null) await guard(() => repo.createRelease(boardId, body));
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.agileNewRelease),
                ),
            ]),
            const SizedBox(height: DfSpacing.sm),
            if (releases.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: DfSpacing.xxl),
                child: Column(children: [
                  const Icon(Icons.new_releases_outlined, size: 40, color: DfColors.textTertiary),
                  const SizedBox(height: DfSpacing.xs),
                  Text(l10n.agileNoReleases(context.term.item.many), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
            for (final r in releases) ...[
              _ReleaseCard(release: r, canEdit: canEdit, onAction: (a) => onAction(r, a, releases)),
              const SizedBox(height: DfSpacing.xs),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.release, required this.canEdit, required this.onAction});

  final Release release;
  final bool canEdit;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final r = release;
    final color = r.released ? DfColors.statusGreen : DfColors.statusBlue;
    final dates = [
      if (r.startDate != null) DfFormat.monthDay(context, r.startDate!),
      if (r.releaseDate != null) DfFormat.date(context, r.releaseDate!),
    ].join(' – ');
    return DfCard(
      onTap: () => onAction('notes'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(r.released ? Icons.verified_rounded : Icons.new_releases_outlined, color: color, size: 20),
          const SizedBox(width: DfSpacing.xs),
          Expanded(child: Text(r.name, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(DfRadius.pill)),
            child: Text(r.released ? l10n.agileReleased : l10n.agileUnreleased, style: text.labelSmall?.copyWith(color: color)),
          ),
          PopupMenuButton<String>(
            tooltip: l10n.agileReleaseOptions,
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(value: 'notes', child: Text(l10n.agileReleaseNotes)),
              if (canEdit) ...[
                PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
                if (!r.released) PopupMenuItem(value: 'release', child: Text(l10n.agileRelease)),
                if (r.released) PopupMenuItem(value: 'unrelease', child: Text(l10n.agileUnrelease)),
                PopupMenuItem(value: 'delete', child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger))),
              ],
            ],
          ),
        ]),
        if (dates.isNotEmpty) Text(dates, style: text.bodySmall),
        if (r.description != null && r.description!.isNotEmpty) ...[
          const SizedBox(height: DfSpacing.xxs),
          Text(r.description!, style: text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
        const SizedBox(height: DfSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(DfRadius.pill),
          child: LinearProgressIndicator(
            value: r.progress,
            minHeight: 6,
            color: DfColors.statusGreen,
            backgroundColor: DfColors.statusGrey.withValues(alpha: 0.35),
            semanticsLabel: l10n.agileProgressLabel((r.progress * 100).round()),
          ),
        ),
        const SizedBox(height: DfSpacing.xxs),
        Text(l10n.agileItemsDone(r.doneCount, r.itemCount), style: text.bodySmall),
      ]),
    );
  }
}

// ------------------------------------------------------------------ editor

Future<Map<String, dynamic>?> showReleaseEditor(BuildContext context, {Release? release}) =>
    showDialog<Map<String, dynamic>>(context: context, builder: (_) => _ReleaseEditor(release: release));

class _ReleaseEditor extends StatefulWidget {
  const _ReleaseEditor({this.release});

  final Release? release;

  @override
  State<_ReleaseEditor> createState() => _ReleaseEditorState();
}

class _ReleaseEditorState extends State<_ReleaseEditor> {
  late final _name = TextEditingController(text: widget.release?.name ?? '');
  late final _description = TextEditingController(text: widget.release?.description ?? '');
  late DateTime? _start = widget.release?.startDate;
  late DateTime? _date = widget.release?.releaseDate;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final picked = await showDfDatePicker(
      context: context,
      initialDate: (start ? _start : _date) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => start ? _start = picked : _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.release != null;
    Widget date(String label, DateTime? value, bool start) => InkWell(
          onTap: () => _pick(start),
          child: InputDecorator(
            decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event_outlined, size: 18)),
            child: Text(value == null ? l10n.agileNoDate : DfFormat.date(context, value), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        );
    return AlertDialog(
      title: Text(editing ? l10n.agileEditRelease : l10n.agileNewRelease),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('release-name'),
              controller: _name,
              autofocus: !editing,
              decoration: InputDecoration(labelText: l10n.agileReleaseName, hintText: 'v1.0', errorText: _error),
            ),
            const SizedBox(height: DfSpacing.sm),
            TextField(controller: _description, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: l10n.agileReleaseDescription)),
            const SizedBox(height: DfSpacing.sm),
            Row(children: [
              Expanded(child: date(l10n.agileReleaseStartDate, _start, true)),
              const SizedBox(width: DfSpacing.xs),
              Expanded(child: date(l10n.agileReleaseDate, _date, false)),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              setState(() => _error = l10n.agileReleaseNameRequired);
              return;
            }
            final description = _description.text.trim();
            Navigator.pop(context, <String, dynamic>{
              'name': name,
              if (description.isNotEmpty) 'description': description else if (editing) 'description': null,
              if (_start != null) 'startDate': ymd(_start!) else if (editing) 'startDate': null,
              if (_date != null) 'releaseDate': ymd(_date!) else if (editing) 'releaseDate': null,
            });
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- release

/// Releases [release]. When the API reports unresolved items, asks what to do
/// with them (move to another version / remove / keep) and retries. Returns
/// true when released.
Future<bool> releaseWithChoice(BuildContext context, AgileRepository repo, Release release, List<Release> all) async {
  try {
    await repo.release(release.id);
    return true;
  } on ApiException catch (e) {
    if (e.data?['code'] != releaseHasUnresolvedItems || !context.mounted) rethrow;
    final unresolved = [
      for (final i in (e.data?['unresolvedItems'] as List<dynamic>? ?? const []))
        if (i is Map<String, dynamic>) ReleaseNoteItem.fromJson(i),
    ];
    final targets = all.where((r) => r.id != release.id && !r.released).toList();
    final choice = await showDialog<({String unresolved, String? moveTo})>(
      context: context,
      builder: (_) => UnresolvedItemsDialog(release: release, items: unresolved, targets: targets),
    );
    if (choice == null) return false;
    await repo.release(release.id, unresolved: choice.unresolved, moveToReleaseId: choice.moveTo);
    return true;
  }
}

class UnresolvedItemsDialog extends StatefulWidget {
  const UnresolvedItemsDialog({super.key, required this.release, required this.items, required this.targets});

  final Release release;
  final List<ReleaseNoteItem> items;

  /// Unreleased versions the items can move to.
  final List<Release> targets;

  @override
  State<UnresolvedItemsDialog> createState() => _UnresolvedItemsDialogState();
}

class _UnresolvedItemsDialogState extends State<UnresolvedItemsDialog> {
  late String _choice = widget.targets.isEmpty ? 'remove' : 'move';
  late String? _moveTo = widget.targets.firstOrNull?.id;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(l10n.agileUnresolvedTitle(widget.items.length, context.term.item.one, context.term.item.many)),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.agileUnresolvedBody(widget.release.name, context.term.item.many, context.term.item.manyCap), style: text.bodyMedium),
            const SizedBox(height: DfSpacing.xs),
            for (final i in widget.items.take(8))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  const Icon(Icons.radio_button_unchecked_rounded, size: 14, color: DfColors.textTertiary),
                  const SizedBox(width: DfSpacing.xs),
                  Expanded(child: Text('${i.name} (#${i.serial})', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (i.statusLabel != null) DfStatusPill(label: i.statusLabel!, colorToken: i.statusColor ?? 'grey', height: 20),
                ]),
              ),
            if (widget.items.length > 8) Text(l10n.agileAndMore(widget.items.length - 8), style: text.bodySmall),
            const SizedBox(height: DfSpacing.sm),
            RadioGroup<String>(
              groupValue: _choice,
              onChanged: (v) => setState(() => _choice = v ?? _choice),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (widget.targets.isNotEmpty) ...[
                  RadioListTile<String>(value: 'move', contentPadding: EdgeInsets.zero, title: Text(l10n.agileUnresolvedMove)),
                  if (_choice == 'move')
                    DropdownButton<String>(
                      isExpanded: true,
                      value: _moveTo,
                      items: [for (final r in widget.targets) DropdownMenuItem(value: r.id, child: Text(r.name))],
                      onChanged: (v) => setState(() => _moveTo = v),
                    ),
                ],
                RadioListTile<String>(value: 'remove', contentPadding: EdgeInsets.zero, title: Text(l10n.agileUnresolvedRemove)),
                RadioListTile<String>(value: 'keep', contentPadding: EdgeInsets.zero, title: Text(l10n.agileUnresolvedKeep)),
              ]),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.commonCancel)),
        FilledButton(
          onPressed: () => Navigator.pop(context, (unresolved: _choice, moveTo: _choice == 'move' ? _moveTo : null)),
          child: Text(l10n.agileRelease),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- notes

class ReleaseNotesScreen extends ConsumerWidget {
  const ReleaseNotesScreen({super.key, required this.releaseId});

  final String releaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(releaseNotesProvider(releaseId));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.agileReleaseNotes)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (notes) => ReleaseNotesView(notes: notes),
      ),
    );
  }
}

/// Release notes grouped by item type, with copy-as-text / copy-as-Markdown.
class ReleaseNotesView extends StatelessWidget {
  const ReleaseNotesView({super.key, required this.notes});

  final ReleaseNotes notes;

  String _groupName(BuildContext context, ReleaseNoteGroup g) => g.typeId == null ? context.l10n.agileOtherType : g.name;

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) showDfToast(context, context.l10n.agileCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final groups = notes.groups.where((g) => g.items.isNotEmpty).toList();
    final r = notes.release;
    return DfMaxWidth(
      child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Text(r.name, style: text.headlineSmall),
          const SizedBox(height: DfSpacing.xxs),
          Text(
            [
              r.released ? l10n.agileReleased : l10n.agileUnreleased,
              if (r.releaseDate != null) DfFormat.date(context, r.releaseDate!),
              l10n.agileItemsDone(notes.doneItems, notes.totalItems),
            ].join(' · '),
            style: text.bodySmall,
          ),
          if (r.description != null && r.description!.isNotEmpty) ...[
            const SizedBox(height: DfSpacing.xs),
            Text(r.description!, style: text.bodyMedium),
          ],
          const SizedBox(height: DfSpacing.sm),
          Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
            OutlinedButton.icon(
              key: const ValueKey('copy-text'),
              onPressed: () => _copy(context, notes.plainText(groupName: (g) => _groupName(context, g))),
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(l10n.agileCopyText),
            ),
            OutlinedButton.icon(
              key: const ValueKey('copy-markdown'),
              onPressed: () => _copy(context, notes.markdown),
              icon: const Icon(Icons.code_rounded, size: 16),
              label: Text(l10n.agileCopyMarkdown),
            ),
          ]),
          const SizedBox(height: DfSpacing.md),
          if (groups.isEmpty) Text(l10n.agileReleaseNoItems(context.term.item.many), style: text.bodySmall),
          for (final g in groups) ...[
            Row(children: [
              Icon(itemTypeIcon(g.icon), size: 18, color: DfColors.token(g.color)),
              const SizedBox(width: DfSpacing.xs),
              Text('${_groupName(context, g)} (${g.items.length})', style: text.titleMedium),
            ]),
            const SizedBox(height: DfSpacing.xxs),
            for (final i in g.items)
              Padding(
                padding: const EdgeInsets.only(left: DfSpacing.lg, top: 2, bottom: 2),
                child: Row(children: [
                  Icon(
                    i.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: i.done ? DfColors.statusGreen : DfColors.textTertiary,
                    semanticLabel: i.done ? l10n.agileDone : l10n.agileNotDone,
                  ),
                  const SizedBox(width: DfSpacing.xs),
                  Expanded(child: Text(i.name, style: text.bodyMedium)),
                  Text('#${i.serial}', style: text.labelSmall),
                ]),
              ),
            const SizedBox(height: DfSpacing.sm),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ fix versions

/// Picks an item's fix versions (several). Returns true when saved.
Future<bool> showFixVersionsSheet(BuildContext context, WidgetRef ref, {required String boardId, required AgileItem item}) async {
  final repo = ref.read(agileRepositoryProvider);
  final l10n = context.l10n;
  final releases = await repo.releases(boardId).catchError((Object _) => <Release>[]);
  if (!context.mounted) return false;
  final picked = await showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final selected = {...item.fixVersionIds};
      return StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.all(DfSpacing.md),
              child: Text(l10n.agileFixVersions, style: Theme.of(context).textTheme.titleMedium),
            ),
            if (releases.isEmpty)
              Padding(padding: const EdgeInsets.all(DfSpacing.md), child: Text(l10n.agileNoReleases(context.term.item.many))),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final r in releases)
                  CheckboxListTile(
                    value: selected.contains(r.id),
                    title: Text(r.name),
                    subtitle: r.released ? Text(l10n.agileReleased) : null,
                    onChanged: (on) => setState(() => on == true ? selected.add(r.id) : selected.remove(r.id)),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(DfSpacing.md),
              child: FilledButton(onPressed: () => Navigator.pop(context, selected), child: Text(l10n.commonSave)),
            ),
          ]),
        ),
      );
    },
  );
  if (picked == null) return false;
  try {
    await repo.setFixVersions(item.itemId, picked.toList());
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    return false;
  }
}
