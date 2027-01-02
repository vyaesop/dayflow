import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_exception.dart';
import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../home/home_providers.dart';
import 'solution_packs.dart';

/// Admin screen for solution packs: the gallery (preview → install), the
/// installed packs (with upgrades) and export of workspaces/boards as a
/// pack file. See docs/api/solution-packs.md.
class SolutionPacksScreen extends ConsumerWidget {
  const SolutionPacksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final canEdit = ref.watch(orgSettingsProvider).valueOrNull?.canEdit ?? false;
    final back = BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/settings'));
    if (!canEdit) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.packsTitle), leading: back),
        body: Center(child: Text(l10n.packsAdminOnly, key: const ValueKey('packs-admin-only'))),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.packsTitle),
          leading: back,
          bottom: TabBar(tabs: [
            Tab(key: const ValueKey('packs-tab-gallery'), text: l10n.packsTabGallery),
            Tab(key: const ValueKey('packs-tab-installed'), text: l10n.packsTabInstalled),
            Tab(key: const ValueKey('packs-tab-export'), text: l10n.packsTabExport),
          ]),
        ),
        body: const TabBarView(children: [_GalleryTab(), _InstalledTab(), _ExportTab()]),
      ),
    );
  }
}

String _errorText(Object e) => e is ApiException ? e.message : e.toString();

Widget _asyncError(BuildContext context, Object error, VoidCallback retry) => Center(
      child: Padding(
        padding: const EdgeInsets.all(DfSpacing.lg),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_errorText(error), textAlign: TextAlign.center),
          const SizedBox(height: DfSpacing.sm),
          TextButton(onPressed: retry, child: Text(context.l10n.packsRetry)),
        ]),
      ),
    );

/// Contents of a pack (gallery) or of a plan, as short "3 boards · 5 automations" parts.
List<String> _countParts(BuildContext context, Map<String, int> c) {
  final l10n = context.l10n;
  final t = context.term;
  return [
    if ((c['workspaces'] ?? 0) > 0) l10n.packsNounCount(c['workspaces']!, t.workspace.one, t.workspace.many),
    if ((c['folders'] ?? 0) > 0) l10n.packsFolderCount(c['folders']!),
    if ((c['boards'] ?? 0) > 0) l10n.packsNounCount(c['boards']!, t.board.one, t.board.many),
    if ((c['columns'] ?? 0) > 0) l10n.packsColumnCount(c['columns']!),
    if ((c['groups'] ?? 0) > 0) l10n.packsNounCount(c['groups']!, t.group.one, t.group.many),
    if ((c['views'] ?? 0) > 0) l10n.packsViewCount(c['views']!),
    if ((c['workflows'] ?? 0) > 0) l10n.packsWorkflowCount(c['workflows']!),
    if ((c['automations'] ?? 0) > 0) l10n.packsAutomationCount(c['automations']!),
    if ((c['teams'] ?? 0) > 0) l10n.packsTeamCount(c['teams']!),
    if ((c['items'] ?? 0) > 0) l10n.packsNounCount(c['items']!, t.item.one, t.item.many),
  ];
}

// ======================================================================= gallery

class _GalleryTab extends ConsumerWidget {
  const _GalleryTab();

  Future<void> _fromFile(BuildContext context) async {
    final l10n = context.l10n;
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['json'], withData: true);
    final bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null || !context.mounted) return;
    Map<String, dynamic>? doc;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map<String, dynamic> && decoded['format'] == 'dayflow.pack') doc = decoded;
    } catch (_) {}
    if (doc == null) {
      showDfToast(context, l10n.packsInvalidFile, icon: Icons.error_outline_rounded);
      return;
    }
    final manifest = doc['manifest'] as Map<String, dynamic>? ?? const {};
    await showPackInstallSheet(context, PackSource.document(doc), name: manifest['name'] as String? ?? '');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final gallery = ref.watch(packGalleryProvider);
    return DfMaxWidth(
      child: switch (gallery) {
        AsyncData(:final value) => ListView(
            padding: const EdgeInsets.all(DfSpacing.md),
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: const ValueKey('packs-import-file'),
                  onPressed: () => _fromFile(context),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: Text(l10n.packsImportFile),
                ),
              ),
              for (final pack in [...value.where((p) => !p.isTemplate), ...value.where((p) => p.isTemplate)])
                Padding(padding: const EdgeInsets.only(bottom: DfSpacing.sm), child: _PackCard(pack: pack)),
            ],
          ),
        AsyncError(:final error) => _asyncError(context, error, () => ref.invalidate(packGalleryProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack});

  final PackSummary pack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return DfCard(
      key: ValueKey('pack-${pack.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(pack.name, style: text.titleMedium)),
          if (pack.isTemplate) DfStatusPill(label: l10n.packsTemplateBadge, colorToken: 'indigo', height: 24),
        ]),
        const SizedBox(height: DfSpacing.xxs),
        Text([l10n.packsVersion(pack.version), if (pack.author.isNotEmpty) pack.author].join(' · '), style: text.bodySmall),
        if (pack.description.isNotEmpty) ...[const SizedBox(height: DfSpacing.xs), Text(pack.description)],
        const SizedBox(height: DfSpacing.xs),
        Text(_countParts(context, pack.contents).join(' · '), style: text.bodySmall),
        const SizedBox(height: DfSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: DfButton(
            key: ValueKey('pack-preview-${pack.id}'),
            label: l10n.packsPreview,
            expand: false,
            onPressed: () => showPackInstallSheet(context, PackSource.builtIn(pack.id), name: pack.name),
          ),
        ),
      ]),
    );
  }
}

// ======================================================= preview → install sheet

/// Runs a dry run, shows what would happen, and installs on confirmation.
Future<void> showPackInstallSheet(BuildContext context, PackSource source, {required String name}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _InstallSheet(source: source, name: name),
    );

class _InstallSheet extends ConsumerStatefulWidget {
  const _InstallSheet({required this.source, required this.name});

  final PackSource source;
  final String name;

  @override
  ConsumerState<_InstallSheet> createState() => _InstallSheetState();
}

class _InstallSheetState extends ConsumerState<_InstallSheet> {
  PackPlan? _plan;
  Object? _error;
  bool _rename = false;
  bool _sampleItems = true;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _preview();
  }

  Future<void> _preview() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final plan = await ref.read(packsApiProvider).preview(widget.source.body(rename: _rename, sampleItems: _sampleItems));
      if (mounted) setState(() => _plan = plan);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _install() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(packsApiProvider).install(widget.source.body(rename: _rename, sampleItems: _sampleItems));
      ref.invalidate(installedPacksProvider);
      ref.invalidate(workspacesProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      showDfToast(context, l10n.packsInstalledToast(result.name));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.term;
    final text = Theme.of(context).textTheme;
    final plan = _plan;
    final title = plan != null && plan.isUpgrade
        ? l10n.packsUpgradeTitle(plan.name, plan.installedVersion ?? '', plan.version)
        : l10n.packsPreviewTitle(plan?.name ?? widget.name);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.md + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(key: const ValueKey('pack-install-sheet'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: text.titleLarge),
            const SizedBox(height: DfSpacing.sm),
            if (plan == null && _busy) const Padding(padding: EdgeInsets.all(DfSpacing.lg), child: Center(child: CircularProgressIndicator())),
            if (plan != null) ...[
              if (plan.isUpgrade) Text(l10n.packsUpgradeNote, style: text.bodySmall),
              if (plan.missingFeatures.isNotEmpty)
                _Notice(key: const ValueKey('pack-missing-features'), text: l10n.packsMissingFeatures(plan.missingFeatures.join(', ')), error: true),
              for (final c in plan.conflicts)
                _Notice(
                  text: c.renamedTo != null ? '${l10n.packsConflict(t.workspace.one, c.name)} ${l10n.packsRenamedTo(c.renamedTo!)}' : l10n.packsConflict(t.workspace.one, c.name),
                  error: c.resolution == 'fail',
                ),
              if (plan.conflicts.isNotEmpty)
                SwitchListTile(
                  key: const ValueKey('pack-rename'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.packsRenameOnConflict),
                  value: _rename,
                  onChanged: _busy
                      ? null
                      : (v) {
                          setState(() => _rename = v);
                          _preview();
                        },
                ),
              const SizedBox(height: DfSpacing.sm),
              Text(l10n.packsWillCreate, style: text.labelMedium),
              const SizedBox(height: DfSpacing.xs),
              if (plan.createsNothing) Text(l10n.packsNothingNew),
              if (plan.workspaces.isNotEmpty) Text('${t.workspace.manyCap}: ${plan.workspaces.join(', ')}'),
              if (plan.boards.isNotEmpty) Text('${t.board.manyCap}: ${plan.boards.join(', ')}', key: const ValueKey('pack-plan-boards')),
              if (plan.teams.isNotEmpty) Text(plan.teams.join(', ')),
              Text(_countParts(context, plan.counts).join(' · '), style: text.bodySmall),
              if (plan.settings.isNotEmpty) Text(l10n.packsSettingsChange(plan.settings.join(', ')), style: text.bodySmall),
              if (plan.skipped.isNotEmpty) Text(l10n.packsSkipped(plan.skipped.join(', ')), style: text.bodySmall),
              if (!plan.isUpgrade)
                CheckboxListTile(
                  key: const ValueKey('pack-sample-items'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(l10n.packsIncludeSampleItems(t.item.many)),
                  value: _sampleItems,
                  onChanged: _busy
                      ? null
                      : (v) {
                          setState(() => _sampleItems = v ?? true);
                          _preview();
                        },
                ),
            ],
            if (_error != null) _Notice(key: const ValueKey('pack-error'), text: _errorText(_error!), error: true),
            const SizedBox(height: DfSpacing.md),
            DfButton(
              key: const ValueKey('pack-install'),
              label: _busy && plan != null ? l10n.packsInstalling : (plan?.isUpgrade ?? false ? l10n.packsUpgradeTo(plan!.version) : l10n.packsInstall),
              loading: _busy,
              onPressed: plan == null || plan.blocked || _busy || (plan.isUpgrade && plan.createsNothing) ? null : _install,
            ),
          ]),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: DfSpacing.xs),
        padding: const EdgeInsets.all(DfSpacing.sm),
        decoration: BoxDecoration(
          color: error ? Theme.of(context).colorScheme.errorContainer : DfColors.surfaceAlt,
          borderRadius: BorderRadius.circular(DfRadius.sm),
        ),
        child: Text(text, style: TextStyle(color: error ? Theme.of(context).colorScheme.onErrorContainer : null)),
      );
}

// ===================================================================== installed

class _InstalledTab extends ConsumerWidget {
  const _InstalledTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final installed = ref.watch(installedPacksProvider);
    final date = DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag());
    return DfMaxWidth(
      child: switch (installed) {
        AsyncData(:final value) when value.isEmpty => Center(child: Text(l10n.packsNoneInstalled, key: const ValueKey('packs-none-installed'))),
        AsyncData(:final value) => ListView(
            padding: const EdgeInsets.all(DfSpacing.md),
            children: [
              for (final p in value)
                Padding(
                  padding: const EdgeInsets.only(bottom: DfSpacing.sm),
                  child: DfCard(
                    key: ValueKey('installed-${p.packId}'),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: text.titleMedium),
                          Text(
                            [l10n.packsVersion(p.version), if (p.installedAt != null) l10n.packsInstalledOn(date.format(p.installedAt!.toLocal()))].join(' · '),
                            style: text.bodySmall,
                          ),
                        ]),
                      ),
                      if (p.upgradeAvailable)
                        DfButton(
                          key: ValueKey('upgrade-${p.packId}'),
                          label: l10n.packsUpgradeTo(p.latestVersion ?? ''),
                          expand: false,
                          onPressed: () => showPackInstallSheet(context, PackSource.builtIn(p.packId), name: p.name),
                        )
                      else
                        Text(l10n.packsUpToDate, style: text.bodySmall),
                    ]),
                  ),
                ),
            ],
          ),
        AsyncError(:final error) => _asyncError(context, error, () => ref.invalidate(installedPacksProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

// ======================================================================== export

class _ExportTab extends ConsumerStatefulWidget {
  const _ExportTab();

  @override
  ConsumerState<_ExportTab> createState() => _ExportTabState();
}

class _ExportTabState extends ConsumerState<_ExportTab> {
  final _workspaceIds = <String>{};
  final _boardIds = <String>{};
  final _name = TextEditingController();
  final _version = TextEditingController(text: '1.0.0');
  bool _items = false;
  bool _settings = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _version.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final l10n = context.l10n;
    final t = context.term;
    if (_workspaceIds.isEmpty && _boardIds.isEmpty) {
      showDfToast(context, l10n.packsExportNothing(t.workspace.one, t.board.one), icon: Icons.info_outline_rounded);
      return;
    }
    setState(() => _busy = true);
    try {
      final pack = await ref.read(packsApiProvider).export({
        'workspaceIds': _workspaceIds.toList(),
        'boardIds': _boardIds.toList(),
        'includeItems': _items,
        'includeSettings': _settings,
        'manifest': {
          if (_name.text.trim().isNotEmpty) 'name': _name.text.trim(),
          if (_version.text.trim().isNotEmpty) 'version': _version.text.trim(),
        },
      });
      final manifest = pack['manifest'] as Map<String, dynamic>? ?? const {};
      final json = const JsonEncoder.withIndent('  ').convert(pack);
      final fileName = '${manifest['id'] ?? 'pack'}-${manifest['version'] ?? '1.0.0'}.json';
      final boards = (pack['boards'] as List<dynamic>? ?? const []).length;
      if (!mounted) return;
      showDfToast(context, l10n.packsExportDone(l10n.packsNounCount(boards, t.board.one, t.board.many)));
      await _save(fileName, json);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String fileName, String json) async {
    final l10n = context.l10n;
    final outcome = await ref.read(packFileSaverProvider)(fileName, json);
    if (!mounted) return;
    switch (outcome) {
      case PackSaveOutcome.saved:
        showDfToast(context, l10n.packsExportSaved);
      case PackSaveOutcome.copied:
        showDfToast(context, l10n.packsExportCopied);
      case PackSaveOutcome.cancelled:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = context.term;
    final text = Theme.of(context).textTheme;
    final workspaces = ref.watch(workspacesProvider);
    return DfMaxWidth(
      child: switch (workspaces) {
        AsyncData(:final value) => ListView(
            padding: const EdgeInsets.all(DfSpacing.md),
            children: [
              Text(l10n.packsExportHint(t.workspace.many, t.board.many, t.item.many), style: text.bodySmall),
              const SizedBox(height: DfSpacing.sm),
              DfCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final ws in value) ...[
                    CheckboxListTile(
                      key: ValueKey('export-ws-${ws.id}'),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(ws.name, style: text.titleSmall),
                      value: _workspaceIds.contains(ws.id),
                      onChanged: (v) => setState(() => v == true ? _workspaceIds.add(ws.id) : _workspaceIds.remove(ws.id)),
                    ),
                    for (final b in ws.boards)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: DfSpacing.lg),
                        child: CheckboxListTile(
                          key: ValueKey('export-board-${b.id}'),
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(b.name),
                          // A selected workspace exports all its boards.
                          value: _workspaceIds.contains(ws.id) || _boardIds.contains(b.id),
                          onChanged: _workspaceIds.contains(ws.id)
                              ? null
                              : (v) => setState(() => v == true ? _boardIds.add(b.id) : _boardIds.remove(b.id)),
                        ),
                      ),
                  ],
                ]),
              ),
              const SizedBox(height: DfSpacing.sm),
              TextField(key: const ValueKey('export-name'), controller: _name, decoration: InputDecoration(labelText: l10n.packsExportName)),
              const SizedBox(height: DfSpacing.sm),
              TextField(key: const ValueKey('export-version'), controller: _version, decoration: InputDecoration(labelText: l10n.packsExportVersion)),
              SwitchListTile(
                key: const ValueKey('export-items'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.packsExportIncludeItems(t.item.many)),
                value: _items,
                onChanged: (v) => setState(() => _items = v),
              ),
              SwitchListTile(
                key: const ValueKey('export-settings'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.packsExportIncludeSettings),
                value: _settings,
                onChanged: (v) => setState(() => _settings = v),
              ),
              const SizedBox(height: DfSpacing.sm),
              DfButton(key: const ValueKey('export-run'), label: l10n.packsExportButton, loading: _busy, onPressed: _busy ? null : _export),
              const SizedBox(height: DfSpacing.xl),
            ],
          ),
        AsyncError(:final error) => _asyncError(context, error, () => ref.invalidate(workspacesProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
