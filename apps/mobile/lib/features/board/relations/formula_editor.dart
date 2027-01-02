/// Formula column editor: column-reference autocomplete (`{` suggests column
/// titles), the function list from `GET /formulas/functions`, and debounced
/// live validation through `POST /boards/:id/formulas/validate`.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/api_errors.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/terminology.dart';
import '../../../ui/widgets/df_button.dart';
import 'relations_api.dart';

/// Replaces canonical `{<columnId>}` / `{<id>#part}` / `{@name}` references
/// with `{Title}` (the API's `displayFormula`).
String displayFormula(String canonical, List<BoardColumn> columns) {
  return canonical.replaceAllMapped(RegExp(r'\{((?:\\.|[^{}\\])*)\}'), (m) {
    final inner = m[1]!.trim();
    if (inner == '@name') return '{Name}';
    final hash = inner.lastIndexOf('#');
    final id = hash > 0 ? inner.substring(0, hash) : inner;
    final part = hash > 0 ? inner.substring(hash) : '';
    final column = columns.where((c) => c.id == id).firstOrNull;
    if (column == null) return m[0]!;
    return '{${column.title.replaceAllMapped(RegExp(r'[\\}{]'), (c) => '\\${c[0]}')}$part}';
  });
}

String formulaResultTypeLabel(AppLocalizations l10n, String type) => switch (type) {
      'number' => l10n.formulaColResultNumber,
      'text' => l10n.formulaColResultText,
      'boolean' => l10n.formulaColResultBoolean,
      'date' => l10n.formulaColResultDate,
      _ => l10n.formulaColResultAny,
    };

/// Opens the editor; returns the settings changes (`{formula}`) or null.
Future<Map<String, dynamic>?> showFormulaEditor(
  BuildContext context, {
  required String boardId,
  required BoardColumn column,
  required List<BoardColumn> columns,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.9,
      child: FormulaEditor(boardId: boardId, column: column, columns: columns),
    ),
  );
}

class FormulaEditor extends StatefulWidget {
  const FormulaEditor({
    super.key,
    required this.boardId,
    required this.column,
    required this.columns,
    this.debounce = const Duration(milliseconds: 400),
  });

  final String boardId;

  /// The formula column (id empty while creating it).
  final BoardColumn column;

  /// The board's columns (any scope; filtered to the column's).
  final List<BoardColumn> columns;
  final Duration debounce;

  @override
  State<FormulaEditor> createState() => _FormulaEditorState();
}

enum _Check { idle, checking, valid, invalid }

class _FormulaEditorState extends State<FormulaEditor> {
  late final List<BoardColumn> _columns =
      widget.columns.where((c) => c.scope == widget.column.scope && c.id != widget.column.id).toList();
  late final TextEditingController _controller =
      TextEditingController(text: displayFormula(widget.column.settings['formula'] as String? ?? '', _columns));
  late bool _showFooter = widget.column.summaryMode != 'none';
  final _focus = FocusNode();
  Timer? _debounce;
  _Check _check = _Check.idle;
  FormulaValidation? _result;
  String? _error;
  int _generation = 0;
  List<FormulaFunction> _functions = const [];

  RelationsApi get _api => RelationsApi.instance;

  @override
  void initState() {
    super.initState();
    _lastText = _controller.text;
    _controller.addListener(_onChanged);
    _api.formulaFunctions().then((f) {
      if (mounted) setState(() => _functions = f);
    }, onError: (Object _) {});
    if (_controller.text.trim().isNotEmpty) _validate();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _lastText = '';

  void _onChanged() {
    // Cursor moves also notify: rebuild for suggestions, validate on edits.
    setState(() {});
    if (_controller.text == _lastText) return;
    _lastText = _controller.text;
    _debounce?.cancel();
    if (_controller.text.trim().isEmpty) {
      setState(() {
        _check = _Check.idle;
        _error = null;
        _result = null;
      });
      return;
    }
    setState(() => _check = _Check.checking);
    _debounce = Timer(widget.debounce, _validate);
  }

  Future<void> _validate() async {
    final generation = ++_generation;
    final formula = _controller.text;
    setState(() => _check = _Check.checking);
    try {
      final result = await _api.validateFormula(
        widget.boardId,
        formula,
        columnId: widget.column.id.isEmpty ? null : widget.column.id,
        scope: widget.column.scope,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _check = _Check.valid;
        _result = result;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _check = _Check.invalid;
        _result = null;
        _error = context.apiErrorText(e, columns: widget.columns);
      });
    }
  }

  /// The partial reference being typed (`{Bud|`), or null outside braces.
  ({int start, String partial})? get _openReference {
    final sel = _controller.selection;
    if (!sel.isValid || !sel.isCollapsed) return null;
    final before = _controller.text.substring(0, sel.baseOffset);
    final open = before.lastIndexOf('{');
    if (open < 0 || before.lastIndexOf('}') > open) return null;
    return (start: open, partial: before.substring(open + 1));
  }

  /// The identifier being typed outside braces (`SU|`), for function hints.
  ({int start, String word})? get _currentWord {
    final sel = _controller.selection;
    if (!sel.isValid || !sel.isCollapsed || _openReference != null) return null;
    final before = _controller.text.substring(0, sel.baseOffset);
    final match = RegExp(r'[A-Za-z_][A-Za-z0-9_]*$').firstMatch(before);
    return match == null ? null : (start: match.start, word: match[0]!);
  }

  void _replace(int start, String insert) {
    final sel = _controller.selection;
    final end = sel.isValid ? sel.baseOffset : _controller.text.length;
    final text = _controller.text.replaceRange(start, end, insert);
    _controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: start + insert.length));
    _focus.requestFocus();
  }

  void _insertColumn(String title) {
    final escaped = title.replaceAllMapped(RegExp(r'[\\}{]'), (c) => '\\${c[0]}');
    final open = _openReference;
    if (open != null) {
      _replace(open.start, '{$escaped}');
    } else {
      _insertAtCursor('{$escaped}');
    }
  }

  void _insertFunction(String name) {
    final word = _currentWord;
    if (word != null) {
      _replace(word.start, '$name(');
    } else {
      _insertAtCursor('$name(');
    }
  }

  void _insertAtCursor(String insert) {
    final sel = _controller.selection;
    final at = sel.isValid ? sel.baseOffset : _controller.text.length;
    _replace(at, insert);
  }

  void _save() {
    final formula = _result?.formula ?? _controller.text.trim();
    Navigator.pop(context, <String, dynamic>{
      'formula': formula,
      'summary': _showFooter ? null : 'none',
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final open = _openReference;
    final word = _currentWord;
    final partial = open?.partial.trim().toLowerCase() ?? '';
    final columnSuggestions = open == null
        ? const <String>[]
        : [
            for (final c in _columns)
              if (c.title.toLowerCase().contains(partial)) c.title,
            if ('name'.contains(partial)) 'Name',
          ];
    final prefix = word?.word.toUpperCase() ?? '';
    final functions = [for (final f in _functions) if (f.name.startsWith(prefix)) f];
    final empty = _controller.text.trim().isEmpty;
    final canSave = empty || _check == _Check.valid;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, DfSpacing.xs),
          child: Text('${l10n.formulaColEditorTitle} · ${widget.column.title}', style: text.titleMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: TextField(
            key: const ValueKey('formula-input'),
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: 2000,
            style: const TextStyle(fontFamily: 'monospace'),
            decoration: InputDecoration(hintText: l10n.formulaColHint('{Budget} * 2'), helperText: l10n.formulaColColumnsHint('{')),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
          child: switch (_check) {
            _Check.idle => Text(empty ? l10n.formulaColEmpty : '', style: text.bodySmall),
            _Check.checking => Row(children: [
                const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: DfSpacing.xs),
                Text(l10n.formulaColChecking, style: text.bodySmall),
              ]),
            _Check.valid => Row(key: const ValueKey('formula-valid'), children: [
                const Icon(Icons.check_circle_rounded, size: 16, color: DfColors.success),
                const SizedBox(width: DfSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.formulaColValid(formulaResultTypeLabel(l10n, _result?.resultType ?? 'any')),
                    style: text.bodySmall?.copyWith(color: DfColors.success),
                  ),
                ),
              ]),
            _Check.invalid => Row(key: const ValueKey('formula-invalid'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.error_outline_rounded, size: 16, color: DfColors.danger),
                const SizedBox(width: DfSpacing.xs),
                Expanded(child: Text(_error ?? '', style: text.bodySmall?.copyWith(color: DfColors.danger))),
              ]),
          },
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md), children: [
            Text(l10n.formulaColColumns, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xxs),
            Wrap(spacing: DfSpacing.xxs, runSpacing: DfSpacing.xxs, children: [
              for (final title in open == null ? [for (final c in _columns) c.title] : columnSuggestions)
                ActionChip(
                  key: ValueKey('formula-col-$title'),
                  label: Text(title),
                  avatar: const Icon(Icons.view_column_outlined, size: 16),
                  onPressed: () => _insertColumn(title),
                ),
            ]),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.formulaColFunctions, style: text.labelMedium),
            for (final f in functions)
              ListTile(
                key: ValueKey('formula-fn-${f.name}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(f.signature, style: const TextStyle(fontFamily: 'monospace')),
                trailing: Text(f.returns, style: text.bodySmall),
                onTap: () => _insertFunction(f.name),
              ),
          ]),
        ),
        SwitchListTile.adaptive(
          title: Text(l10n.colSettingsShowFooterSummary),
          subtitle: Text(l10n.colSettingsFooterHintFormula(context.term.group.one, context.term.group.oneCap)),
          value: _showFooter,
          onChanged: (v) => setState(() => _showFooter = v),
        ),
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: DfButton(key: const ValueKey('formula-save'), label: l10n.commonSave, onPressed: canSave ? _save : null),
        ),
      ]),
    );
  }
}
