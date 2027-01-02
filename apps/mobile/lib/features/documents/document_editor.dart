import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import '../item/rich_text.dart' show styleWithMarks, wrapSelectionValue;
import 'document_models.dart';

/// Block types offered by the menu, in order. `board` is added separately.
const docBlockTypes = <({String type, IconData icon})>[
  (type: 'paragraph', icon: Icons.notes_rounded),
  (type: 'heading1', icon: Icons.title_rounded),
  (type: 'heading2', icon: Icons.title_rounded),
  (type: 'heading3', icon: Icons.title_rounded),
  (type: 'bullet', icon: Icons.format_list_bulleted_rounded),
  (type: 'numbered', icon: Icons.format_list_numbered_rounded),
  (type: 'check', icon: Icons.check_box_outlined),
  (type: 'quote', icon: Icons.format_quote_rounded),
  (type: 'code', icon: Icons.code_rounded),
  (type: 'divider', icon: Icons.horizontal_rule_rounded),
];

String docBlockLabel(AppLocalizations l10n, String type) => switch (type) {
      'heading1' => l10n.docHeading(1),
      'heading2' => l10n.docHeading(2),
      'heading3' => l10n.docHeading(3),
      'bullet' => l10n.docBullet,
      'numbered' => l10n.docNumbered,
      'check' => l10n.docCheck,
      'quote' => l10n.docQuote,
      'code' => l10n.docCode,
      'divider' => l10n.docDivider,
      _ => l10n.docParagraph,
    };

const _lists = {'bullet', 'numbered', 'check'};
bool _hasText(String type) => type != 'divider' && type != 'board';

final _marks = RegExp(r'\*\*(.+?)\*\*|~~(.+?)~~|`([^`]+)`|(?<![\w_])_([^_]+)_(?![\w_])');

/// [text] with its marks applied. With [showMarkers] every character stays
/// (as an editable field needs) and the markers are dimmed; without, they go.
List<InlineSpan> markedSpans(String text, TextStyle base, {required bool showMarkers}) {
  final spans = <InlineSpan>[];
  final dim = base.copyWith(color: DfColors.textTertiary);
  var at = 0;
  for (final m in _marks.allMatches(text)) {
    if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start), style: base));
    final (mark, width) = m.group(1) != null
        ? ('bold', 2)
        : m.group(2) != null
            ? ('strike', 2)
            : m.group(3) != null
                ? ('code', 1)
                : ('italic', 1);
    if (showMarkers) spans.add(TextSpan(text: text.substring(m.start, m.start + width), style: dim));
    spans.add(TextSpan(text: text.substring(m.start + width, m.end - width), style: styleWithMarks(base, [mark])));
    if (showMarkers) spans.add(TextSpan(text: text.substring(m.end - width, m.end), style: dim));
    at = m.end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at), style: base));
  return spans;
}

class _MarkedController extends TextEditingController {
  _MarkedController({super.text, required this.plain});

  /// Code blocks show their text as it is.
  bool Function() plain;

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    // While an input method is composing, keep its underline.
    if (plain() || (withComposing && value.isComposingRangeValid && !value.composing.isCollapsed)) {
      return super.buildTextSpan(context: context, style: style, withComposing: withComposing);
    }
    return TextSpan(style: style, children: markedSpans(text, style ?? const TextStyle(), showMarkers: true));
  }
}

class EditorBlock {
  EditorBlock(DocBlock b)
      : id = b.id,
        type = b.type,
        checked = b.checked,
        boardId = b.boardId {
    text = _MarkedController(text: b.text, plain: () => type == 'code');
  }

  final String id;
  String type;
  bool checked;
  String? boardId;
  late final TextEditingController text;
  final focus = FocusNode();

  DocBlock toBlock() => DocBlock(id: id, type: type, text: _hasText(type) ? text.text : '', checked: checked, boardId: boardId);

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

final _random = math.Random();
String _newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_random.nextInt(0x7fffffff).toRadixString(36)}';

/// The blocks being edited. Enter splits a block, Backspace at its start
/// joins it to the one above, and markdown prefixes (`# `, `- `, `[] `, `> `,
/// `1. `) set the type. Listeners hear about structure; [onEdited] about
/// every change the person makes.
class DocumentEditorController extends ChangeNotifier {
  DocumentEditorController({required this.onEdited});

  final VoidCallback onEdited;
  final blocks = <EditorBlock>[];
  final _heard = <String, String>{};
  bool _muted = false;
  String? _activeId;

  EditorBlock? get active => blocks.where((b) => b.id == _activeId).firstOrNull;

  List<DocBlock> toBlocks() => [for (final b in blocks) b.toBlock()];

  /// Shows [next], keeping the caret in a block that is still there.
  void load(List<DocBlock> next) {
    final existing = {for (final b in blocks) b.id: b};
    final out = <EditorBlock>[];
    final seen = <String>{};
    for (final b in next.isEmpty ? [DocBlock(id: _newId(), type: 'paragraph')] : next) {
      if (!seen.add(b.id)) continue;
      final kept = existing.remove(b.id);
      if (kept == null) {
        out.add(_create(b));
        continue;
      }
      kept
        ..type = b.type
        ..checked = b.checked
        ..boardId = b.boardId;
      if (kept.text.text != b.text) {
        final caret = kept.text.selection.isValid ? kept.text.selection.extentOffset.clamp(0, b.text.length) : 0;
        _setText(kept, b.text, caret);
      }
      out.add(kept);
    }
    blocks
      ..clear()
      ..addAll(out);
    _release(existing.values);
    notifyListeners();
  }

  EditorBlock _create(DocBlock b) {
    final block = EditorBlock(b);
    _heard[block.id] = b.text;
    block.text.addListener(() => _onText(block));
    block.focus
      ..addListener(() {
        if (!block.focus.hasFocus || _activeId == block.id) return;
        _activeId = block.id;
        notifyListeners();
      })
      ..onKeyEvent = (_, event) => _onKey(block, event);
    return block;
  }

  /// Fields may still be mounted this frame, so they are disposed after it.
  void _release(Iterable<EditorBlock> gone) {
    final list = gone.toList();
    for (final b in list) {
      _heard.remove(b.id);
    }
    if (list.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final b in list) {
        b.dispose();
      }
    });
  }

  void _setText(EditorBlock block, String text, int caret) {
    _muted = true;
    block.text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: caret));
    _muted = false;
    _heard[block.id] = text;
  }

  void _edited() {
    notifyListeners();
    onEdited();
  }

  void _focus(EditorBlock block, [int? caret]) {
    _activeId = block.id;
    if (caret != null) block.text.selection = TextSelection.collapsed(offset: caret);
    // A new block has no field until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (blocks.contains(block)) block.focus.requestFocus();
    });
  }

  void _onText(EditorBlock block) {
    final text = block.text.text;
    // Selection moves notify too.
    if (_muted || _heard[block.id] == text) return;
    _heard[block.id] = text;
    if (block.type == 'code') return onEdited();
    if (text.contains('\n')) return _split(block);
    if (_applyPrefix(block)) return _edited();
    onEdited();
  }

  void _split(EditorBlock block) {
    final value = block.text.value;
    final text = value.text;
    final at = blocks.indexOf(block);
    if (at < 0) return;
    if (text == '\n' && block.type != 'paragraph') {
      // Enter on an empty list item ends the list.
      block.type = 'paragraph';
      _setText(block, '', 0);
      return _edited();
    }
    final lines = text.split('\n');
    final caret = value.selection.isValid ? value.selection.extentOffset : text.length;
    final type = _lists.contains(block.type) ? block.type : 'paragraph';
    _setText(block, lines.first, lines.first.length);
    _applyPrefix(block);
    final added = [for (final line in lines.skip(1)) _create(DocBlock(id: _newId(), type: type, text: line))];
    blocks.insertAll(at + 1, added);
    // The caret stays at the character it was on.
    var start = lines.first.length + 1;
    for (final b in added) {
      final length = b.text.text.length;
      if (caret <= start + length || b == added.last) {
        _focus(b, (caret - start).clamp(0, length));
        break;
      }
      start += length + 1;
    }
    // Pasted markdown becomes blocks.
    for (final b in added) {
      _applyPrefix(b);
    }
    _edited();
  }

  static final _prefix = RegExp(r'^(#{1,3}|[-*]|\d{1,3}\.|\[[ xX]?\]|- \[[ xX]?\]|>) ');

  bool _applyPrefix(EditorBlock block) {
    if (block.type != 'paragraph') return false;
    final text = block.text.text;
    if (text == '---') {
      block.type = 'divider';
      _setText(block, '', 0);
      final next = _create(DocBlock(id: _newId(), type: 'paragraph'));
      blocks.insert(blocks.indexOf(block) + 1, next);
      _focus(next, 0);
      return true;
    }
    // "- [x] " before "- ".
    final match = RegExp(r'^- \[[ xX]?\] ').firstMatch(text) ?? _prefix.firstMatch(text);
    if (match == null) return false;
    final mark = match.group(0)!.trim();
    block.type = switch (mark) {
      '#' => 'heading1',
      '##' => 'heading2',
      '###' => 'heading3',
      '>' => 'quote',
      _ when mark.contains('[') => 'check',
      '-' || '*' => 'bullet',
      _ => 'numbered',
    };
    if (block.type == 'check') block.checked = mark.toLowerCase().contains('x');
    final caret = block.text.selection.isValid ? block.text.selection.extentOffset : text.length;
    _setText(block, text.substring(match.end), (caret - match.end).clamp(0, text.length - match.end));
    return true;
  }

  KeyEventResult _onKey(EditorBlock block, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final selection = block.text.selection;
    if (!selection.isValid || !selection.isCollapsed || HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
    final at = blocks.indexOf(block);
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace && selection.extentOffset == 0) return _joinUp(at);
    if ((key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.arrowLeft) && selection.extentOffset == 0) {
      return _step(at, -1, key == LogicalKeyboardKey.arrowLeft);
    }
    if ((key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowRight) && selection.extentOffset == block.text.text.length) {
      return _step(at, 1, false);
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _step(int from, int by, bool toEnd) {
    for (var i = from + by; i >= 0 && i < blocks.length; i += by) {
      if (!_hasText(blocks[i].type)) continue;
      _focus(blocks[i], toEnd ? blocks[i].text.text.length : 0);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _joinUp(int at) {
    final block = blocks[at];
    if (block.type != 'paragraph') {
      block.type = 'paragraph';
      _edited();
      return KeyEventResult.handled;
    }
    if (at == 0) return KeyEventResult.ignored;
    final above = blocks[at - 1];
    if (!_hasText(above.type)) {
      _release([blocks.removeAt(at - 1)]);
    } else {
      final joinAt = above.text.text.length;
      _setText(above, above.text.text + block.text.text, joinAt);
      _release([blocks.removeAt(at)]);
      _focus(above, joinAt);
    }
    _edited();
    return KeyEventResult.handled;
  }

  // ----------------------------------------------------------------- toolbar

  void setType(String type) {
    final block = active ?? blocks.lastOrNull;
    if (block == null) return;
    if (type == 'divider') return _insert(DocBlock(id: _newId(), type: type));
    if (!_hasText(block.type)) return _insert(DocBlock(id: _newId(), type: type));
    // Code may hold line breaks that other blocks cannot.
    if (block.type == 'code' && block.text.text.contains('\n')) {
      final text = block.text.text;
      block.type = type;
      _muted = true;
      block.text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
      _muted = false;
      return _split(block);
    }
    block.type = type;
    _focus(block);
    _edited();
  }

  void addBoard(String boardId) => _insert(DocBlock(id: _newId(), type: 'board', boardId: boardId));

  /// Adds a block that holds no text below the active one, with a line after it to go on writing.
  void _insert(DocBlock b) {
    final current = active;
    final at = current == null ? blocks.length : blocks.indexOf(current) + 1;
    final added = _create(b);
    blocks.insert(at, added);
    if (_hasText(b.type)) {
      _focus(added, 0);
    } else if (at + 1 >= blocks.length || !_hasText(blocks[at + 1].type)) {
      final next = _create(DocBlock(id: _newId(), type: 'paragraph'));
      blocks.insert(at + 1, next);
      _focus(next, 0);
    }
    _edited();
  }

  void mark(String marker) {
    final block = active;
    if (block == null || !_hasText(block.type) || block.type == 'code') return;
    block.text.value = wrapSelectionValue(block.text.value, marker);
    _focus(block);
  }

  void toggle(EditorBlock block) {
    block.checked = !block.checked;
    _edited();
  }

  void move(int by) {
    final block = active;
    if (block == null) return;
    final from = blocks.indexOf(block);
    final to = from + by;
    if (to < 0 || to >= blocks.length) return;
    blocks.insert(to, blocks.removeAt(from));
    _edited();
  }

  void remove(EditorBlock block) {
    final at = blocks.indexOf(block);
    if (at < 0) return;
    _release([blocks.removeAt(at)]);
    if (blocks.isEmpty) blocks.add(_create(DocBlock(id: _newId(), type: 'paragraph')));
    final next = blocks[math.min(at, blocks.length - 1)];
    _activeId = next.id;
    if (_hasText(next.type)) _focus(next);
    _edited();
  }

  /// Puts the caret at the end, adding a line when the document ends in something else.
  void focusEnd() {
    final last = blocks.lastOrNull;
    if (last != null && _hasText(last.type)) return _focus(last, last.text.text.length);
    final next = _create(DocBlock(id: _newId(), type: 'paragraph'));
    blocks.add(next);
    _focus(next, 0);
    _edited();
  }

  @override
  void dispose() {
    for (final b in blocks) {
      b.dispose();
    }
    super.dispose();
  }
}

TextStyle _styleOf(BuildContext context, String type, {bool checked = false}) {
  final text = Theme.of(context).textTheme;
  final body = (text.bodyLarge ?? const TextStyle()).copyWith(height: 1.5);
  return switch (type) {
    'heading1' => text.headlineSmall ?? body,
    'heading2' => text.titleLarge ?? body,
    'heading3' => text.titleMedium ?? body,
    'quote' => body.copyWith(fontStyle: FontStyle.italic),
    'code' => body.copyWith(fontFamily: 'monospace', fontFamilyFallback: const ['Courier New', 'Courier'], fontSize: 13),
    'check' when checked => body.copyWith(decoration: TextDecoration.lineThrough, color: DfColors.textTertiary),
    _ => body,
  };
}

/// What surrounds a block's text, the same while editing and reading.
class _BlockFrame extends StatelessWidget {
  const _BlockFrame({required this.type, required this.checked, required this.number, this.onToggle, required this.child});

  final String type;
  final bool checked;
  final int? number;
  final VoidCallback? onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = _styleOf(context, 'paragraph');
    Widget lead(Widget w) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 32, child: w),
          Expanded(child: child),
        ]);
    return switch (type) {
      'bullet' => lead(Text('•', style: style, textAlign: TextAlign.center)),
      'numbered' => lead(Text('$number.', style: style, textAlign: TextAlign.center)),
      'check' => lead(SizedBox(
          height: 24,
          child: Checkbox(
            value: checked,
            visualDensity: VisualDensity.compact,
            onChanged: onToggle == null ? null : (_) => onToggle!(),
          ),
        )),
      'quote' => Container(
          padding: const EdgeInsets.only(left: DfSpacing.sm),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: DfColors.primary, width: 3))),
          child: child,
        ),
      'code' => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(DfSpacing.sm),
          decoration: BoxDecoration(
            color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
            borderRadius: BorderRadius.circular(DfRadius.sm),
          ),
          child: child,
        ),
      _ => child,
    };
  }
}

class _BoardLink extends StatelessWidget {
  const _BoardLink({required this.name, this.onOpen, this.onRemove});

  /// Null when this person cannot open the board, or it is gone.
  final String? name;
  final VoidCallback? onOpen;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => DfCard(
        onTap: name == null ? null : onOpen,
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.sm),
        child: Row(children: [
          Icon(name == null ? Icons.lock_outline_rounded : Icons.table_rows_outlined, size: 20, color: DfColors.primary),
          const SizedBox(width: DfSpacing.sm),
          Expanded(child: Text(name ?? context.l10n.docBoardUnavailable(context.term.board.one), overflow: TextOverflow.ellipsis)),
          if (onRemove != null) IconButton(icon: const Icon(Icons.close_rounded, size: 18), tooltip: context.l10n.commonRemove, onPressed: onRemove),
        ]),
      );
}

double _gapAbove(String type) => type.startsWith('heading') ? DfSpacing.md : DfSpacing.xxs;

/// Reads a document: the editor's read-only twin, also used for old versions.
class DocumentView extends StatelessWidget {
  const DocumentView({super.key, required this.blocks, required this.boards, this.onOpenBoard});

  final List<DocBlock> blocks;
  final Map<String, String> boards;
  final ValueChanged<String>? onOpenBoard;

  @override
  Widget build(BuildContext context) {
    final numbers = numberedPositions(blocks.map((b) => (id: b.id, type: b.type)));
    return SelectionArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final b in blocks)
          Padding(
            padding: EdgeInsets.only(top: _gapAbove(b.type), bottom: DfSpacing.xxs),
            child: switch (b.type) {
              'divider' => const Divider(),
              'board' => _BoardLink(name: boards[b.boardId], onOpen: () => onOpenBoard?.call(b.boardId!)),
              _ => _BlockFrame(
                  type: b.type,
                  checked: b.checked,
                  number: numbers[b.id],
                  child: Builder(builder: (context) {
                    final style = _styleOf(context, b.type, checked: b.checked);
                    return Text.rich(
                      TextSpan(children: b.type == 'code' ? [TextSpan(text: b.text)] : markedSpans(b.text, style, showMarkers: false)),
                      style: style,
                    );
                  }),
                ),
            },
          ),
      ]),
    );
  }
}

class DocumentEditor extends StatelessWidget {
  const DocumentEditor({super.key, required this.controller, required this.boards, this.onOpenBoard});

  final DocumentEditorController controller;
  final Map<String, String> boards;
  final ValueChanged<String>? onOpenBoard;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final blocks = controller.blocks;
          final numbers = numberedPositions(blocks.map((b) => (id: b.id, type: b.type)));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final b in blocks)
              Padding(
                key: ValueKey('doc-block-${b.id}'),
                padding: EdgeInsets.only(top: _gapAbove(b.type), bottom: DfSpacing.xxs),
                child: switch (b.type) {
                  'divider' => Row(children: [
                      const Expanded(child: Divider()),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        tooltip: context.l10n.commonRemove,
                        onPressed: () => controller.remove(b),
                      ),
                    ]),
                  'board' => _BoardLink(
                      name: boards[b.boardId],
                      onOpen: () => onOpenBoard?.call(b.boardId!),
                      onRemove: () => controller.remove(b),
                    ),
                  _ => _BlockFrame(
                      type: b.type,
                      checked: b.checked,
                      number: numbers[b.id],
                      onToggle: () => controller.toggle(b),
                      child: TextField(
                        // Keyed by block, so a change of type keeps the field and its focus.
                        key: GlobalObjectKey(b),
                        controller: b.text,
                        focusNode: b.focus,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: b.type == 'code' ? TextCapitalization.none : TextCapitalization.sentences,
                        autocorrect: b.type != 'code',
                        inputFormatters: [LengthLimitingTextInputFormatter(20000)],
                        style: _styleOf(context, b.type, checked: b.checked),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: blocks.length == 1 && b.type == 'paragraph' ? context.l10n.docHint : null,
                        ),
                      ),
                    ),
                },
              ),
          ]);
        },
      );
}

class DocumentToolbar extends StatelessWidget {
  const DocumentToolbar({super.key, required this.controller, required this.onAddBoard});

  final DocumentEditorController controller;
  final VoidCallback onAddBoard;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget button(IconData icon, String tip, VoidCallback onPressed) => IconButton(icon: Icon(icon, size: 20), tooltip: tip, onPressed: onPressed);
    // Buttons must not take the focus: it says which block they act on.
    return Focus(
      canRequestFocus: false,
      descendantsAreFocusable: false,
      child: Material(
        elevation: 2,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
            child: Row(children: [
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => PopupMenuButton<String>(
                  key: const ValueKey('doc-block-type'),
                  tooltip: l10n.docBlockType,
                  requestFocus: false,
                  onSelected: controller.setType,
                  itemBuilder: (_) => [
                    for (final t in docBlockTypes)
                      PopupMenuItem(
                        value: t.type,
                        child: Row(children: [
                          Icon(t.icon, size: 18),
                          const SizedBox(width: DfSpacing.sm),
                          Text(docBlockLabel(l10n, t.type)),
                        ]),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(DfSpacing.sm),
                    child: Row(children: [
                      Text(docBlockLabel(l10n, controller.active?.type ?? 'paragraph')),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ]),
                  ),
                ),
              ),
              button(Icons.format_bold_rounded, l10n.docBold, () => controller.mark('**')),
              button(Icons.format_italic_rounded, l10n.docItalic, () => controller.mark('_')),
              button(Icons.format_strikethrough_rounded, l10n.docStrike, () => controller.mark('~~')),
              button(Icons.code_rounded, l10n.docCode, () => controller.mark('`')),
              button(Icons.table_rows_outlined, l10n.docAddBoard(context.term.board.one), onAddBoard),
              button(Icons.arrow_upward_rounded, l10n.docMoveUp, () => controller.move(-1)),
              button(Icons.arrow_downward_rounded, l10n.docMoveDown, () => controller.move(1)),
              button(Icons.delete_outline_rounded, l10n.docDeleteBlock, () {
                final block = controller.active;
                if (block != null) controller.remove(block);
              }),
            ]),
          ),
        ),
      ),
    );
  }
}
