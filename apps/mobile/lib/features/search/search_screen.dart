import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_misc.dart';
import 'search_models.dart';

/// Debounced full-text search over items, boards, updates, files and people
/// (`GET /search/full`), with the matched words highlighted.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  FullSearchResults? _results;
  bool _searching = false;
  bool _includeArchived = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _results = null;
        _error = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(query));
  }

  Future<void> _run(String query) async {
    try {
      final json = await ApiClient.instance.get('/search/full', query: {
        'q': query,
        if (_includeArchived) 'includeArchived': 'true',
      });
      if (!mounted || _query.text.trim() != query) return;
      setState(() {
        _results = FullSearchResults.fromJson(json);
        _error = null;
        _searching = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final results = _results;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        titleSpacing: 0,
        title: TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          decoration: InputDecoration(
            hintText: context.l10n.searchHint(context.term.board.many, context.term.board.manyCap, context.term.item.many, context.term.item.manyCap),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: context.l10n.commonClear,
                    onPressed: () {
                      _query.clear();
                      _onChanged('');
                    },
                  ),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(_includeArchived ? Icons.inventory_2_rounded : Icons.inventory_2_outlined),
            tooltip: _includeArchived ? 'Hide archived' : 'Include archived',
            isSelected: _includeArchived,
            onPressed: () {
              setState(() => _includeArchived = !_includeArchived);
              _onChanged(_query.text);
            },
          ),
        ],
      ),
      body: DfMaxWidth(child: Builder(builder: (context) {
        if (_error != null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(DfSpacing.xl),
              child: Text(_error!, textAlign: TextAlign.center, style: text.bodySmall),
            ),
          );
        }
        if (_query.text.trim().length < 2) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(DfSpacing.xl),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.search_rounded, size: 32, color: DfColors.textTertiary),
                const SizedBox(height: DfSpacing.xs),
                Text(context.l10n.searchMinChars, style: text.bodySmall),
              ]),
            ),
          );
        }
        if (_searching && results == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (results == null || results.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(DfSpacing.xl),
              child: Text(context.l10n.searchNoMatches(_query.text.trim()), style: text.bodySmall),
            ),
          );
        }
        return SearchResultsList(results: results);
      })),
    );
  }
}

/// The grouped result list; public so it can be tested without the network.
class SearchResultsList extends StatelessWidget {
  const SearchResultsList({super.key, required this.results});

  final FullSearchResults results;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    Widget section(String title, List<Widget> rows) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.labelMedium),
            const SizedBox(height: DfSpacing.xs),
            ...rows,
            const SizedBox(height: DfSpacing.md),
          ],
        );

    Widget card({required VoidCallback? onTap, required Widget leading, required List<Widget> lines}) => Padding(
          padding: const EdgeInsets.only(bottom: DfSpacing.xs),
          child: DfCard(
            padding: const EdgeInsets.all(DfSpacing.sm),
            onTap: onTap,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              leading,
              const SizedBox(width: DfSpacing.sm),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines)),
            ]),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        if (results.items.isNotEmpty)
          section('Items', [
            for (final item in results.items)
              card(
                onTap: () => context.push('/items/${item.id}'),
                leading: Container(
                  width: 3,
                  height: 32,
                  decoration: BoxDecoration(
                    color: DfColors.token(item.groupColor),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                lines: [
                  HighlightedText(item.highlight, style: text.bodyMedium, maxLines: 2),
                  if (item.cellSnippet != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: HighlightedText(
                        item.cellSnippet!,
                        prefix: item.cellTitle == null ? null : '${item.cellTitle}: ',
                        style: text.bodySmall,
                        maxLines: 2,
                      ),
                    ),
                  Text(
                    [item.boardName, item.groupTitle, if (item.archived) 'Archived'].join(' · '),
                    style: text.labelSmall,
                  ),
                ],
              ),
          ]),
        if (results.boards.isNotEmpty)
          section('Boards', [
            for (final board in results.boards)
              card(
                onTap: () => context.push('/boards/${board.id}'),
                leading: const DfBoardGlyph(size: 32),
                lines: [
                  HighlightedText(board.highlight, style: text.titleMedium),
                  if (board.snippet != null) HighlightedText(board.snippet!, style: text.bodySmall, maxLines: 2),
                  Text(
                    [if (board.workspaceName.isNotEmpty) board.workspaceName, if (board.archived) 'Archived'].join(' · '),
                    style: text.labelSmall,
                  ),
                ],
              ),
          ]),
        if (results.updates.isNotEmpty)
          section('Updates', [
            for (final update in results.updates)
              card(
                onTap: () => context.push(
                  update.itemId != null ? '/items/${update.itemId}' : '/boards/${update.boardId}/discussion',
                ),
                leading: const Icon(Icons.chat_bubble_outline_rounded, size: 20, color: DfColors.textTertiary),
                lines: [
                  HighlightedText(update.snippet, style: text.bodyMedium, maxLines: 3),
                  Text(
                    [if (update.authorName != null) update.authorName!, update.itemName ?? update.boardName].join(' · '),
                    style: text.labelSmall,
                  ),
                ],
              ),
          ]),
        if (results.files.isNotEmpty)
          section('Files', [
            for (final file in results.files)
              card(
                onTap: () => context.push(file.itemId != null ? '/items/${file.itemId}' : '/boards/${file.boardId}'),
                leading: const Icon(Icons.insert_drive_file_outlined, size: 20, color: DfColors.textTertiary),
                lines: [
                  HighlightedText(file.highlight, style: text.bodyMedium),
                  Text(
                    file.itemName == null ? file.boardName : '${file.itemName} · ${file.boardName}',
                    style: text.labelSmall,
                  ),
                ],
              ),
          ]),
        if (results.people.isNotEmpty)
          section('People', [
            for (final person in results.people)
              card(
                onTap: null,
                leading: DfAvatar(name: person.fullName, seed: person.userId, imageUrl: person.avatarUrl, size: 32),
                lines: [
                  HighlightedText(person.highlight, style: text.bodyMedium),
                  Text(person.email, style: text.labelSmall),
                ],
              ),
          ]),
      ],
    );
  }
}

/// [highlight]'s text with the matched spans emphasised.
class HighlightedText extends StatelessWidget {
  const HighlightedText(this.highlight, {super.key, this.style, this.maxLines = 1, this.prefix});

  final Highlight highlight;
  final TextStyle? style;
  final int maxLines;

  /// Plain text shown before the highlighted text (e.g. the cell's column).
  final String? prefix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final match = (style ?? const TextStyle()).copyWith(
      fontWeight: FontWeight.w700,
      backgroundColor: scheme.primary.withValues(alpha: 0.14),
    );
    return Text.rich(
      TextSpan(style: style, children: [
        if (prefix != null) TextSpan(text: prefix, style: TextStyle(color: scheme.onSurfaceVariant)),
        for (final (segment, isMatch) in highlight.segments) TextSpan(text: segment, style: isMatch ? match : null),
      ]),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
