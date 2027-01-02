/// Recipes as fill-in-the-blank sentences: the renderer, and the form that
/// turns a recipe into a rule.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import 'automation_logic.dart';
import 'automation_models.dart';
import 'automation_pickers.dart';
import 'recipe_templates.dart';

export 'recipe_templates.dart';

// ------------------------------------------------------------- the parser

/// One piece of a sentence: plain text, or the blank for [field].
typedef SentencePart = ({String? text, String? field});

final _token = RegExp(r'\{(\w+)\}');

/// Splits "When {status} changes to {label}" into text and blanks. Tokens
/// that are not fields of the recipe stay as text.
List<SentencePart> parseSentence(String template, {Set<String>? fields}) {
  final parts = <SentencePart>[];
  var at = 0;
  for (final m in _token.allMatches(template)) {
    final key = m.group(1)!;
    if (fields != null && !fields.contains(key)) continue;
    if (m.start > at) parts.add((text: template.substring(at, m.start), field: null));
    parts.add((text: null, field: key));
    at = m.end;
  }
  if (at < template.length) parts.add((text: template.substring(at), field: null));
  return parts;
}

/// Field keys that appear as blanks in [template].
Set<String> sentenceFields(String template) => {for (final m in _token.allMatches(template)) m.group(1)!};

// ----------------------------------------------------------- the renderer

/// A recipe sentence whose blanks are chips. [valueLabel] gives a filled
/// blank's text (null = still empty → placeholder); [onTapField] opens its
/// picker (null = read-only preview).
class RecipeSentence extends StatelessWidget {
  const RecipeSentence({
    super.key,
    required this.recipe,
    required this.template,
    required this.valueLabel,
    this.onTapField,
    this.errors = const {},
    this.style,
  });

  final Recipe recipe;
  final String template;
  final String? Function(RecipeField field) valueLabel;
  final void Function(RecipeField field)? onTapField;
  final Map<String, String> errors;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final textStyle = style ?? Theme.of(context).textTheme.titleMedium;
    final parts = parseSentence(template, fields: {for (final f in recipe.fields) f.key});
    final children = <Widget>[];
    for (final part in parts) {
      if (part.text != null) {
        // Word by word, so the Wrap can break lines like running text.
        for (final word in part.text!.split(RegExp(r'(?<=\s)'))) {
          if (word.trim().isEmpty) continue;
          children.add(Text(word, style: textStyle));
        }
        continue;
      }
      final field = recipe.field(part.field!)!;
      final label = valueLabel(field);
      children.add(BlankChip(
        key: ValueKey('blank-${field.key}'),
        label: label ?? _placeholder(context, field),
        filled: label != null,
        error: errors.containsKey(field.key),
        onTap: onTapField == null ? null : () => onTapField!(field),
      ));
    }
    return Wrap(
      spacing: 4,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

/// The empty blank's text: a localized word for its kind.
String _placeholder(BuildContext context, RecipeField f) {
  final l10n = context.l10n;
  return switch (f.type) {
    'column' => f.columnTypes.length == 1 ? _columnTypeWord(l10n, f.columnTypes.first) : l10n.autoBlankColumn,
    'status_label' => l10n.autoBlankLabel,
    'group' => context.term.group.one,
    'board_group' => context.term.board.one,
    'users' => l10n.autoBlankSomeone,
    'days' || 'day_of_month' => '#',
    'time' => '09:00',
    'frequency' => l10n.autoFreqDaily,
    'weekdays' => l10n.recipeFieldWeekdays,
    _ => _fieldName(context, f),
  };
}

String _columnTypeWord(AppLocalizations l10n, String type) => switch (type) {
      'status' => l10n.autoBlankStatus,
      'people' => l10n.autoBlankPerson,
      'date' => l10n.autoBlankDate,
      'checkbox' => l10n.autoBlankCheckbox,
      _ => l10n.autoBlankColumn,
    };

String _fieldName(BuildContext context, RecipeField f) {
  final l10n = context.l10n;
  return switch (f.key) {
    'message' => l10n.recipeFieldMessage,
    'name' => l10n.recipeFieldName,
    'time' => l10n.recipeFieldTime,
    'weekdays' => l10n.recipeFieldWeekdays,
    'dayOfMonth' => l10n.recipeFieldDayOfMonth,
    'days' => l10n.recipeFieldDays,
    _ => f.placeholder,
  };
}

String categoryLabel(AppLocalizations l10n, String category) => switch (category) {
      'status' => l10n.autoCatStatus,
      'items' => l10n.autoCatItems(l10n.term.item.many, l10n.term.item.manyCap),
      'dates' => l10n.autoCatDates,
      'recurring' => l10n.autoCatRecurring,
      'notifications' => l10n.autoCatNotifications,
      'assignments' => l10n.autoCatAssignments,
      _ => category,
    };

// ------------------------------------------------------------ the values

/// Starting params: the non-text defaults (days, time, frequency).
Map<String, Object?> initialRecipeParams(Recipe recipe) => {
      for (final f in recipe.fields)
        if (f.defaultValue != null && f.type != 'text') f.key: f.defaultValue,
    };

/// Which fields still need a value. Weekly / monthly schedules need their
/// weekdays / day of month.
Map<String, String> validateRecipeParams(AppLocalizations l10n, Recipe recipe, Map<String, Object?> params) {
  final errors = <String, String>{};
  bool empty(Object? v) => v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty);
  for (final f in recipe.fields) {
    final v = params[f.key];
    var required = !f.optional && f.defaultValue == null;
    if (f.key == 'weekdays' && params['frequency'] == 'weekly') required = true;
    if (f.key == 'dayOfMonth' && params['frequency'] == 'monthly') required = true;
    if (required && empty(v)) {
      errors[f.key] = l10n.autoErrValue;
      continue;
    }
    if (f.type == 'time' && v != null && !isHhMm(v)) errors[f.key] = l10n.autoErrTime;
    if (f.type == 'days' && v != null && (v is! int || v < -365 || v > 365)) errors[f.key] = l10n.autoErrOffset;
  }
  return errors;
}

/// The params as the API takes them (empty optional text dropped).
Map<String, Object?> recipeParamsJson(Recipe recipe, Map<String, Object?> params) => {
      for (final f in recipe.fields)
        if (params[f.key] != null && !(params[f.key] is String && (params[f.key] as String).trim().isEmpty))
          f.key: _wireValue(params[f.key]),
    };

/// Board/group picks carry a display `label` that the API does not take.
Object? _wireValue(Object? value) {
  if (value is! Map) return value;
  return {for (final e in value.entries) if (e.key != 'label') '${e.key}': e.value};
}

// --------------------------------------------------------------- the form

/// Fill-in-the-blank form for one recipe. Calls [onCreated] with the new rule.
class RecipeForm extends ConsumerStatefulWidget {
  const RecipeForm({
    super.key,
    required this.recipe,
    required this.board,
    required this.members,
    required this.onCreated,
    this.onCancel,
  });

  final Recipe recipe;
  final BoardDetail board;
  final List<BoardMember> members;
  final ValueChanged<AutomationRule> onCreated;
  final VoidCallback? onCancel;

  @override
  ConsumerState<RecipeForm> createState() => _RecipeFormState();
}

class _RecipeFormState extends ConsumerState<RecipeForm> {
  late final Map<String, Object?> _params = initialRecipeParams(widget.recipe);
  Map<String, String> _errors = const {};
  String? _formError;
  bool _saving = false;

  Recipe get recipe => widget.recipe;
  AutomationNames get _names => AutomationNames(board: widget.board, members: widget.members);

  String? _label(RecipeField f) {
    final l10n = context.l10n;
    final v = _params[f.key];
    if (v == null || (v is List && v.isEmpty) || (v is String && v.isEmpty)) return null;
    return switch (f.type) {
      'column' => _names.column(l10n, v),
      'status_label' => _names.label(l10n, _params[f.dependsOn ?? 'status'], v),
      'group' => _names.group(l10n, v),
      'board_group' => (v as Map)['label'] as String? ?? context.term.board.one,
      'users' => joinAnd(l10n, [for (final id in v as List) _names.user(l10n, id)]),
      'frequency' => switch (v) { 'weekly' => l10n.autoFreqWeekly, 'monthly' => l10n.autoFreqMonthly, _ => l10n.autoFreqDaily },
      'weekdays' => weekdaysText(l10n, v),
      _ => '$v',
    };
  }

  Future<void> _edit(RecipeField f) async {
    final l10n = context.l10n;
    final board = widget.board;
    final current = _params[f.key];
    Object? next;
    var changed = false;
    switch (f.type) {
      case 'column':
        next = await pickColumn(context, board, types: f.columnTypes.isEmpty ? null : f.columnTypes, current: current as String?);
        changed = next != null;
        if (changed && next != current) {
          // Labels picked for the old column no longer apply.
          for (final dep in recipe.fields.where((d) => d.dependsOn == f.key)) {
            _params.remove(dep.key);
          }
        }
      case 'status_label':
        final column = _names.columnOf(_params[f.dependsOn ?? 'status']);
        next = await pickStatusLabel(context, column, current: current as String?);
        changed = next != null;
      case 'group':
        next = await pickGroup(context, board.groups, current: current as String?);
        changed = next != null;
      case 'board_group':
        final picked = await pickBoardGroup(context, ref, currentBoardId: board.id);
        if (picked != null) {
          next = {'boardId': picked.boardId, 'groupId': picked.groupId, 'label': '${picked.boardName} · ${picked.groupName}'};
          changed = true;
        }
      case 'users':
        next = await pickUsers(context, boardId: board.id, members: widget.members, selected: [...(current as List? ?? const []).cast<String>()]);
        changed = next != null;
      case 'days':
        next = await pickInt(context, title: _fieldName(context, f), current: current as int?, min: 0, max: 365);
        changed = next != null;
      case 'day_of_month':
        next = await pickInt(context, title: l10n.recipeFieldDayOfMonth, current: current as int?, min: 1, max: 31);
        changed = next != null;
      case 'time':
        next = await pickTime(context, current: current as String?);
        changed = next != null;
      case 'frequency':
        next = await pickFrequency(context, current: current as String?);
        changed = next != null;
      case 'weekdays':
        next = await pickWeekdays(context, current: [...(current as List? ?? const []).cast<int>()]);
        changed = next != null;
      default:
        next = await pickText(
          context,
          title: _fieldName(context, f),
          current: current as String?,
          hint: f.defaultValue is String ? l10n.recipeDefaultHint : null,
        );
        changed = next != null;
    }
    if (!changed || !mounted) return;
    setState(() {
      _params[f.key] = next;
      _errors = Map.of(_errors)..remove(f.key);
    });
  }

  Future<void> _create() async {
    final l10n = context.l10n;
    final errors = validateRecipeParams(l10n, recipe, _params);
    setState(() {
      _errors = errors;
      _formError = errors.isEmpty ? null : l10n.autoFixFields;
    });
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'recipe': {'key': recipe.key, 'params': recipeParamsJson(recipe, _params)},
        // The user's effective zone (IANA) for date and schedule triggers.
        'timezone': context.org.effective.timezone,
      };
      final rule = await ref.read(automationRepositoryProvider).create(widget.board.id, body);
      if (mounted) widget.onCreated(rule);
    } on ApiException catch (e) {
      if (!mounted) return;
      final path = e.path;
      final field = path != null && path.startsWith('recipe.params.') ? path.substring('recipe.params.'.length) : null;
      setState(() {
        _formError = context.apiErrorText(e, columns: widget.board.columns);
        if (field != null && recipe.field(field) != null) _errors = {..._errors, field: _formError!};
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final template = recipeTemplate(l10n, context.term, recipe);
    final inSentence = sentenceFields(template);
    final extras = recipe.fields.where((f) {
      if (inSentence.contains(f.key)) return false;
      if (f.key == 'weekdays') return _params['frequency'] == 'weekly';
      if (f.key == 'dayOfMonth') return _params['frequency'] == 'monthly';
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(DfSpacing.md),
      children: [
        Text(categoryLabel(l10n, recipe.category).toUpperCase(), style: text.labelSmall?.copyWith(color: DfColors.primary, letterSpacing: 0.6)),
        const SizedBox(height: DfSpacing.xs),
        RecipeSentence(
          recipe: recipe,
          template: template,
          valueLabel: _label,
          onTapField: _edit,
          errors: _errors,
          style: text.titleLarge?.copyWith(height: 1.5),
        ),
        const SizedBox(height: DfSpacing.xs),
        Text(l10n.recipeFillBlanks, style: text.bodySmall),
        if (extras.isNotEmpty) ...[
          const SizedBox(height: DfSpacing.lg),
          Text(l10n.recipeOptions, style: text.titleSmall),
          for (final f in extras)
            ListTile(
              key: ValueKey('extra-${f.key}'),
              contentPadding: EdgeInsets.zero,
              title: Text(_fieldName(context, f)),
              subtitle: Text(
                _errors[f.key] ?? _label(f) ?? (f.defaultValue is String ? l10n.recipeDefaultHint : ''),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _errors.containsKey(f.key) ? text.bodySmall?.copyWith(color: DfColors.danger) : null,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _edit(f),
            ),
        ],
        if (_formError != null) ...[
          const SizedBox(height: DfSpacing.md),
          FormErrorBanner(message: _formError!),
        ],
        const SizedBox(height: DfSpacing.lg),
        DfButton(label: l10n.recipeCreate, loading: _saving, onPressed: widget.board.canEdit ? _create : null),
        if (widget.onCancel != null) ...[
          const SizedBox(height: DfSpacing.xs),
          DfButton(label: l10n.commonCancel, variant: DfButtonVariant.text, onPressed: widget.onCancel),
        ],
      ],
    );
  }
}

/// A red notice above a form's submit button.
class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(DfSpacing.sm),
        decoration: BoxDecoration(
          color: DfColors.danger.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(DfRadius.sm),
          border: Border.all(color: DfColors.danger.withValues(alpha: 0.4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.error_outline_rounded, size: 18, color: DfColors.danger),
          const SizedBox(width: DfSpacing.xs),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: DfColors.danger))),
        ]),
      );
}

/// A read-only preview of a recipe for the gallery.
class RecipeCard extends StatelessWidget {
  const RecipeCard({super.key, required this.recipe, required this.onTap});

  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    return Material(
      color: isDark ? DfColors.surfaceDark : DfColors.surface,
      borderRadius: BorderRadius.circular(DfRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(DfRadius.md),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(DfSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DfRadius.md),
            border: Border.all(color: isDark ? DfColors.borderDark : DfColors.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(_categoryIcon(recipe.category), size: 16, color: DfColors.primary),
              const SizedBox(width: DfSpacing.xxs),
              Text(categoryLabel(context.l10n, recipe.category), style: text.labelSmall),
            ]),
            const SizedBox(height: DfSpacing.xs),
            RecipeSentence(
              recipe: recipe,
              template: recipeTemplate(context.l10n, context.term, recipe),
              valueLabel: (_) => null,
              style: text.bodyLarge,
            ),
          ]),
        ),
      ),
    );
  }
}

IconData _categoryIcon(String category) => switch (category) {
      'status' => Icons.donut_large_rounded,
      'items' => Icons.add_box_outlined,
      'dates' => Icons.event_outlined,
      'recurring' => Icons.repeat_rounded,
      'notifications' => Icons.notifications_none_rounded,
      'assignments' => Icons.person_add_alt_outlined,
      _ => Icons.bolt_rounded,
    };
