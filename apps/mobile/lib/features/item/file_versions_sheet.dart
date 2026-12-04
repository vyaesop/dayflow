import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/cell_editors.dart' show promptForText;
import 'item_repository.dart';

/// A file the user picked for upload.
typedef PickedUpload = ({List<int> bytes, String name});

/// Picks one file from the device (overridable in tests).
typedef UploadPicker = Future<PickedUpload?> Function();

Future<PickedUpload?> _pickFromDevice() async {
  final picked = await FilePicker.platform.pickFiles(withData: true);
  final file = picked?.files.firstOrNull;
  if (file == null || file.bytes == null) return null;
  return (bytes: file.bytes!, name: file.name);
}

/// The signed-in user's id, when a ProviderScope is around.
String? _currentUserId(BuildContext context) {
  try {
    final state = ProviderScope.containerOf(context, listen: false).read(authControllerProvider);
    return state is SignedIn ? state.me.id : null;
  } catch (_) {
    return null;
  }
}

/// Opens [file]'s version history: upload a new version, download, restore
/// or delete old ones, and check the file out. [onChanged] runs after any
/// change so the caller can refresh its file list.
Future<void> showFileVersionsSheet(
  BuildContext context, {
  required AppFile file,
  required ItemRepository repository,
  required bool canEdit,
  VoidCallback? onChanged,
}) {
  final userId = _currentUserId(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85),
        child: FileVersionsPanel(
          file: file,
          repository: repository,
          canEdit: canEdit,
          currentUserId: userId,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

/// "v3" pill shown next to file names.
class FileVersionBadge extends StatelessWidget {
  const FileVersionBadge({super.key, required this.number, this.highlighted = false});

  final int number;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? DfColors.primary : DfColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(DfRadius.sm),
      ),
      child: Text(
        context.l10n.fileVersionBadge(number),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class FileVersionsPanel extends StatefulWidget {
  const FileVersionsPanel({
    super.key,
    required this.file,
    required this.repository,
    required this.canEdit,
    this.currentUserId,
    this.onChanged,
    this.pickFile,
  });

  final AppFile file;
  final ItemRepository repository;
  final bool canEdit;
  final String? currentUserId;
  final VoidCallback? onChanged;
  final UploadPicker? pickFile;

  @override
  State<FileVersionsPanel> createState() => _FileVersionsPanelState();
}

class _FileVersionsPanelState extends State<FileVersionsPanel> {
  late AppFile _file = widget.file;
  List<FileVersion>? _versions;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final history = await widget.repository.fileHistory(widget.file.id);
      if (mounted) {
        setState(() {
          _file = history.file;
          _versions = history.versions;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Runs a change, applies its result and tells the caller.
  Future<void> _run(Future<void> Function() action, {String? success}) async {
    setState(() => _busy = true);
    try {
      await action();
      widget.onChanged?.call();
      if (mounted && success != null) showDfToast(context, success);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _apply(FileHistory history) {
    if (!mounted) return;
    setState(() {
      _file = history.file;
      _versions = history.versions;
    });
  }

  bool get _lockedByOther => _file.lock != null && _file.lock!.userId != widget.currentUserId;

  Future<void> _uploadVersion() async {
    final picked = await (widget.pickFile ?? _pickFromDevice)();
    if (picked == null || !mounted) return;
    final l10n = context.l10n;
    final note = await promptForText(context, title: l10n.fileVersionChangeNote, hint: l10n.fileVersionChangeNoteHint);
    if (note == null || !mounted) return;
    await _run(() async {
      final history = await widget.repository.uploadFileVersion(
        fileId: _file.id,
        bytes: picked.bytes,
        filename: picked.name,
        changeNote: note,
      );
      _apply(history);
    }, success: l10n.fileVersionUploaded(_file.versionNumber + 1));
  }

  Future<void> _restore(FileVersion version) async {
    final l10n = context.l10n;
    await _run(() async => _apply(await widget.repository.restoreFileVersion(_file.id, version.id)),
        success: l10n.fileVersionRestored(version.versionNumber));
  }

  Future<void> _delete(FileVersion version) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.fileVersionDelete),
        content: Text(l10n.fileVersionDeleteConfirm(version.versionNumber)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.fileVersionDelete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await widget.repository.deleteFileVersion(_file.id, version.id);
      if (mounted) setState(() => _versions = _versions?.where((v) => v.id != version.id).toList());
    });
  }

  Future<void> _editNote(FileVersion version) async {
    final l10n = context.l10n;
    final note = await promptForText(
      context,
      title: l10n.fileVersionEditNote,
      initial: version.changeNote ?? '',
      hint: l10n.fileVersionChangeNoteHint,
    );
    if (note == null || !mounted) return;
    await _run(() async {
      final updated = await widget.repository.updateFileVersionNote(_file.id, version.id, note.isEmpty ? null : note);
      if (mounted) setState(() => _versions = [for (final v in _versions ?? <FileVersion>[]) v.id == updated.id ? updated : v]);
    });
  }

  Future<void> _copyLink(FileVersion version) async {
    await Clipboard.setData(ClipboardData(text: version.url));
    if (mounted) showDfToast(context, context.l10n.itemUpdateLinkCopied, icon: Icons.link_rounded);
  }

  Future<void> _toggleLock() async {
    final locked = _file.lock != null;
    await _run(() async {
      final file = locked ? await widget.repository.releaseFile(_file.id) : await widget.repository.checkOutFile(_file.id);
      if (mounted) setState(() => _file = file);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final versions = _versions;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.fileVersionsTitle, style: text.labelMedium),
              Text(_file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
            ]),
          ),
          FileVersionBadge(number: _file.versionNumber, highlighted: true),
        ]),
      ),
      _lockRow(context),
      if (widget.canEdit)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
          child: DfButton(
            label: l10n.fileVersionUpload,
            variant: DfButtonVariant.tonal,
            icon: const Icon(Icons.upload_file_rounded, size: 20),
            loading: _busy,
            onPressed: _busy || _lockedByOther || versions == null ? null : _uploadVersion,
          ),
        ),
      const Divider(height: 1),
      Flexible(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
              )
            : versions == null
                ? const Padding(
                    padding: EdgeInsets.all(DfSpacing.lg),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : ListView(shrinkWrap: true, children: [for (final v in versions) _versionTile(context, v)]),
      ),
    ]);
  }

  Widget _lockRow(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final lock = _file.lock;
    if (lock == null) {
      if (!widget.canEdit) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: Row(children: [
          Expanded(child: Text(l10n.fileLockHint(context.term.board.one), style: text.bodySmall)),
          TextButton.icon(
            icon: const Icon(Icons.lock_outline_rounded, size: 18),
            label: Text(l10n.fileLockCheckOut),
            onPressed: _busy ? null : _toggleLock,
          ),
        ]),
      );
    }
    final mine = lock.userId == widget.currentUserId;
    final until = DfFormat.dateTime(context, lock.expiresAt.toLocal());
    return Padding(
      key: const ValueKey('file-lock-indicator'),
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
      child: Row(children: [
        const Icon(Icons.lock_rounded, size: 18, color: DfColors.accentAmber),
        const SizedBox(width: DfSpacing.xs),
        Expanded(
          child: Text(
            mine ? l10n.fileLockedByYou(until) : l10n.fileLockedBy(lock.userName, until),
            style: text.bodySmall,
          ),
        ),
        if (mine || widget.canEdit)
          TextButton(
            onPressed: _busy ? null : _toggleLock,
            child: Text(mine ? l10n.fileLockRelease : l10n.fileLockBreak),
          ),
      ]),
    );
  }

  Widget _versionTile(BuildContext context, FileVersion v) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final meta = l10n.fileVersionMeta(v.uploadedByName, DfFormat.dateTime(context, v.createdAt.toLocal()), v.sizeLabel);
    return ListTile(
      key: ValueKey('file-version-${v.versionNumber}'),
      leading: FileVersionBadge(number: v.versionNumber, highlighted: v.isCurrent),
      title: Row(children: [
        Flexible(child: Text(v.fileName, maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (v.isCurrent) ...[
          const SizedBox(width: DfSpacing.xs),
          Text(l10n.fileVersionCurrent, style: text.labelSmall?.copyWith(color: DfColors.primary)),
        ],
      ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (v.changeNote != null) Text(v.changeNote!, style: text.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
        if (v.restoredFromVersionNumber != null) Text(l10n.fileVersionRestoredFrom(v.restoredFromVersionNumber!)),
      ]),
      isThreeLine: v.changeNote != null || v.restoredFromVersionNumber != null,
      trailing: PopupMenuButton<String>(
        enabled: !_busy,
        onSelected: (action) => switch (action) {
          'download' => _copyLink(v),
          'note' => _editNote(v),
          'restore' => _restore(v),
          'delete' => _delete(v),
          _ => Future<void>.value(),
        },
        itemBuilder: (context) => [
          PopupMenuItem(value: 'download', child: Text(l10n.fileVersionDownload)),
          if (widget.canEdit) PopupMenuItem(value: 'note', child: Text(l10n.fileVersionEditNote)),
          if (widget.canEdit && !v.isCurrent && !_lockedByOther)
            PopupMenuItem(value: 'restore', child: Text(l10n.fileVersionRestore)),
          if (widget.canEdit && !v.isCurrent) PopupMenuItem(value: 'delete', child: Text(l10n.fileVersionDelete)),
        ],
      ),
    );
  }
}
