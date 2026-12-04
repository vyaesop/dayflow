import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/settings/org_settings.dart' show OrgFeature;
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_date_picker.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../../l10n/l10n.dart';
import '../item/file_versions_sheet.dart';
import '../item/item_repository.dart';
import 'column_types/column_type_definition.dart';
import 'column_types/column_type_registry.dart';
import 'column_types/money_types.dart' show canonicalMoney, currencySettingsOf, formatMoney;
import '../../l10n/terminology.dart';
import 'view_engine.dart' show formatNumberCell, l10nOrEnglish;
import '../workflows/workflow_models.dart';

export 'column_types/column_type_definition.dart' show CellChipRequest, CellEditRequest;

/// Result of an editor: the new cell value, or null to clear the cell.
typedef CellValue = Map<String, dynamic>?;

/// `refresh` asks the caller to re-read the item/board because the server
/// changed the cell itself (Files column uploads/removals).
typedef CellEditResult = ({bool changed, CellValue value, bool refresh});

const CellEditResult _dismissed = (changed: false, value: null, refresh: false);

CellEditResult _set(CellValue value) => (changed: true, value: value, refresh: false);

// ---------------------------------------------------------------- validators

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
final _phonePattern = RegExp(r'^[+()\-\s\d]{3,32}$');

/// Null when [raw] is empty (clear) or a plausible address ≤254 chars.
/// Messages come from [l10n] (English when omitted).
String? validateEmail(String raw, {AppLocalizations? l10n}) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final t = l10nOrEnglish(l10n);
  if (value.length > 254) return t.cellEmailTooLong;
  return _emailPattern.hasMatch(value) ? null : t.cellEmailInvalid;
}

/// Null when [raw] is empty (clear) or matches the contract's phone shape.
/// Messages come from [l10n] (English when omitted).
String? validatePhone(String raw, {AppLocalizations? l10n}) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final t = l10nOrEnglish(l10n);
  if (!_phonePattern.hasMatch(value)) return t.cellPhoneInvalid;
  return RegExp(r'\d').hasMatch(value) ? null : t.cellPhoneInvalid;
}

/// "Jan 3 – Mar 9" ("Tir 25 – Megabit 30" in the Ethiopian calendar); falls
/// back to the raw strings when they do not parse. [locale] (e.g.
/// `context.localeTag`) localizes the month names; [prefs] defaults to
/// [CalendarPrefs.current].
String formatTimelineLabel(String from, String to, {String? locale, CalendarPrefs? prefs}) {
  final a = DateTime.tryParse(from);
  final b = DateTime.tryParse(to);
  if (a == null || b == null) return '$from – $to';
  return '${formatCompactDay(a, locale: locale, prefs: prefs)} – ${formatCompactDay(b, locale: locale, prefs: prefs)}';
}

/// "★★★☆☆" — [rating] filled stars out of [max].
String ratingLabel(int rating, int max) {
  final total = max.clamp(1, 10);
  final filled = rating.clamp(0, total);
  return '${'★' * filled}${'☆' * (total - filled)}';
}

// ------------------------------------------------------------------- editors

/// Opens the right editor for [column] and returns the chosen value.
/// Returns `(changed: false, value: null, refresh: false)` when the user
/// dismisses without choosing.
///
/// The editor itself comes from the column type's [ColumnTypeDefinition.edit]
/// (see `column_types/`).
Future<CellEditResult> editCell({
  required BuildContext context,
  required BoardColumn column,
  required BoardItem item,
  required List<BoardMember> members,
  String? meUserId,
  ItemRepository? files,
  List<BoardColumn> boardColumns = const [],
}) async {
  final current = item.values[column.id] as Map<String, dynamic>?;
  final l10n = context.l10n;

  if (column.isReadOnly) {
    showDfToast(context, l10n.cellReadOnly(column.title), icon: Icons.info_outline_rounded);
    return _dismissed;
  }

  return ColumnTypes.of(column.type).edit(CellEditRequest(
    context: context,
    column: column,
    item: item,
    current: current,
    members: members,
    meUserId: meUserId,
    files: files,
    boardColumns: boardColumns,
  ));
}

// The per-type editors below are wired to their column types in
// `column_types/`. They live here because they share this file's sheets.

/// Fallback editor: the type has no editor on mobile.
Future<CellEditResult> editUnsupportedCell(CellEditRequest r) async {
  showDfToast(r.context, r.context.l10n.cellNotEditable(r.column.title), icon: Icons.info_outline_rounded);
  return _dismissed;
}

Future<CellEditResult> editStatusCell(CellEditRequest r) async {
  final column = r.column;
  // With a status workflow, offer only the labels the server allows next
  // (placeholder ids such as `__pending__` have no server item yet).
  final loader = itemTransitionsLoader;
  final transitions = loader != null && !r.item.id.startsWith('__') && r.context.featureOn(OrgFeature.agile)
      ? loader(r.item.id, column.id).then<ItemTransitions?>((t) => t, onError: (Object _) => null)
      : null;
  final picked = await _showSheet<_Choice<String?>>(
    r.context,
    title: column.title,
    builder: (context) => _StatusPicker(
      column: column,
      current: r.current?['labelId'] as String?,
      transitions: transitions,
      boardColumns: r.boardColumns,
    ),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value == null ? null : {'labelId': picked.value});
}

/// A team a People cell can be assigned to.
typedef PeopleTeam = ({String id, String name, String? color});

/// Loads the account's teams for the People editor (`GET /teams`); set in
/// `main.dart`, replaced in tests. Null offers people only.
Future<List<PeopleTeam>> Function()? peopleTeamsLoader;

/// Teams seen by the People editor, by id — lets chips name and colour them.
final Map<String, PeopleTeam> knownPeopleTeams = {};

Future<CellEditResult> editPeopleCell(CellEditRequest r) async {
  final currentIds = asStringList(r.current?['userIds']);
  final currentTeams = asStringList(r.current?['teamIds']);
  final loader = peopleTeamsLoader;
  final teams = loader == null
      ? Future.value(const <PeopleTeam>[])
      : loader().then((list) {
          for (final t in list) {
            knownPeopleTeams[t.id] = t;
          }
          return list;
        }, onError: (Object _) => const <PeopleTeam>[]);
  final picked = await _showSheet<_Choice<({List<String> userIds, List<String> teamIds})>>(
    r.context,
    title: r.column.title,
    builder: (context) => _PeoplePicker(members: r.members, selected: currentIds, teams: teams, selectedTeams: currentTeams),
  );
  if (picked == null) return _dismissed;
  final value = picked.value;
  // Always send the full value: writing only `userIds` would drop the teams.
  if (value.userIds.isEmpty && value.teamIds.isEmpty) return _set(null);
  return _set({'userIds': value.userIds, if (value.teamIds.isNotEmpty) 'teamIds': value.teamIds});
}

Future<CellEditResult> editDateCell(CellEditRequest r) async {
  final context = r.context;
  final current = r.current;
  final l10n = context.l10n;
  final existing = current?['date'] as String?;
  final existingTime = current?['time'] as String?;
  final initial = existing != null ? DateTime.tryParse(existing) : null;
  final picked = await showDfDatePicker(
    context: context,
    initialDate: initial ?? DateTime.now(),
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
    helpText: l10n.cellSelectDate(r.column.title.toLowerCase()),
  );
  if (picked == null || !context.mounted) return _dismissed;
  final date = DateFormat('yyyy-MM-dd').format(picked);
  // Optional time step. Swiping the sheet away keeps the date just picked
  // (and any time it already had) so the quick path stays one tap.
  final timeChoice = await _showSheet<_Choice<String?>>(
    context,
    title: DfFormat.date(context, picked),
    builder: (context) => _DateTimeStep(initialTime: existingTime),
  );
  final time = timeChoice == null ? existingTime : timeChoice.value;
  return _set({'date': date, 'time': ?time});
}

Future<CellEditResult> editCheckboxCell(CellEditRequest r) async {
  final checked = r.current?['checked'] == true;
  return _set(checked ? null : {'checked': true});
}

Future<CellEditResult> editTextCell(CellEditRequest r) async {
  final value = await promptForText(
    r.context,
    title: r.column.title,
    initial: r.current?['text'] as String? ?? '',
  );
  if (value == null) return _dismissed;
  return _set(value.isEmpty ? null : {'text': value});
}

Future<CellEditResult> editLongTextCell(CellEditRequest r) async {
  final picked = await _showSheet<_Choice<String>>(
    r.context,
    title: r.column.title,
    builder: (context) => _LongTextEditor(initial: r.current?['text'] as String? ?? ''),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value.isEmpty ? null : {'text': picked.value});
}

Future<CellEditResult> editNumberCell(CellEditRequest r) async {
  final l10n = r.context.l10n;
  final value = await promptForText(
    r.context,
    title: r.column.title,
    initial: r.current?['number']?.toString() ?? '',
    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
    validator: (raw) => raw.isEmpty || double.tryParse(raw) != null ? null : l10n.cellEnterNumber,
  );
  if (value == null) return _dismissed;
  if (value.isEmpty) return _set(null);
  return _set({'number': double.parse(value)});
}

Future<CellEditResult> editLinkCell(CellEditRequest r) async {
  final l10n = r.context.l10n;
  final value = await promptForText(
    r.context,
    title: r.column.title,
    initial: r.current?['url'] as String? ?? '',
    hint: 'https://example.com',
    keyboardType: TextInputType.url,
    validator: (raw) {
      if (raw.isEmpty) return null;
      final uri = Uri.tryParse(raw);
      return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty
          ? null
          : l10n.cellLinkInvalid;
    },
  );
  if (value == null) return _dismissed;
  return _set(value.isEmpty ? null : {'url': value});
}

Future<CellEditResult> editEmailCell(CellEditRequest r) async {
  final l10n = r.context.l10n;
  final current = r.current;
  final value = await promptForText(
    r.context,
    title: r.column.title,
    initial: current?['email'] as String? ?? '',
    hint: 'name@example.com',
    keyboardType: TextInputType.emailAddress,
    validator: (raw) => validateEmail(raw, l10n: l10n),
  );
  if (value == null) return _dismissed;
  if (value.isEmpty) return _set(null);
  final label = current?['label'] as String?;
  return _set({'email': value, if (label != null && label.isNotEmpty) 'label': label});
}

Future<CellEditResult> editPhoneCell(CellEditRequest r) async {
  final picked = await _showSheet<_Choice<Map<String, dynamic>?>>(
    r.context,
    title: r.column.title,
    builder: (context) => _PhoneEditor(
      initialPhone: r.current?['phone'] as String? ?? '',
      initialCountryCode: r.current?['countryCode'] as String? ?? '',
    ),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value);
}

Future<CellEditResult> editLocationCell(CellEditRequest r) async {
  final value = await promptForText(
    r.context,
    title: r.column.title,
    initial: r.current?['address'] as String? ?? '',
    hint: r.context.l10n.cellLocationHint,
  );
  if (value == null) return _dismissed;
  return _set(value.isEmpty ? null : {'address': value});
}

/// Tags (multi-select) and dropdown (single-select) options.
Future<CellEditResult> editOptionsCell(CellEditRequest r) async {
  final context = r.context;
  final column = r.column;
  final options = column.options;
  if (options.isEmpty) {
    showDfToast(context, context.l10n.cellAddOptionsFirst, icon: Icons.info_outline_rounded);
    return _dismissed;
  }
  final currentIds = ((r.current?['optionIds'] as List<dynamic>?) ?? const []).cast<String>();
  final picked = await _showSheet<_Choice<List<String>>>(
    context,
    title: column.title,
    builder: (context) => _OptionPicker(
      options: options,
      selected: currentIds,
      multiSelect: column.type == 'tags',
    ),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value.isEmpty ? null : {'optionIds': picked.value});
}

Future<CellEditResult> editRatingCell(CellEditRequest r) async {
  final picked = await _showSheet<_Choice<int?>>(
    r.context,
    title: r.column.title,
    builder: (context) => _RatingPicker(
      max: r.column.ratingMax,
      current: (r.current?['rating'] as num?)?.toInt() ?? 0,
    ),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value == null ? null : {'rating': picked.value});
}

Future<CellEditResult> editVoteCell(CellEditRequest r) async {
  final meUserId = r.meUserId;
  if (meUserId == null) {
    showDfToast(r.context, r.context.l10n.cellSignInToVote, icon: Icons.info_outline_rounded);
    return _dismissed;
  }
  final ids = ((r.current?['userIds'] as List<dynamic>?) ?? const []).cast<String>().toList();
  if (ids.contains(meUserId)) {
    ids.remove(meUserId);
  } else {
    ids.add(meUserId);
  }
  return _set(ids.isEmpty ? null : {'userIds': ids});
}

Future<CellEditResult> editTimelineCell(CellEditRequest r) async {
  final picked = await _showSheet<_Choice<Map<String, dynamic>?>>(
    r.context,
    title: r.column.title,
    builder: (context) => _TimelineEditor(
      initialFrom: r.current?['from'] as String?,
      initialTo: r.current?['to'] as String?,
    ),
  );
  if (picked == null) return _dismissed;
  return _set(picked.value);
}

Future<CellEditResult> editFilesCell(CellEditRequest r) async {
  final files = r.files;
  if (files == null) {
    showDfToast(r.context, r.context.l10n.cellOpenItemForFiles(r.context.term.item.one, r.context.term.item.oneCap), icon: Icons.info_outline_rounded);
    return _dismissed;
  }
  final session = _FilesSession(
    ids: ((r.current?['fileIds'] as List<dynamic>?) ?? const []).cast<String>().toSet(),
  );
  await _showSheet<void>(
    r.context,
    title: r.column.title,
    builder: (context) => _FilesEditor(column: r.column, item: r.item, files: files, session: session),
  );
  return (changed: false, value: null, refresh: session.dirty);
}

/// Wraps a chosen value so `null` stays distinguishable from "dismissed".
class _Choice<T> {
  const _Choice(this.value);
  final T value;
}

Future<T?> _showSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: DfSpacing.sm + MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: DfSpacing.sm),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: DfColors.borderStrong, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(title, style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          Flexible(child: builder(sheetContext)),
        ]),
      ),
    ),
  );
}

/// Single-field text prompt. Returns null when cancelled, the trimmed text
/// otherwise (possibly empty, which callers treat as "clear").
Future<String?> promptForText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  TextInputType? keyboardType,
  String? Function(String)? validator,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _TextPromptDialog(
      title: title,
      initial: initial,
      hint: hint,
      keyboardType: keyboardType,
      validator: validator,
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    this.hint,
    this.keyboardType,
    this.validator,
  });

  final String title;
  final String initial;
  final String? hint;
  final TextInputType? keyboardType;
  final String? Function(String)? validator;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  // Owned by the dialog so it outlives the route's exit animation (disposing
  // it when the future completes broke rebuilds during the fade-out).
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _controller.text.trim();
    final error = widget.validator?.call(raw);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, raw);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
      content: DfTextField(
        controller: _controller,
        hint: widget.hint,
        autofocus: true,
        keyboardType: widget.keyboardType,
        errorText: _error,
        textInputAction: TextInputAction.done,
        onChanged: (_) => _error == null ? null : setState(() => _error = null),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.commonCancel)),
        TextButton(onPressed: _submit, child: Text(context.l10n.commonSave)),
      ],
    );
  }
}

/// Save / Clear pair used at the bottom of value editor sheets.
class _SheetActions extends StatelessWidget {
  const _SheetActions({required this.onSave, required this.onClear});

  final VoidCallback onSave;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        DfButton(label: context.l10n.commonSave, onPressed: onSave),
        const SizedBox(height: DfSpacing.xxs),
        DfButton(label: context.l10n.commonClear, variant: DfButtonVariant.text, onPressed: onClear),
      ]),
    );
  }
}

class _StatusPicker extends StatelessWidget {
  const _StatusPicker({required this.column, required this.current, this.transitions, this.boardColumns = const []});

  final BoardColumn column;
  final String? current;

  /// The allowed next labels; null = no workflow lookup (every label).
  final Future<ItemTransitions?>? transitions;
  final List<BoardColumn> boardColumns;

  @override
  Widget build(BuildContext context) {
    final pending = transitions;
    if (pending == null) return _list(context, null);
    return FutureBuilder<ItemTransitions?>(
      future: pending,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(DfSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final t = snapshot.data;
        return _list(context, t != null && t.hasWorkflow ? t : null);
      },
    );
  }

  Widget _list(BuildContext context, ItemTransitions? workflow) {
    final l10n = context.l10n;
    final names = ApiErrorNames(columns: [...boardColumns, column]);
    String columnList(Object? ids) {
      final titles = [for (final id in (ids is List ? ids : const [])) names.column('$id') ?? l10n.errUnknownColumn];
      return titles.isEmpty ? l10n.errUnknownColumn : titles.join(', ');
    }

    final labels = workflow == null
        ? column.statusLabels
        : column.statusLabels
            .where((l) => l.id == current || workflow.allowedLabelIds.contains(l.id) || workflow.blocked.containsKey(l.id))
            .toList();
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
      children: [
        if (workflow != null)
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
            child: Row(children: [
              const Icon(Icons.account_tree_outlined, size: 16, color: DfColors.textSecondary),
              const SizedBox(width: DfSpacing.xxs),
              Expanded(child: Text(l10n.workflowPickerHint, style: Theme.of(context).textTheme.labelSmall)),
            ]),
          ),
        if (workflow != null && labels.every((l) => l.id == current))
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
            child: Text(l10n.workflowPickerNoMoves, style: Theme.of(context).textTheme.bodySmall),
          ),
        for (final label in labels)
          if (workflow != null && label.id != current && !workflow.allowedLabelIds.contains(label.id))
            Padding(
              key: ValueKey('status-blocked-${label.id}'),
              padding: const EdgeInsets.only(bottom: DfSpacing.xs),
              child: Opacity(
                opacity: 0.5,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  DfStatusPill(label: label.label, colorToken: label.color, height: 40),
                  const SizedBox(height: 2),
                  Text(
                    [
                      for (final f in workflow.blocked[label.id] ?? const <Map<String, dynamic>>[])
                        workflowFailureText(l10n, f, columnList),
                    ].join(' '),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ]),
              ),
            )
          else
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
            child: InkWell(
              borderRadius: BorderRadius.circular(DfRadius.sm),
              onTap: () => Navigator.pop(context, _Choice<String?>(label.id)),
              child: Row(children: [
                Expanded(child: DfStatusPill(label: label.label, colorToken: label.color, height: 40)),
                if (label.id == current)
                  const Padding(
                    padding: EdgeInsets.only(left: DfSpacing.xs),
                    child: Icon(Icons.check_rounded, color: DfColors.primary),
                  ),
              ]),
            ),
          ),
        if (workflow == null || workflow.canClear) ...[
          const Divider(height: DfSpacing.lg),
          DfButton(
            label: context.l10n.commonClear,
            variant: DfButtonVariant.text,
            onPressed: () => Navigator.pop(context, const _Choice<String?>(null)),
          ),
        ],
      ],
    );
  }
}

class _PeoplePicker extends StatefulWidget {
  const _PeoplePicker({
    required this.members,
    required this.selected,
    required this.teams,
    this.selectedTeams = const [],
  });

  final List<BoardMember> members;
  final List<String> selected;
  final Future<List<PeopleTeam>> teams;
  final List<String> selectedTeams;

  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  late final Set<String> _selected = {...widget.selected};
  late final Set<String> _selectedTeams = {...widget.selectedTeams};
  List<PeopleTeam> _teams = const [];

  @override
  void initState() {
    super.initState();
    widget.teams.then((teams) {
      if (mounted) setState(() => _teams = teams);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labelStyle = Theme.of(context).textTheme.labelMedium;
    // Teams already in the cell stay visible even when the list cannot load.
    final teams = [
      ..._teams,
      for (final id in widget.selectedTeams)
        if (!_teams.any((t) => t.id == id)) knownPeopleTeams[id] ?? (id: id, name: l10n.permTeams, color: null),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (teams.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
                child: Text(l10n.permTeams, style: labelStyle),
              ),
              for (final team in teams)
                CheckboxListTile(
                  key: ValueKey('people-team-${team.id}'),
                  value: _selectedTeams.contains(team.id),
                  onChanged: (checked) => setState(() {
                    checked == true ? _selectedTeams.add(team.id) : _selectedTeams.remove(team.id);
                  }),
                  title: Text(team.name),
                  secondary: _TeamGlyph(color: team.color),
                  controlAffinity: ListTileControlAffinity.trailing,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
                child: Text(l10n.permPeople, style: labelStyle),
              ),
            ],
            if (widget.members.isEmpty)
              Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(context.l10n.cellNoBoardMembers(context.term.board.one, context.term.board.oneCap)),
              ),
            for (final member in widget.members)
              CheckboxListTile(
                value: _selected.contains(member.userId),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selected.add(member.userId);
                  } else {
                    _selected.remove(member.userId);
                  }
                }),
                title: Text(member.fullName),
                secondary: DfAvatar(name: member.fullName, seed: member.userId, imageUrl: member.avatarUrl),
                controlAffinity: ListTileControlAffinity.trailing,
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
        child: DfButton(
          label: context.l10n.commonDone,
          onPressed: () => Navigator.pop(
            context,
            _Choice<({List<String> userIds, List<String> teamIds})>(
              (userIds: _selected.toList(), teamIds: _selectedTeams.toList()),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// A team's glyph in its colour (People editor and chips).
class _TeamGlyph extends StatelessWidget {
  const _TeamGlyph({super.key, this.color, this.size = 32});

  final String? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = DfColors.token(color ?? 'indigo');
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(Icons.groups_2_rounded, size: size * 0.6, color: tone),
    );
  }
}

class _OptionPicker extends StatefulWidget {
  const _OptionPicker({required this.options, required this.selected, required this.multiSelect});

  final List<Map<String, dynamic>> options;
  final List<String> selected;
  final bool multiSelect;

  @override
  State<_OptionPicker> createState() => _OptionPickerState();
}

class _OptionPickerState extends State<_OptionPicker> {
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final option in widget.options)
              ListTile(
                title: Text(option['label'] as String? ?? ''),
                leading: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: DfColors.token(option['color'] as String? ?? 'grey'),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                trailing: _selected.contains(option['id'])
                    ? const Icon(Icons.check_rounded, color: DfColors.primary)
                    : null,
                onTap: () {
                  final id = option['id'] as String;
                  if (widget.multiSelect) {
                    setState(() => _selected.contains(id) ? _selected.remove(id) : _selected.add(id));
                  } else {
                    Navigator.pop(context, _Choice<List<String>>(_selected.contains(id) ? [] : [id]));
                  }
                },
              ),
          ],
        ),
      ),
      if (widget.multiSelect)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
          child: DfButton(
            label: context.l10n.commonDone,
            onPressed: () => Navigator.pop(context, _Choice<List<String>>(_selected.toList())),
          ),
        ),
    ]);
  }
}

/// Second step of the date editor: optionally attach an `HH:mm` time.
class _DateTimeStep extends StatefulWidget {
  const _DateTimeStep({required this.initialTime});

  final String? initialTime;

  @override
  State<_DateTimeStep> createState() => _DateTimeStepState();
}

class _DateTimeStepState extends State<_DateTimeStep> {
  late String? _time = widget.initialTime;

  Future<void> _pickTime() async {
    final parts = _time?.split(':');
    final initial = parts != null && parts.length == 2
        ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 9, minute: int.tryParse(parts[1]) ?? 0)
        : const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() => _time = _formatTime(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(
        leading: const Icon(Icons.schedule_rounded, color: DfColors.textSecondary),
        title: Text(_time == null ? l10n.cellAddTime : l10n.cellTimeValue(_time!)),
        subtitle: _time == null ? Text(l10n.cellOptional) : null,
        trailing: _time == null
            ? const Icon(Icons.chevron_right_rounded, color: DfColors.textTertiary)
            : IconButton(
                tooltip: l10n.cellRemoveTime,
                icon: const Icon(Icons.close_rounded, size: 18, color: DfColors.textTertiary),
                onPressed: () => setState(() => _time = null),
              ),
        onTap: _pickTime,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
        child: DfButton(label: l10n.commonSave, onPressed: () => Navigator.pop(context, _Choice<String?>(_time))),
      ),
    ]);
  }
}

String _formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _LongTextEditor extends StatefulWidget {
  const _LongTextEditor({required this.initial});

  final String initial;

  @override
  State<_LongTextEditor> createState() => _LongTextEditorState();
}

class _LongTextEditorState extends State<_LongTextEditor> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    if (text.length > 20000) {
      setState(() => _error = context.l10n.cellLongTextTooLong(20000));
      return;
    }
    Navigator.pop(context, _Choice<String>(text));
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        // DfTextField is single-line; the theme's InputDecoration keeps the look.
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: 6,
          maxLines: 12,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: context.l10n.cellLongTextHint,
            errorText: _error,
            alignLabelWithHint: true,
          ),
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
        ),
      ),
      const SizedBox(height: DfSpacing.sm),
      _SheetActions(
        onSave: _save,
        onClear: () => Navigator.pop(context, const _Choice<String>('')),
      ),
    ]);
  }
}

class _PhoneEditor extends StatefulWidget {
  const _PhoneEditor({required this.initialPhone, required this.initialCountryCode});

  final String initialPhone;
  final String initialCountryCode;

  @override
  State<_PhoneEditor> createState() => _PhoneEditorState();
}

class _PhoneEditorState extends State<_PhoneEditor> {
  late final TextEditingController _phone = TextEditingController(text: widget.initialPhone);
  late final TextEditingController _country = TextEditingController(text: widget.initialCountryCode);
  String? _phoneError;
  String? _countryError;

  @override
  void dispose() {
    _phone.dispose();
    _country.dispose();
    super.dispose();
  }

  void _save() {
    final phone = _phone.text.trim();
    final country = _country.text.trim().toUpperCase();
    final l10n = context.l10n;
    final phoneError = validatePhone(phone, l10n: l10n);
    final countryError =
        country.isEmpty || RegExp(r'^[A-Z]{2}$').hasMatch(country) ? null : l10n.cellCountryCodeInvalid;
    if (phoneError != null || countryError != null) {
      setState(() {
        _phoneError = phoneError;
        _countryError = countryError;
      });
      return;
    }
    if (phone.isEmpty) {
      Navigator.pop(context, const _Choice<Map<String, dynamic>?>(null));
      return;
    }
    Navigator.pop(context, _Choice<Map<String, dynamic>?>({'phone': phone, if (country.isNotEmpty) 'countryCode': country}));
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 92,
            child: DfTextField(
              controller: _country,
              label: context.l10n.cellCountry,
              hint: 'US',
              errorText: _countryError,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _countryError == null ? null : setState(() => _countryError = null),
            ),
          ),
          const SizedBox(width: DfSpacing.xs),
          Expanded(
            child: DfTextField(
              controller: _phone,
              label: context.l10n.cellPhone,
              hint: '+1 555 010 2030',
              autofocus: true,
              keyboardType: TextInputType.phone,
              errorText: _phoneError,
              textInputAction: TextInputAction.done,
              onChanged: (_) => _phoneError == null ? null : setState(() => _phoneError = null),
              onSubmitted: (_) => _save(),
            ),
          ),
        ]),
      ),
      const SizedBox(height: DfSpacing.sm),
      _SheetActions(
        onSave: _save,
        onClear: () => Navigator.pop(context, const _Choice<Map<String, dynamic>?>(null)),
      ),
    ]);
  }
}

class _RatingPicker extends StatefulWidget {
  const _RatingPicker({required this.max, required this.current});

  final int max;
  final int current;

  @override
  State<_RatingPicker> createState() => _RatingPickerState();
}

class _RatingPickerState extends State<_RatingPicker> {
  @override
  Widget build(BuildContext context) {
    final size = widget.max > 7 ? 30.0 : 36.0;
    final l10n = context.l10n;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
        child: Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (var i = 1; i <= widget.max; i++)
              IconButton(
                tooltip: l10n.cellRatingOf(i, widget.max),
                iconSize: size,
                icon: Icon(
                  i <= widget.current ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: i <= widget.current ? DfColors.accentAmber : DfColors.textTertiary,
                ),
                // Tapping the current value again clears the rating.
                onPressed: () => Navigator.pop(context, _Choice<int?>(i == widget.current ? null : i)),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(DfSpacing.xs),
        child: Text(
          widget.current == 0 ? l10n.cellRatingHint : l10n.cellRatingCurrent(widget.current, widget.max),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      DfButton(
        label: l10n.commonClear,
        variant: DfButtonVariant.text,
        onPressed: () => Navigator.pop(context, const _Choice<int?>(null)),
      ),
    ]);
  }
}

class _TimelineEditor extends StatefulWidget {
  const _TimelineEditor({required this.initialFrom, required this.initialTo});

  final String? initialFrom;
  final String? initialTo;

  @override
  State<_TimelineEditor> createState() => _TimelineEditorState();
}

class _TimelineEditorState extends State<_TimelineEditor> {
  late DateTime? _from = widget.initialFrom != null ? DateTime.tryParse(widget.initialFrom!) : null;
  late DateTime? _to = widget.initialTo != null ? DateTime.tryParse(widget.initialTo!) : null;
  String? _error;

  Future<void> _pick({required bool start}) async {
    final picked = await showDfDatePicker(
      context: context,
      initialDate: (start ? _from : (_to ?? _from)) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: start ? context.l10n.cellTimelineSelectStart : context.l10n.cellTimelineSelectEnd,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _error = null;
      if (start) {
        _from = picked;
        // End defaults to Start (and follows it when it would fall before).
        if (_to == null || _to!.isBefore(picked)) _to = picked;
      } else {
        _to = picked;
      }
    });
  }

  void _save() {
    final from = _from;
    final to = _to ?? from;
    if (from == null || to == null) {
      setState(() => _error = context.l10n.cellTimelinePickStart);
      return;
    }
    if (to.isBefore(from)) {
      setState(() => _error = context.l10n.cellTimelineEndBeforeStart);
      return;
    }
    final f = DateFormat('yyyy-MM-dd');
    Navigator.pop(context, _Choice<Map<String, dynamic>?>({'from': f.format(from), 'to': f.format(to)}));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    Widget row(String label, DateTime? value, bool start) => ListTile(
          leading: Icon(start ? Icons.play_arrow_rounded : Icons.stop_rounded, color: DfColors.textSecondary),
          title: Text(label),
          trailing: Text(
            value == null ? l10n.cellPickDate : DfFormat.date(context, value),
            style: text.bodyMedium?.copyWith(color: value == null ? DfColors.textTertiary : DfColors.primary),
          ),
          onTap: () => _pick(start: start),
        );

    return Column(mainAxisSize: MainAxisSize.min, children: [
      row(l10n.cellTimelineStart, _from, true),
      row(l10n.cellTimelineEnd, _to ?? _from, false),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xxs),
          child: Text(_error!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
        ),
      const SizedBox(height: DfSpacing.xs),
      _SheetActions(
        onSave: _save,
        onClear: () => Navigator.pop(context, const _Choice<Map<String, dynamic>?>(null)),
      ),
    ]);
  }
}

/// Mutable state shared between the Files sheet and its caller, so a swipe
/// dismissal still reports whether the server-side cell changed.
class _FilesSession {
  _FilesSession({required this.ids});

  final Set<String> ids;
  bool dirty = false;
}

class _FilesEditor extends StatefulWidget {
  const _FilesEditor({required this.column, required this.item, required this.files, required this.session});

  final BoardColumn column;
  final BoardItem item;
  final ItemRepository files;
  final _FilesSession session;

  @override
  State<_FilesEditor> createState() => _FilesEditorState();
}

class _FilesEditorState extends State<_FilesEditor> {
  List<AppFile>? _all;
  String? _loadError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.files.filesForItem(widget.item.id);
      if (mounted) setState(() => _all = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  List<AppFile> get _visible => (_all ?? const []).where((f) => widget.session.ids.contains(f.id)).toList();

  Future<void> _add() async {
    final picked = await FilePicker.platform.pickFiles(withData: true);
    final file = picked?.files.firstOrNull;
    if (file == null || file.bytes == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final uploaded = await widget.files.uploadFile(
        bytes: file.bytes!,
        filename: file.name,
        itemId: widget.item.id,
        columnId: widget.column.id,
      );
      widget.session.dirty = true;
      widget.session.ids.add(uploaded.id);
      if (mounted) setState(() => _all = [...?_all, uploaded]);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(AppFile file) async {
    setState(() => _busy = true);
    try {
      await widget.files.deleteFile(file.id);
      widget.session.dirty = true;
      widget.session.ids.remove(file.id);
      if (mounted) setState(() => _all = _all?.where((f) => f.id != file.id).toList());
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final files = _visible;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (_loadError != null)
              Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(_loadError!, style: text.bodySmall?.copyWith(color: DfColors.danger)),
              )
            else if (_all == null)
              const Padding(
                padding: EdgeInsets.all(DfSpacing.lg),
                child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
              )
            else if (files.isEmpty)
              Padding(
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Text(context.l10n.cellNoFiles, style: text.bodySmall),
              ),
            for (final file in files)
              ListTile(
                leading: _FileThumb(file: file),
                title: Row(children: [
                  Flexible(child: Text(file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (file.lock != null) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.lock_rounded, size: 14, color: DfColors.accentAmber),
                  ],
                  const SizedBox(width: DfSpacing.xs),
                  FileVersionBadge(number: file.versionNumber),
                ]),
                subtitle: Text(file.sizeLabel),
                onTap: () => showFileVersionsSheet(
                  context,
                  file: file,
                  repository: widget.files,
                  canEdit: true,
                  onChanged: () {
                    widget.session.dirty = true;
                    _load();
                  },
                ),
                trailing: IconButton(
                  tooltip: context.l10n.commonRemove,
                  icon: const Icon(Icons.close_rounded, size: 18, color: DfColors.textTertiary),
                  onPressed: _busy ? null : () => _remove(file),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
        child: DfButton(
          label: context.l10n.cellAddFile,
          variant: DfButtonVariant.tonal,
          icon: const Icon(Icons.attach_file_rounded, size: 20),
          loading: _busy,
          onPressed: _all == null ? null : _add,
        ),
      ),
    ]);
  }
}

class _FileThumb extends StatelessWidget {
  const _FileThumb({required this.file});

  final AppFile file;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final url = resolveMediaUrl(file.url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(DfRadius.sm),
      child: Container(
        width: 40,
        height: 40,
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        alignment: Alignment.center,
        child: file.isImage && url != null
            ? Image.network(
                url,
                fit: BoxFit.cover,
                width: 40,
                height: 40,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined, size: 20, color: DfColors.textTertiary),
              )
            : const Icon(Icons.insert_drive_file_outlined, size: 20, color: DfColors.textSecondary),
      ),
    );
  }
}

// --------------------------------------------------------------------- chips

/// Renders a cell's current value as a compact chip. Returns null when unset.
///
/// [autoNumber] is the item's 1-based index in the current board order, used
/// by `auto_number` columns; when omitted that chip renders nothing.
///
/// The chip itself comes from the column type's [ColumnTypeDefinition.chip]
/// (see `column_types/`).
Widget? cellChip(
  BuildContext context,
  BoardColumn column,
  BoardItem item,
  List<BoardMember> members, {
  int? autoNumber,
}) {
  final value = item.values[column.id] as Map<String, dynamic>?;
  return ColumnTypes.of(column.type).chip(CellChipRequest(
    context: context,
    column: column,
    item: item,
    value: value,
    members: members,
    autoNumber: autoNumber,
  ));
}

// The per-type chips below are wired to their column types in
// `column_types/`.

Widget? statusCellChip(CellChipRequest r) {
  final label = r.column.statusLabels.where((l) => l.id == r.value?['labelId']).firstOrNull;
  if (label == null) return null;
  return DfStatusPill(label: label.label, colorToken: label.color, height: 24);
}

Widget? peopleCellChip(CellChipRequest r) {
  final members = r.members;
  final ids = asStringList(r.value?['userIds']);
  final teamIds = asStringList(r.value?['teamIds']);
  if (ids.isEmpty && teamIds.isEmpty) return null;
  return Row(mainAxisSize: MainAxisSize.min, children: [
    for (final id in teamIds.take(2))
      Padding(
        padding: const EdgeInsets.only(right: 2),
        child: Tooltip(
          message: knownPeopleTeams[id]?.name ?? '',
          child: _TeamGlyph(key: ValueKey('people-chip-team-$id'), color: knownPeopleTeams[id]?.color, size: 22),
        ),
      ),
    for (final id in ids.take(3))
      Padding(
        padding: const EdgeInsets.only(right: 2),
        child: DfAvatar(
          name: members.where((m) => m.userId == id).firstOrNull?.fullName ?? '?',
          seed: id,
          imageUrl: members.where((m) => m.userId == id).firstOrNull?.avatarUrl,
          size: 22,
        ),
      ),
    if (ids.length > 3)
      Text('+${ids.length - 3}', style: Theme.of(r.context).textTheme.labelSmall),
  ]);
}

Widget? dateCellChip(CellChipRequest r) {
  final raw = r.value?['date'] as String?;
  final date = raw != null ? DateTime.tryParse(raw) : null;
  if (date == null) return null;
  final time = r.value?['time'] as String?;
  final day = DfFormat.shortDate(r.context, date);
  return _MetaChip(
    icon: Icons.event_rounded,
    label: time == null ? day : '$day $time',
  );
}

Widget? timelineCellChip(CellChipRequest r) {
  final from = r.value?['from'] as String?;
  final to = r.value?['to'] as String?;
  if (from == null || to == null) return null;
  if (DateTime.tryParse(from) == null || DateTime.tryParse(to) == null) return null;
  return _MetaChip(
    icon: Icons.date_range_rounded,
    label: formatTimelineLabel(from, to, locale: r.context.localeTag, prefs: CalendarPrefs.of(r.context)),
  );
}

Widget? checkboxCellChip(CellChipRequest r) {
  if (r.value?['checked'] != true) return null;
  return _MetaChip(icon: Icons.check_box_rounded, label: r.context.l10n.cellChecked);
}

Widget? textCellChip(CellChipRequest r) {
  final text = r.value?['text'] as String?;
  if (text == null || text.isEmpty) return null;
  return _MetaChip(icon: Icons.notes_rounded, label: text);
}

Widget? longTextCellChip(CellChipRequest r) {
  final text = (r.value?['text'] as String?)?.trim();
  if (text == null || text.isEmpty) return null;
  final firstLine = text.split(RegExp(r'\r?\n')).firstWhere((l) => l.trim().isNotEmpty, orElse: () => text);
  return _MetaChip(icon: Icons.subject_rounded, label: firstLine.trim());
}

Widget? numberCellChip(CellChipRequest r) {
  final number = r.value?['number'];
  if (number is! num) return null;
  return _MetaChip(
    icon: Icons.numbers_rounded,
    label: formatNumberCell(r.column, number, locale: r.context.localeTag),
  );
}

Widget? currencyCellChip(CellChipRequest r) {
  final amount = r.value?['amount'];
  if (amount is! String) return null;
  final s = currencySettingsOf(r.column);
  return _MetaChip(
    icon: Icons.payments_outlined,
    mono: true,
    label: formatMoney(
      amount,
      r.value?['currency'] as String? ?? s.currency,
      decimals: s.decimals,
      display: s.display,
      numberFormat: r.context.org.effective.numberFormat,
      locale: r.context.localeTag,
    ),
  );
}

/// Amount in the column's currency (or the cell's own), kept as an exact decimal string.
Future<CellEditResult> editCurrencyCell(CellEditRequest r) async {
  final l10n = r.context.l10n;
  final s = currencySettingsOf(r.column);
  final currency = r.current?['currency'] as String? ?? s.currency;
  final value = await promptForText(
    r.context,
    title: '${r.column.title} ($currency)',
    initial: r.current?['amount'] as String? ?? '',
    hint: '1250.50',
    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
    validator: (raw) => raw.trim().isEmpty || canonicalMoney(raw, s.decimals) != null ? null : l10n.currencyEnterAmount,
  );
  if (value == null) return _dismissed;
  if (value.trim().isEmpty) return _set(null);
  return _set({'amount': canonicalMoney(value, s.decimals), 'currency': currency});
}

Widget? linkCellChip(CellChipRequest r) {
  final url = r.value?['url'] as String?;
  if (url == null) return null;
  return _MetaChip(icon: Icons.link_rounded, label: r.value?['label'] as String? ?? Uri.parse(url).host);
}

Widget? emailCellChip(CellChipRequest r) {
  final email = r.value?['email'] as String?;
  if (email == null || email.isEmpty) return null;
  return _MetaChip(icon: Icons.mail_outline_rounded, label: email);
}

Widget? phoneCellChip(CellChipRequest r) {
  final phone = r.value?['phone'] as String?;
  if (phone == null || phone.isEmpty) return null;
  return _MetaChip(icon: Icons.phone_outlined, label: phone);
}

Widget? locationCellChip(CellChipRequest r) {
  final address = r.value?['address'] as String?;
  if (address == null) return null;
  return _MetaChip(icon: Icons.place_outlined, label: address);
}

/// Tags and dropdown: one pill per selected option.
Widget? optionsCellChip(CellChipRequest r) {
  final ids = ((r.value?['optionIds'] as List<dynamic>?) ?? const []).cast<String>();
  if (ids.isEmpty) return null;
  final options = r.column.options;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final id in ids)
        Padding(
          padding: const EdgeInsets.only(right: 3),
          child: DfStatusPill(
            label: options.where((o) => o['id'] == id).firstOrNull?['label'] as String? ?? id,
            colorToken: options.where((o) => o['id'] == id).firstOrNull?['color'] as String? ?? 'grey',
            height: 24,
          ),
        ),
    ],
  );
}

Widget? ratingCellChip(CellChipRequest r) {
  final rating = (r.value?['rating'] as num?)?.toInt();
  if (rating == null || rating <= 0) return null;
  return _MetaChip(label: ratingLabel(rating, r.column.ratingMax), tint: DfColors.accentAmber);
}

Widget? voteCellChip(CellChipRequest r) {
  final ids = ((r.value?['userIds'] as List<dynamic>?) ?? const []).cast<String>();
  if (ids.isEmpty) return null;
  return _MetaChip(icon: Icons.thumb_up_alt_outlined, label: DfFormat.number(r.context, ids.length));
}

Widget? filesCellChip(CellChipRequest r) {
  final ids = ((r.value?['fileIds'] as List<dynamic>?) ?? const []).cast<String>();
  if (ids.isEmpty) return null;
  return _MetaChip(icon: Icons.attach_file_rounded, label: r.context.l10n.cellFileCount(ids.length));
}

Widget? itemIdCellChip(CellChipRequest r) {
  if (r.item.serial <= 0) return null;
  return _MetaChip(icon: Icons.tag_rounded, label: '#${r.item.serial}', mono: true);
}

Widget? creationLogCellChip(CellChipRequest r) =>
    _logChip(r.context, r.item.createdAt, r.item.createdByUserId, r.members, Icons.add_circle_outline_rounded);

Widget? lastUpdatedCellChip(CellChipRequest r) =>
    _logChip(r.context, r.item.updatedAt, r.item.updatedByUserId, r.members, Icons.history_rounded);

Widget? autoNumberCellChip(CellChipRequest r) {
  final autoNumber = r.autoNumber;
  if (autoNumber == null) return null;
  return _MetaChip(icon: Icons.format_list_numbered_rounded, label: '$autoNumber', mono: true);
}

Widget? _logChip(BuildContext context, DateTime? at, String? userId, List<BoardMember> members, IconData icon) {
  if (at == null) return null;
  final name = members.where((m) => m.userId == userId).firstOrNull?.fullName ?? context.l10n.commonSomeone;
  return _MetaChip(icon: icon, label: '${DfFormat.shortDate(context, at.toLocal())} · $name');
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({this.icon, required this.label, this.mono = false, this.tint});

  final IconData? icon;
  final String label;

  /// Tabular figures for ids and counters.
  final bool mono;

  /// Overrides the label colour (e.g. amber stars).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = Theme.of(context).textTheme.labelSmall;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: DfColors.textSecondary),
          const SizedBox(width: 3),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: base?.copyWith(
              color: tint,
              fontFeatures: mono ? const [FontFeature.tabularFigures()] : null,
              letterSpacing: mono ? 0.2 : null,
            ),
          ),
        ),
      ]),
    );
  }
}
