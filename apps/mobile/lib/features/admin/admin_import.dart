import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../home/home_providers.dart';
import 'admin_api.dart';
import 'admin_common.dart';

final adminStorageProvider = FutureProvider.autoDispose<StorageUsage>((ref) => ref.watch(adminApiProvider).storage());

/// Picks the file to import; overridden in widget tests.
final importFilePickerProvider = Provider<Future<({String name, List<int> bytes})?> Function()>((ref) => () async {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'tsv', 'txt', 'xlsx'],
        withData: true,
      );
      final file = picked?.files.firstOrNull;
      if (file == null || file.bytes == null) return null;
      return (name: file.name, bytes: file.bytes!.toList());
    });

/// "Status", "People", … for an importable column type.
String importTypeLabel(AppLocalizations l10n, String type) => switch (type) {
      'text' => l10n.admTypeText,
      'long_text' => l10n.admTypeLongText,
      'number' => l10n.admTypeNumber,
      'status' => l10n.admTypeStatus,
      'dropdown' => l10n.admTypeDropdown,
      'tags' => l10n.admTypeTags,
      'people' => l10n.admTypePeople,
      'date' => l10n.admTypeDate,
      'timeline' => l10n.admTypeTimeline,
      'checkbox' => l10n.admTypeCheckbox,
      'email' => l10n.admTypeEmail,
      'phone' => l10n.admTypePhone,
      'link' => l10n.admTypeLink,
      'location' => l10n.admTypeLocation,
      'rating' => l10n.admTypeRating,
      _ => type,
    };

/// Import wizard, board Excel export and storage usage.
class AdminImportExportSection extends ConsumerWidget {
  const AdminImportExportSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      key: const ValueKey('admin-data'),
      padding: const EdgeInsets.all(DfSpacing.md),
      children: const [ImportWizard(), _ExportCard(), _StorageCard()],
    );
  }
}

enum ImportStep { pick, mapping, confirm, progress }

/// Upload CSV / Excel / Jira CSV / monday.com Excel → preview with detected
/// column types and editable mappings (types, titles, status labels, people)
/// → confirm → progress (job polling) → row errors.
class ImportWizard extends ConsumerStatefulWidget {
  const ImportWizard({super.key});

  @override
  ConsumerState<ImportWizard> createState() => ImportWizardState();
}

class ImportWizardState extends ConsumerState<ImportWizard> {
  ImportStep step = ImportStep.pick;
  String _source = 'auto';
  bool _busy = false;
  String? _error;
  ImportJob? _job;
  String? _fileName;

  // Mapping state.
  int _nameColumn = 0;
  int? _groupColumn;
  List<ImportColumnMapping> columns = [];
  bool _newBoard = true;
  final _boardName = TextEditingController();
  String? _workspaceId;
  String? _boardId;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    _boardName.dispose();
    super.dispose();
  }

  ImportPreview get _preview => _job!.preview!;

  Future<void> _pickAndUpload() async {
    final file = await ref.read(importFilePickerProvider)();
    if (file == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final job = await ref.read(adminApiProvider).uploadImport(bytes: file.bytes, fileName: file.name, source: _source);
      if (!mounted) return;
      final suggested = job.preview?.suggestedMapping ?? const {};
      setState(() {
        _job = job;
        _fileName = file.name;
        _nameColumn = (suggested['nameColumn'] as num?)?.toInt() ?? 0;
        final groups = (suggested['groupColumns'] as List<dynamic>? ?? const []);
        _groupColumn = groups.isEmpty ? null : (groups.last as num).toInt();
        columns = (suggested['columns'] as List<dynamic>? ?? const []).map((c) => ImportColumnMapping.fromJson(c as Map<String, dynamic>)).toList();
        _boardName.text = job.preview?.boardName ?? file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
        step = ImportStep.mapping;
      });
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The body for `POST /imports/:id/start`.
  Map<String, dynamic> mappingBody() {
    final suggested = Map<String, dynamic>.from(_preview.suggestedMapping);
    return {
      ...suggested,
      'target': _newBoard
          ? {
              'newBoard': {'name': _boardName.text.trim(), 'workspaceId': ?_workspaceId},
            }
          : {'boardId': _boardId},
      'nameColumn': _nameColumn,
      'groupColumns': [?_groupColumn],
      'columns': [for (final c in columns) if (c.index != _nameColumn) c.toJson()],
    };
  }

  bool get _targetValid => _newBoard ? _boardName.text.trim().isNotEmpty : _boardId != null;

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final job = await ref.read(adminApiProvider).startImport(_job!.id, mappingBody());
      if (!mounted) return;
      setState(() {
        _job = job;
        step = ImportStep.progress;
      });
      _schedulePoll();
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _schedulePoll() {
    _poll?.cancel();
    if (_job == null || _job!.finished) return;
    _poll = Timer(ref.read(adminPollIntervalProvider), () async {
      try {
        final next = await ref.read(adminApiProvider).importStatus(_job!.id);
        if (!mounted) return;
        setState(() => _job = ImportJob(
              id: next.id,
              status: next.status,
              fileName: next.fileName,
              boardId: next.boardId,
              preview: _job!.preview,
              totalRows: next.totalRows,
              processedRows: next.processedRows,
              createdItems: next.createdItems,
              createdSubitems: next.createdSubitems,
              errorCount: next.errorCount,
              percent: next.percent,
              errors: next.errors,
              failureReason: next.failureReason,
            ));
      } catch (_) {
        // Keep polling through a hiccup.
      }
      if (mounted) _schedulePoll();
    });
  }

  Future<void> _reset() async {
    _poll?.cancel();
    final job = _job;
    if (job != null && job.status == 'uploaded') {
      try {
        await ref.read(adminApiProvider).discardImport(job.id);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      step = ImportStep.pick;
      _job = null;
      _error = null;
      columns = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final body = switch (step) {
      ImportStep.pick => _pickStep(context),
      ImportStep.mapping => _mappingStep(context),
      ImportStep.confirm => _confirmStep(context),
      ImportStep.progress => _progressStep(context),
    };
    return AdminCard(
      key: const ValueKey('import-wizard'),
      title: l10n.admImportTitle,
      subtitle: l10n.admImportBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _StepIndicator(step: step),
        const SizedBox(height: DfSpacing.sm),
        body,
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: DfSpacing.xs),
            child: Text(_error!, key: const ValueKey('import-error'), style: text.bodySmall?.copyWith(color: DfColors.danger)),
          ),
      ]),
    );
  }

  Widget _pickStep(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.admImportFormats, style: text.bodySmall),
      const SizedBox(height: DfSpacing.sm),
      Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<String>(
            key: const ValueKey('import-source'),
            initialValue: _source,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.admImportSource, isDense: true),
            items: [
              DropdownMenuItem(value: 'auto', child: Text(l10n.admImportSourceAuto)),
              const DropdownMenuItem(value: 'csv', child: Text('CSV')),
              const DropdownMenuItem(value: 'xlsx', child: Text('Excel (.xlsx)')),
              const DropdownMenuItem(value: 'jira', child: Text('Jira CSV')),
              const DropdownMenuItem(value: 'monday', child: Text('monday.com Excel')),
            ],
            onChanged: (v) => setState(() => _source = v ?? 'auto'),
          ),
        ),
        DfButton(
          key: const ValueKey('import-pick'),
          label: l10n.admImportChooseFile,
          expand: false,
          height: 40,
          loading: _busy,
          icon: const Icon(Icons.upload_file_rounded, size: 18),
          onPressed: _pickAndUpload,
        ),
      ]),
    ]);
  }

  Widget _mappingStep(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final preview = _preview;
    final workspaces = ref.watch(workspacesProvider).valueOrNull ?? const <WorkspaceSummary>[];
    final headers = preview.headers;
    final byIndex = {for (final c in preview.columns) c.index: c};
    return Column(key: const ValueKey('import-mapping'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.admImportDetected(_fileName ?? '', _sourceLabel(l10n, preview.source)), style: text.titleSmall),
      for (final w in preview.warnings) Text('• $w', style: text.bodySmall?.copyWith(color: DfColors.statusAmber)),
      const SizedBox(height: DfSpacing.sm),
      // Target board.
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: true, label: Text(l10n.admImportNewBoard(context.term.board.one))),
          ButtonSegment(value: false, label: Text(l10n.admImportExistingBoard(context.term.board.one))),
        ],
        selected: {_newBoard},
        onSelectionChanged: (s) => setState(() => _newBoard = s.first),
      ),
      const SizedBox(height: DfSpacing.xs),
      if (_newBoard)
        Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, children: [
          SizedBox(
            width: 280,
            child: TextField(
              key: const ValueKey('import-board-name'),
              controller: _boardName,
              decoration: InputDecoration(labelText: l10n.admImportBoardName(context.term.board.oneCap), isDense: true),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<String?>(
              initialValue: _workspaceId,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.term.workspace.oneCap, isDense: true),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(l10n.admImportDefaultWorkspace(context.term.workspace.one, context.term.workspace.oneCap))),
                for (final w in workspaces) DropdownMenuItem<String?>(value: w.id, child: Text(w.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _workspaceId = v),
            ),
          ),
        ])
      else
        DropdownButtonFormField<String>(
          key: const ValueKey('import-existing-board'),
          initialValue: _boardId,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.term.board.oneCap, isDense: true),
          items: [
            for (final w in workspaces)
              for (final b in w.boards) DropdownMenuItem(value: b.id, child: Text('${w.name} / ${b.name}', overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _boardId = v),
        ),
      const SizedBox(height: DfSpacing.sm),
      Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, children: [
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<int>(
            key: const ValueKey('import-name-column'),
            initialValue: _nameColumn,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.admImportNameColumn(context.term.item.oneCap), isDense: true),
            items: [for (var i = 0; i < headers.length; i++) DropdownMenuItem(value: i, child: Text(headers[i], overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _nameColumn = v ?? _nameColumn),
          ),
        ),
        if (preview.source != 'monday')
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<int?>(
              key: const ValueKey('import-group-column'),
              initialValue: _groupColumn,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.admImportGroupColumn(context.term.group.many), isDense: true),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(l10n.admImportNoGrouping)),
                for (var i = 0; i < headers.length; i++) DropdownMenuItem<int?>(value: i, child: Text(headers[i], overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _groupColumn = v),
            ),
          ),
      ]),
      const SizedBox(height: DfSpacing.sm),
      Text(l10n.admImportColumns, style: text.labelMedium),
      for (final c in columns)
        if (c.index != _nameColumn && c.index != _groupColumn)
          ImportColumnRow(
            key: ValueKey('import-col-${c.index}'),
            mapping: c,
            preview: byIndex[c.index],
            header: c.index < headers.length ? headers[c.index] : '#${c.index}',
            onChanged: () => setState(() {}),
          ),
      const SizedBox(height: DfSpacing.sm),
      Row(children: [
        TextButton(onPressed: _reset, child: Text(l10n.commonCancel)),
        const Spacer(),
        DfButton(
          key: const ValueKey('import-next'),
          label: l10n.admNext,
          expand: false,
          height: 40,
          onPressed: _targetValid ? () => setState(() => step = ImportStep.confirm) : null,
        ),
      ]),
    ]);
  }

  Widget _confirmStep(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final active = columns.where((c) => c.index != _nameColumn && c.index != _groupColumn && c.action != 'skip').toList();
    final skipped = columns.where((c) => c.index != _nameColumn && c.index != _groupColumn && c.action == 'skip').length;
    final renamed = active.fold<int>(0, (n, c) => n + c.valueMap.length);
    final targetName = _newBoard
        ? _boardName.text.trim()
        : (ref.read(workspacesProvider).valueOrNull ?? const <WorkspaceSummary>[])
                .expand((w) => w.boards)
                .where((b) => b.id == _boardId)
                .firstOrNull
                ?.name ??
            '';
    return Column(key: const ValueKey('import-confirm'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(_newBoard ? l10n.admImportIntoNew(targetName, context.term.board.one, context.term.board.oneCap) : l10n.admImportIntoExisting(targetName), style: text.titleSmall),
      const SizedBox(height: DfSpacing.xxs),
      Text(l10n.admImportSummary(active.length, skipped), style: text.bodySmall),
      if (renamed > 0) Text(l10n.admImportValuesRemapped(renamed), style: text.bodySmall),
      Text(l10n.admImportWorkflowNote, style: text.bodySmall),
      const SizedBox(height: DfSpacing.sm),
      Row(children: [
        TextButton(onPressed: () => setState(() => step = ImportStep.mapping), child: Text(l10n.admBack)),
        const Spacer(),
        DfButton(key: const ValueKey('import-start'), label: l10n.admImportStart, expand: false, height: 40, loading: _busy, onPressed: _start),
      ]),
    ]);
  }

  Widget _progressStep(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final job = _job!;
    return Column(key: const ValueKey('import-progress'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (job.running) ...[
        LinearProgressIndicator(value: job.totalRows == 0 ? null : job.percent / 100),
        const SizedBox(height: DfSpacing.xs),
        Text(l10n.admImportProgress(job.processedRows, job.totalRows), style: text.bodySmall),
      ] else if (job.status == 'failed')
        Text(l10n.admImportFailed(job.failureReason ?? ''), key: const ValueKey('import-failed'), style: text.titleSmall?.copyWith(color: DfColors.danger))
      else
        Text(
          l10n.admImportDone(job.createdItems, job.createdSubitems, context.term.item.many, context.term.item.manyCap, context.term.subitem.many, context.term.subitem.manyCap),
          key: const ValueKey('import-done'),
          style: text.titleSmall?.copyWith(color: DfColors.success),
        ),
      if (job.errorCount > 0) ...[
        const SizedBox(height: DfSpacing.sm),
        Text(l10n.admImportRowErrors(job.errorCount), style: text.labelMedium),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: ListView(
            key: const ValueKey('import-errors'),
            shrinkWrap: true,
            children: [
              for (final e in job.errors)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    e.column == null ? l10n.admImportRowError(e.row, e.message) : l10n.admImportCellError(e.row, e.column!, e.message),
                    style: text.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ],
      if (job.finished) ...[
        const SizedBox(height: DfSpacing.sm),
        Wrap(spacing: DfSpacing.sm, children: [
          if (job.boardId != null && job.status == 'completed')
            DfButton(
              key: const ValueKey('import-open-board'),
              label: l10n.admImportOpenBoard(context.term.board.one),
              expand: false,
              height: 40,
              onPressed: () => context.go('/boards/${job.boardId}'),
            ),
          DfButton(label: l10n.admImportAnother, variant: DfButtonVariant.outline, expand: false, height: 40, onPressed: _reset),
        ]),
      ],
    ]);
  }

  String _sourceLabel(AppLocalizations l10n, String source) => switch (source) {
        'jira' => 'Jira CSV',
        'monday' => 'monday.com Excel',
        'xlsx' => 'Excel',
        _ => 'CSV',
      };
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step});

  final ImportStep step;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labels = [l10n.admImportStepUpload, l10n.admImportStepMap, l10n.admImportStepConfirm, l10n.admImportStepRun];
    final text = Theme.of(context).textTheme;
    return Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xxs, children: [
      for (var i = 0; i < labels.length; i++)
        Text(
          '${i + 1}. ${labels[i]}',
          style: text.labelMedium?.copyWith(
            color: i == step.index ? DfColors.primary : (i < step.index ? DfColors.success : DfColors.textTertiary),
            fontWeight: i == step.index ? FontWeight.w700 : null,
          ),
        ),
    ]);
  }
}

/// One source column in the mapping step: import or skip, type, title,
/// detected-type statistics, and (status / dropdown / tags / people) a
/// value map so labels can be renamed or merged and names pointed at members.
class ImportColumnRow extends StatelessWidget {
  const ImportColumnRow({super.key, required this.mapping, required this.preview, required this.header, required this.onChanged});

  final ImportColumnMapping mapping;
  final ImportColumnPreview? preview;
  final String header;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final p = preview;
    final skip = mapping.action == 'skip';
    final mappedExisting = mapping.action == 'map';
    final type = mapping.type ?? p?.suggestedType ?? 'text';
    final stats = [
      if (p != null) l10n.admImportDetectedType(importTypeLabel(l10n, p.suggestedType)),
      if (p?.dateParseRate != null) l10n.admImportDateRate((p!.dateParseRate! * 100).round()),
      if (p?.peopleMatchRate != null) l10n.admImportPeopleRate((p!.peopleMatchRate! * 100).round()),
      if (p != null && p.emptyCount > 0) l10n.admImportEmpty(p.emptyCount),
    ];
    return Container(
      margin: const EdgeInsets.only(top: DfSpacing.xs),
      padding: const EdgeInsets.all(DfSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? DfColors.borderDark : DfColors.border),
        borderRadius: BorderRadius.circular(DfRadius.md),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(header, style: text.titleSmall),
              if (p != null && p.samples.isNotEmpty)
                Text(p.samples.take(3).join(' · '), style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (stats.isNotEmpty) Text(stats.join(' · '), style: text.labelSmall),
            ]),
          ),
          Switch(
            key: ValueKey('import-col-on-${mapping.index}'),
            value: !skip,
            onChanged: (on) {
              mapping.action = on ? (mappedExisting || mapping.extra.containsKey('columnId') ? 'map' : 'create') : 'skip';
              if (on && mapping.action == 'create') {
                mapping.type ??= p?.suggestedType ?? 'text';
                mapping.title ??= header;
              }
              onChanged();
            },
          ),
        ]),
        if (!skip && mappedExisting) Text(l10n.admImportMappedExisting, style: text.bodySmall),
        if (!skip && !mappedExisting) ...[
          const SizedBox(height: DfSpacing.xs),
          Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, children: [
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                key: ValueKey('import-col-type-${mapping.index}'),
                initialValue: importableTypes.contains(type) ? type : 'text',
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.admImportType, isDense: true),
                items: [for (final t in importableTypes) DropdownMenuItem(value: t, child: Text(importTypeLabel(l10n, t)))],
                onChanged: (v) {
                  mapping.type = v;
                  if (!valueMappedTypes.contains(v)) mapping.valueMap.clear();
                  onChanged();
                },
              ),
            ),
            SizedBox(
              width: 220,
              child: TextFormField(
                key: ValueKey('import-col-title-${mapping.index}'),
                initialValue: mapping.title ?? header,
                decoration: InputDecoration(labelText: l10n.admImportColumnTitle, isDense: true),
                onChanged: (v) {
                  mapping.title = v.trim().isEmpty ? header : v.trim();
                  onChanged();
                },
              ),
            ),
          ]),
          if (valueMappedTypes.contains(type) && (p?.distinctValues.isNotEmpty ?? false))
            _ValueMapEditor(mapping: mapping, values: p!.distinctValues, type: type, onChanged: onChanged),
        ],
      ]),
    );
  }
}

class _ValueMapEditor extends StatelessWidget {
  const _ValueMapEditor({required this.mapping, required this.values, required this.type, required this.onChanged});

  final ImportColumnMapping mapping;
  final List<String> values;
  final String type;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final people = type == 'people';
    return ExpansionTile(
      key: ValueKey('import-values-${mapping.index}'),
      tilePadding: EdgeInsets.zero,
      title: Text(people ? l10n.admImportPeopleValues(values.length) : l10n.admImportLabelValues(values.length), style: text.labelMedium),
      subtitle: Text(people ? l10n.admImportPeopleHint : l10n.admImportLabelHint, style: text.bodySmall),
      children: [
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xxs),
            child: Row(children: [
              Expanded(child: Text(v, style: text.bodySmall, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.arrow_forward_rounded, size: 14, color: DfColors.textTertiary),
              const SizedBox(width: DfSpacing.xs),
              Expanded(
                child: TextFormField(
                  key: ValueKey('import-value-${mapping.index}-$v'),
                  initialValue: mapping.valueMap[v] ?? v,
                  style: text.bodySmall,
                  decoration: InputDecoration(isDense: true, hintText: people ? 'name@agency.gov' : v),
                  onChanged: (next) {
                    if (next == v) {
                      mapping.valueMap.remove(v);
                    } else {
                      mapping.valueMap[v] = next.trim();
                    }
                    onChanged();
                  },
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------- export

class _ExportCard extends ConsumerStatefulWidget {
  const _ExportCard();

  @override
  ConsumerState<_ExportCard> createState() => _ExportCardState();
}

class _ExportCardState extends ConsumerState<_ExportCard> {
  String? _boardId;
  bool _includeUpdates = false;
  ExportJob? _job;
  bool _busy = false;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      final job = await ref.read(adminApiProvider).startExport(_boardId!, includeUpdates: _includeUpdates);
      if (!mounted) return;
      setState(() => _job = job);
      _schedulePoll();
    } catch (e) {
      if (mounted) showAdminError(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  void _schedulePoll() {
    _poll?.cancel();
    final job = _job;
    if (job == null) return;
    if (!job.running) {
      setState(() => _busy = false);
      if (job.status == 'completed') _download(job);
      return;
    }
    _poll = Timer(ref.read(adminPollIntervalProvider), () async {
      try {
        final next = await ref.read(adminApiProvider).exportStatus(job.id);
        if (!mounted) return;
        setState(() => _job = next);
      } catch (_) {}
      if (mounted) _schedulePoll();
    });
  }

  Future<void> _download(ExportJob job) async {
    try {
      final bytes = await ref.read(adminApiProvider).downloadExport(job.id);
      if (mounted) await saveAdminFile(context, ref, job.fileName ?? 'export.xlsx', bytes);
    } catch (e) {
      if (mounted) showAdminError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final workspaces = ref.watch(workspacesProvider).valueOrNull ?? const <WorkspaceSummary>[];
    final job = _job;
    return AdminCard(
      key: const ValueKey('export-card'),
      title: l10n.admExportTitle(context.term.board.one),
      subtitle: l10n.admExportBlurb,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          key: const ValueKey('export-board'),
          initialValue: _boardId,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.term.board.oneCap, isDense: true),
          items: [
            for (final w in workspaces)
              for (final b in w.boards) DropdownMenuItem(value: b.id, child: Text('${w.name} / ${b.name}', overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _boardId = v),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _includeUpdates,
          title: Text(l10n.admExportIncludeUpdates(context.term.update.many)),
          onChanged: (v) => setState(() => _includeUpdates = v ?? false),
        ),
        Row(children: [
          DfButton(
            key: const ValueKey('export-start'),
            label: l10n.admExportStart,
            expand: false,
            height: 40,
            loading: _busy,
            icon: const Icon(Icons.table_view_rounded, size: 18),
            onPressed: _boardId == null ? null : _start,
          ),
          const SizedBox(width: DfSpacing.sm),
          if (job != null)
            Expanded(
              child: Text(
                switch (job.status) {
                  'completed' => l10n.admExportReady(job.fileName ?? '', formatBytes(context, job.sizeBytes ?? 0)),
                  'failed' => l10n.admImportFailed(job.failureReason ?? ''),
                  _ => l10n.admExportRunning,
                },
                key: const ValueKey('export-status'),
                style: text.bodySmall,
              ),
            ),
          if (job?.status == 'completed')
            IconButton(tooltip: l10n.admDownload, icon: const Icon(Icons.download_rounded), onPressed: () => _download(job!)),
        ]),
      ]),
    );
  }
}

class _StorageCard extends ConsumerWidget {
  const _StorageCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final usage = ref.watch(adminStorageProvider);
    return AdminCard(
      key: const ValueKey('storage-card'),
      title: l10n.admStorageTitle,
      child: adminAsync(context, usage, retry: () => ref.invalidate(adminStorageProvider), data: (u) {
        return Wrap(spacing: DfSpacing.lg, runSpacing: DfSpacing.sm, children: [
          _Stat(label: l10n.admStorageStored, value: formatBytes(context, u.storedBytes), text: text),
          _Stat(label: l10n.admStorageFiles, value: DfFormat.number(context, u.files), text: text),
          _Stat(label: l10n.admStorageVersions, value: DfFormat.number(context, u.versions), text: text),
          _Stat(label: l10n.admStorageAllVersions, value: formatBytes(context, u.versionBytes), text: text),
        ]);
      }),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.text});

  final String label;
  final String value;
  final TextTheme text;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: text.titleLarge),
        Text(label, style: text.bodySmall),
      ]);
}
