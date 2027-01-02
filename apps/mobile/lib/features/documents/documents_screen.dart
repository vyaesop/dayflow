import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../admin/admin_common.dart' show confirmAdmin, saveAdminFile;
import '../home/home_providers.dart';
import 'document_editor.dart';
import 'document_models.dart';

IconData _accessIcon(String access) => switch (access) {
      'view' => Icons.visibility_outlined,
      'edit' => Icons.groups_outlined,
      _ => Icons.lock_outline_rounded,
    };

String _accessLabel(AppLocalizations l10n, String access) => switch (access) {
      'view' => l10n.docAccessView,
      'edit' => l10n.docAccessEdit,
      _ => l10n.docAccessPrivate,
    };

/// The person's own documents and the ones open to them.
class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final role = auth is SignedIn ? auth.me.account.role : 'viewer';
    final canCreate = role == 'admin' || role == 'member';

    Future<void> create() async {
      try {
        final created = await ref.read(documentsApiProvider).create(l10n.commonUntitled);
        ref.invalidate(documentsProvider);
        if (context.mounted) context.push('/documents/${created.id}');
      } catch (e) {
        if (context.mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDocuments),
        actions: [if (canCreate) IconButton(icon: const Icon(Icons.add_rounded), tooltip: l10n.docNew, onPressed: create)],
      ),
      body: ref.watch(documentsProvider).when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _Failed(error: error, onRetry: () => ref.invalidate(documentsProvider)),
            data: (documents) => documents.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(DfSpacing.xl),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.description_outlined, size: 40, color: DfColors.textTertiary),
                        const SizedBox(height: DfSpacing.sm),
                        Text(l10n.docEmptyTitle, style: text.titleMedium),
                        const SizedBox(height: DfSpacing.xxs),
                        Text(l10n.docEmptyBody, style: text.bodySmall, textAlign: TextAlign.center),
                        if (canCreate) ...[
                          const SizedBox(height: DfSpacing.md),
                          DfButton(label: l10n.docNew, expand: false, onPressed: create),
                        ],
                      ]),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(documentsProvider.future),
                    child: DfMaxWidth(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(DfSpacing.md),
                        itemCount: documents.length,
                        itemBuilder: (context, i) {
                          final d = documents[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
                            child: DfCard(
                              onTap: () => context.push('/documents/${d.id}'),
                              child: Row(children: [
                                const Icon(Icons.description_outlined, color: DfColors.primary),
                                const SizedBox(width: DfSpacing.sm),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(d.title, style: text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(
                                      [?d.ownerName, DfFormat.relative(context, d.updatedAt)].join(' · '),
                                      style: text.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ]),
                                ),
                                Tooltip(
                                  message: _accessLabel(l10n, d.access),
                                  child: Icon(_accessIcon(d.access), size: 18, color: DfColors.textTertiary),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
          ),
    );
  }
}

/// One document. Changes save by themselves a moment after typing stops;
/// while nothing is waiting to be saved, other people's changes are fetched.
class DocumentScreen extends ConsumerStatefulWidget {
  const DocumentScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends ConsumerState<DocumentScreen> {
  static const _saveDelay = Duration(seconds: 1);
  static const _retryDelay = Duration(seconds: 5);
  static const _refreshEvery = Duration(seconds: 15);

  late final _editor = DocumentEditorController(onEdited: _onEdited);
  final _title = TextEditingController();
  late final DocumentsApi _api = ref.read(documentsApiProvider);
  late ProviderContainer _container;
  late String _untitled;

  DocumentDetail? _doc;

  /// The newer document a save ran into.
  DocumentDetail? _conflict;
  Object? _loadError;
  Object? _saveError;
  bool _dirty = false;
  Future<void>? _saving;
  Timer? _saveTimer;
  Timer? _refreshTimer;

  /// Names of the linked boards, including ones added just now.
  final _boards = <String, String>{};

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(_refreshEvery, (_) => _refresh());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context);
    _untitled = context.l10n.commonUntitled;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _refreshTimer?.cancel();
    if (_doc != null && (_dirty || _saving != null) && _conflict == null) _saveAfterLeaving();
    _editor.dispose();
    _title.dispose();
    super.dispose();
  }

  /// The last words typed before leaving by a route change, behind any save
  /// still on its way. The fields are gone by then, so they are read first.
  Future<void> _saveAfterLeaving() async {
    final container = _container;
    final title = _titleToSave;
    final blocks = _editor.toBlocks();
    try {
      await _saving;
      if (!_dirty || _conflict != null) return;
      await _api.save(widget.documentId, title: title, blocks: blocks, baseVersion: _doc!.version);
      container.invalidate(documentsProvider);
    } catch (_) {
      // Nobody is left to tell.
    }
  }

  String get _titleToSave => _title.text.trim().isEmpty ? _untitled : _title.text.trim();

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final doc = await _api.get(widget.documentId);
      if (mounted) setState(() => _show(doc));
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _show(DocumentDetail doc) {
    _doc = doc;
    _conflict = null;
    _saveError = null;
    _dirty = false;
    _boards.addAll(doc.boards);
    if (_title.text != doc.title) _title.text = doc.title;
    _editor.load(doc.blocks);
  }

  Future<void> _refresh() async {
    final doc = _doc;
    if (doc == null || _dirty || _saving != null || _conflict != null) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    try {
      final next = await _api.get(widget.documentId);
      // Typing may have started while this was on its way.
      if (!mounted || _dirty || _saving != null || !identical(doc, _doc)) return;
      if (next.version != doc.version || next.access != doc.access || next.canEdit != doc.canEdit) setState(() => _show(next));
    } catch (_) {
      // The next round tries again.
    }
  }

  void _onEdited() {
    if (_doc?.canEdit != true) return;
    if (!_dirty || _saveError != null) {
      setState(() {
        _dirty = true;
        _saveError = null;
      });
    }
    _saveTimer?.cancel();
    if (_conflict == null) _saveTimer = Timer(_saveDelay, _save);
  }

  /// Saves what is waiting; true when everything is on the server.
  Future<bool> _save() async {
    _saveTimer?.cancel();
    while (_saving != null) {
      await _saving;
    }
    if (!mounted || !_dirty) return mounted;
    if (_conflict != null) return false;
    final done = Completer<void>();
    setState(() {
      _saving = done.future;
      _dirty = false;
      _saveError = null;
    });
    try {
      final saved = await _api.save(widget.documentId, title: _titleToSave, blocks: _editor.toBlocks(), baseVersion: _doc!.version);
      _doc = saved;
      _boards.addAll(saved.boards);
      _container.invalidate(documentsProvider);
    } catch (e) {
      _dirty = true;
      final error = ApiException.from(e);
      final newer = error.data?['document'];
      if (error.statusCode == 409 && newer is Map<String, dynamic>) {
        _conflict = DocumentDetail.fromJson(newer);
      } else {
        _saveError = e;
        final worthRetrying = error.isNetworkError || (error.statusCode ?? 500) >= 500 || error.statusCode == 429;
        if (mounted && worthRetrying) _saveTimer = Timer(_retryDelay, _save);
      }
    }
    _saving = null;
    done.complete();
    if (!mounted) return !_dirty;
    setState(() {});
    return !_dirty && _saveError == null;
  }

  Future<void> _keepMine() async {
    setState(() {
      // Their text goes into the history when this is saved over it.
      _doc = _conflict;
      _conflict = null;
    });
    await _save();
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _share() async {
    final l10n = context.l10n;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(title: Text(l10n.docShare), children: [
        RadioGroup<String>(
          groupValue: _doc!.access,
          onChanged: (v) => Navigator.pop(dialogContext, v),
          child: Column(children: [
            for (final access in const ['private', 'view', 'edit'])
              RadioListTile<String>(
                key: ValueKey('doc-access-$access'),
                value: access,
                title: Text(_accessLabel(l10n, access)),
                secondary: Icon(_accessIcon(access)),
              ),
          ]),
        ),
      ]),
    );
    if (picked == null || picked == _doc?.access) return;
    await _guard(() async {
      // Sharing answers with the whole document, so what was typed goes first.
      if (!await _save()) return;
      final doc = await _api.setAccess(widget.documentId, picked);
      _container.invalidate(documentsProvider);
      if (mounted && !_dirty && _saving == null) setState(() => _show(doc));
    });
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final ok = await confirmAdmin(context, title: l10n.docDeleteTitle(_doc!.title), body: l10n.docDeleteBody, action: l10n.commonDelete);
    if (!ok) return;
    await _guard(() async {
      _saveTimer?.cancel();
      await _saving;
      await _api.delete(widget.documentId);
      _dirty = false;
      _container.invalidate(documentsProvider);
      if (mounted) _leave();
    });
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/documents');

  Future<void> _export() async {
    final title = _titleToSave;
    final name = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '-');
    await saveAdminFile(context, ref, '$name.md', utf8.encode(documentToMarkdown(title, _editor.toBlocks(), _boards)), isText: true);
  }

  Future<void> _history() async {
    if (_doc!.canEdit && !await _save()) return;
    if (!mounted) return;
    final restored = await showModalBottomSheet<DocumentDetail>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _HistorySheet(documentId: widget.documentId, canRestore: _doc!.canEdit),
    );
    if (restored == null || !mounted) return;
    setState(() => _show(restored));
    _container.invalidate(documentsProvider);
  }

  Future<void> _addBoard() async {
    final picked = await showModalBottomSheet<({String id, String name})>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _BoardPicker(),
    );
    if (picked == null || !mounted) return;
    setState(() => _boards[picked.id] = picked.name);
    _editor.addBoard(picked.id);
  }

  /// Saves first; asks only when that did not work.
  Future<void> _back() async {
    if (_doc == null || await _save()) {
      if (mounted) _leaveNextFrame();
      return;
    }
    if (!mounted) return;
    final l10n = context.l10n;
    final ok = await confirmAdmin(context, title: l10n.docLeaveTitle, body: l10n.docLeaveBody, action: l10n.docLeave);
    if (!ok || !mounted) return;
    _saveTimer?.cancel();
    setState(() {
      _dirty = false;
      _conflict = null;
      _saveError = null;
    });
    _leaveNextFrame();
  }

  /// [PopScope] must first be rebuilt with nothing left to save.
  void _leaveNextFrame() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _leave();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final doc = _doc;
    final canEdit = doc?.canEdit ?? false;
    final stuck = _conflict != null || (_dirty && _saveError != null);
    final status = !canEdit
        ? l10n.docReadOnly
        : stuck
            ? l10n.docNotSaved
            : _dirty || _saving != null
                ? l10n.docSaving
                : l10n.commonSaved;

    return PopScope(
      canPop: !_dirty && _saving == null && _conflict == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _back),
          titleSpacing: 0,
          title: doc == null ? null : Text(status, key: const ValueKey('doc-status'), style: text.labelMedium),
          actions: [
            if (doc != null) ...[
              if (doc.canManage) IconButton(icon: Icon(_accessIcon(doc.access)), tooltip: l10n.docShare, onPressed: _share),
              PopupMenuButton<Future<void> Function()>(
                key: const ValueKey('doc-menu'),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: _history, child: Text(l10n.docHistory)),
                  PopupMenuItem(value: _export, child: Text(l10n.docExport)),
                  if (doc.canManage) PopupMenuItem(value: _delete, child: Text(l10n.commonDelete)),
                ],
              ),
            ],
          ],
        ),
        body: doc == null
            ? (_loadError != null ? _Failed(error: _loadError!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : Column(children: [
                if (_conflict != null)
                  MaterialBanner(
                    content: Text(l10n.docConflict(_conflict!.updatedByName ?? l10n.commonSomeone)),
                    leading: const Icon(Icons.warning_amber_rounded, color: DfColors.accentAmber),
                    actions: [
                      TextButton(onPressed: () => setState(() => _show(_conflict!)), child: Text(l10n.docUseTheirs)),
                      TextButton(onPressed: _keepMine, child: Text(l10n.docKeepMine)),
                    ],
                  )
                else if (_dirty && _saveError != null)
                  MaterialBanner(
                    content: Text(context.apiErrorText(_saveError!)),
                    actions: [TextButton(onPressed: _save, child: Text(l10n.commonTryAgain))],
                  ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: canEdit ? _editor.focusEnd : null,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, 120),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            TextField(
                              key: const ValueKey('doc-title'),
                              controller: _title,
                              readOnly: !canEdit,
                              maxLines: null,
                              style: text.headlineMedium,
                              inputFormatters: [LengthLimitingTextInputFormatter(200), FilteringTextInputFormatter.singleLineFormatter],
                              decoration: InputDecoration(
                                isCollapsed: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hintText: l10n.commonUntitled,
                              ),
                              onChanged: (_) => _onEdited(),
                            ),
                            const SizedBox(height: DfSpacing.md),
                            if (canEdit)
                              DocumentEditor(controller: _editor, boards: _boards, onOpenBoard: (id) => context.push('/boards/$id'))
                            else
                              DocumentView(blocks: doc.blocks, boards: doc.boards, onOpenBoard: (id) => context.push('/boards/$id')),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
                if (canEdit) DocumentToolbar(controller: _editor, onAddBoard: _addBoard),
              ]),
      ),
    );
  }
}

class _BoardPicker extends ConsumerWidget {
  const _BoardPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(workspacesProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(padding: const EdgeInsets.all(DfSpacing.lg), child: Text(context.apiErrorText(e))),
        data: (workspaces) => ListView(children: [
          for (final w in workspaces)
            for (final b in w.boards)
              ListTile(
                leading: const Icon(Icons.table_rows_outlined),
                title: Text(b.name),
                subtitle: Text(w.name),
                onTap: () => Navigator.pop(context, (id: b.id, name: b.name)),
              ),
        ]),
      );
}

class _HistorySheet extends ConsumerStatefulWidget {
  const _HistorySheet({required this.documentId, required this.canRestore});

  final String documentId;
  final bool canRestore;

  @override
  ConsumerState<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends ConsumerState<_HistorySheet> {
  late final _api = ref.read(documentsApiProvider);
  late final _versions = _api.versions(widget.documentId);
  DocumentVersion? _selected;
  DocumentVersionContent? _content;
  Object? _error;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(DocumentVersion version) => _run(() async {
        final content = await _api.version(widget.documentId, version.id);
        _selected = version;
        _content = content;
      });

  Future<void> _restore() => _run(() async {
        final doc = await _api.restore(widget.documentId, _selected!.id);
        if (mounted) Navigator.pop(context, doc);
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final content = _content;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.lg),
        children: [
          Row(children: [
            if (content != null) BackButton(onPressed: () => setState(() => _content = null)),
            Expanded(
              child: Text(
                content == null ? l10n.docHistory : DfFormat.dateTime(context, _selected!.savedAt),
                style: text.titleMedium,
              ),
            ),
            if (content != null && widget.canRestore) TextButton(onPressed: _busy ? null : _restore, child: Text(l10n.commonRestore)),
          ]),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(context.apiErrorText(_error!), style: const TextStyle(color: DfColors.danger)),
          const SizedBox(height: DfSpacing.sm),
          if (content != null) ...[
            Text(content.title, style: text.headlineSmall),
            DocumentView(blocks: content.blocks, boards: content.boards),
          ] else
            FutureBuilder(
              future: _versions,
              builder: (context, snapshot) {
                if (snapshot.hasError) return Text(context.apiErrorText(snapshot.error!));
                final versions = snapshot.data;
                if (versions == null) return const Center(child: CircularProgressIndicator());
                if (versions.isEmpty) return Text(l10n.docHistoryEmpty, style: text.bodySmall);
                return Column(children: [
                  for (final v in versions)
                    ListTile(
                      key: ValueKey('doc-version-${v.id}'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history_rounded),
                      title: Text(DfFormat.dateTime(context, v.savedAt)),
                      subtitle: Text(v.authorName ?? l10n.commonSomeone),
                      onTap: _busy ? null : () => _open(v),
                    ),
                ]);
              },
            ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.apiErrorText(error), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: DfSpacing.md),
          DfButton(label: context.l10n.commonTryAgain, variant: DfButtonVariant.tonal, expand: false, onPressed: onRetry),
        ]),
      );
}
