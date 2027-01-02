// Generated from the recipe keys in app_en.arb — keep in sync with
// apps/api/src/modules/automations/recipes.ts.
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import 'automation_models.dart';

/// The recipe's sentence in the active language, with `{field}` tokens left
/// in place for the blanks (organisation nouns are filled in). Unknown
/// recipes fall back to the server's English sentence.
String recipeTemplate(AppLocalizations l10n, Terms terms, Recipe recipe) {
  return switch (recipe.key) {
    'status_change_notify' => l10n.recipeStatusChangeNotify('{status}', '{label}', '{people}'),
    'status_change_move_group' => l10n.recipeStatusChangeMoveGroup('{status}', '{label}', terms.item.one, '{group}'),
    'status_change_notify_and_move' => l10n.recipeStatusChangeNotifyAndMove('{status}', '{label}', '{people}', terms.item.one, '{group}'),
    'status_change_archive' => l10n.recipeStatusChangeArchive('{status}', '{label}', terms.item.one),
    'status_change_move_board' => l10n.recipeStatusChangeMoveBoard('{status}', '{label}', terms.item.one, '{target}'),
    'status_from_to_notify' => l10n.recipeStatusFromToNotify('{status}', '{from}', '{to}', '{people}'),
    'status_change_create_item' => l10n.recipeStatusChangeCreateItem('{status}', '{label}', terms.item.one, '{group}'),
    'status_change_duplicate' => l10n.recipeStatusChangeDuplicate('{status}', '{label}', terms.item.one),
    'item_created_assign_creator' => l10n.recipeItemCreatedAssignCreator(terms.item.one, '{peopleColumn}'),
    'item_created_notify' => l10n.recipeItemCreatedNotify(terms.item.one, '{people}'),
    'item_created_set_status' => l10n.recipeItemCreatedSetStatus(terms.item.one, '{status}', '{label}'),
    'item_created_set_date' => l10n.recipeItemCreatedSetDate(terms.item.one, '{date}', '{days}'),
    'person_assigned_notify' => l10n.recipePersonAssignedNotify('{peopleColumn}'),
    'date_arrives_notify' => l10n.recipeDateArrivesNotify('{date}', '{peopleColumn}'),
    'date_before_notify' => l10n.recipeDateBeforeNotify('{days}', '{date}', '{time}', '{peopleColumn}'),
    'date_passed_not_done_notify' => l10n.recipeDatePassedNotDoneNotify('{date}', '{status}', '{label}', '{peopleColumn}'),
    'date_arrives_set_status' => l10n.recipeDateArrivesSetStatus('{date}', '{status}', '{label}'),
    'recurring_create_item' => l10n.recipeRecurringCreateItem('{frequency}', '{time}', terms.item.one, '{group}', '{name}'),
    'moved_to_group_set_status' => l10n.recipeMovedToGroupSetStatus(terms.item.one, '{group}', '{status}', '{label}'),
    'moved_to_group_notify' => l10n.recipeMovedToGroupNotify(terms.item.one, '{group}', '{people}'),
    'subitem_created_notify' => l10n.recipeSubitemCreatedNotify(terms.subitem.one, '{people}'),
    'update_posted_notify' => l10n.recipeUpdatePostedNotify(terms.update.one, '{peopleColumn}'),
    'column_change_notify' => l10n.recipeColumnChangeNotify('{column}', '{people}'),
    'checkbox_checked_set_status' => l10n.recipeCheckboxCheckedSetStatus('{checkbox}', '{status}', '{label}'),
    'item_archived_notify' => l10n.recipeItemArchivedNotify(terms.item.one, '{people}'),
    _ => recipe.sentence,
  };
}
