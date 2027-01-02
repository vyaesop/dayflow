/// The board `form` view: builds the public form (questions, target group,
/// open/closed, sign-in) and shares its link and QR code.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_date_picker.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart';
import '../board/column_types/column_type_registry.dart';
import 'form_models.dart';

class FormBuilderScreen extends ConsumerStatefulWidget {
  const FormBuilderScreen({super.key, required this.boardId, required this.viewId});

  final String boardId;
  final String viewId;

  @override
  ConsumerState<FormBuilderScreen> createState() => _FormBuilderScreenState();
}

class _FormBuilderScreenState extends ConsumerState<FormBuilderScreen> {
  late Future<BoardForm> _load = ref.read(formRepositoryProvider).fetch(widget.viewId);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final board = ref.watch(boardControllerProvider(widget.boardId)).value;
    final view = board?.views.where((v) => v.id == widget.viewId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        centerTitle: false,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(board?.name ?? l10n.boardViewTypeForm, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (board != null) Text(view?.name ?? l10n.boardViewTypeForm, style: text.labelSmall),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_rows_outlined),
            tooltip: l10n.boardTableViewTooltip,
            onPressed: () => context.pushReplacement('/boards/${widget.boardId}'),
          ),
        ],
      ),
      body: board == null
          ? const Center(child: CircularProgressIndicator())
          : FutureBuilder<BoardForm>(
              future: _load,
              builder: (context, snap) {
                if (snap.hasError) {
                  final error = snap.error;
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(error is ApiException ? error.message : '$error', style: text.bodySmall),
                      const SizedBox(height: DfSpacing.md),
                      DfButton(
                        label: l10n.commonTryAgain,
                        variant: DfButtonVariant.tonal,
                        expand: false,
                        onPressed: () => setState(() => _load = ref.read(formRepositoryProvider).fetch(widget.viewId)),
                      ),
                    ]),
                  );
                }
                final form = snap.data;
                if (form == null) return const Center(child: CircularProgressIndicator());
                final repo = ref.read(formRepositoryProvider);
                return FormBuilderBody(
                  board: board,
                  viewName: view?.name ?? l10n.boardViewTypeForm,
                  form: form,
                  canEdit: board.canEdit,
                  onSave: (patch) => repo.update(widget.viewId, patch),
                  onRotate: () => repo.rotateToken(widget.viewId),
                );
              },
            ),
    );
  }
}

/// The builder, wired through callbacks (testable without providers).
class FormBuilderBody extends StatefulWidget {
  const FormBuilderBody({
    super.key,
    required this.board,
    required this.viewName,
    required this.form,
    required this.onSave,
    required this.onRotate,
    this.canEdit = true,
  });

  final BoardDetail board;
  final String viewName;
  final BoardForm form;
  final bool canEdit;

  /// PATCH with the changed fields; returns the stored form.
  final Future<BoardForm> Function(Map<String, dynamic> patch) onSave;

  /// New token (the old link stops working).
  final Future<BoardForm> Function() onRotate;

  @override
  State<FormBuilderBody> createState() => FormBuilderBodyState();
}

class FormBuilderBodyState extends State<FormBuilderBody> {
  late BoardForm _form = widget.form;
  late final _title = TextEditingController(text: _form.title ?? '');
  late final _description = TextEditingController(text: _form.description ?? '');
  late final _thanks = TextEditingController(text: _form.thankYouMessage ?? '');
  late List<FormQuestion> questions = [..._form.questions];
  late String? _groupId = _form.groupId;
  late bool _isOpen = _form.isOpen;
  late DateTime? _closesAt = _form.closesAt;
  late bool _requireSignIn = _form.requireSignIn;
  late bool _allowFiles = _form.allowFiles;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _description, _thanks]) {
      c.addListener(_touch);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _thanks]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty) setState(() => _dirty = true);
  }

  void _change(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  String? _orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  /// The whole builder as a PATCH body.
  Map<String, dynamic> buildPatch() => {
        'title': _orNull(_title),
        'description': _orNull(_description),
        'thankYouMessage': _orNull(_thanks),
        'questions': [for (final q in questions) q.toJson()],
        'groupId': _groupId,
        'isOpen': _isOpen,
        'closesAt': _closesAt?.toUtc().toIso8601String(),
        'requireSignIn': _requireSignIn,
        'allowFiles': _allowFiles,
      };

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final stored = await widget.onSave(buildPatch());
      if (!mounted) return;
      setState(() {
        _form = stored;
        _dirty = false;
      });
      showDfToast(context, context.l10n.formSaved);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  BoardColumn? _column(String field) => widget.board.itemColumns.where((c) => c.id == field).firstOrNull;

  String _fieldTitle(String field) =>
      field == 'name' ? context.l10n.boardScreenItemName(context.term.item.one, context.term.item.oneCap) : (_column(field)?.title ?? field);

  String _fieldType(String field) {
    if (field == 'name') return context.l10n.colTypeText;
    final column = _column(field);
    return column == null ? field : ColumnTypes.of(column.type).label(context.l10n);
  }

  /// Fields not asked yet: the item name, then the questionable columns.
  List<String> get availableFields {
    final used = {for (final q in questions) q.field};
    return [
      if (!used.contains('name')) 'name',
      for (final id in _form.questionableColumnIds)
        if (!used.contains(id) && _column(id) != null && (_allowFiles || _column(id)!.type != 'files')) id,
    ];
  }

  Future<void> _addQuestion() async {
    final l10n = context.l10n;
    final fields = availableFields;
    if (fields.isEmpty) {
      showDfToast(context, l10n.formNoMoreFields, icon: Icons.info_outline_rounded);
      return;
    }
    final field = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(l10n.formAddQuestion, style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          for (final f in fields)
            ListTile(
              key: ValueKey('form-field-$f'),
              leading: Icon(f == 'name' ? Icons.title_rounded : ColumnTypes.of(_column(f)!.type).icon),
              title: Text(_fieldTitle(f)),
              subtitle: Text(_fieldType(f)),
              onTap: () => Navigator.pop(sheetContext, f),
            ),
        ]),
      ),
    );
    if (field == null || !mounted) return;
    _change(() => questions.add(FormQuestion(field: field, label: _fieldTitle(field), required: field == 'name')));
  }

  Future<void> _editQuestion(int index) async {
    final l10n = context.l10n;
    final q = questions[index];
    final label = TextEditingController(text: q.label);
    final help = TextEditingController(text: q.help ?? '');
    var required = q.required;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(_fieldTitle(q.field), style: Theme.of(dialogContext).textTheme.titleMedium),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('form-q-label'),
              controller: label,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.formQuestionLabel),
            ),
            const SizedBox(height: DfSpacing.sm),
            TextField(
              key: const ValueKey('form-q-help'),
              controller: help,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.formQuestionHelp),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.formRequired),
              value: required,
              onChanged: (v) => setDialog(() => required = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.commonSave)),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      _change(() => questions[index] = q.copyWith(
            label: label.text.trim().isEmpty ? _fieldTitle(q.field) : label.text.trim(),
            help: () => help.text.trim().isEmpty ? null : help.text.trim(),
            required: required,
          ));
    }
    label.dispose();
    help.dispose();
  }

  /// [to] is the index after removing the question at [from].
  void reorder(int from, int to) => _change(() => questions.insert(to, questions.removeAt(from)));

  Future<void> _pickCloseDate() async {
    final now = DateTime.now();
    final picked = await showDfDatePicker(
      context: context,
      initialDate: _closesAt?.toLocal() ?? now.add(const Duration(days: 7)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    // Closes at the end of the chosen day.
    if (picked != null) _change(() => _closesAt = DateTime(picked.year, picked.month, picked.day, 23, 59));
  }

  /// Open/close and rotate from the share sheet save at once.
  Future<BoardForm?> _quickPatch(Map<String, dynamic> patch) async {
    try {
      final stored = await widget.onSave(patch);
      if (mounted) {
        setState(() {
          _form = stored;
          _isOpen = stored.isOpen;
        });
      }
      return stored;
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
      return null;
    }
  }

  Future<BoardForm?> _rotate() async {
    try {
      final stored = await widget.onRotate();
      if (mounted) setState(() => _form = stored);
      return stored;
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
      return null;
    }
  }

  void _preview() {
    final title = _orNull(_title) ?? widget.viewName;
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => FormPreviewScreen(
        title: title,
        description: _orNull(_description),
        questions: [for (final q in questions) (question: q, column: _column(q.field))],
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final canEdit = widget.canEdit;
    final groups = widget.board.groups;

    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: DfSpacing.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            DfCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          ]),
        );

    return DfMaxWidth(
      child: ListView(padding: const EdgeInsets.all(DfSpacing.md), children: [
        // Status, responses and the main actions.
        DfCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              DfStatusPill(
                key: const ValueKey('form-status'),
                label: _form.acceptingSubmissions ? l10n.formAccepting : l10n.formClosed,
                colorToken: _form.acceptingSubmissions ? 'green' : 'grey',
                height: 26,
              ),
              const SizedBox(width: DfSpacing.sm),
              Expanded(
                child: Text(
                  l10n.formResponses(_form.submissionCount),
                  key: const ValueKey('form-responses'),
                  style: text.bodyMedium,
                ),
              ),
            ]),
            if (_form.lastSubmittedAt != null) ...[
              const SizedBox(height: DfSpacing.xxs),
              Text(l10n.formLastResponse(DfFormat.shortDate(context, _form.lastSubmittedAt!.toLocal())), style: text.bodySmall),
            ],
            const SizedBox(height: DfSpacing.sm),
            Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
              DfButton(
                key: const ValueKey('form-share'),
                label: l10n.formShare,
                expand: false,
                height: 40,
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                onPressed: () => showFormShareSheet(
                  context,
                  form: _form,
                  canEdit: canEdit,
                  onSetOpen: (open) => _quickPatch({'isOpen': open}),
                  onRotate: _rotate,
                ),
              ),
              DfButton(
                key: const ValueKey('form-preview'),
                label: l10n.formPreview,
                expand: false,
                height: 40,
                variant: DfButtonVariant.tonal,
                icon: const Icon(Icons.visibility_outlined, size: 18),
                onPressed: _preview,
              ),
            ]),
          ]),
        ),
        const SizedBox(height: DfSpacing.md),
        section(l10n.formSectionForm, [
          TextField(
            key: const ValueKey('form-title'),
            controller: _title,
            enabled: canEdit,
            decoration: InputDecoration(labelText: l10n.formTitle, hintText: widget.viewName),
          ),
          const SizedBox(height: DfSpacing.sm),
          TextField(
            key: const ValueKey('form-description'),
            controller: _description,
            enabled: canEdit,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: l10n.formDescription),
          ),
          const SizedBox(height: DfSpacing.sm),
          TextField(
            key: const ValueKey('form-thanks'),
            controller: _thanks,
            enabled: canEdit,
            maxLines: 2,
            minLines: 1,
            decoration: InputDecoration(labelText: l10n.formThankYou, hintText: l10n.formThankYouHint),
          ),
          const SizedBox(height: DfSpacing.sm),
          DropdownButtonFormField<String?>(
            key: const ValueKey('form-group'),
            initialValue: groups.any((g) => g.id == _groupId) ? _groupId : null,
            decoration: InputDecoration(labelText: l10n.formTargetGroup),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.formFirstGroup(context.term.group.one), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              for (final g in groups)
                DropdownMenuItem<String?>(value: g.id, child: Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: canEdit ? (v) => _change(() => _groupId = v) : null,
          ),
        ]),
        Row(children: [
          Expanded(child: Text(l10n.formQuestions, style: text.labelMedium)),
          if (canEdit)
            TextButton.icon(
              key: const ValueKey('form-add-question'),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.formAddQuestion),
              onPressed: _addQuestion,
            ),
        ]),
        const SizedBox(height: DfSpacing.xs),
        if (questions.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.md),
            child: Text(l10n.formNoQuestions, style: text.bodySmall),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.md),
            child: ReorderableListView(
              key: const ValueKey('form-questions'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: canEdit ? reorder : (_, _) {},
              children: [
                for (final (i, q) in questions.indexed)
                  Padding(
                    key: ValueKey('form-q-${q.field}'),
                    padding: const EdgeInsets.only(bottom: DfSpacing.xs),
                    child: DfCard(
                      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs, vertical: DfSpacing.xxs),
                      onTap: canEdit ? () => _editQuestion(i) : null,
                      child: Row(children: [
                        if (canEdit)
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(DfSpacing.xs),
                              child: Icon(Icons.drag_indicator_rounded, color: DfColors.textTertiary),
                            ),
                          ),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(q.required ? '${q.label} *' : q.label, style: text.bodyMedium),
                            Text(
                              q.help == null ? _fieldType(q.field) : '${_fieldType(q.field)} · ${q.help}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ]),
                        ),
                        Tooltip(
                          message: l10n.formRequired,
                          child: Switch(
                            key: ValueKey('form-q-required-${q.field}'),
                            value: q.required,
                            onChanged: canEdit ? (v) => _change(() => questions[i] = q.copyWith(required: v)) : null,
                          ),
                        ),
                        if (canEdit)
                          IconButton(
                            key: ValueKey('form-q-remove-${q.field}'),
                            icon: const Icon(Icons.close_rounded, size: 20),
                            tooltip: l10n.commonRemove,
                            onPressed: () => _change(() => questions.removeAt(i)),
                          ),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        section(l10n.formSectionSettings, [
          SwitchListTile(
            key: const ValueKey('form-open'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.formAcceptResponses),
            value: _isOpen,
            onChanged: canEdit ? (v) => _change(() => _isOpen = v) : null,
          ),
          ListTile(
            key: const ValueKey('form-closes-at'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.formCloseDate),
            subtitle: Text(_closesAt == null ? l10n.formNoCloseDate : DfFormat.date(context, _closesAt!.toLocal())),
            onTap: canEdit ? _pickCloseDate : null,
            trailing: _closesAt != null && canEdit
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: l10n.commonClear,
                    onPressed: () => _change(() => _closesAt = null),
                  )
                : const Icon(Icons.event_outlined),
          ),
          SwitchListTile(
            key: const ValueKey('form-sign-in'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.formRequireSignIn),
            subtitle: Text(l10n.formRequireSignInHint),
            value: _requireSignIn,
            onChanged: canEdit ? (v) => _change(() => _requireSignIn = v) : null,
          ),
          SwitchListTile(
            key: const ValueKey('form-files'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.formAllowFiles),
            subtitle: Text(l10n.formAllowFilesHint(_form.maxUploadMb)),
            value: _allowFiles,
            onChanged: canEdit ? (v) => _change(() => _allowFiles = v) : null,
          ),
        ]),
        if (canEdit)
          DfButton(
            key: const ValueKey('form-save'),
            label: l10n.commonSave,
            loading: _saving,
            onPressed: _dirty && !_saving ? _save : null,
          ),
        const SizedBox(height: DfSpacing.xl),
      ]),
    );
  }
}

// ------------------------------------------------------------------- share

/// Link (copy), QR code, open/close, rotate link and open in the browser.
Future<void> showFormShareSheet(
  BuildContext context, {
  required BoardForm form,
  required bool canEdit,
  required Future<BoardForm?> Function(bool open) onSetOpen,
  required Future<BoardForm?> Function() onRotate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ShareSheet(form: form, canEdit: canEdit, onSetOpen: onSetOpen, onRotate: onRotate),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.form, required this.canEdit, required this.onSetOpen, required this.onRotate});

  final BoardForm form;
  final bool canEdit;
  final Future<BoardForm?> Function(bool open) onSetOpen;
  final Future<BoardForm?> Function() onRotate;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  late BoardForm _form = widget.form;
  bool _busy = false;

  Future<void> _run(Future<BoardForm?> Function() action) async {
    setState(() => _busy = true);
    final stored = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (stored != null) _form = stored;
    });
  }

  Future<void> _confirmRotate() async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.formRotateTitle, style: Theme.of(dialogContext).textTheme.titleMedium),
        content: Text(l10n.formRotateBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(
            key: const ValueKey('form-rotate-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.formRotate, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _run(widget.onRotate);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final url = _form.url;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(DfSpacing.md),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.formShareTitle, style: text.titleLarge),
        const SizedBox(height: DfSpacing.xs),
        Text(l10n.formShareHint, style: text.bodySmall),
        const SizedBox(height: DfSpacing.md),
        Center(
          child: Container(
            padding: const EdgeInsets.all(DfSpacing.xs),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(DfRadius.sm)),
            child: QrImageView(key: const ValueKey('form-qr'), data: url, size: 180, backgroundColor: Colors.white),
          ),
        ),
        const SizedBox(height: DfSpacing.md),
        Row(children: [
          Expanded(child: SelectableText(url, key: const ValueKey('form-link'), style: text.bodySmall)),
          IconButton(
            key: const ValueKey('form-copy'),
            icon: const Icon(Icons.copy_rounded),
            tooltip: l10n.commonCopy,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) showDfToast(context, l10n.formLinkCopied);
            },
          ),
        ]),
        SwitchListTile(
          key: const ValueKey('form-share-open'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.formAcceptResponses),
          value: _form.isOpen,
          onChanged: widget.canEdit && !_busy ? (v) => _run(() => widget.onSetOpen(v)) : null,
        ),
        const SizedBox(height: DfSpacing.xs),
        Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xs, children: [
          DfButton(
            key: const ValueKey('form-open-browser'),
            label: l10n.formOpenInBrowser,
            expand: false,
            height: 40,
            variant: DfButtonVariant.tonal,
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            onPressed: url.isEmpty ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          ),
          if (widget.canEdit)
            DfButton(
              key: const ValueKey('form-rotate'),
              label: l10n.formRotate,
              expand: false,
              height: 40,
              variant: DfButtonVariant.tonal,
              icon: const Icon(Icons.autorenew_rounded, size: 18),
              loading: _busy,
              onPressed: _busy ? null : _confirmRotate,
            ),
        ]),
      ]),
    );
  }
}

// ----------------------------------------------------------------- preview

/// The questions as the public page shows them, read-only.
class FormPreviewScreen extends StatelessWidget {
  const FormPreviewScreen({super.key, required this.title, required this.questions, this.description});

  final String title;
  final String? description;
  final List<({FormQuestion question, BoardColumn? column})> questions;

  Widget _input(BuildContext context, FormQuestion q, BoardColumn? column) {
    final l10n = context.l10n;
    final type = q.isName ? 'text' : column?.type ?? 'text';
    InputDecoration deco({String? hint, IconData? icon}) =>
        InputDecoration(hintText: hint, suffixIcon: icon == null ? null : Icon(icon, size: 20));
    return switch (type) {
      'checkbox' => Row(children: [
          const Checkbox(value: false, onChanged: null),
          Expanded(child: Text(q.required ? '${q.label} *' : q.label)),
        ]),
      'status' || 'dropdown' || 'tags' => DropdownButtonFormField<String>(
          decoration: deco(hint: l10n.formPreviewChoose),
          items: [
            for (final o in type == 'status'
                ? [for (final l in column!.statusLabels) l.label]
                : [for (final o in column!.options) '${o['label'] ?? ''}'])
              DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: null,
        ),
      'date' => TextField(enabled: false, decoration: deco(icon: Icons.event_outlined)),
      'geo' || 'location' => TextField(enabled: false, decoration: deco(hint: l10n.formPreviewMap, icon: Icons.map_outlined)),
      'files' => TextField(enabled: false, decoration: deco(hint: l10n.formPreviewFiles, icon: Icons.attach_file_rounded)),
      'long_text' => const TextField(enabled: false, maxLines: 3),
      _ => const TextField(enabled: false),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.formPreview)),
      body: DfMaxWidth(
        child: ListView(padding: const EdgeInsets.all(DfSpacing.md), children: [
          Text(title, style: text.headlineSmall),
          if (description != null) ...[
            const SizedBox(height: DfSpacing.xs),
            Text(description!, style: text.bodyMedium),
          ],
          const SizedBox(height: DfSpacing.lg),
          for (final (:question, :column) in questions) ...[
            if (question.isName || column?.type != 'checkbox')
              Text(question.required ? '${question.label} *' : question.label, style: text.titleSmall),
            if (question.help != null) Text(question.help!, style: text.bodySmall),
            const SizedBox(height: DfSpacing.xxs),
            _input(context, question, column),
            const SizedBox(height: DfSpacing.md),
          ],
          DfButton(label: l10n.formSubmit, onPressed: null),
        ]),
      ),
    );
  }
}
