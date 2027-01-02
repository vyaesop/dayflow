// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Dayflow';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonSaved => 'Saved';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonDone => 'Done';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonRename => 'Rename';

  @override
  String get commonDuplicate => 'Duplicate';

  @override
  String get commonArchive => 'Archive';

  @override
  String get commonRestore => 'Restore';

  @override
  String get commonClose => 'Close';

  @override
  String get commonTryAgain => 'Try again';

  @override
  String get commonNext => 'Next';

  @override
  String get commonBack => 'Back';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonOk => 'OK';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonSelectAll => 'Select all';

  @override
  String get commonMore => 'More';

  @override
  String get commonOpen => 'Open';

  @override
  String get commonSend => 'Send';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonShowMore => 'Show more';

  @override
  String get commonNone => 'None';

  @override
  String get commonUntitled => 'Untitled';

  @override
  String get commonSomeone => 'Someone';

  @override
  String get commonSomethingWentWrong =>
      'Something went wrong. Please try again.';

  @override
  String get navHome => 'Home';

  @override
  String get navMyWork => 'My work';

  @override
  String get navNotifications => 'Notifications';

  @override
  String get navMore => 'More';

  @override
  String get navSearch => 'Search';

  @override
  String navUpdateFeed(String update, String updates, String updateCap) {
    return '$updateCap feed';
  }

  @override
  String get navFavorites => 'Favorites';

  @override
  String navWorkspaces(String workspacesCap) {
    return '$workspacesCap';
  }

  @override
  String get navSettings => 'Settings';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'Device language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageChinese => '中文';

  @override
  String get languageSaved => 'Language updated';

  @override
  String get timeJustNow => 'just now';

  @override
  String timeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String timeMinutesShort(int count) {
    return '${count}m';
  }

  @override
  String timeHoursShort(int count) {
    return '${count}h';
  }

  @override
  String timeDaysShort(int count) {
    return '${count}d';
  }

  @override
  String get timeYesterday => 'yesterday';

  @override
  String get timeToday => 'Today';

  @override
  String get timeTomorrow => 'Tomorrow';

  @override
  String get authAccountPickerTitle => 'Choose an account to log in';

  @override
  String authAccountPickerSubtitle(String email) {
    return 'We\'ve found several accounts linked to\n$email';
  }

  @override
  String authAccountLastUsed(String time) {
    return 'Last used: $time';
  }

  @override
  String get authCreateAccountTitle => 'Let\'s create your account';

  @override
  String authCreateAccountSubtitle(String email) {
    return 'Enter your name and password to create an account for\n$email';
  }

  @override
  String get authFullNameLabel => 'Your full name';

  @override
  String get authCreatePasswordLabel => 'Create password (8+ characters)';

  @override
  String get authEmailSignupTitle => 'Create new account';

  @override
  String get authEmailLoginTitle => 'Log in to your account';

  @override
  String get authHelp => 'Help';

  @override
  String get authContinueWithTelegram => 'Continue with Telegram';

  @override
  String get authTelegramEmailTitle => 'Almost there';

  @override
  String get authTelegramEmailBlurb =>
      'Telegram does not share your email address. Enter it once and we\'ll send a code to confirm it; after that, Telegram alone signs you in.';

  @override
  String get authTelegramOpened =>
      'Finish signing in with Telegram in your browser. You will come back here automatically.';

  @override
  String get authOr => 'or';

  @override
  String get authEmailLabel => 'Email address';

  @override
  String get authEmailHint => 'Enter your work email address';

  @override
  String get authCreateAccountButton => 'Create account';

  @override
  String get authContinueWithEmail => 'Continue with email';

  @override
  String get authOtpTitle => 'We\'ve sent you an email';

  @override
  String authOtpSubtitle(String email) {
    return 'Please enter the verification code we sent to\n$email';
  }

  @override
  String authOtpDevCode(String code) {
    return 'Dev code: $code';
  }

  @override
  String authOtpResendIn(int seconds) {
    return 'Didn\'t get an email? Send again (${seconds}s)';
  }

  @override
  String get authOtpResend => 'Send the code again';

  @override
  String get authPasswordTitle => 'Enter your password';

  @override
  String authLoggingInAs(String email) {
    return 'Logging in as\n$email';
  }

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authLogIn => 'Log in';

  @override
  String get authEmailCodeInstead => 'Email me a one-time code instead';

  @override
  String get onboardingDoneTitle => 'Done!';

  @override
  String onboardingDoneSubtitle(String workspace, String workspaceCap) {
    return 'Your $workspace is ready.\nLet’s get your work flowing.';
  }

  @override
  String get onboardingStartExploring => 'Start exploring';

  @override
  String get onboardingNotificationsTitle =>
      'Allow notifications to know when you\'re mentioned';

  @override
  String get onboardingNotificationsSubtitle =>
      'You can pause or turn them off anytime';

  @override
  String onboardingHereFor(String slot) {
    return 'I\'m here for $slot';
  }

  @override
  String onboardingWantToManage(String slot) {
    return 'I want to manage $slot';
  }

  @override
  String onboardingMainlyWorkOn(String slot) {
    return 'and I mainly work on $slot';
  }

  @override
  String get onboardingUseForWork => 'Work';

  @override
  String get onboardingUseForPersonal => 'Personal';

  @override
  String get onboardingUseForSchool => 'School';

  @override
  String get onboardingManageMoreWorkflows => 'More Workflows';

  @override
  String get onboardingManageConstruction => 'Construction';

  @override
  String get onboardingManageOperations => 'Operations';

  @override
  String get onboardingManageProductManagement => 'Product management';

  @override
  String get onboardingManageHrRecruiting => 'HR and Recruiting';

  @override
  String get onboardingWorkTaskManagement => 'Task management';

  @override
  String get onboardingWorkBusinessOperations => 'Business operations';

  @override
  String get onboardingWorkClientProjects => 'Client projects';

  @override
  String get onboardingWorkContentCalendar => 'Content calendar';

  @override
  String get onboardingWorkEventManagement => 'Event management';

  @override
  String get onboardingWorkDigitalAssetManagement => 'Digital asset management';

  @override
  String get onboardingWorkRequestsAndApprovals => 'Requests and approvals';

  @override
  String get onboardingWorkResourceManagement => 'Resource management';

  @override
  String get onboardingWorkPortfolioManagement => 'Portfolio management';

  @override
  String get onboardingWorkGoalsAndStrategy => 'Goals and strategy';

  @override
  String get onboardingTermsNotice =>
      'By signing up you agree to the Terms of Use and Privacy Policy';

  @override
  String get onboardingCreateAccount => 'Create your account';

  @override
  String get welcomeTagline => 'Get your work done anytime, anywhere';

  @override
  String get welcomeCreateAccount => 'Create new account';

  @override
  String get inviteJoining => 'Joining the team…';

  @override
  String get inviteFailedTitle => 'This invitation could not be used';

  @override
  String get inviteGoHome => 'Go to Home';

  @override
  String get inviteJoinedTeam => 'You joined the team!';

  @override
  String inviteWelcomeTo(String account) {
    return 'Welcome to $account!';
  }

  @override
  String inviteAllSet(String boards, String boardsCap) {
    return 'You are all set — the team\'s $boards are waiting.';
  }

  @override
  String get inviteTakeMeThere => 'Take me there';

  @override
  String get supportTitle => 'Help & support';

  @override
  String get supportFaqHeader => 'Frequently asked';

  @override
  String get supportFaqInviteQuestion => 'How do I invite my team?';

  @override
  String get supportFaqInviteAnswer =>
      'Open More → Members & invitations and enter their email. They get an invite link by email; opening it on a phone with Dayflow installed joins them straight into your account.';

  @override
  String supportFaqBoardTypesQuestion(String board, String boardCap) {
    return 'What is the difference between $board types?';
  }

  @override
  String supportFaqBoardTypesAnswer(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'Main $boards are visible to everyone in the account. Private and shareable $boards are visible only to their $board members and account admins.';
  }

  @override
  String get supportFaqNotificationsQuestion =>
      'Where do my notifications come from?';

  @override
  String supportFaqNotificationsAnswer(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'You are notified when someone @mentions you, replies to your $update, or assigns you to an $item. Email delivery for these can be turned off under Settings → Notifications.';
  }

  @override
  String get supportFaqMyWorkQuestion => 'How does My Work decide its buckets?';

  @override
  String supportFaqMyWorkAnswer(
    String item,
    String itemCap,
    String boards,
    String boardsCap,
  ) {
    return 'My Work gathers every $item assigned to you through a People column across all $boards you can see, grouped by the $item\'s date: overdue, today, this week, later, or without a date.';
  }

  @override
  String get supportFaqOfflineQuestion => 'Can I use Dayflow offline?';

  @override
  String supportFaqOfflineAnswer(String boards, String boardsCap) {
    return 'Dayflow needs a connection to load and save work. If the live-updates link drops, $boards fall back to refreshing automatically every half minute until it recovers.';
  }

  @override
  String supportFaqExportQuestion(String board, String boardCap) {
    return 'How do I export a $board?';
  }

  @override
  String supportFaqExportAnswer(
    String board,
    String boardCap,
    String group,
    String groupCap,
    String item,
    String itemCap,
  ) {
    return 'Open the $board, tap the ⋮ menu, and choose “Export to CSV”. The file includes every $group, $item, and column.';
  }

  @override
  String get supportStillStuck => 'Still stuck?';

  @override
  String get supportContactUs => 'Contact us';

  @override
  String get supportContactHint => 'Tell us what happened or what you need';

  @override
  String get supportMessageSent => 'Thanks — your message was sent';

  @override
  String get supportContactSubtitle =>
      'Report a problem or ask a question — it lands with the team.';

  @override
  String moreAccountRole(String account, String role) {
    return '$account · $role';
  }

  @override
  String moreUpdateFeed(String update, String updateCap) {
    return '$updateCap feed';
  }

  @override
  String moreNewBoard(String board) {
    return 'New $board';
  }

  @override
  String get moreMembers => 'Members & invitations';

  @override
  String get moreArchive => 'Archive & trash';

  @override
  String get moreAcceptInvite => 'Accept an invitation';

  @override
  String get moreAcceptInviteBody => 'Paste the invitation link you were sent.';

  @override
  String get moreJoin => 'Join';

  @override
  String moreJoinedAs(String account, String role) {
    return 'You joined $account as $role';
  }

  @override
  String get widgetShowPassword => 'Show password';

  @override
  String get widgetHidePassword => 'Hide password';

  @override
  String get settingsYourName => 'Your name';

  @override
  String get settingsPhotoUpdated => 'Profile photo updated';

  @override
  String get settingsChangePhoto => 'Change profile photo';

  @override
  String get settingsChangePassword => 'Change password';

  @override
  String get settingsCurrentPassword => 'Current password';

  @override
  String get settingsNewPassword => 'New password (8+ characters)';

  @override
  String get settingsChangePasswordNote =>
      'Changing your password signs out your other sessions.';

  @override
  String get settingsChange => 'Change';

  @override
  String get settingsPasswordChanged => 'Password changed';

  @override
  String get settingsSendFeedback => 'Send feedback';

  @override
  String get settingsFeedbackHint => 'What\'s on your mind?';

  @override
  String get settingsFeedbackSent => 'Your request was sent';

  @override
  String settingsDeleteAccountTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String settingsDeleteAccountBody(int days, String boards, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Everything in this account — $boards, $items, files, and members — will be permanently deleted in $_temp0. Until then any admin can cancel from this screen.';
  }

  @override
  String get settingsKeepAccount => 'Keep account';

  @override
  String get settingsScheduleDeletion => 'Schedule deletion';

  @override
  String settingsDeletionScheduled(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Deletion scheduled — cancel any time in the next $days days',
      one: 'Deletion scheduled — cancel any time in the next day',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeletionCancelled =>
      'Deletion cancelled — the account stays';

  @override
  String get settingsSetStatus => 'Set your status';

  @override
  String get settingsStatusNone => 'No status';

  @override
  String get settingsStatusWorkingFromHome => 'Working from home';

  @override
  String get settingsStatusOutSick => 'Out sick';

  @override
  String get settingsStatusOnBreak => 'On a break';

  @override
  String get settingsStatusOutOfOffice => 'Out of office';

  @override
  String get settingsStatusWorkingOutside => 'Working outside';

  @override
  String get settingsStatusFamilyTime => 'Family time';

  @override
  String get settingsStatusDoNotDisturb => 'Do not disturb';

  @override
  String get settingsRoleAdmin => 'Admin';

  @override
  String get settingsRoleMember => 'Member';

  @override
  String get settingsRoleViewer => 'Viewer';

  @override
  String get settingsRoleGuest => 'Guest';

  @override
  String get settingsProfile => 'Profile';

  @override
  String get settingsName => 'Name';

  @override
  String get settingsStatus => 'Status';

  @override
  String get settingsEmail => 'Email';

  @override
  String get settingsPassword => 'Password';

  @override
  String get settingsNotificationsSection => 'Notifications';

  @override
  String get settingsPushNotifications => 'Push notifications';

  @override
  String get settingsPushNotificationsSubtitle =>
      'Mentions, assignments and replies';

  @override
  String get settingsEmailNotifications => 'Email notifications';

  @override
  String get settingsEmailNotificationsSubtitle =>
      'A summary when you are away';

  @override
  String get settingsPreferences => 'Preferences';

  @override
  String get settingsSupport => 'Support';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsYourRole => 'Your role';

  @override
  String get settingsMembers => 'Members';

  @override
  String get settingsManage => 'Manage';

  @override
  String get settingsSwitchAccount => 'Switch account';

  @override
  String settingsSwitchedTo(String name) {
    return 'Switched to $name';
  }

  @override
  String get settingsDangerZone => 'Danger zone';

  @override
  String get settingsDeleteThisAccount => 'Delete this account';

  @override
  String settingsGracePeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days-day grace period',
      one: '1-day grace period',
    );
    return '$_temp0';
  }

  @override
  String settingsDeletionDate(String date) {
    return 'This account will be permanently deleted on $date.';
  }

  @override
  String get settingsCancelDeletion => 'Cancel deletion';

  @override
  String get settingsLogOut => 'Log out';

  @override
  String get boardViewTypeTable => 'Table';

  @override
  String get boardViewTypeList => 'List';

  @override
  String get boardViewTypeKanban => 'Kanban';

  @override
  String get boardViewTypeCalendar => 'Calendar';

  @override
  String get boardViewTypeDashboard => 'Dashboard';

  @override
  String get boardTableViewTooltip => 'Table view';

  @override
  String get boardBackToTable => 'Back to table';

  @override
  String boardViewSubtitleItems(
    String view,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$view · $_temp0';
  }

  @override
  String boardViewOnlyToast(String board, String boardCap) {
    return 'You can only view this $board';
  }

  @override
  String get boardFieldName => 'Name';

  @override
  String get boardViewsTitle => 'Views';

  @override
  String get boardNewView => 'New view';

  @override
  String boardNoSavedViews(String item, String itemCap) {
    return 'No saved views yet. The table shows every $item.';
  }

  @override
  String get boardViewOptions => 'View options';

  @override
  String get boardViewSetDefault => 'Set as default';

  @override
  String boardViewKeepOne(String board, String boardCap) {
    return 'A $board keeps at least one view';
  }

  @override
  String get boardRenameView => 'Rename view';

  @override
  String boardDeleteViewTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String boardDeleteViewBody(String items, String itemsCap) {
    return 'Its filters, sort and column settings are lost. $itemsCap are not affected.';
  }

  @override
  String get boardCreateView => 'Create view';

  @override
  String get boardDuplicateModeStructure => 'Structure only';

  @override
  String boardDuplicateModeStructureBlurb(
    String groups,
    String groupsCap,
    String items,
    String itemsCap,
  ) {
    return 'Columns, $groups and views — no $items';
  }

  @override
  String boardDuplicateModeItems(String items, String itemsCap) {
    return 'Structure and $items';
  }

  @override
  String boardDuplicateModeItemsBlurb(
    String item,
    String itemCap,
    String subitem,
    String subitemCap,
  ) {
    return 'Everything above plus every $item and $subitem';
  }

  @override
  String boardDuplicateModeItemsAndUpdates(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'Structure, $items and $updates';
  }

  @override
  String boardDuplicateModeItemsAndUpdatesBlurb(String item, String itemCap) {
    return 'Also copies each $item\'s conversation';
  }

  @override
  String boardDuplicatedAs(String name) {
    return 'Duplicated as \"$name\"';
  }

  @override
  String boardDuplicateCopyName(String name) {
    return '$name (copy)';
  }

  @override
  String boardDuplicateTitle(String board, String boardCap) {
    return 'Duplicate $board';
  }

  @override
  String get boardDuplicateWhatToCopy => 'What to copy';

  @override
  String get boardSavedAsTemplate => 'Saved as template';

  @override
  String get boardSaveAsTemplateTitle => 'Save as template';

  @override
  String boardSaveAsTemplateSubtitle(String board, String boardCap) {
    return 'Anyone in your account can start a $board from it';
  }

  @override
  String get boardTemplateNameLabel => 'Template name';

  @override
  String get boardTemplateDescriptionLabel => 'Description (optional)';

  @override
  String boardTemplateIncludeItems(String items, String itemsCap) {
    return 'Include $items';
  }

  @override
  String boardTemplateNoItems(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return 'This $board has no $items yet';
  }

  @override
  String boardTemplateCopiesItems(
    int count,
    String item,
    String subitems,
    String updates,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copies $count $items as sample rows (no $subitems or $updates)',
      one: 'Copies 1 $item as sample rows (no $subitems or $updates)',
    );
    return '$_temp0';
  }

  @override
  String get boardSaveTemplateButton => 'Save template';

  @override
  String boardMovedTo(String board) {
    return 'Moved to $board';
  }

  @override
  String boardMoveToAnotherBoard(String board, String boardCap) {
    return 'Move to another $board';
  }

  @override
  String boardQuotedName(String name) {
    return '\"$name\"';
  }

  @override
  String boardSearchBoards(String boards, String boardsCap) {
    return 'Search $boards';
  }

  @override
  String boardMoveNoOtherBoard(
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return 'There is no other $board to move this $item to.';
  }

  @override
  String boardMoveNoBoardsMatch(String query, String boards, String boardsCap) {
    return 'No $boards match \"$query\".';
  }

  @override
  String boardMoveToTitle(String board) {
    return 'Move to $board';
  }

  @override
  String boardMoveGroup(String group, String groupCap) {
    return '$groupCap';
  }

  @override
  String boardMoveTargetNoGroups(
    String board,
    String boardCap,
    String groups,
    String groupsCap,
  ) {
    return 'That $board has no $groups yet.';
  }

  @override
  String get boardMoveWhatMoves => 'What moves';

  @override
  String boardMoveNoValues(String item, String itemCap) {
    return 'The $item name moves; it has no column values to carry over.';
  }

  @override
  String boardMoveColumnLost(String column) {
    return '$column will be lost';
  }

  @override
  String boardMoveNoMatchingColumn(String type, String board) {
    return 'No matching $type column on $board';
  }

  @override
  String boardMoveSubitems(
    int count,
    String subitem,
    String board,
    String subitems,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count $subitems move along and map to the target $board\'s $subitem columns.',
      one:
          '1 $subitem moves along and maps to the target $board\'s $subitem columns.',
    );
    return '$_temp0';
  }

  @override
  String boardMoveTravels(
    String updates,
    String updatesCap,
    String item,
    String itemCap,
  ) {
    return '$updatesCap, files and activity travel with the $item.';
  }

  @override
  String get boardMove => 'Move';

  @override
  String get boardColumnTypeStatus => 'status';

  @override
  String get boardColumnTypePeople => 'people';

  @override
  String get boardColumnTypeDate => 'date';

  @override
  String get boardColumnTypeTimeline => 'timeline';

  @override
  String get boardColumnTypeText => 'text';

  @override
  String get boardColumnTypeLongText => 'long text';

  @override
  String get boardColumnTypeNumber => 'number';

  @override
  String get boardColumnTypeCheckbox => 'checkbox';

  @override
  String get boardColumnTypeDropdown => 'dropdown';

  @override
  String get boardColumnTypeTags => 'tags';

  @override
  String get boardColumnTypeLink => 'link';

  @override
  String get boardColumnTypeEmail => 'email';

  @override
  String get boardColumnTypePhone => 'phone';

  @override
  String get boardColumnTypeLocation => 'location';

  @override
  String get boardColumnTypeFiles => 'files';

  @override
  String get boardColumnTypeRating => 'rating';

  @override
  String get boardColumnTypeVote => 'vote';

  @override
  String boardColumnTypeItemId(String item, String itemCap) {
    return '$item ID';
  }

  @override
  String get boardColumnTypeCreationLog => 'creation log';

  @override
  String get boardColumnTypeLastUpdated => 'last updated';

  @override
  String get boardColumnTypeAutoNumber => 'auto number';

  @override
  String get boardKanbanLanesBy => 'Lanes by';

  @override
  String get boardKanbanFilteredByView => 'Filtered by view';

  @override
  String boardKanbanNoValueLane(String column) {
    return 'No $column';
  }

  @override
  String get boardKanbanDropHere => 'Drop here';

  @override
  String get boardKanbanEmptyLane => 'Empty';

  @override
  String get boardKanbanNoStatusTitle => 'No status column';

  @override
  String get boardKanbanNoStatusBody =>
      'Kanban lanes come from a status or dropdown column.\nAdd one on the table view to use this.';

  @override
  String get boardCalendarDatesFrom => 'Dates from';

  @override
  String boardCalendarSelectDay(String items, String itemsCap) {
    return 'Select a day to see its $items';
  }

  @override
  String boardCalendarNothingDue(String date) {
    return 'Nothing due $date';
  }

  @override
  String get boardCalendarPreviousMonth => 'Previous month';

  @override
  String get boardCalendarNextMonth => 'Next month';

  @override
  String get boardCalendarNoDateTitle => 'No date column';

  @override
  String boardCalendarNoDateBody(String items, String itemsCap) {
    return 'The calendar places $items by their date column.\nAdd one on the table view to use this.';
  }

  @override
  String get boardDashboardEmptyTitle => 'Nothing to chart yet';

  @override
  String boardDashboardEmptyBody(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return 'Add $items to the $board and this dashboard fills itself in.';
  }

  @override
  String boardDashboardItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get boardDashboardDone => 'Done';

  @override
  String boardDashboardDoneOf(int done, int total) {
    return '$done of $total';
  }

  @override
  String get boardDashboardOverdue => 'Overdue';

  @override
  String get boardDashboardStatus => 'Status';

  @override
  String boardDashboardItemsPerGroup(
    String items,
    String itemsCap,
    String group,
    String groupCap,
  ) {
    return '$itemsCap per $group';
  }

  @override
  String get boardDashboardNumbers => 'Numbers';

  @override
  String boardDashboardSum(String value) {
    return 'Σ $value';
  }

  @override
  String boardDashboardAverage(String value) {
    return 'avg $value';
  }

  @override
  String get boardDashboardComingUp => 'Coming up';

  @override
  String boardDashboardNothingScheduled(String items, String itemsCap) {
    return 'Nothing scheduled — $items with a date land here.';
  }

  @override
  String get boardTypeMain => 'Main';

  @override
  String get boardTypeMainDescription => 'Visible to everyone in your account';

  @override
  String get boardTypePrivate => 'Private';

  @override
  String get boardTypePrivateDescription => 'Only people you invite can see it';

  @override
  String get boardTypeShareable => 'Shareable';

  @override
  String boardTypeShareableDescription(String board, String boardCap) {
    return 'Invite-only — the $board type guests can join';
  }

  @override
  String boardDeleteTemplateTitle(String name) {
    return 'Delete template \"$name\"?';
  }

  @override
  String boardDeleteTemplateBody(String boards, String boardsCap) {
    return '$boardsCap already created from it are not affected.';
  }

  @override
  String get boardTemplateDeleted => 'Template deleted';

  @override
  String boardNewBoardTitle(String board) {
    return 'New $board';
  }

  @override
  String boardNameLabel(String board, String boardCap) {
    return '$boardCap name';
  }

  @override
  String get boardNameHint => 'e.g. Campaign tracker';

  @override
  String boardWorkspaceLabel(String workspaceCap) {
    return '$workspaceCap';
  }

  @override
  String get boardPrivacy => 'Privacy';

  @override
  String get boardStartFromTemplate => 'Start from a template';

  @override
  String get boardYourTemplates => 'Your templates';

  @override
  String boardYourTemplatesSubtitle(String boards, String boardsCap) {
    return 'Saved from $boards in this account';
  }

  @override
  String boardCreateBoard(String board) {
    return 'Create $board';
  }

  @override
  String boardTemplateColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns',
      one: '1 column',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateGroupCount(int count, String group, String groups) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $groups',
      one: '1 $group',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateBy(String name) {
    return 'by $name';
  }

  @override
  String get boardTemplateCustom => 'Custom';

  @override
  String get boardTemplateOptions => 'Template options';

  @override
  String get boardDeleteTemplate => 'Delete template';

  @override
  String get boardBatchSetStatus => 'Set status';

  @override
  String get boardBatchAssign => 'Assign';

  @override
  String get boardPeoplePickerTitle => 'People';

  @override
  String get boardPeoplePickerMe => 'Me';

  @override
  String get boardPeoplePickerMeSubtitle => 'Whoever is looking at the view';

  @override
  String boardPeoplePickerEmpty(String board, String boardCap) {
    return 'No one has been added to this $board yet.';
  }

  @override
  String boardSubitemToggle(
    int count,
    int done,
    String subitem,
    String subitems,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $subitems',
      one: '1 $subitem',
    );
    return '$_temp0 · $done done';
  }

  @override
  String boardAddSubitem(String subitem) {
    return 'Add $subitem';
  }

  @override
  String boardSubitemOptions(String subitem, String subitemCap) {
    return '$subitemCap options';
  }

  @override
  String get boardRoleOwner => 'Owner';

  @override
  String boardRoleOwnerDescription(String board, String boardCap) {
    return 'Manages members, settings, and the $board type';
  }

  @override
  String get boardRoleMember => 'Member';

  @override
  String boardRoleMemberDescription(String board, String boardCap) {
    return 'Edits everything on the $board';
  }

  @override
  String get boardRoleViewer => 'Viewer';

  @override
  String boardRoleViewerDescription(String board, String boardCap) {
    return 'Read-only on this $board';
  }

  @override
  String get boardRolePillOwner => 'owner';

  @override
  String get boardRolePillMember => 'member';

  @override
  String get boardRolePillViewer => 'viewer';

  @override
  String boardMembersEveryoneAdded(String board, String boardCap) {
    return 'Everyone in the account is already on this $board';
  }

  @override
  String boardMembersAddToBoard(String board, String boardCap) {
    return 'Add to $board';
  }

  @override
  String boardMembersCannotOwn(String boards, String boardsCap) {
    return 'Account viewers and guests cannot own $boards';
  }

  @override
  String boardMembersLeave(String board, String boardCap) {
    return 'Leave $board';
  }

  @override
  String boardMembersRemove(String board, String boardCap) {
    return 'Remove from $board';
  }

  @override
  String boardMembersYouLeft(String board, String boardCap) {
    return 'You left the $board';
  }

  @override
  String boardMembersTitle(String board, String boardCap) {
    return '$boardCap members';
  }

  @override
  String get boardMembersAddSomeone => 'Add someone';

  @override
  String boardMembersManageHint(String board, String boardCap) {
    return 'Only $board owners and account admins can change this list.';
  }

  @override
  String boardMembersYou(String name) {
    return '$name (you)';
  }

  @override
  String boardDiscussionTitle(String board, String boardCap) {
    return '$boardCap discussion';
  }

  @override
  String boardDiscussionEmptyTitle(String board, String boardCap) {
    return 'Start the conversation about this $board';
  }

  @override
  String boardDiscussionEmptyBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return '$updatesCap here are about the $board as a whole,\nnot a single $item.';
  }

  @override
  String boardDiscussionHint(String board, String boardCap) {
    return 'Write to the $board… (@name to mention)';
  }

  @override
  String get boardDiscussionReplyHint => 'Write a reply…';

  @override
  String get boardQuickFilters => 'Quick filters';

  @override
  String get boardFilterPerson => 'Person';

  @override
  String get cellEmailTooLong => 'Email is too long';

  @override
  String get cellEmailInvalid => 'Enter a valid email address';

  @override
  String get cellPhoneInvalid => 'Enter a valid phone number';

  @override
  String cellReadOnly(String column) {
    return '$column is set automatically';
  }

  @override
  String cellSelectDate(String column) {
    return 'Select $column';
  }

  @override
  String get cellEnterNumber => 'Enter a number';

  @override
  String get cellLinkInvalid => 'Enter a full http(s) URL';

  @override
  String get cellLocationHint => 'Address or place';

  @override
  String get cellAddOptionsFirst => 'Add options to this column first';

  @override
  String get cellSignInToVote => 'Sign in to vote';

  @override
  String cellOpenItemForFiles(String item, String itemCap) {
    return 'Open the $item to manage its files';
  }

  @override
  String cellNotEditable(String column) {
    return '$column cannot be edited yet';
  }

  @override
  String cellNoBoardMembers(String board, String boardCap) {
    return 'No one has been added to this $board yet.';
  }

  @override
  String get cellAddTime => 'Add time';

  @override
  String cellTimeValue(String time) {
    return 'Time: $time';
  }

  @override
  String get cellOptional => 'Optional';

  @override
  String get cellRemoveTime => 'Remove time';

  @override
  String cellLongTextTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Keep it under $maxString characters';
  }

  @override
  String get cellLongTextHint => 'Write something…';

  @override
  String get cellCountryCodeInvalid => 'Use a 2-letter code (e.g. US)';

  @override
  String get cellCountry => 'Country';

  @override
  String get cellPhone => 'Phone';

  @override
  String cellRatingOf(int value, int max) {
    return '$value of $max';
  }

  @override
  String get cellRatingHint => 'Tap a star to rate';

  @override
  String cellRatingCurrent(int value, int max) {
    return '$value of $max — tap again to clear';
  }

  @override
  String get cellTimelineSelectStart => 'Select start';

  @override
  String get cellTimelineSelectEnd => 'Select end';

  @override
  String get cellTimelinePickStart => 'Pick a start date';

  @override
  String get cellTimelineEndBeforeStart => 'End must be on or after start';

  @override
  String get cellPickDate => 'Pick a date';

  @override
  String get cellTimelineStart => 'Start';

  @override
  String get cellTimelineEnd => 'End';

  @override
  String get cellNoFiles => 'No files yet.';

  @override
  String get cellAddFile => 'Add file';

  @override
  String cellFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get cellChecked => 'Done';

  @override
  String get cellStatusNone => 'No status';

  @override
  String get cellColorBlue => 'Blue';

  @override
  String get cellColorPurple => 'Purple';

  @override
  String get cellColorGreen => 'Green';

  @override
  String get cellColorPink => 'Pink';

  @override
  String get cellColorAmber => 'Amber';

  @override
  String get cellColorRed => 'Red';

  @override
  String get cellColorTeal => 'Teal';

  @override
  String get cellColorIndigo => 'Indigo';

  @override
  String get cellColorGrey => 'Grey';

  @override
  String cellColorPick(String color) {
    return 'Color: $color';
  }

  @override
  String get colTypeStatus => 'Status';

  @override
  String get colTypePeople => 'People';

  @override
  String get colTypeDate => 'Date';

  @override
  String get colTypeTimeline => 'Timeline';

  @override
  String get colTypeText => 'Text';

  @override
  String get colTypeLongText => 'Long text';

  @override
  String get colTypeNumber => 'Number';

  @override
  String get colTypeCheckbox => 'Checkbox';

  @override
  String get colTypeDropdown => 'Dropdown';

  @override
  String get colTypeTags => 'Tags';

  @override
  String get colTypeLink => 'Link';

  @override
  String get colTypeEmail => 'Email';

  @override
  String get colTypePhone => 'Phone';

  @override
  String get colTypeLocation => 'Location';

  @override
  String get colTypeFiles => 'Files';

  @override
  String get colTypeRating => 'Rating';

  @override
  String get colTypeVote => 'Vote';

  @override
  String colTypeItemId(String item, String itemCap) {
    return '$itemCap ID';
  }

  @override
  String get colTypeCreationLog => 'Creation log';

  @override
  String get colTypeLastUpdated => 'Last updated';

  @override
  String get colTypeAutoNumber => 'Auto number';

  @override
  String colTypeSectionBoardInfo(String board, String boardCap) {
    return '$boardCap info';
  }

  @override
  String get colTypeReadOnlyHint => 'Read-only, filled in automatically';

  @override
  String get colTypePickerTitle => 'Add a column';

  @override
  String colTypePickerTitleSubitem(String subitem, String subitemCap) {
    return 'Add a $subitem column';
  }

  @override
  String get colTypeColumnName => 'Column name';

  @override
  String get columnsSheetTitle => 'Columns';

  @override
  String get columnsSheetAddColumn => 'Add column';

  @override
  String columnsSheetAddSubitemColumn(String subitem, String subitemCap) {
    return 'Add $subitem column';
  }

  @override
  String columnsSheetItemColumns(String item, String itemCap) {
    return '$itemCap columns';
  }

  @override
  String columnsSheetSubitemColumns(String subitem, String subitemCap) {
    return '$subitemCap columns';
  }

  @override
  String columnsSheetHintEditable(String board, String boardCap) {
    return 'Drag to reorder the $board. The eye only changes this view.';
  }

  @override
  String get columnsSheetHintReadOnly => 'The eye only changes this view.';

  @override
  String columnsSheetEmptySubitems(String subitem, String subitemCap) {
    return 'No $subitem columns yet — they appear with the first $subitem.';
  }

  @override
  String get columnsSheetEmpty => 'No columns yet.';

  @override
  String get columnsSheetShowInView => 'Show in this view';

  @override
  String get columnsSheetHideInView => 'Hide in this view';

  @override
  String get columnsSheetRenameColumn => 'Rename column';

  @override
  String get columnsSheetSettings => 'Settings';

  @override
  String columnsSheetDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String columnsSheetDeleteBodyItems(
    String item,
    String itemCap,
    String board,
    String boardCap,
  ) {
    return 'Its values are removed from every $item on this $board.';
  }

  @override
  String columnsSheetDeleteBodySubitems(
    String subitem,
    String subitemCap,
    String board,
    String boardCap,
  ) {
    return 'Its values are removed from every $subitem on this $board.';
  }

  @override
  String get colSettingsNewLabel => 'New label';

  @override
  String get colSettingsNewOption => 'New option';

  @override
  String get colSettingsNameHint => 'Name';

  @override
  String colSettingsDescriptionTooLong(int max) {
    return 'Keep the description under $max characters';
  }

  @override
  String colSettingsUnitTooLong(int max) {
    return 'Keep the unit under $max characters';
  }

  @override
  String get colSettingsKeepOne => 'Keep at least one entry';

  @override
  String colSettingsTitle(String column) {
    return '$column settings';
  }

  @override
  String get colSettingsSection => 'Settings';

  @override
  String get colSettingsDescription => 'Description';

  @override
  String get colSettingsDescriptionHint => 'What goes in this column?';

  @override
  String get colSettingsLabels => 'Labels';

  @override
  String get colSettingsOptions => 'Options';

  @override
  String colSettingsDoneHint(String items, String itemsCap) {
    return '$itemsCap on a \"done\" label count as complete.';
  }

  @override
  String get colSettingsAddLabel => 'Add label';

  @override
  String get colSettingsAddOption => 'Add option';

  @override
  String get colSettingsUnit => 'Unit';

  @override
  String get colSettingsPrefix => 'Prefix';

  @override
  String get colSettingsSuffix => 'Suffix';

  @override
  String get colSettingsDecimals => 'Decimals';

  @override
  String get colSettingsAuto => 'Auto';

  @override
  String get colSettingsSummary => 'Summary';

  @override
  String get colSettingsSummarySum => 'Sum';

  @override
  String get colSettingsSummaryAvg => 'Average';

  @override
  String get colSettingsSummaryMin => 'Minimum';

  @override
  String get colSettingsSummaryMax => 'Maximum';

  @override
  String get colSettingsSummaryCount => 'Count';

  @override
  String get colSettingsMaxStars => 'Max stars';

  @override
  String get colSettingsShowFooterSummary => 'Show summary in footer';

  @override
  String colSettingsFooterHintStatus(String group, String groupCap) {
    return 'Distribution of labels under each $group';
  }

  @override
  String get colSettingsFooterHintCheckbox => 'Checked out of total, e.g. 3/8';

  @override
  String get colSettingsFooterHintPeople => 'Number of distinct assignees';

  @override
  String get colSettingsFooterHintDate => 'Earliest to latest date';

  @override
  String get colSettingsFooterHintTimeline => 'Earliest start to latest end';

  @override
  String get colSettingsCountsAsDone => 'Counts as done';

  @override
  String get ruleFieldName => 'Name';

  @override
  String ruleFieldGroup(String group, String groupCap) {
    return '$groupCap';
  }

  @override
  String get ruleFieldDeleted => 'Deleted column';

  @override
  String get ruleClearAll => 'Clear all';

  @override
  String get filterOpContains => 'contains';

  @override
  String get filterOpNotContains => 'does not contain';

  @override
  String get filterOpIs => 'is';

  @override
  String get filterOpIsNot => 'is not';

  @override
  String get filterOpIsAnyOf => 'is any of';

  @override
  String get filterOpIsNoneOf => 'is none of';

  @override
  String get filterOpIsEmpty => 'is empty';

  @override
  String get filterOpIsNotEmpty => 'is not empty';

  @override
  String get filterOpIsBefore => 'is before';

  @override
  String get filterOpIsAfter => 'is after';

  @override
  String get filterOpIsBetween => 'is between';

  @override
  String get filterOpIsChecked => 'is checked';

  @override
  String get filterOpIsNotChecked => 'is not checked';

  @override
  String get datePresetToday => 'Today';

  @override
  String get datePresetYesterday => 'Yesterday';

  @override
  String get datePresetTomorrow => 'Tomorrow';

  @override
  String get datePresetThisWeek => 'This week';

  @override
  String get datePresetLastWeek => 'Last week';

  @override
  String get datePresetNextWeek => 'Next week';

  @override
  String get datePresetThisMonth => 'This month';

  @override
  String get datePresetLastMonth => 'Last month';

  @override
  String get datePresetNextMonth => 'Next month';

  @override
  String get datePresetPast => 'In the past';

  @override
  String get datePresetFuture => 'In the future';

  @override
  String get filterSheetValuePlaceholder => 'value';

  @override
  String get filterSheetMe => 'Me';

  @override
  String get filterSheetTitle => 'Filters';

  @override
  String filterSheetMatchLabel(String items, String itemsCap) {
    return 'Show $items that match';
  }

  @override
  String get filterSheetMatchAll => 'All';

  @override
  String get filterSheetMatchAny => 'Any';

  @override
  String get filterSheetEmpty =>
      'No filters yet. Add one to narrow down what this view shows.';

  @override
  String get filterSheetWhere => 'Where';

  @override
  String get filterSheetAnd => 'And';

  @override
  String get filterSheetOr => 'Or';

  @override
  String get filterSheetAddFilter => 'Add filter';

  @override
  String get filterSheetAddAnother => 'Add another filter';

  @override
  String get filterSheetField => 'Field';

  @override
  String get filterSheetCondition => 'Condition';

  @override
  String get filterSheetValue => 'Value';

  @override
  String filterSheetGroups(String groups, String groupsCap) {
    return '$groupsCap';
  }

  @override
  String get filterSheetNothingToChoose => 'Nothing to choose from yet.';

  @override
  String get filterSheetDate => 'Date';

  @override
  String get filterSheetPickSpecificDay => 'Pick a specific day';

  @override
  String get filterSheetBetween => 'Between';

  @override
  String get filterSheetFrom => 'From';

  @override
  String get filterSheetTo => 'To';

  @override
  String get filterSheetEndBeforeStart =>
      'The end must not be before the start.';

  @override
  String get sortSheetFieldCreated => 'Created';

  @override
  String get sortSheetFieldUpdated => 'Updated';

  @override
  String get sortSheetSortBy => 'Sort by';

  @override
  String get sortSheetTitle => 'Sort';

  @override
  String sortSheetTieHint(String items, String itemsCap) {
    return '$itemsCap sort by the first rule, then ties by the next.';
  }

  @override
  String sortSheetEmpty(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return '$itemsCap follow the $board order. Add a rule to sort them.';
  }

  @override
  String get sortSheetDesc => 'Desc';

  @override
  String get sortSheetAsc => 'Asc';

  @override
  String get sortSheetAddSort => 'Add sort';

  @override
  String get sortSheetAddAnother => 'Add another';

  @override
  String get condColorsColor => 'Color';

  @override
  String get condColorsTitle => 'Conditional colors';

  @override
  String condColorsHint(String item, String itemCap) {
    return 'The first matching rule wins. Row rules tint the whole $item.';
  }

  @override
  String get condColorsEmpty =>
      'No colour rules yet. Highlight cells or rows that match a condition.';

  @override
  String get condColorsIf => 'If';

  @override
  String get condColorsCell => 'Cell';

  @override
  String get condColorsRow => 'Row';

  @override
  String get condColorsAddRule => 'Add rule';

  @override
  String get condColorsAddAnother => 'Add another rule';

  @override
  String get summaryFooterAvg => 'avg';

  @override
  String get summaryFooterMin => 'min';

  @override
  String get summaryFooterMax => 'max';

  @override
  String summaryFooterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String summaryFooterStatusCount(String label, int count) {
    return '$label: $count';
  }

  @override
  String summaryFooterNoStatus(int count) {
    return 'No status: $count';
  }

  @override
  String summaryFooterDone(int done, int total) {
    return '$done/$total done';
  }

  @override
  String get shellCreate => 'Create';

  @override
  String shellNewBoard(String board) {
    return 'New $board';
  }

  @override
  String get shellNewBoardSubtitle => 'Start from scratch or use a template';

  @override
  String shellSearchSubtitle(String boards, String items) {
    return 'Find $boards and $items by name';
  }

  @override
  String get shellSearchHint => 'Search everything';

  @override
  String get shellProfileTooltip => 'Profile and settings';

  @override
  String get shellSidebarCollapse => 'Collapse sidebar';

  @override
  String get shellSidebarExpand => 'Expand sidebar';

  @override
  String shellNoBoards(String boards) {
    return 'No $boards yet';
  }

  @override
  String get shellNavigation => 'Main navigation';

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get shortcutsSectionGeneral => 'General';

  @override
  String shortcutsSectionTable(String board, String boardCap) {
    return '$boardCap table';
  }

  @override
  String get shortcutsSearch => 'Search';

  @override
  String get shortcutsClose => 'Close a panel or dialog';

  @override
  String get shortcutsHelp => 'Show keyboard shortcuts';

  @override
  String get shortcutsMoveCell => 'Move between cells';

  @override
  String get shortcutsEditCell => 'Edit the focused cell';

  @override
  String shortcutsOpenItem(String item, String itemCap) {
    return 'Open the focused $item';
  }

  @override
  String shortcutsAddBelow(String item, String itemCap) {
    return 'Add an $item below';
  }

  @override
  String get appMisconfiguredTitle => 'This build is misconfigured';

  @override
  String get appMisconfiguredBody =>
      'It was compiled without an API address. Rebuild with\n--dart-define=API_BASE_URL=https://…';

  @override
  String boardScreenTitleFallback(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get boardScreenCancelSelection => 'Cancel selection';

  @override
  String boardScreenSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String boardScreenSubtitle(
    String context,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$context · $_temp0';
  }

  @override
  String get boardScreenAddFavorite => 'Add to favorites';

  @override
  String get boardScreenRemoveFavorite => 'Remove from favorites';

  @override
  String get boardScreenViews => 'Views';

  @override
  String boardScreenOptions(String board, String boardCap) {
    return '$boardCap options';
  }

  @override
  String boardScreenLiveSyncOffline(int seconds) {
    return 'Live sync unavailable — refreshing every ${seconds}s';
  }

  @override
  String get boardScreenQuickFind => 'Quick find';

  @override
  String get boardScreenClearQuickFind => 'Clear search';

  @override
  String get boardScreenQuickFilters => 'Quick filters';

  @override
  String get boardScreenFilters => 'Filters';

  @override
  String get boardScreenSorted => 'Sorted';

  @override
  String get boardScreenViewSaved => 'View saved';

  @override
  String get boardScreenUnsaved => 'Unsaved changes';

  @override
  String get boardScreenSaveToView => 'Save to view';

  @override
  String get boardScreenDiscard => 'Discard';

  @override
  String boardScreenArchiveItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Archive $count $items?',
      one: 'Archive 1 $item?',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveItemsBody(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return 'They disappear from the $board and can be restored from Archived $items.';
  }

  @override
  String boardScreenDeleteItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count $items?',
      one: 'Delete 1 $item?',
    );
    return '$_temp0';
  }

  @override
  String get boardScreenTrashBody =>
      'They move to the trash and are deleted for good after 30 days.';

  @override
  String boardScreenItemsUpdated(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items updated',
      one: '1 $item updated',
    );
    return '$_temp0';
  }

  @override
  String boardMenuAddGroup(String group) {
    return 'Add $group';
  }

  @override
  String get boardMenuAddColumn => 'Add column';

  @override
  String get boardMenuColumns => 'Columns';

  @override
  String get boardMenuSort => 'Sort';

  @override
  String get boardMenuConditionalColors => 'Conditional colors';

  @override
  String boardMenuSelectItems(String items, String itemsCap) {
    return 'Select $items';
  }

  @override
  String boardMenuMembers(String board, String boardCap) {
    return '$boardCap members';
  }

  @override
  String boardMenuDiscussion(String board, String boardCap) {
    return '$boardCap discussion';
  }

  @override
  String get boardMenuActivity => 'Activity log';

  @override
  String boardMenuArchived(String items, String itemsCap) {
    return 'Archived $items';
  }

  @override
  String boardMenuRename(String board, String boardCap) {
    return 'Rename $board';
  }

  @override
  String boardMenuChangeType(String board, String boardCap) {
    return 'Change $board type';
  }

  @override
  String boardMenuDuplicate(String board, String boardCap) {
    return 'Duplicate $board';
  }

  @override
  String get boardMenuSaveTemplate => 'Save as template';

  @override
  String boardMenuInfo(String board, String boardCap) {
    return '$boardCap info';
  }

  @override
  String get boardMenuExport => 'Export to CSV';

  @override
  String boardMenuArchive(String board, String boardCap) {
    return 'Archive $board';
  }

  @override
  String boardMenuDelete(String board, String boardCap) {
    return 'Delete $board';
  }

  @override
  String boardScreenInfoLine(String workspace, String type) {
    return '$workspace · $type';
  }

  @override
  String boardScreenGroupCount(int count, String group, String groups) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $groups',
      one: '1 $group',
    );
    return '$_temp0';
  }

  @override
  String boardScreenItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String boardScreenColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns',
      one: '1 column',
    );
    return '$_temp0';
  }

  @override
  String boardScreenSubitemColumnCount(int count, String subitem) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $subitem columns',
      one: '1 $subitem column',
    );
    return '$_temp0';
  }

  @override
  String boardScreenViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count views',
      one: '1 view',
    );
    return '$_temp0';
  }

  @override
  String boardScreenCsvCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'CSV copied to clipboard ($count rows)',
      one: 'CSV copied to clipboard (1 row)',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveNamed(String name) {
    return 'Archive \"$name\"?';
  }

  @override
  String boardScreenDeleteNamed(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String boardScreenArchiveBoardBody(String board, String boardCap) {
    return 'The $board disappears from lists. Its data is kept and it can be restored any time.';
  }

  @override
  String boardScreenDeleteBoardBody(
    int count,
    String board,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The $board and its $count $items move to the trash and are deleted for good after 30 days.',
      one:
          'The $board and its $item move to the trash and are deleted for good after 30 days.',
      zero:
          'The $board moves to the trash and is deleted for good after 30 days.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenBoardType(String board, String boardCap) {
    return '$boardCap type';
  }

  @override
  String boardScreenNowMain(String board, String boardCap) {
    return '$boardCap is now visible to everyone in the account';
  }

  @override
  String boardScreenNowPrivate(String board, String boardCap) {
    return '$boardCap is now private — members only';
  }

  @override
  String boardScreenNowShareable(String board, String boardCap) {
    return '$boardCap is now shareable — members only';
  }

  @override
  String boardScreenNewGroup(String group) {
    return 'New $group';
  }

  @override
  String boardScreenGroupName(String group, String groupCap) {
    return '$groupCap name';
  }

  @override
  String get boardScreenWhichStatus => 'Which status column?';

  @override
  String boardScreenExpandGroup(String group, String groupCap) {
    return 'Expand $group';
  }

  @override
  String boardScreenCollapseGroup(String group, String groupCap) {
    return 'Collapse $group';
  }

  @override
  String boardScreenRenameGroup(String group, String groupCap) {
    return 'Rename $group';
  }

  @override
  String boardScreenGroupOptions(String group, String groupCap) {
    return '$groupCap options';
  }

  @override
  String get boardScreenChangeColor => 'Change color';

  @override
  String boardScreenDeleteGroup(String group, String groupCap) {
    return 'Delete $group';
  }

  @override
  String boardScreenDeleteGroupEmpty(String group, String groupCap) {
    return 'The $group will be removed.';
  }

  @override
  String boardScreenDeleteGroupBody(
    int count,
    String group,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This deletes the $group and its $count $items.',
      one: 'This deletes the $group and its $item.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenGroupFiltered(int visible, int total) {
    return '$visible of $total';
  }

  @override
  String boardScreenGroupColor(String group, String groupCap) {
    return '$groupCap color';
  }

  @override
  String boardScreenUpdatesCount(int count, String update, String updates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $updates',
      one: '1 $update',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNewSubitem(String subitem, String subitemCap) {
    return 'New $subitem';
  }

  @override
  String boardScreenSubitemName(String subitem, String subitemCap) {
    return '$subitemCap name';
  }

  @override
  String boardScreenNewItem(String item) {
    return 'New $item';
  }

  @override
  String boardScreenOpenItem(String item, String itemCap) {
    return 'Open $item';
  }

  @override
  String boardScreenItemOptions(String item, String itemCap) {
    return '$itemCap options';
  }

  @override
  String boardScreenRenameItem(String item, String itemCap) {
    return 'Rename $item';
  }

  @override
  String boardScreenRenameSubitem(String subitem, String subitemCap) {
    return 'Rename $subitem';
  }

  @override
  String boardScreenAddSubitem(String subitem, String subitemCap) {
    return 'Add $subitem';
  }

  @override
  String boardScreenMoveToGroup(String group, String groupCap) {
    return 'Move to $group';
  }

  @override
  String boardScreenMoveToBoard(String board, String boardCap) {
    return 'Move to $board';
  }

  @override
  String boardScreenArchiveSubtitle(String board, String boardCap) {
    return 'Hidden from the $board, restorable any time';
  }

  @override
  String boardScreenDeleteItemBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'It moves to the trash and is deleted for good after 30 days. Its $count $subitems go with it.',
      one:
          'It moves to the trash and is deleted for good after 30 days. Its $subitem goes with it.',
      zero: 'It moves to the trash and is deleted for good after 30 days.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNoOtherGroup(String group, String groupCap) {
    return 'There is no other $group to move to';
  }

  @override
  String get boardScreenMoveTo => 'Move to';

  @override
  String boardScreenAddItem(String item) {
    return 'Add $item';
  }

  @override
  String boardScreenItemName(String item, String itemCap) {
    return '$itemCap name';
  }

  @override
  String gridItemColumn(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String gridResizeColumn(String column) {
    return 'Resize $column';
  }

  @override
  String gridSelectRow(String name) {
    return 'Select $name';
  }

  @override
  String gridLabel(
    int rows,
    String board,
    String boardCap,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows $items',
      one: '1 $item',
    );
    return '$boardCap table, $_temp0';
  }

  @override
  String itemUpdateTimeEdited(String time) {
    return '$time · edited';
  }

  @override
  String get itemUpdateBookmark => 'Bookmark';

  @override
  String get itemUpdateRemoveBookmark => 'Remove bookmark';

  @override
  String itemUpdateActions(String update, String updateCap) {
    return '$updateCap actions';
  }

  @override
  String itemUpdateEditTitle(String update, String updateCap) {
    return 'Edit $update';
  }

  @override
  String itemUpdateEditHint(String update, String updateCap) {
    return 'Edit your $update…';
  }

  @override
  String itemUpdateDeleteTitle(String update, String updateCap) {
    return 'Delete this $update?';
  }

  @override
  String itemUpdateDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count replies will be deleted too.',
      one: 'Its 1 reply will be deleted too.',
      zero: 'This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get itemUpdateLinkCopied => 'Link copied';

  @override
  String get itemUpdateReact => 'React';

  @override
  String get itemUpdateAddReaction => 'Add reaction';

  @override
  String get itemUpdateReply => 'Reply';

  @override
  String itemComposerReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get itemComposerCancelReply => 'Cancel reply';

  @override
  String get itemComposerAttach => 'Attach a file';

  @override
  String get itemComposerBold => 'Bold';

  @override
  String get itemComposerItalic => 'Italic';

  @override
  String get itemComposerStrikethrough => 'Strikethrough';

  @override
  String get itemComposerCode => 'Code';

  @override
  String get itemComposerLink => 'Link';

  @override
  String get itemComposerBulletList => 'Bullet list';

  @override
  String get itemComposerNumberedList => 'Numbered list';

  @override
  String itemComposerMentionEveryone(String board, String boardCap) {
    return 'Everyone on this $board';
  }

  @override
  String itemComposerMentionEveryoneHint(String board, String boardCap) {
    return 'Notifies every member of this $board';
  }

  @override
  String get homeSwitchAccount => 'Switch account';

  @override
  String get homeGoodMorning => 'Good morning,';

  @override
  String get homeGoodAfternoon => 'Good afternoon,';

  @override
  String get homeGoodEvening => 'Good evening,';

  @override
  String get homeYourAccounts => 'Your accounts';

  @override
  String get homeSetupTitle => 'Finish setting up';

  @override
  String get homeSetupSubtitle => 'A few steps to get the most out of Dayflow';

  @override
  String homeSetupCreateFirstBoard(String board) {
    return 'Create your first $board';
  }

  @override
  String get homeSetupCreateFirstBoardHint =>
      'Every great project starts with a plan';

  @override
  String get homeSetupGetStartedBasics => 'Get started with basics';

  @override
  String get homeSetupGetStartedBasicsHint => 'Learn how to create a workflow';

  @override
  String get homeSetupUnlockFullExperience => 'Unlock the full experience';

  @override
  String get homeSetupUnlockFullExperienceHint => 'Try Dayflow on your desktop';

  @override
  String homeFavoritesEmptyTitle(String boards) {
    return 'Star the $boards you use most';
  }

  @override
  String get homeFavoritesEmptyBody =>
      'They will show up right here for quick access';

  @override
  String get homeRecentlyVisited => 'Recently visited';

  @override
  String get homeAddToFavorites => 'Add to favorites';

  @override
  String get homeRemoveFromFavorites => 'Remove from favorites';

  @override
  String myWorkHideDone(String items, String itemsCap) {
    return 'Hide done $items';
  }

  @override
  String myWorkShowingDone(String items, String itemsCap) {
    return 'Showing done $items';
  }

  @override
  String myWorkBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String myWorkBoardsFiltered(String boards, String boardsCap) {
    return '$boardsCap (filtered)';
  }

  @override
  String get myWorkOverdue => 'Overdue';

  @override
  String get myWorkToday => 'Today';

  @override
  String get myWorkThisWeek => 'This week';

  @override
  String get myWorkLater => 'Later';

  @override
  String get myWorkNoDate => 'No date';

  @override
  String get myWorkDone => 'Done';

  @override
  String myWorkVisibleBoards(String boards, String boardsCap) {
    return 'Visible $boards';
  }

  @override
  String myWorkEmptyFilteredTitle(String boards, String boardsCap) {
    return 'Nothing on the visible $boards';
  }

  @override
  String myWorkEmptyFilteredBody(String boards, String boardsCap) {
    return 'Adjust the $boards filter to see more.';
  }

  @override
  String myWorkEmptyTitle(String items, String itemsCap) {
    return 'Well done!\nYou don\'t have any $items here.';
  }

  @override
  String myWorkEmptyBody(
    String items,
    String itemsCap,
    String boards,
    String boardsCap,
  ) {
    return 'For $items to appear in My Work, you need a People\ncolumn in the relevant $boards.';
  }

  @override
  String myWorkEmptyCompletedBody(
    int count,
    String item,
    String items,
    String boards,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You\'ve completed $count $items.\nFor $items to appear here, you need a People column\nin the relevant $boards.',
      one:
          'You\'ve completed 1 $item.\nFor $items to appear here, you need a People column\nin the relevant $boards.',
    );
    return '$_temp0';
  }

  @override
  String notificationsAssigned(String actor, String item) {
    return '$actor assigned you to \"$item\"';
  }

  @override
  String notificationsMentioned(String actor, String item) {
    return '$actor mentioned you in \"$item\"';
  }

  @override
  String notificationsReplied(String actor, String update, String updateCap) {
    return '$actor replied to your $update';
  }

  @override
  String notificationsNewUpdate(String item, String update, String updateCap) {
    return 'New $update on \"$item\"';
  }

  @override
  String notificationsBoardInvite(String actor, String board) {
    return '$actor invited you to \"$board\"';
  }

  @override
  String notificationsAccountInvite(String actor) {
    return '$actor invited you to their account';
  }

  @override
  String get notificationsFilterAll => 'All';

  @override
  String get notificationsFilterUnread => 'Unread';

  @override
  String get notificationsFilterMentioned => 'I was mentioned';

  @override
  String get notificationsFilterAssigned => 'Assigned to me';

  @override
  String get notificationsSearchHint => 'Search notifications';

  @override
  String get notificationsStopSearching => 'Stop searching';

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notificationsEmptyFilteredTitle => 'Nothing matches';

  @override
  String get notificationsEmptyTitle => 'Ready, set, get notified!';

  @override
  String get notificationsEmptyFilteredBody =>
      'Try a different filter or search term.';

  @override
  String get notificationsEmptyBody =>
      'Here\'s where you\'ll get notified every time\nsomething important happens.';

  @override
  String searchHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Search $boards and $items';
  }

  @override
  String get searchMinChars => 'Type at least two characters';

  @override
  String searchNoMatches(String query) {
    return 'No matches for \"$query\"';
  }

  @override
  String searchBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String searchItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String feedTitle(String update, String updateCap) {
    return '$updateCap feed';
  }

  @override
  String feedTitleWithCount(int count, String update, String updateCap) {
    return '$updateCap feed ($count)';
  }

  @override
  String get feedShowEverything => 'Show everything';

  @override
  String get feedBookmarksOnly => 'Bookmarks only';

  @override
  String feedFilterByBoard(String board, String boardCap) {
    return 'Filter by $board';
  }

  @override
  String get feedNoBookmarks => 'No bookmarks yet';

  @override
  String feedNoUpdates(String updates, String updatesCap) {
    return 'No $updates yet';
  }

  @override
  String feedNoBookmarksBody(String update, String updateCap) {
    return 'Bookmark an $update to find it here later.';
  }

  @override
  String feedNoUpdatesBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
  ) {
    return '$updatesCap from every $board land here.';
  }

  @override
  String feedAllBoards(String boards, String boardsCap) {
    return 'All $boards';
  }

  @override
  String get membersTitle => 'Members';

  @override
  String get membersInvite => 'Invite';

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String membersActiveDeactivated(int active, int deactivated) {
    return '$active active · $deactivated deactivated';
  }

  @override
  String get membersPendingInvitations => 'Pending invitations';

  @override
  String get membersInviteTeammates => 'Invite teammates';

  @override
  String membersInvitationSent(String email) {
    return 'Invitation sent to $email';
  }

  @override
  String get membersInviteTitle => 'Invite a teammate';

  @override
  String get membersEmailLabel => 'Email address';

  @override
  String get membersSendInvitation => 'Send invitation';

  @override
  String get membersChangeRole => 'Change role';

  @override
  String get membersYouSuffix => '(you)';

  @override
  String get membersDeactivatedBadge => 'Deactivated';

  @override
  String get membersOptions => 'Member options';

  @override
  String get membersReactivate => 'Reactivate';

  @override
  String get membersDeactivate => 'Deactivate';

  @override
  String get membersRemoveFromAccount => 'Remove from account';

  @override
  String membersRoleChanged(String name, String role) {
    return '$name is now $role';
  }

  @override
  String membersDeactivateTitle(String name) {
    return 'Deactivate $name?';
  }

  @override
  String membersDeactivateBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'They won\'t be able to sign in to this account until reactivated. Their $items and $updates stay.';
  }

  @override
  String membersDeactivated(String name) {
    return '$name deactivated';
  }

  @override
  String membersReactivated(String name) {
    return '$name reactivated';
  }

  @override
  String membersRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String membersRemoveBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'They lose access to this account. Their $items and $updates stay.';
  }

  @override
  String membersRemoved(String name) {
    return '$name removed';
  }

  @override
  String membersInvitedAs(String role) {
    return 'Invited as $role · pending';
  }

  @override
  String get membersCopyInviteLink => 'Copy invite link';

  @override
  String get membersInviteLinkCopied => 'Invite link copied';

  @override
  String get membersRevoke => 'Revoke';

  @override
  String get membersRoleAdmin => 'Admin';

  @override
  String get membersRoleMember => 'Member';

  @override
  String get membersRoleViewer => 'Viewer';

  @override
  String get membersRoleGuest => 'Guest';

  @override
  String get membersRoleAdminBlurb => 'Full access, can manage members';

  @override
  String membersRoleMemberBlurb(String boards, String boardsCap) {
    return 'Can create and edit $boards';
  }

  @override
  String get membersRoleViewerBlurb => 'Read-only access';

  @override
  String membersRoleGuestBlurb(String boards, String boardsCap) {
    return 'Only sees shareable $boards they\'re added to';
  }

  @override
  String get archiveTitle => 'Archive & trash';

  @override
  String get archiveTabArchive => 'Archive';

  @override
  String get archiveTabTrash => 'Trash';

  @override
  String archiveDeleteTitle(String name) {
    return 'Delete \"$name\" permanently?';
  }

  @override
  String get archiveDeleteBody => 'This cannot be undone.';

  @override
  String get archiveDeletePermanently => 'Delete permanently';

  @override
  String archiveRestored(String name) {
    return 'Restored \"$name\"';
  }

  @override
  String archiveDeleted(String name) {
    return 'Deleted \"$name\" permanently';
  }

  @override
  String archiveBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String archiveItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get archiveStampArchived => 'Archived';

  @override
  String get archiveStampDeleted => 'Deleted';

  @override
  String get archiveStampArchivedJustNow => 'Archived just now';

  @override
  String get archiveStampDeletedJustNow => 'Deleted just now';

  @override
  String archiveStampArchivedAgo(String time) {
    return 'Archived $time ago';
  }

  @override
  String archiveStampDeletedAgo(String time) {
    return 'Deleted $time ago';
  }

  @override
  String get archiveStampArchivedYesterday => 'Archived yesterday';

  @override
  String get archiveStampDeletedYesterday => 'Deleted yesterday';

  @override
  String archiveStampArchivedOn(String date) {
    return 'Archived on $date';
  }

  @override
  String archiveStampDeletedOn(String date) {
    return 'Deleted on $date';
  }

  @override
  String get archivePurgedSoon => 'purged soon';

  @override
  String archivePurgedIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'purged in $count days',
      one: 'purged in 1 day',
    );
    return '$_temp0';
  }

  @override
  String archivePrivateBoard(String board, String boardCap) {
    return 'Private $board';
  }

  @override
  String archiveShareableBoard(String board, String boardCap) {
    return 'Shareable $board';
  }

  @override
  String archiveBoardMeta(
    String workspace,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$workspace · $_temp0';
  }

  @override
  String archiveInParent(String name) {
    return 'in $name';
  }

  @override
  String get archiveTrashEmptyTitle => 'The trash is empty';

  @override
  String get archiveEmptyTitle => 'Nothing in the archive';

  @override
  String archiveTrashEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Deleted $boards and $items stay here for 30 days\nbefore they are purged for good.';
  }

  @override
  String archiveEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Archived $boards and $items show up here,\nready to restore whenever you need them.';
  }

  @override
  String get activityTitle => 'Activity';

  @override
  String get activityGroupAll => 'All';

  @override
  String activityGroupItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get activityGroupValues => 'Values';

  @override
  String get activityGroupStructure => 'Structure';

  @override
  String activityGroupBoard(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get activityPerson => 'Person';

  @override
  String get activityFilterByPerson => 'Filter by person';

  @override
  String get activityAnyone => 'Anyone';

  @override
  String get activityUndoTitle => 'Undo this change?';

  @override
  String activityUndoBody(String change) {
    return 'This reverts \"$change\". The undo is logged too.';
  }

  @override
  String get activityUndo => 'Undo';

  @override
  String get activityChangeUndone => 'Change undone';

  @override
  String get activityUndoneTag => 'Undone';

  @override
  String get activityLoading => 'Loading…';

  @override
  String get activityLoadMore => 'Load more';

  @override
  String get activityBeginningOfLog => 'Beginning of the log';

  @override
  String get activityEmptyFilteredTitle => 'Nothing matches this filter';

  @override
  String get activityEmptyTitle => 'No activity yet';

  @override
  String get activityEmptyFilteredBody => 'Try another group or person.';

  @override
  String activityEmptyBody(String board, String boardCap) {
    return 'Every change on this $board is recorded here,\nand recent ones can be undone.';
  }

  @override
  String get activityLoadOlder => 'Load older activity';

  @override
  String get activityValueYes => 'Yes';

  @override
  String get activityValueNo => 'No';

  @override
  String get activityValueChecked => 'Checked';

  @override
  String get activityValueUnchecked => 'Unchecked';

  @override
  String activityValueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count values',
      one: '1 value',
    );
    return '$_temp0';
  }

  @override
  String activityValuePeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String activityValueTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '1 tag',
    );
    return '$_temp0';
  }

  @override
  String activityValueFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String activityItemCreated(String actor, String item, String itemCap) {
    return '$actor created this $item';
  }

  @override
  String activitySubitemAdded(String actor, String subitem, String subitemCap) {
    return '$actor added a $subitem';
  }

  @override
  String activityItemRenamedTo(String actor, String name) {
    return '$actor renamed it to \"$name\"';
  }

  @override
  String activityItemMoved(String actor, String group, String groupCap) {
    return '$actor moved it to another $group';
  }

  @override
  String activityItemMovedToBoard(String actor, String board, String boardCap) {
    return '$actor moved it to another $board';
  }

  @override
  String activityItemDuplicated(String actor, String item, String itemCap) {
    return '$actor duplicated an $item';
  }

  @override
  String activityItemArchived(String actor) {
    return '$actor archived it';
  }

  @override
  String activityItemTrashed(String actor) {
    return '$actor deleted it';
  }

  @override
  String activityItemRestored(String actor) {
    return '$actor restored it';
  }

  @override
  String activityColumnValueChanged(String actor, String column) {
    return '$actor changed $column';
  }

  @override
  String activityValueChanged(String actor) {
    return '$actor changed a column value';
  }

  @override
  String activityBoardCreated(String actor, String board, String boardCap) {
    return '$actor created the $board';
  }

  @override
  String activityBoardRenamed(
    String actor,
    String name,
    String board,
    String boardCap,
  ) {
    return '$actor renamed the $board to \"$name\"';
  }

  @override
  String activityBoardArchived(String actor, String board, String boardCap) {
    return '$actor archived the $board';
  }

  @override
  String activityBoardTrashed(String actor, String board, String boardCap) {
    return '$actor deleted the $board';
  }

  @override
  String activityBoardRestored(String actor, String board, String boardCap) {
    return '$actor restored the $board';
  }

  @override
  String activityGroupCreated(String actor, String group, String groupCap) {
    return '$actor added a $group';
  }

  @override
  String activityGroupRenamed(
    String actor,
    String name,
    String group,
    String groupCap,
  ) {
    return '$actor renamed a $group to \"$name\"';
  }

  @override
  String activityGroupDeleted(String actor, String group, String groupCap) {
    return '$actor deleted a $group';
  }

  @override
  String activityColumnCreated(String actor, String name) {
    return '$actor added the column \"$name\"';
  }

  @override
  String activityColumnRenamed(String actor, String name) {
    return '$actor renamed a column to \"$name\"';
  }

  @override
  String activityColumnMoved(String actor) {
    return '$actor reordered columns';
  }

  @override
  String activityColumnDeleted(String actor, String name) {
    return '$actor deleted the column \"$name\"';
  }

  @override
  String activityMemberAdded(String actor) {
    return '$actor added a member';
  }

  @override
  String activityMemberRemoved(String actor) {
    return '$actor removed a member';
  }

  @override
  String activityUndone(String actor) {
    return '$actor undid a change';
  }

  @override
  String activityOther(String actor, String event) {
    return '$actor $event';
  }

  @override
  String activityFeedItemCreated(String actor, String item) {
    return '$actor created \"$item\"';
  }

  @override
  String activityFeedSubitemAdded(
    String actor,
    String item,
    String subitem,
    String subitemCap,
  ) {
    return '$actor added $subitem \"$item\"';
  }

  @override
  String activityFeedItemRenamed(String actor, String from, String to) {
    return '$actor renamed \"$from\" to \"$to\"';
  }

  @override
  String activityFeedItemMoved(
    String actor,
    String item,
    String group,
    String groupCap,
  ) {
    return '$actor moved \"$item\" to another $group';
  }

  @override
  String activityFeedItemArchived(String actor, String item) {
    return '$actor archived \"$item\"';
  }

  @override
  String activityFeedItemTrashed(String actor, String item) {
    return '$actor deleted \"$item\"';
  }

  @override
  String activityFeedItemRestored(String actor, String item) {
    return '$actor restored \"$item\"';
  }

  @override
  String activityFeedItemDuplicated(String actor, String name) {
    return '$actor duplicated \"$name\"';
  }

  @override
  String activityFeedColumnValueChanged(
    String actor,
    String column,
    String item,
  ) {
    return '$actor changed $column on \"$item\"';
  }

  @override
  String activityFeedValueChanged(String actor, String item) {
    return '$actor changed a value on \"$item\"';
  }

  @override
  String itemRenameTitle(String item, String itemCap) {
    return 'Rename $item';
  }

  @override
  String itemArchivedToast(String name) {
    return 'Archived \"$name\"';
  }

  @override
  String itemTrashedToast(String name) {
    return 'Moved \"$name\" to the trash';
  }

  @override
  String itemDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String itemDeleteBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'It and its $count $subitems move to the trash and are deleted for good after 30 days unless you restore them.',
      one:
          'It and its 1 $subitem move to the trash and are deleted for good after 30 days unless you restore them.',
      zero:
          'It moves to the trash and is deleted for good after 30 days unless you restore it.',
    );
    return '$_temp0';
  }

  @override
  String itemCreatedAgo(String time) {
    return 'created $time';
  }

  @override
  String itemTitleFallback(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String itemOpenBoard(String board, String boardCap) {
    return 'Open $board';
  }

  @override
  String get itemTabColumns => 'Columns';

  @override
  String itemTabUpdates(String updatesCap) {
    return '$updatesCap';
  }

  @override
  String itemTabUpdatesCount(int count, String updatesCap) {
    return '$updatesCap ($count)';
  }

  @override
  String get itemTabFiles => 'Files';

  @override
  String itemTabSubitemsCount(int count, String subitemsCap) {
    return '$subitemsCap ($count)';
  }

  @override
  String itemInParent(String name) {
    return 'in $name';
  }

  @override
  String itemParentFallback(String item, String itemCap) {
    return 'parent $item';
  }

  @override
  String itemSetColumn(String column) {
    return 'Set $column';
  }

  @override
  String get itemActivityUndone => 'undone';

  @override
  String itemUpdatesEmptyTitle(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'Write the first $update in this $item';
  }

  @override
  String get itemUpdatesEmptyBody =>
      'Mention someone or upload files to share\nwith your team';

  @override
  String itemWriteUpdateHint(String update, String updateCap) {
    return 'Write an $update… (@name to mention)';
  }

  @override
  String get itemWriteReplyHint => 'Write a reply…';

  @override
  String itemFilesEmptyTitle(String item, String itemCap) {
    return 'There are no files in this $item';
  }

  @override
  String itemFilesEmptyBody(String item, String itemCap) {
    return 'Upload files to keep everything for this\n$item in one place.';
  }

  @override
  String get itemUploadFile => 'Upload file';

  @override
  String get itemDeleteFile => 'Delete file';

  @override
  String itemSubitemsEmptyTitle(String subitems, String subitemsCap) {
    return 'No $subitems yet';
  }

  @override
  String itemSubitemsEmptyBody(String item, String itemCap) {
    return 'Break this $item into smaller steps\nyou can track one by one.';
  }

  @override
  String itemSubitemsEmptyReadOnly(String item, String itemCap) {
    return 'This $item has not been broken into steps.';
  }

  @override
  String itemSubitemActions(String subitem, String subitemCap) {
    return '$subitemCap actions';
  }

  @override
  String itemAddSubitem(String subitem, String subitemCap) {
    return 'Add $subitem';
  }

  @override
  String get itemSetShort => 'Set';

  @override
  String get termWorkspace => 'workspace';

  @override
  String get termWorkspaces => 'workspaces';

  @override
  String get termBoard => 'board';

  @override
  String get termBoards => 'boards';

  @override
  String get termGroup => 'group';

  @override
  String get termGroups => 'groups';

  @override
  String get termItem => 'item';

  @override
  String get termItems => 'items';

  @override
  String get termSubitem => 'subitem';

  @override
  String get termSubitems => 'subitems';

  @override
  String get termUpdate => 'update';

  @override
  String get termUpdates => 'updates';

  @override
  String get orgSettingsTitle => 'Organisation settings';

  @override
  String get orgSettingsEntrySubtitle =>
      'Branding, terminology, region and features';

  @override
  String get orgReadOnly => 'Only admins can change these settings.';

  @override
  String get orgBranding => 'Branding';

  @override
  String get orgDisplayName => 'Display name';

  @override
  String get orgLogo => 'Logo';

  @override
  String get orgLogoUpload => 'Upload logo';

  @override
  String get orgLogoRemove => 'Remove logo';

  @override
  String get orgPrimaryColor => 'Primary colour';

  @override
  String get orgAccentColor => 'Accent colour';

  @override
  String get orgColorHint => '#RRGGBB, empty for the default';

  @override
  String get orgColorInvalid => 'Use a #RRGGBB colour';

  @override
  String orgContrastLow(String ratio, String min) {
    return 'Contrast $ratio:1 with white text, needs $min:1';
  }

  @override
  String orgContrastOk(String ratio) {
    return 'Contrast $ratio:1 with white text';
  }

  @override
  String get orgLoginMessage => 'Login screen message';

  @override
  String get orgTerminology => 'Terminology';

  @override
  String get orgTerminologyHint =>
      'Rename the core nouns for everyone in this organisation. Leave a field empty to keep the default.';

  @override
  String get orgTerminologyLanguage => 'Terms for';

  @override
  String get orgSingular => 'Singular';

  @override
  String get orgPlural => 'Plural';

  @override
  String get orgLocale => 'Language & region';

  @override
  String get orgDefaultLanguage => 'Default language';

  @override
  String get orgTimezone => 'Time zone';

  @override
  String get orgTimezoneHint => 'IANA name, e.g. Africa/Addis_Ababa';

  @override
  String get orgCalendar => 'Calendar';

  @override
  String get orgCalendarGregorian => 'Gregorian';

  @override
  String get orgCalendarEthiopian => 'Ethiopian';

  @override
  String get orgCalendarBoth => 'Both';

  @override
  String get orgWeekStart => 'Week starts on';

  @override
  String get orgWeekMonday => 'Monday';

  @override
  String get orgWeekSunday => 'Sunday';

  @override
  String get orgWeekSaturday => 'Saturday';

  @override
  String get orgDateFormat => 'Date format';

  @override
  String get orgNumberFormat => 'Number format';

  @override
  String get orgFormatLocale => 'Follow the language';

  @override
  String get orgCurrency => 'Default currency';

  @override
  String get orgCurrencyHint => 'ISO 4217 code, e.g. ETB';

  @override
  String get orgFeatures => 'Features';

  @override
  String get orgFeaturesHint =>
      'Modules that are off are hidden in the app and refused by the server.';

  @override
  String get orgFeatureAutomations => 'Automations';

  @override
  String get orgFeatureAgile => 'Agile: sprints & reports';

  @override
  String get orgFeatureTimeTracking => 'Time tracking';

  @override
  String get orgFeatureFormulas => 'Formulas';

  @override
  String get orgFeaturePublicApi => 'Public API & tokens';

  @override
  String get orgFeatureWebhooks => 'Webhooks';

  @override
  String get orgFeatureImportExport => 'Import & export';

  @override
  String get orgFeatureSso => 'Single sign-on';

  @override
  String get orgSave => 'Save changes';

  @override
  String get orgSaved => 'Organisation settings saved';

  @override
  String get languageAmharic => 'አማርኛ (Amharic)';

  @override
  String get settingsTimezone => 'Time zone';

  @override
  String get settingsCalendarDisplay => 'Calendar';

  @override
  String settingsFollowOrg(String value) {
    return 'Organisation default ($value)';
  }

  @override
  String fileVersionBadge(int number) {
    return 'v$number';
  }

  @override
  String get fileVersionsTitle => 'Version history';

  @override
  String get fileVersionsOpen => 'Versions';

  @override
  String get fileVersionUpload => 'Upload new version';

  @override
  String get fileVersionChangeNote => 'Change note';

  @override
  String get fileVersionChangeNoteHint => 'What changed in this version?';

  @override
  String get fileVersionCurrent => 'Current';

  @override
  String get fileVersionRestore => 'Restore';

  @override
  String fileVersionRestored(int number) {
    return 'Restored v$number as the current version';
  }

  @override
  String fileVersionRestoredFrom(int number) {
    return 'Restored from v$number';
  }

  @override
  String get fileVersionDelete => 'Delete version';

  @override
  String fileVersionDeleteConfirm(int number) {
    return 'Delete v$number? This can\'t be undone.';
  }

  @override
  String get fileVersionDownload => 'Copy download link';

  @override
  String get fileVersionEditNote => 'Edit note';

  @override
  String fileVersionUploaded(int number) {
    return 'Uploaded v$number';
  }

  @override
  String fileVersionMeta(String name, String date, String size) {
    return '$name · $date · $size';
  }

  @override
  String get fileLockCheckOut => 'Check out';

  @override
  String get fileLockRelease => 'Release';

  @override
  String get fileLockBreak => 'Break lock';

  @override
  String fileLockedBy(String name, String time) {
    return 'Checked out by $name until $time';
  }

  @override
  String fileLockedByYou(String time) {
    return 'You have this file checked out until $time';
  }

  @override
  String fileLockHint(String board) {
    return 'Checking out stops others on this $board from uploading new versions until you release it.';
  }

  @override
  String activityFileVersionAdded(String actor, int number, String file) {
    return '$actor uploaded v$number of $file';
  }

  @override
  String activityFileVersionRestored(
    String actor,
    int from,
    int number,
    String file,
  ) {
    return '$actor restored v$from of $file as v$number';
  }

  @override
  String get datePresetThisQuarter => 'This quarter';

  @override
  String get datePresetLastQuarter => 'Last quarter';

  @override
  String get datePresetNextQuarter => 'Next quarter';

  @override
  String get datePresetThisYear => 'This year';

  @override
  String get datePresetLastYear => 'Last year';

  @override
  String get datePresetNextYear => 'Next year';

  @override
  String get datePresetThisEfy => 'This fiscal year (EFY)';

  @override
  String get datePresetLastEfy => 'Last fiscal year (EFY)';

  @override
  String get datePresetNextEfy => 'Next fiscal year (EFY)';

  @override
  String get datePresetThisEfyQuarter => 'This EFY quarter';

  @override
  String get datePresetLastEfyQuarter => 'Last EFY quarter';

  @override
  String get datePresetNextEfyQuarter => 'Next EFY quarter';

  @override
  String get ecClockDay => 'day';

  @override
  String get ecClockNight => 'night';

  @override
  String get ecPickerChooseMonth => 'Choose month';

  @override
  String get ecPickerPreviousMonth => 'Previous month';

  @override
  String get ecPickerNextMonth => 'Next month';

  @override
  String get ecPickerPreviousYear => 'Previous year';

  @override
  String get ecPickerNextYear => 'Next year';

  @override
  String ecPickerGregorianHint(String date) {
    return 'Gregorian: $date';
  }

  @override
  String get packsTitle => 'Solution packs';

  @override
  String get packsEntrySubtitle =>
      'Install, upgrade and export ready-made setups';

  @override
  String get packsAdminOnly => 'Only admins can manage solution packs.';

  @override
  String get packsTabGallery => 'Gallery';

  @override
  String get packsTabInstalled => 'Installed';

  @override
  String get packsTabExport => 'Export';

  @override
  String get packsTemplateBadge => 'Template';

  @override
  String packsVersion(String version) {
    return 'Version $version';
  }

  @override
  String packsNounCount(int count, String one, String many) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $many',
      one: '1 $one',
    );
    return '$_temp0';
  }

  @override
  String packsColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columns',
      one: '1 column',
    );
    return '$_temp0';
  }

  @override
  String packsViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count views',
      one: '1 view',
    );
    return '$_temp0';
  }

  @override
  String packsAutomationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count automations',
      one: '1 automation',
    );
    return '$_temp0';
  }

  @override
  String packsWorkflowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workflows',
      one: '1 workflow',
    );
    return '$_temp0';
  }

  @override
  String packsTeamCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count teams',
      one: '1 team',
    );
    return '$_temp0';
  }

  @override
  String packsFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String get packsPreview => 'Preview';

  @override
  String get packsInstall => 'Install';

  @override
  String packsUpgradeTo(String version) {
    return 'Upgrade to $version';
  }

  @override
  String get packsImportFile => 'Install from file…';

  @override
  String get packsInvalidFile => 'This file is not a solution pack.';

  @override
  String packsPreviewTitle(String name) {
    return 'Install $name?';
  }

  @override
  String packsUpgradeTitle(String name, String from, String to) {
    return 'Upgrade $name from $from to $to?';
  }

  @override
  String get packsWillCreate => 'Will create';

  @override
  String get packsNothingNew => 'Nothing new to add.';

  @override
  String packsMissingFeatures(String features) {
    return 'Switched off in this organisation: $features. Turn them on in Organisation settings first.';
  }

  @override
  String packsConflict(String noun, String name) {
    return 'A $noun named “$name” already exists.';
  }

  @override
  String get packsRenameOnConflict => 'Create with a new name instead';

  @override
  String packsRenamedTo(String name) {
    return 'Will be created as “$name”.';
  }

  @override
  String packsIncludeSampleItems(String items) {
    return 'Add sample $items';
  }

  @override
  String packsSettingsChange(String sections) {
    return 'Changes organisation settings: $sections';
  }

  @override
  String get packsUpgradeNote =>
      'An upgrade only adds what is new. Everything you changed, and all your data, stays as it is.';

  @override
  String packsSkipped(String list) {
    return 'Deleted since the last install, not recreated: $list';
  }

  @override
  String get packsInstalling => 'Installing…';

  @override
  String packsInstalledToast(String name) {
    return '$name installed';
  }

  @override
  String get packsNoneInstalled => 'No packs installed yet.';

  @override
  String packsInstalledOn(String date) {
    return 'Installed $date';
  }

  @override
  String get packsUpToDate => 'Up to date';

  @override
  String packsExportHint(String workspaces, String boards, String items) {
    return 'Choose $workspaces and $boards to package as a pack another organisation can install. People, files and links between $items are not included.';
  }

  @override
  String get packsExportName => 'Pack name';

  @override
  String get packsExportVersion => 'Version';

  @override
  String packsExportIncludeItems(String items) {
    return 'Include $items';
  }

  @override
  String get packsExportIncludeSettings =>
      'Include terminology, region and feature settings';

  @override
  String get packsExportButton => 'Export pack';

  @override
  String get packsExportSaved => 'Pack saved';

  @override
  String get packsExportCopied => 'Pack copied to the clipboard';

  @override
  String packsExportNothing(String workspace, String board) {
    return 'Select at least one $workspace or $board.';
  }

  @override
  String packsExportDone(String boards) {
    return 'Exported $boards';
  }

  @override
  String get packsRetry => 'Retry';

  @override
  String get colTypeApproval => 'Approval';

  @override
  String get boardColumnTypeApproval => 'approval';

  @override
  String get colTypeCurrency => 'Currency';

  @override
  String get boardColumnTypeCurrency => 'currency';

  @override
  String colSettingsFooterHintCurrency(String group, String groupCap) {
    return 'Total per currency under each $group';
  }

  @override
  String get approvalStateNotStarted => 'Not started';

  @override
  String get approvalStatePending => 'Pending';

  @override
  String get approvalStateApproved => 'Approved';

  @override
  String get approvalStateRejected => 'Rejected';

  @override
  String get approvalStateWithdrawn => 'Withdrawn';

  @override
  String approvalStepOf(int step, int count) {
    return 'Step $step of $count';
  }

  @override
  String approvalChipPending(int step, int count, String name) {
    return '$step/$count · $name';
  }

  @override
  String get approvalSubmit => 'Submit for approval';

  @override
  String approvalSubmitHint(String item) {
    return 'Submit this $item for approval';
  }

  @override
  String get approvalResubmit => 'Resubmit';

  @override
  String get approvalApprove => 'Approve';

  @override
  String get approvalReject => 'Reject';

  @override
  String get approvalWithdraw => 'Withdraw';

  @override
  String get approvalReassign => 'Reassign';

  @override
  String get approvalReassignTitle => 'Reassign approvers of this step';

  @override
  String get approvalCommentHint => 'Comment (optional)';

  @override
  String get approvalCommentRequired => 'Add a comment to reject';

  @override
  String get approvalRuleAny => 'Any one approver';

  @override
  String get approvalRuleAll => 'All approvers';

  @override
  String approvalRound(int round) {
    return 'Round $round';
  }

  @override
  String approvalDecisionApproved(String name) {
    return '$name approved';
  }

  @override
  String approvalDecisionRejected(String name) {
    return '$name rejected';
  }

  @override
  String approvalWaitingFor(String names) {
    return 'Waiting for $names';
  }

  @override
  String approvalSubmittedBy(String name) {
    return 'Submitted by $name';
  }

  @override
  String approvalDue(String date) {
    return 'Due $date';
  }

  @override
  String get approvalOverdue => 'Overdue';

  @override
  String get approvalHistory => 'Previous rounds';

  @override
  String get approvalNoSteps =>
      'Add approval steps in the column settings first.';

  @override
  String get approvalLocked => 'Locked while the approval is pending';

  @override
  String get approvalSettingsSteps => 'Steps';

  @override
  String get approvalSettingsAddStep => 'Add step';

  @override
  String get approvalSettingsStepName => 'Step name';

  @override
  String get approvalSettingsApprovers => 'Approvers';

  @override
  String get approvalSettingsTeams => 'Teams';

  @override
  String approvalSettingsPeopleColumns(String item) {
    return 'People columns of the $item';
  }

  @override
  String approvalSettingsRoles(String board, String boardCap) {
    return '$boardCap roles';
  }

  @override
  String approvalSettingsRoleOwners(String board, String boardCap) {
    return '$boardCap owners';
  }

  @override
  String approvalSettingsRoleMembers(String board, String boardCap) {
    return '$boardCap members';
  }

  @override
  String get approvalSettingsRule => 'Rule';

  @override
  String get approvalSettingsDueDays => 'Due in days (optional)';

  @override
  String get approvalSettingsOnReject => 'When rejected';

  @override
  String get approvalSettingsOnRejectStop => 'Stop until resubmitted';

  @override
  String get approvalSettingsOnRejectRestart => 'Back to step 1';

  @override
  String get approvalSettingsLockColumns => 'Lock columns while pending';

  @override
  String get approvalSettingsRequireComment => 'Require a comment to reject';

  @override
  String get approvalSettingsAllowSelf =>
      'Submitter may approve their own request';

  @override
  String get approvalSettingsNeedApprover =>
      'Every step needs a name and at least one approver';

  @override
  String get myWorkAwaitingApproval => 'Awaiting my approval';

  @override
  String notificationsApprovalRequested(String actor, String item) {
    return '$actor asks for your approval of \"$item\"';
  }

  @override
  String notificationsApprovalReminder(String item) {
    return 'Your approval of \"$item\" is overdue';
  }

  @override
  String notificationsApprovalApproved(String item) {
    return '\"$item\" was approved';
  }

  @override
  String notificationsApprovalRejected(String actor, String item) {
    return '$actor rejected \"$item\"';
  }

  @override
  String activityApprovalSubmit(String actor, String column) {
    return '$actor submitted $column for approval';
  }

  @override
  String activityApprovalResubmit(String actor, String column) {
    return '$actor resubmitted $column';
  }

  @override
  String activityApprovalApprove(String actor, String column) {
    return '$actor approved $column';
  }

  @override
  String activityApprovalReject(String actor, String column) {
    return '$actor rejected $column';
  }

  @override
  String activityApprovalWithdraw(String actor, String column) {
    return '$actor withdrew $column';
  }

  @override
  String activityApprovalReassign(String actor, String column) {
    return '$actor reassigned approvers of $column';
  }

  @override
  String get currencyEnterAmount => 'Enter an amount, e.g. 1250.50';

  @override
  String get currencySettingsCode => 'Currency (ISO 4217)';

  @override
  String get currencySettingsCodeInvalid => 'Use a 3-letter code such as ETB';

  @override
  String get currencySettingsDisplay => 'Show';

  @override
  String get currencyDisplaySymbol => 'Symbol';

  @override
  String get currencyDisplayCode => 'Code';

  @override
  String get currencySettingsBudgetRole => 'Budget reporting';

  @override
  String get budgetRoleNone => 'Not reported';

  @override
  String get budgetRoleBudget => 'Budget';

  @override
  String get budgetRoleCommitted => 'Committed';

  @override
  String get budgetRoleActual => 'Actual';

  @override
  String get budgetAvailable => 'Available';

  @override
  String budgetPerGroup(String group) {
    return 'Per $group';
  }

  @override
  String get budgetEmpty =>
      'Mark currency columns as Budget, Committed or Actual to see the roll-up.';

  @override
  String get boardMenuAgile => 'Backlog & sprints';

  @override
  String get colTypeSprint => 'Sprint';

  @override
  String get boardColumnTypeSprint => 'sprint';

  @override
  String colTypeItemType(String item, String itemCap) {
    return '$itemCap type';
  }

  @override
  String boardColumnTypeItemType(String item, String itemCap) {
    return '$item type';
  }

  @override
  String get agileTitle => 'Agile';

  @override
  String get agileBacklog => 'Backlog';

  @override
  String get agileReleases => 'Releases';

  @override
  String get agileReports => 'Reports';

  @override
  String get agileFeatureOff =>
      'Agile features are turned off for your organisation.';

  @override
  String agileOwnersOnly(String board) {
    return 'Only $board owners can change the agile setup.';
  }

  @override
  String get agileSetupTitle => 'Agile setup';

  @override
  String get agileSettingsSaved => 'Agile settings saved';

  @override
  String get agileSprintsSection => 'Sprints';

  @override
  String get agileEnableSprints => 'Enable sprints';

  @override
  String get agileEnableSprintsHint =>
      'Adds a Sprint column and the sprint planning backlog.';

  @override
  String get agileEstimateColumn => 'Estimate (story points) column';

  @override
  String get agileEstimateColumnHint =>
      'A Number column; drives capacity and reports in points.';

  @override
  String get agileStatusColumn => 'Status column for reports';

  @override
  String get agileStatusColumnHint =>
      'Its done labels decide what counts as finished.';

  @override
  String get agileFirstStatusColumn => 'First status column';

  @override
  String agileItemTypes(String item, String itemCap) {
    return '$itemCap types';
  }

  @override
  String agileItemTypesHint(String items) {
    return 'Types such as Story or Bug. Required columns must be filled before $items can take the type.';
  }

  @override
  String agileNoItemTypes(String item, String itemCap) {
    return 'No $item types yet.';
  }

  @override
  String get agileAddItemType => 'Add type';

  @override
  String get agileEditItemType => 'Edit type';

  @override
  String get agileItemTypeName => 'Name';

  @override
  String get agileItemTypeNameRequired => 'Enter a name';

  @override
  String get agileItemTypeIcon => 'Icon';

  @override
  String get agileItemTypeColor => 'Colour';

  @override
  String get agileRequiredColumns => 'Required columns';

  @override
  String get agileRequiredColumnsHint => 'Must be filled to set this type.';

  @override
  String agileRequires(String columns) {
    return 'Requires: $columns';
  }

  @override
  String agileDefaultType(String items, String itemsCap) {
    return 'Default type for new $items';
  }

  @override
  String agileFlaggedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count grandfathered $items',
      one: '1 grandfathered $item',
    );
    return '$_temp0';
  }

  @override
  String get agileFlaggedHint =>
      'These were created before a rule was added and still miss a required column. They are not blocked.';

  @override
  String agileMissing(String columns) {
    return 'Missing: $columns';
  }

  @override
  String agileMissingRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Missing $count required columns',
      one: 'Missing 1 required column',
    );
    return '$_temp0';
  }

  @override
  String get agileClearType => 'Clear type';

  @override
  String get agileNoType => 'No type';

  @override
  String get agileOtherType => 'Other';

  @override
  String agileBacklogEmpty(String items) {
    return 'No $items here. Drag $items in to plan them.';
  }

  @override
  String agileSprintEmpty(String items, String itemsCap) {
    return 'Drag $items here to plan this sprint.';
  }

  @override
  String agileCountAndPoints(
    int count,
    String item,
    String items,
    String points,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0 · $points pts';
  }

  @override
  String get agileCreateSprint => 'Create sprint';

  @override
  String get agileFilterAssignee => 'Assignee';

  @override
  String get agileFilterLabel => 'Label';

  @override
  String get agileClearFilters => 'Clear filters';

  @override
  String get agileDragToRank => 'Drag to rank';

  @override
  String agileItemOptions(String item, String itemCap) {
    return '$itemCap options';
  }

  @override
  String get agileNotEstimated => 'Not estimated';

  @override
  String agileEstimateLabel(String points) {
    return 'Estimate $points';
  }

  @override
  String get agileMoveToTop => 'Move to top';

  @override
  String get agileMoveToBottom => 'Move to bottom';

  @override
  String get agileMoveToBacklog => 'Move to backlog';

  @override
  String agileMoveToSprint(String name) {
    return 'Move to $name';
  }

  @override
  String get agileFixVersions => 'Fix versions';

  @override
  String get agileSprintActive => 'Active';

  @override
  String get agileSprintPlanned => 'Planned';

  @override
  String get agileSprintOptions => 'Sprint options';

  @override
  String get agileNewSprint => 'New sprint';

  @override
  String get agileEditSprint => 'Edit sprint';

  @override
  String get agileSprintName => 'Name';

  @override
  String get agileSprintNameHint => 'Sprint 1';

  @override
  String get agileSprintGoal => 'Sprint goal';

  @override
  String get agileSprintStartDate => 'Start date';

  @override
  String get agileSprintEndDate => 'End date';

  @override
  String get agileSprintCapacity => 'Capacity (points)';

  @override
  String get agileSprintCapacityHint =>
      'Optional. Warns when the committed points exceed it.';

  @override
  String get agileCapacityInvalid => 'Enter a number of points';

  @override
  String get agileSprintDatesOrder =>
      'The start date must not be after the end date.';

  @override
  String get agileSprintDatesRequired =>
      'Set a start and an end date to start the sprint.';

  @override
  String get agileNoDate => 'No date';

  @override
  String get agileStartSprint => 'Start sprint';

  @override
  String get agileCompleteSprint => 'Complete sprint';

  @override
  String get agileCannotStartSprint => 'Can\'t start this sprint';

  @override
  String agileSprintAlreadyActive(String board, String boardCap) {
    return 'Another sprint is already active on this $board. Complete it before starting a new one.';
  }

  @override
  String agileSprintAlreadyActiveNamed(String name) {
    return '“$name” is already active. Only one sprint can run at a time — complete it first.';
  }

  @override
  String agileSprintStarted(String name) {
    return '$name started';
  }

  @override
  String agileSprintCompleted(String name) {
    return '$name completed';
  }

  @override
  String agileDeleteSprintTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String agileDeleteSprintBody(String items, String itemsCap) {
    return 'Its $items go back to the backlog.';
  }

  @override
  String agileCompleteSprintTitle(String name) {
    return 'Complete $name';
  }

  @override
  String agileCompleteSummary(
    int done,
    int total,
    String donePoints,
    String points,
  ) {
    return '$done of $total done · $donePoints of $points points';
  }

  @override
  String get agileCompleteAllDone => 'Everything in this sprint is done.';

  @override
  String agileCompleteMoveOpen(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move the $count unfinished $items to:',
      one: 'Move the unfinished $item to:',
    );
    return '$_temp0';
  }

  @override
  String get agileMoveToNewSprint => 'A new sprint';

  @override
  String agileDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String get agileEndsToday => 'Ends today';

  @override
  String agileOverdueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String agileProgressLabel(int percent) {
    return '$percent% done';
  }

  @override
  String agilePointsDone(String done, String total) {
    return '$done of $total points done';
  }

  @override
  String agileItemsDone(int done, int total) {
    return '$done of $total done';
  }

  @override
  String agileCommittedPoints(String points) {
    return 'Committed $points pts';
  }

  @override
  String agileCommittedOfCapacity(String points, String capacity) {
    return 'Committed $points / capacity $capacity pts';
  }

  @override
  String agileOverCapacity(String points) {
    return '$points pts over capacity';
  }

  @override
  String agileUnestimated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count not estimated',
      one: '1 not estimated',
    );
    return '$_temp0';
  }

  @override
  String get agileNewRelease => 'New release';

  @override
  String get agileEditRelease => 'Edit release';

  @override
  String get agileReleaseName => 'Version name';

  @override
  String get agileReleaseNameRequired => 'Enter a version name';

  @override
  String get agileReleaseDescription => 'Description';

  @override
  String get agileReleaseStartDate => 'Start date';

  @override
  String get agileReleaseDate => 'Release date';

  @override
  String agileNoReleases(String items) {
    return 'No releases yet. Create one, then add it to $items as a fix version.';
  }

  @override
  String get agileReleased => 'Released';

  @override
  String get agileUnreleased => 'Unreleased';

  @override
  String get agileRelease => 'Release';

  @override
  String get agileUnrelease => 'Mark unreleased';

  @override
  String get agileReleaseOptions => 'Release options';

  @override
  String get agileReleaseNotes => 'Release notes';

  @override
  String agileReleaseDone(String name) {
    return '$name released';
  }

  @override
  String agileDeleteReleaseTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String agileDeleteReleaseBody(String items, String itemsCap) {
    return '$itemsCap keep their other fix versions.';
  }

  @override
  String agileUnresolvedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unresolved $items',
      one: '1 unresolved $item',
    );
    return '$_temp0';
  }

  @override
  String agileUnresolvedBody(String name, String items, String itemsCap) {
    return 'These $items in $name are not done. What should happen to them?';
  }

  @override
  String get agileUnresolvedMove => 'Move them to another version';

  @override
  String get agileUnresolvedRemove => 'Remove them from this version';

  @override
  String get agileUnresolvedKeep => 'Keep them in this version';

  @override
  String agileAndMore(int count) {
    return 'and $count more';
  }

  @override
  String get agileCopyText => 'Copy as text';

  @override
  String get agileCopyMarkdown => 'Copy as Markdown';

  @override
  String get agileCopied => 'Copied to the clipboard';

  @override
  String agileReleaseNoItems(String items) {
    return 'No $items in this release yet.';
  }

  @override
  String get agileDone => 'Done';

  @override
  String get agileNotDone => 'Not done';

  @override
  String get agileReportPeriod => 'Period';

  @override
  String agileLastDays(int days) {
    return '$days d';
  }

  @override
  String get agileUnitPoints => 'points';

  @override
  String get agileUnitPointsCap => 'Points';

  @override
  String get agileReportBurndown => 'Burndown';

  @override
  String get agileReportBurnup => 'Burnup';

  @override
  String get agileReportVelocity => 'Velocity';

  @override
  String get agileReportCumulativeFlow => 'Cumulative flow';

  @override
  String get agileReportCreatedResolved => 'Created vs resolved';

  @override
  String get agileCycleTime => 'Cycle time';

  @override
  String get agileLeadTime => 'Lead time';

  @override
  String get agileGroupDay => 'Daily';

  @override
  String get agileGroupMonth => 'By month';

  @override
  String get agileGroupQuarter => 'By quarter';

  @override
  String get agileGroupEcMonth => 'By Ethiopian month';

  @override
  String get agileGroupEfyQuarter => 'By EFY quarter';

  @override
  String get agileReportNoStartedSprint =>
      'Start a sprint to see its burndown.';

  @override
  String get agileReportNoSprintData => 'No data for this sprint yet.';

  @override
  String get agileReportNoClosedSprints => 'Complete a sprint to see velocity.';

  @override
  String get agileReportNoData => 'Nothing in this period.';

  @override
  String get agileReportNoDoneItems => 'Nothing was finished in this period.';

  @override
  String get agileSeriesRemaining => 'Remaining';

  @override
  String get agileSeriesIdeal => 'Ideal';

  @override
  String get agileSeriesScope => 'Scope';

  @override
  String get agileSeriesCompleted => 'Completed';

  @override
  String get agileSeriesCommitted => 'Committed';

  @override
  String get agileSeriesScopeChange => 'Scope change';

  @override
  String agileSeriesAverage(String value) {
    return 'Average $value';
  }

  @override
  String get agileSeriesCreated => 'Created';

  @override
  String get agileSeriesResolved => 'Resolved';

  @override
  String agileSeriesItemsByDays(String items, String itemsCap) {
    return '$itemsCap by days to done';
  }

  @override
  String get agileSeriesAboveP85 => 'Slower than p85';

  @override
  String agileStatItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get agileNoStatus => 'No status';

  @override
  String agileDays(String days) {
    return '$days d';
  }

  @override
  String agileScopeChanges(String added, String removed, String unit) {
    return 'Scope changes: +$added / −$removed $unit';
  }

  @override
  String agileBurndownSummary(String remaining, String committed, String unit) {
    return 'Burndown chart: $remaining of $committed $unit remaining.';
  }

  @override
  String agileBurnupSummary(String completed, String scope, String unit) {
    return 'Burnup chart: $completed of $scope $unit completed.';
  }

  @override
  String agileVelocitySummary(int count, String average, String unit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Velocity chart: $count sprints',
      one: 'Velocity chart: 1 sprint',
    );
    return '$_temp0, average $average $unit completed.';
  }

  @override
  String agileFlowSummary(String counts) {
    return 'Cumulative flow chart. Now: $counts.';
  }

  @override
  String agileCycleSummary(
    String kind,
    int count,
    String p50,
    String p85,
    String p95,
    String items,
    String itemsCap,
  ) {
    return '$kind of $count $items: median $p50, 85th percentile $p85, 95th percentile $p95.';
  }

  @override
  String agileCreatedResolvedSummary(int created, int resolved) {
    return 'Created vs resolved: $created created, $resolved resolved.';
  }

  @override
  String get errStaleVersion => 'Someone else changed this — reloaded';

  @override
  String get errFileLocked => 'This file is checked out by someone else';

  @override
  String get errFeatureDisabled =>
      'This feature is turned off for your organization';

  @override
  String errApprovalLocked(String columns) {
    return '$columns is locked while its approval is pending';
  }

  @override
  String get errApprovalNotApprover => 'You are not an approver for this step';

  @override
  String get errApprovalSelfApproval => 'You can\'t approve your own request';

  @override
  String get errApprovalForbidden =>
      'Only the requester or an owner can do that';

  @override
  String get errApprovalInvalidState =>
      'This approval has already moved on — refresh to see where it is';

  @override
  String get errApprovalNotConfigured =>
      'This approval column has no steps yet';

  @override
  String get errApprovalNoApprovers => 'Nobody can approve this step yet';

  @override
  String get errApprovalCommentRequired => 'Add a comment to continue';

  @override
  String errWorkflowTransition(String from, String to) {
    return 'The workflow doesn\'t allow moving from $from to $to';
  }

  @override
  String get errWorkflowConditionFailed =>
      'This status change doesn\'t meet the workflow\'s conditions';

  @override
  String errRequiredColumns(String columns) {
    return 'Fill in $columns first.';
  }

  @override
  String get errAccountReadOnly => 'Your account role can only view';

  @override
  String errBoardViewer(String board, String boardCap) {
    return 'You can only view this $board';
  }

  @override
  String errBoardViewOnly(String board, String boardCap) {
    return 'Only owners can edit this $board right now';
  }

  @override
  String errBoardStructureLocked(String groups, String groupsCap) {
    return 'Only owners can change columns, $groups and views here';
  }

  @override
  String get errBoardAssignedRowsOnly =>
      'You can only edit rows assigned to you or your team';

  @override
  String errBoardOwnerRequired(String board, String boardCap) {
    return 'Only $board owners can do that';
  }

  @override
  String get errColumnEditRestricted =>
      'You don\'t have permission to edit this column';

  @override
  String get errColumnViewRestricted =>
      'You don\'t have permission to see this column';

  @override
  String errWorkspaceClosed(String workspace, String workspaceCap) {
    return 'This $workspace is closed to non-members';
  }

  @override
  String errWorkspaceOwnerRequired(String workspace, String workspaceCap) {
    return 'Only $workspace owners can do that';
  }

  @override
  String get errTeamManagerRequired => 'Only team owners can do that';

  @override
  String get errAdminRequired => 'Only admins can do that';

  @override
  String errAutomationCreatorLostAccess(String board, String boardCap) {
    return 'The automation\'s owner can no longer edit this $board';
  }

  @override
  String get errRateLimited => 'Too many requests — try again in a moment';

  @override
  String get errWorkflowOnlyAssignees =>
      'Only the assignees can make this change.';

  @override
  String errWorkflowOnlyOwners(String board, String boardCap) {
    return 'Only $board owners can make this change.';
  }

  @override
  String get errWorkflowBlocked => 'This is blocked by unfinished work.';

  @override
  String errWorkflowApprovalRequired(String columns) {
    return '$columns must be approved first.';
  }

  @override
  String get errUnknownColumn => 'a column';

  @override
  String get errNoStatus => 'no status';

  @override
  String presenceViewingNow(String names) {
    return 'Viewing now: $names';
  }

  @override
  String get workflowPickerHint =>
      'Only the moves this workflow allows are shown';

  @override
  String get workflowPickerNoMoves =>
      'The workflow allows no other status from here';

  @override
  String get autoMissingColumn => 'a deleted column';

  @override
  String get autoMissingLabel => 'a deleted label';

  @override
  String autoMissingGroup(String group, String groupCap) {
    return 'a deleted $group';
  }

  @override
  String get autoValueEmpty => 'empty';

  @override
  String get autoValueChecked => 'checked';

  @override
  String get autoValueSet => 'a value';

  @override
  String get autoAnd => 'and';

  @override
  String autoTrigItemCreated(String item) {
    return 'When a new $item is created';
  }

  @override
  String autoTrigColumnChanged(String column) {
    return 'When $column changes';
  }

  @override
  String autoTrigColumnCleared(String column) {
    return 'When $column is cleared';
  }

  @override
  String autoTrigColumnChangedTo(String column, String value) {
    return 'When $column changes to $value';
  }

  @override
  String autoTrigStatusFromTo(String column, String from, String to) {
    return 'When $column changes from $from to $to';
  }

  @override
  String autoTrigStatusFrom(String column, String from) {
    return 'When $column changes from $from';
  }

  @override
  String autoTrigMovedAnyGroup(String item, String group) {
    return 'When the $item moves to another $group';
  }

  @override
  String autoTrigMovedToGroup(String item, String group) {
    return 'When the $item moves to $group';
  }

  @override
  String autoTrigPersonAssigned(String column) {
    return 'When someone is assigned in $column';
  }

  @override
  String autoTrigUserAssigned(String user, String column) {
    return 'When $user is assigned in $column';
  }

  @override
  String autoTrigUpdatePosted(String update) {
    return 'When a new $update is posted';
  }

  @override
  String autoTrigDateArrives(String column) {
    return 'When $column arrives';
  }

  @override
  String autoTrigDaysBefore(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0 before $column';
  }

  @override
  String autoTrigDaysAfter(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0 after $column';
  }

  @override
  String autoAtTime(String sentence, String time) {
    return '$sentence at $time';
  }

  @override
  String autoTrigEveryDay(String time) {
    return 'Every day at $time';
  }

  @override
  String autoTrigEveryWeek(String days, String time) {
    return 'Every week on $days at $time';
  }

  @override
  String autoTrigEveryMonth(String day, String time) {
    return 'Every month on day $day at $time';
  }

  @override
  String autoTrigItemArchived(String item) {
    return 'When the $item is archived';
  }

  @override
  String get autoTrigFileVersion => 'When a new file version is uploaded';

  @override
  String autoTrigFileVersionIn(String column) {
    return 'When a new file version is uploaded in $column';
  }

  @override
  String autoTrigApproved(String column) {
    return 'When $column is approved';
  }

  @override
  String autoTrigRejected(String column) {
    return 'When $column is rejected';
  }

  @override
  String autoTrigAnyStep(String column) {
    return 'When $column reaches any step';
  }

  @override
  String autoTrigStep(String column, int step) {
    return 'When $column reaches step $step';
  }

  @override
  String autoActNotify(String recipients) {
    return 'notify $recipients';
  }

  @override
  String autoActSetToday(String column) {
    return 'set $column to today';
  }

  @override
  String autoActSetTodayPlus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'set $column to today + $_temp0';
  }

  @override
  String autoActSetTodayMinus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return 'set $column to today − $_temp0';
  }

  @override
  String autoActAssignTriggerUser(String column) {
    return 'assign the person who triggered it in $column';
  }

  @override
  String autoActAssignCreator(String item, String column) {
    return 'assign the $item\'s creator in $column';
  }

  @override
  String autoActSetColumn(String column, String value) {
    return 'set $column to $value';
  }

  @override
  String autoActClear(String column) {
    return 'clear $column';
  }

  @override
  String autoActMoveToGroup(String item, String group) {
    return 'move the $item to $group';
  }

  @override
  String autoActMoveToBoard(String item, String board) {
    return 'move the $item to $board';
  }

  @override
  String autoAnotherBoard(String board) {
    return 'another $board';
  }

  @override
  String autoActDuplicate(String item) {
    return 'duplicate the $item';
  }

  @override
  String autoActCreateItem(String item, String group) {
    return 'create a new $item in $group';
  }

  @override
  String autoActCreateSubitem(String subitem) {
    return 'create a new $subitem';
  }

  @override
  String autoActArchive(String item) {
    return 'archive the $item';
  }

  @override
  String autoActDelete(String item) {
    return 'delete the $item';
  }

  @override
  String autoActPostUpdate(String update) {
    return 'post a new $update';
  }

  @override
  String autoActSubmitApproval(String column) {
    return 'submit $column for approval';
  }

  @override
  String autoRecipientColumn(String column) {
    return 'the people in $column';
  }

  @override
  String autoRecipientCreator(String item) {
    return 'the $item\'s creator';
  }

  @override
  String get autoRecipientTriggerUser => 'the person who triggered it';

  @override
  String get autoRecipientNobody => 'nobody yet';

  @override
  String autoRuleSentence(String when, String then) {
    return '$when, $then';
  }

  @override
  String autoRuleSentenceIf(String when, int count, String then) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conditions match',
      one: '1 condition matches',
    );
    return '$when, if $_temp0, $then';
  }

  @override
  String get autoErrPickColumn => 'Choose a column of the right type';

  @override
  String get autoErrColumnGone => 'This column no longer exists';

  @override
  String get autoErrLabelGone => 'This label no longer exists';

  @override
  String autoErrPickGroup(String group) {
    return 'Choose a $group';
  }

  @override
  String autoErrGroupGone(String group) {
    return 'This $group no longer exists';
  }

  @override
  String get autoErrText => 'Write something here';

  @override
  String get autoErrTooLong => 'This is too long';

  @override
  String get autoErrReadOnlyColumn => 'An automation can\'t change this column';

  @override
  String get autoErrOffset => 'Use a number of days between −365 and 365';

  @override
  String get autoErrTime => 'Use a time like 09:00';

  @override
  String get autoErrValue => 'Choose a value';

  @override
  String get autoErrWeekdays => 'Pick at least one weekday';

  @override
  String get autoErrDayOfMonth => 'Pick a day between 1 and 31';

  @override
  String get autoErrStep => 'This approval has no such step';

  @override
  String autoErrNoConditions(String item, String itemCap) {
    return 'Scheduled rules without an $item can\'t have conditions';
  }

  @override
  String autoErrTooMany(int count) {
    return 'You can add at most $count';
  }

  @override
  String get autoErrNoActions => 'Add at least one action';

  @override
  String autoErrAfterTerminal(String item, String board, String boardCap) {
    return 'Nothing can follow the previous action — the $item has left the $board';
  }

  @override
  String autoErrNeedsItem(String item) {
    return 'Add a “create $item” action before this one';
  }

  @override
  String autoErrArchived(String item) {
    return 'This can\'t act on an archived $item';
  }

  @override
  String get autoErrNoTriggerUser =>
      'Scheduled rules have no “person who triggered”';

  @override
  String autoErrNoItemYet(String item) {
    return 'There\'s no $item to take recipients from yet';
  }

  @override
  String get autoErrRecipients => 'Choose at least one recipient';

  @override
  String autoErrSubitemMove(String subitems) {
    return '$subitems move with their parent';
  }

  @override
  String autoErrPickBoard(String board) {
    return 'Choose a $board';
  }

  @override
  String autoErrSameBoard(String item, String board) {
    return 'The $item is already on this $board';
  }

  @override
  String autoErrNestedSubitems(String subitems) {
    return '$subitems can\'t be nested';
  }

  @override
  String recipeStatusChangeNotify(String status, String label, String people) {
    return 'When $status changes to $label, notify $people';
  }

  @override
  String recipeStatusChangeMoveGroup(
    String status,
    String label,
    String item,
    String group,
  ) {
    return 'When $status changes to $label, move the $item to $group';
  }

  @override
  String recipeStatusChangeNotifyAndMove(
    String status,
    String label,
    String people,
    String item,
    String group,
  ) {
    return 'When $status changes to $label, notify $people and move the $item to $group';
  }

  @override
  String recipeStatusChangeArchive(String status, String label, String item) {
    return 'When $status changes to $label, archive the $item';
  }

  @override
  String recipeStatusChangeMoveBoard(
    String status,
    String label,
    String item,
    String target,
  ) {
    return 'When $status changes to $label, move the $item to $target';
  }

  @override
  String recipeStatusFromToNotify(
    String status,
    String from,
    String to,
    String people,
  ) {
    return 'When $status changes from $from to $to, notify $people';
  }

  @override
  String recipeStatusChangeCreateItem(
    String status,
    String label,
    String item,
    String group,
  ) {
    return 'When $status changes to $label, create a new $item in $group';
  }

  @override
  String recipeStatusChangeDuplicate(String status, String label, String item) {
    return 'When $status changes to $label, duplicate the $item';
  }

  @override
  String recipeItemCreatedAssignCreator(String item, String peopleColumn) {
    return 'When a new $item is created, assign its creator in $peopleColumn';
  }

  @override
  String recipeItemCreatedNotify(String item, String people) {
    return 'When a new $item is created, notify $people';
  }

  @override
  String recipeItemCreatedSetStatus(String item, String status, String label) {
    return 'When a new $item is created, set $status to $label';
  }

  @override
  String recipeItemCreatedSetDate(String item, String date, String days) {
    return 'When a new $item is created, set $date to today plus $days days';
  }

  @override
  String recipePersonAssignedNotify(String peopleColumn) {
    return 'When someone is assigned in $peopleColumn, notify them';
  }

  @override
  String recipeDateArrivesNotify(String date, String peopleColumn) {
    return 'When $date arrives, notify $peopleColumn';
  }

  @override
  String recipeDateBeforeNotify(
    String days,
    String date,
    String time,
    String peopleColumn,
  ) {
    return '$days days before $date at $time, notify $peopleColumn';
  }

  @override
  String recipeDatePassedNotDoneNotify(
    String date,
    String status,
    String label,
    String peopleColumn,
  ) {
    return 'When $date has passed and $status is not $label, notify $peopleColumn';
  }

  @override
  String recipeDateArrivesSetStatus(String date, String status, String label) {
    return 'When $date arrives, set $status to $label';
  }

  @override
  String recipeRecurringCreateItem(
    String frequency,
    String time,
    String item,
    String group,
    String name,
  ) {
    return 'Every $frequency at $time, create a new $item in $group named $name';
  }

  @override
  String recipeMovedToGroupSetStatus(
    String item,
    String group,
    String status,
    String label,
  ) {
    return 'When the $item moves to $group, set $status to $label';
  }

  @override
  String recipeMovedToGroupNotify(String item, String group, String people) {
    return 'When the $item moves to $group, notify $people';
  }

  @override
  String recipeSubitemCreatedNotify(String subitem, String people) {
    return 'When a new $subitem is created, notify $people';
  }

  @override
  String recipeUpdatePostedNotify(String update, String peopleColumn) {
    return 'When a new $update is posted, notify $peopleColumn';
  }

  @override
  String recipeColumnChangeNotify(String column, String people) {
    return 'When $column changes, notify $people';
  }

  @override
  String recipeCheckboxCheckedSetStatus(
    String checkbox,
    String status,
    String label,
  ) {
    return 'When $checkbox is checked, set $status to $label';
  }

  @override
  String recipeItemArchivedNotify(String item, String people) {
    return 'When the $item is archived, notify $people';
  }

  @override
  String get autoPickerEmpty => 'Nothing to choose from yet';

  @override
  String get autoPickColumn => 'Choose a column';

  @override
  String autoPickColumnNone(String board, String boardCap) {
    return 'This $board has no column of the right type yet';
  }

  @override
  String get autoPickLabel => 'Choose a label';

  @override
  String get autoPickLabelFirst => 'Choose the status column first';

  @override
  String autoPickGroup(String group) {
    return 'Choose a $group';
  }

  @override
  String get autoPickPeople => 'Choose people';

  @override
  String get autoPickTeams => 'Teams';

  @override
  String get autoPickTeamHint => 'Adds everyone on the team';

  @override
  String get autoTeamLoadFailed => 'Couldn\'t load the team';

  @override
  String autoErrRange(int min, int max) {
    return 'Use a whole number from $min to $max';
  }

  @override
  String get autoPickWeekdays => 'Choose weekdays';

  @override
  String get autoPickFrequency => 'How often';

  @override
  String get autoFreqDaily => 'day';

  @override
  String get autoFreqWeekly => 'week';

  @override
  String get autoFreqMonthly => 'month';

  @override
  String autoPickBoard(String board) {
    return 'Choose a $board';
  }

  @override
  String get autoCatStatus => 'Status';

  @override
  String autoCatItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get autoCatDates => 'Dates';

  @override
  String get autoCatRecurring => 'Recurring';

  @override
  String get autoCatNotifications => 'Notifications';

  @override
  String get autoCatAssignments => 'Assignments';

  @override
  String get autoCatAll => 'All';

  @override
  String get recipeFieldMessage => 'Message';

  @override
  String get recipeFieldName => 'Name';

  @override
  String get recipeFieldTime => 'Time';

  @override
  String get recipeFieldWeekdays => 'Weekdays';

  @override
  String get recipeFieldDayOfMonth => 'Day of the month';

  @override
  String get recipeFieldDays => 'Days';

  @override
  String get recipeOptions => 'Options';

  @override
  String get recipeDefaultHint => 'Leave empty to use the default';

  @override
  String get recipeUse => 'Use this recipe';

  @override
  String get recipeCreate => 'Create automation';

  @override
  String get recipeFillBlanks => 'Tap each blank to fill it in';

  @override
  String get recipeSearch => 'Search recipes';

  @override
  String get autoBlankColumn => 'column';

  @override
  String get autoBlankLabel => 'something';

  @override
  String get autoBlankSomeone => 'someone';

  @override
  String get autoBlankStatus => 'status';

  @override
  String get autoBlankPerson => 'person';

  @override
  String get autoBlankDate => 'date';

  @override
  String get autoBlankCheckbox => 'checkbox';

  @override
  String get autoFixFields => 'Fix the highlighted fields to continue';

  @override
  String get autoWhen => 'When';

  @override
  String get autoIf => 'If';

  @override
  String get autoThen => 'Then';

  @override
  String get autoAnyColumn => 'any column';

  @override
  String get autoAnyLabel => 'anything';

  @override
  String get autoChangesTo => 'Changes to';

  @override
  String get autoAnyChange => 'any change';

  @override
  String get autoIsCleared => 'is cleared';

  @override
  String get autoSpecificValue => 'a specific value…';

  @override
  String get autoWhenExactly => 'When exactly';

  @override
  String get autoCustomDays => 'Custom…';

  @override
  String get autoCustomDaysHint => 'Days (negative = before)';

  @override
  String get autoTimeFromCell => 'the date\'s own time, else 09:00';

  @override
  String get autoTimePick => 'Choose a time…';

  @override
  String get autoPickStep => 'Step';

  @override
  String get autoAnyStep => 'any step';

  @override
  String autoStepN(int n) {
    return 'step $n';
  }

  @override
  String get autoFieldColumn => 'Column';

  @override
  String get autoFieldStatusColumn => 'Status column';

  @override
  String get autoFieldFrom => 'From';

  @override
  String get autoFieldTo => 'To';

  @override
  String autoAnyGroup(String group) {
    return 'any $group';
  }

  @override
  String get autoFieldPeopleColumn => 'People column';

  @override
  String get autoFieldPerson => 'Person';

  @override
  String get autoAnyone => 'anyone';

  @override
  String get autoFieldDateColumn => 'Date column';

  @override
  String get autoFieldFilesColumn => 'Files column';

  @override
  String get autoFieldApprovalColumn => 'Approval column';

  @override
  String autoDefaultMessage(String token) {
    return '“$token” needs your attention';
  }

  @override
  String autoDefaultItemName(String token) {
    return 'Follow up: $token';
  }

  @override
  String get autoFieldValue => 'Value';

  @override
  String get autoValueToday => 'today';

  @override
  String get autoValueTodayPlus => 'today plus some days…';

  @override
  String get autoValueFixed => 'a specific date…';

  @override
  String get autoValuePeople => 'specific people…';

  @override
  String autoValueTodayOffset(String offset) {
    return 'today $offset days';
  }

  @override
  String autoTemplateHint(String tokens) {
    return 'You can use $tokens';
  }

  @override
  String get autoFieldRecipients => 'Recipients';

  @override
  String get autoAddPeopleMode => 'Add to the people already there';

  @override
  String get autoFieldBody => 'Text';

  @override
  String get autoTimezone => 'Time zone';

  @override
  String get autoName => 'Name';

  @override
  String get autoNameHint => 'Optional — defaults to the sentence';

  @override
  String get autoNoConditions => 'No conditions — runs every time';

  @override
  String get autoAddCondition => 'Add condition';

  @override
  String get autoAddAction => 'Add action';

  @override
  String get autoEnabled => 'Turned on';

  @override
  String get autoTest => 'Test';

  @override
  String get autoPickTrigStatus => 'When a status changes';

  @override
  String get autoPickTrigColumn => 'When a column changes';

  @override
  String get autoPickTrigPerson => 'When someone is assigned';

  @override
  String get autoPickTrigDate => 'When a date arrives';

  @override
  String get autoPickTrigSchedule => 'On a schedule';

  @override
  String get autoPickTrigApproved => 'When an approval is approved';

  @override
  String get autoPickTrigRejected => 'When an approval is rejected';

  @override
  String get autoPickTrigStep => 'When an approval step starts';

  @override
  String get autoPickActNotify => 'Notify';

  @override
  String get autoPickActSet => 'Set a column';

  @override
  String get autoPickActClear => 'Clear a column';

  @override
  String get autoPickActAssignCreator => 'Assign the creator';

  @override
  String autoPickActMoveGroup(String group) {
    return 'Move to a $group';
  }

  @override
  String autoPickActMoveBoard(String board) {
    return 'Move to another $board';
  }

  @override
  String autoPickActCreate(String item) {
    return 'Create a new $item';
  }

  @override
  String get autoPickActSubmit => 'Submit for approval';

  @override
  String get autoOnTheDay => 'on the day';

  @override
  String autoDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before',
      one: '1 day before',
    );
    return '$_temp0';
  }

  @override
  String autoDaysAfter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days after',
      one: '1 day after',
    );
    return '$_temp0';
  }

  @override
  String get autoEveryDay => 'every day';

  @override
  String get autoEveryWeek => 'every week';

  @override
  String get autoEveryMonth => 'every month';

  @override
  String get autoMoveUp => 'Move up';

  @override
  String get autoMoveDown => 'Move down';

  @override
  String get autoDryRunTitle => 'Test run';

  @override
  String autoDryRunPick(String item) {
    return 'Pick an $item to see what would happen. Nothing is changed.';
  }

  @override
  String autoDryRunFor(String name) {
    return 'Test on “$name”';
  }

  @override
  String get autoDryRunNothingWritten =>
      'This is a preview — nothing was changed or sent.';

  @override
  String get autoDryRunWouldRun =>
      'The conditions match — these actions would run';

  @override
  String get autoDryRunWouldSkip =>
      'The conditions don\'t match — the rule would be skipped';

  @override
  String autoDryRunFireAt(String date, String time) {
    return 'Would fire on $date at $time';
  }

  @override
  String autoDryRunRecipients(String names) {
    return 'To: $names';
  }

  @override
  String get autoRunSucceeded => 'Succeeded';

  @override
  String get autoRunFailed => 'Failed';

  @override
  String get autoRunSkipped => 'Skipped';

  @override
  String get autoRunStopped => 'Stopped';

  @override
  String get autoRunRunning => 'Running';

  @override
  String get autoReasonCondition => 'conditions not met';

  @override
  String autoReasonItemGone(String item, String itemCap) {
    return 'the $item was gone';
  }

  @override
  String get autoReasonLoop => 'automation loop prevented';

  @override
  String get autoReasonRateLimited => 'too many runs this minute';

  @override
  String get autoReasonCreatorLost =>
      'the owner lost access, so it was turned off';

  @override
  String autoReasonInvalidConfig(String board, String boardCap) {
    return 'the rule no longer fits the $board, so it was turned off';
  }

  @override
  String autoReasonBoardInactive(String board, String boardCap) {
    return 'the $board is archived or deleted';
  }

  @override
  String get autoReasonActionFailed => 'an action was refused';

  @override
  String get autoRunsEmpty => 'No runs yet';

  @override
  String autoRunNoItem(String item) {
    return 'no $item';
  }

  @override
  String autoRunItemGone(String item) {
    return 'a removed $item';
  }

  @override
  String get autoRunNoActions => 'No actions ran';

  @override
  String get autoTitle => 'Automations';

  @override
  String get autoFeatureOff => 'Automations are turned off';

  @override
  String get autoLoadFailed => 'Couldn\'t load automations';

  @override
  String get autoNew => 'New automation';

  @override
  String get autoEdit => 'Edit automation';

  @override
  String get autoRunLog => 'Run log';

  @override
  String get autoSaved => 'Automation saved';

  @override
  String get autoDeleteTitle => 'Delete this automation?';

  @override
  String get autoTabRules => 'Rules';

  @override
  String get autoTabRecipes => 'Recipes';

  @override
  String get autoEmptyTitle => 'No automations yet';

  @override
  String autoEmptyBody(String board) {
    return 'Let this $board do the busywork: start from a recipe or build your own rule.';
  }

  @override
  String get autoBrowseRecipes => 'Browse recipes';

  @override
  String autoRunCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ran $count times',
      one: 'Ran once',
      zero: 'Never ran',
    );
    return '$_temp0';
  }

  @override
  String autoLastRun(String when) {
    return 'last $when';
  }

  @override
  String autoNextRun(String when) {
    return 'next $when';
  }

  @override
  String autoDisabledCreator(String board, String boardCap) {
    return 'Turned off: its owner can no longer edit this $board. Turning it on makes you the owner.';
  }

  @override
  String autoDisabledInvalid(String message) {
    return 'Turned off: $message Edit it to fix.';
  }

  @override
  String get wfMenu => 'Workflow';

  @override
  String wfTitle(String column) {
    return 'Workflow · $column';
  }

  @override
  String wfIntro(String items) {
    return 'Decide which status can follow which, and who may move $items along.';
  }

  @override
  String get wfEnforce => 'Enforce this workflow';

  @override
  String get wfStartLabels => 'Start labels';

  @override
  String wfStartHint(String items) {
    return 'Open from no status; new $items start at the first. None selected = any label.';
  }

  @override
  String get wfDoneLabels => 'Done labels';

  @override
  String get wfDoneHint => 'Used by reports and \"done\" checks.';

  @override
  String get wfAllowClear => 'Allow clearing the status';

  @override
  String get wfTransitions => 'Allowed moves';

  @override
  String get wfNoTransitions =>
      'No moves allowed yet — only start labels can be set.';

  @override
  String get wfAddTransition => 'Add move';

  @override
  String get wfRemove => 'Remove workflow';

  @override
  String get wfRemoveTitle => 'Remove this workflow?';

  @override
  String get wfRemoveBody =>
      'Anyone who can edit will be able to set any status again.';

  @override
  String get wfSaved => 'Workflow saved';

  @override
  String get wfErrEmptyTargets => 'Each move needs at least one target label';

  @override
  String get wfAny => 'Any';

  @override
  String get wfAnyIncludingEmpty => 'Any (including no status)';

  @override
  String get wfFromTo => 'From ↓ / To →';

  @override
  String get wfTransition => 'Move';

  @override
  String get wfFrom => 'From';

  @override
  String get wfTo => 'To';

  @override
  String get wfConditions => 'Only when';

  @override
  String get wfOnlyAssignees => 'Only assignees';

  @override
  String wfOnlyAssigneesIn(String columns) {
    return 'Only people in $columns';
  }

  @override
  String wfOnlyOwners(String board, String boardCap) {
    return 'Only $board owners';
  }

  @override
  String wfRequiredFilled(String columns) {
    return '$columns filled in';
  }

  @override
  String wfApprovedFirst(String columns) {
    return '$columns approved';
  }

  @override
  String get wfNotBlocked => 'Not blocked';

  @override
  String wfNotBlockedHint(String item) {
    return 'Refused while an $item blocking this one is unfinished';
  }

  @override
  String get wfNone => 'None';

  @override
  String get wfAssigneeColumn => 'Assignees column';

  @override
  String get wfAnyPeopleColumn => 'Any people column';

  @override
  String get wfRequiredColumns => 'Required columns filled';

  @override
  String get wfRequiresApproval => 'Requires approval approved';

  @override
  String get acctSecurityTitle => 'Security & sign-in';

  @override
  String get acct2faTitle => 'Two-factor authentication';

  @override
  String get acct2faBlurb =>
      'Ask for a code from an authenticator app when you sign in with a password.';

  @override
  String get acct2faTurnOn => 'Turn on two-factor authentication';

  @override
  String get acct2faDisable => 'Turn off two-factor authentication';

  @override
  String get acct2faDisabled => 'Two-factor authentication is off';

  @override
  String get acct2faScan =>
      'Scan this QR code with an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password…), or enter the key by hand.';

  @override
  String get acct2faManualKey => 'Setup key';

  @override
  String get acct2faCodeLabel => '6-digit code';

  @override
  String get acct2faConfirm => 'Confirm and turn on';

  @override
  String get acct2faVerify => 'Verify';

  @override
  String get acct2faSetupTitle => 'Set up two-factor authentication';

  @override
  String get acct2faRequiredByOrg =>
      'Your organisation requires two-factor authentication. Set it up to finish signing in.';

  @override
  String get acct2faEnterCode => 'Enter the code from your authenticator app.';

  @override
  String get acct2faEnterRecovery =>
      'Enter one of your recovery codes. Each code works once.';

  @override
  String get acct2faUseRecovery => 'Use a recovery code';

  @override
  String get acct2faUseApp => 'Use the authenticator app';

  @override
  String get acct2faExpired => 'This sign-in step has expired. Start again.';

  @override
  String get acctRecoveryCodeLabel => 'Recovery code';

  @override
  String get acctRecoveryTitle => 'Recovery codes';

  @override
  String get acctRecoveryIntro =>
      'Save these codes somewhere safe. Each one signs you in once if you lose your phone. They will not be shown again.';

  @override
  String get acctRecoverySaved => 'I\'ve saved my codes';

  @override
  String get acctRecoveryRegenerate => 'New recovery codes';

  @override
  String acctRecoveryRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recovery codes left',
      one: '1 recovery code left',
    );
    return '$_temp0';
  }

  @override
  String get acctCodeOrRecovery => 'Authenticator or recovery code';

  @override
  String get acctUsePasswordInstead => 'Use my password instead';

  @override
  String get acctUseCodeInstead => 'Use a code instead';

  @override
  String get acctSessionsTitle => 'Where you are signed in';

  @override
  String get acctSessionsBlurb => 'Sign out devices you do not recognise.';

  @override
  String get acctSignOut => 'Sign out';

  @override
  String get acctSignOutSession => 'Sign out this session?';

  @override
  String get acctSignOutOthers => 'Sign out everywhere else';

  @override
  String get acctSignOutOthersBody =>
      'Every other device will be signed out on its next request. This one stays signed in.';

  @override
  String get acctThisSession => 'This device';

  @override
  String get acctUnknownDevice => 'Unknown device';

  @override
  String get acctMethodPassword => 'Password';

  @override
  String get acctMethodOtp => 'Email code';

  @override
  String get acctMethodGoogle => 'Google';

  @override
  String get acctMethodTelegram => 'Telegram';

  @override
  String get acctMethodSsoOidc => 'SSO (OIDC)';

  @override
  String get acctMethodSsoSaml => 'SSO (SAML)';

  @override
  String get acctMethodSignup => 'Sign-up';

  @override
  String get acctMethodOther => 'Other';

  @override
  String get acctErrInvalidCode => 'That code is not right. Try again.';

  @override
  String get acctErr2faLocked =>
      'Too many wrong codes. Wait 15 minutes and try again.';

  @override
  String get acctErrInvalidPassword => 'Your current password is not right.';

  @override
  String get loginSsoTitle => 'Sign in with your organisation';

  @override
  String get loginSsoBlurb =>
      'Enter your work email. We\'ll send you to your organisation\'s sign-in page.';

  @override
  String get loginSsoRequired =>
      'Your organisation requires single sign-on. Continue with your organisation account.';

  @override
  String get loginSsoContinue => 'Continue with your organisation';

  @override
  String loginSsoOpened(String name) {
    return 'Finish signing in to $name in your browser. You will come back here automatically.';
  }

  @override
  String get loginSsoNotUsed =>
      'This email\'s organisation does not use single sign-on.';

  @override
  String get loginSsoUsePassword => 'Sign in with a password instead';

  @override
  String get loginSsoBrowserFailed => 'Could not open the browser.';

  @override
  String get loginSsoSigningIn => 'Signing you in…';

  @override
  String get loginSsoFailed => 'Sign-in did not finish';

  @override
  String get loginSsoTryAgain => 'Try again';

  @override
  String get loginSsoErrDomain =>
      'Your email\'s domain is not verified for this organisation.';

  @override
  String get loginSsoErrNotProvisioned =>
      'You do not have an account in this organisation yet. Ask an admin to add you.';

  @override
  String get loginSsoErrInactive =>
      'Your access to this organisation has been turned off.';

  @override
  String get loginSsoErrDisabled =>
      'Single sign-on is turned off for this organisation.';

  @override
  String get loginSsoErrExpired => 'The sign-in took too long. Start again.';

  @override
  String get loginSsoErrGeneric =>
      'Your identity provider refused the sign-in.';

  @override
  String get admTitle => 'Admin';

  @override
  String get admAdminOnly => 'Only admins can open the admin console.';

  @override
  String get admSectionMembers => 'Members';

  @override
  String get admSectionMembersBlurb =>
      'Roles, status, last activity, invitations';

  @override
  String get admSectionTeams => 'Teams';

  @override
  String get admSectionTeamsBlurb =>
      'Create teams and manage members and owners';

  @override
  String get admSectionSecurity => 'Security';

  @override
  String get admSectionSecurityBlurb =>
      'Two-factor policy, IP allowlist, sessions';

  @override
  String get admSectionSso => 'Single sign-on';

  @override
  String get admSectionSsoBlurb => 'OIDC / SAML, domains, provisioning, SCIM';

  @override
  String get admSectionAudit => 'Audit log';

  @override
  String get admSectionAuditBlurb => 'Who did what, when, and from where';

  @override
  String get admSectionApi => 'API tokens';

  @override
  String get admSectionApiBlurb =>
      'Personal and account tokens for integrations';

  @override
  String get admSectionWebhooks => 'Webhooks';

  @override
  String get admSectionWebhooksBlurb => 'Send events to other systems';

  @override
  String get admSectionData => 'Import & export';

  @override
  String admSectionDataBlurb(String board) {
    return 'Bring data in, export a $board to Excel, storage';
  }

  @override
  String get admAdd => 'Add';

  @override
  String get admCreate => 'Create';

  @override
  String get admNext => 'Next';

  @override
  String get admBack => 'Back';

  @override
  String get admRename => 'Rename';

  @override
  String get admRevoke => 'Revoke';

  @override
  String get admRefresh => 'Refresh';

  @override
  String get admDownload => 'Download';

  @override
  String get admTurnOn => 'Turn on';

  @override
  String get admLoadMore => 'Load more';

  @override
  String get admCopied => 'Copied';

  @override
  String get admSecret => 'Secret';

  @override
  String get admSecretShownOnce =>
      'Copy it now: it is shown only once and cannot be recovered.';

  @override
  String get admSecretSaved => 'I\'ve copied it';

  @override
  String admFileSaved(String name) {
    return 'Saved $name';
  }

  @override
  String get admFileCopied => 'Copied to the clipboard';

  @override
  String get admStatusActive => 'Active';

  @override
  String get adm2faOn => '2FA';

  @override
  String get admNeverActive => 'never';

  @override
  String get admNeverUsed => 'Never used';

  @override
  String admLastActive(String when) {
    return 'Last active $when';
  }

  @override
  String admDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String admErrInvalidCidr(String list) {
    return 'Not a valid IP address or CIDR block: $list';
  }

  @override
  String admErrExcludesYou(String ip) {
    return 'This list would lock you out: your current address $ip is not in it.';
  }

  @override
  String get admErrOidcDiscovery =>
      'Could not read the issuer\'s OpenID configuration. Check the issuer URL.';

  @override
  String get admErrSamlMetadata => 'The SAML metadata could not be read.';

  @override
  String get admErrNoVerifiedDomain =>
      'Verify at least one email domain before enforcing SSO.';

  @override
  String get admErrTxtNotFound =>
      'The DNS TXT record was not found yet. DNS changes can take a while; try again later.';

  @override
  String get admErrDomainClaimed =>
      'Another organisation has already verified this domain.';

  @override
  String get admErrLastVerifiedDomain =>
      'This is the last verified domain while SSO is enforced. Turn off enforcement first.';

  @override
  String get admErrWebhookChallenge =>
      'The URL did not answer the verification challenge. It must echo the challenge within 10 seconds.';

  @override
  String get admErrInvalidUrl => 'Enter a valid https URL.';

  @override
  String get admErrFeatureDisabled =>
      'This feature is turned off for your organisation.';

  @override
  String get admSearchMembers => 'Search members';

  @override
  String get admFilterAll => 'All';

  @override
  String get admFilterActive => 'Active';

  @override
  String admFilterDeactivated(int count) {
    return 'Deactivated ($count)';
  }

  @override
  String get admRevokeSessions => 'Sign out everywhere';

  @override
  String admRevokeSessionsTitle(String name) {
    return 'Sign $name out everywhere?';
  }

  @override
  String get admRevokeSessionsBody =>
      'Every device will be signed out of this organisation at once. They can sign in again.';

  @override
  String admSessionsRevoked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions signed out',
      one: '1 session signed out',
      zero: 'No sessions to sign out',
    );
    return '$_temp0';
  }

  @override
  String get admTeamCreate => 'New team';

  @override
  String get admTeamName => 'Team name';

  @override
  String get admTeamDescription => 'Description';

  @override
  String admTeamCreated(String name) {
    return 'Team $name created';
  }

  @override
  String get admTeamsEmpty => 'No teams yet.';

  @override
  String admTeamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get admTeamOwner => 'Owner';

  @override
  String get admTeamMember => 'Member';

  @override
  String get admTeamMakeOwner => 'Make owner';

  @override
  String get admTeamMakeMember => 'Make member';

  @override
  String get admTeamAddMembers => 'Add members';

  @override
  String admTeamDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String admTeamDeleteBody(String board, String boardCap) {
    return 'The team and its $board access are removed. Its members stay in the organisation.';
  }

  @override
  String get admNobodyToAdd => 'Everyone is already in this team.';

  @override
  String get admRequire2fa => 'Require two-factor authentication';

  @override
  String get admRequire2faBlurb =>
      'Password sign-ins need a code from an authenticator app.';

  @override
  String get admRequire2faNote =>
      'Members without 2FA set it up the next time they sign in with a password. SSO sign-ins follow your identity provider.';

  @override
  String get admRequire2faConfirm =>
      'Members without two-factor authentication will have to set it up on their next password sign-in.';

  @override
  String get admPasswordPolicy => 'Password policy';

  @override
  String get admPasswordPolicyBlurb =>
      'Set by the server operator; applies to every new password.';

  @override
  String admPasswordMinLength(int count) {
    return 'At least $count characters';
  }

  @override
  String admPasswordHistory(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The last $count passwords cannot be reused',
      one: 'The last password cannot be reused',
      zero: 'Earlier passwords may be reused',
    );
    return '$_temp0';
  }

  @override
  String get admPasswordBreachOn =>
      'Passwords found in known data breaches are refused';

  @override
  String get admPasswordBreachOff => 'Breached-password check is off';

  @override
  String get admIpAllowlist => 'IP allowlist';

  @override
  String get admIpAllowlistBlurb =>
      'Only these addresses or CIDR blocks can use the organisation: sign-in, apps, API tokens and SCIM.';

  @override
  String get admIpAllowlistEmpty => 'No restriction: every address is allowed.';

  @override
  String get admIpHint => '203.0.113.0/24 or 2001:db8::/32';

  @override
  String admYourIp(String ip) {
    return 'Your current address: $ip';
  }

  @override
  String get admAddMyIp => 'Add my address';

  @override
  String get admOrgSessions => 'Active sessions';

  @override
  String get admOrgSessionsBlurb =>
      'Every signed-in device in this organisation.';

  @override
  String get admNoSessions => 'No active sessions.';

  @override
  String admRevokeOneBody(String name) {
    return '$name will be signed out on this device at once.';
  }

  @override
  String get admSsoConnection => 'Identity provider';

  @override
  String get admSsoConnectionBlurb =>
      'Let people sign in with your organisation accounts (Microsoft Entra ID, Okta, Keycloak, Google Workspace…).';

  @override
  String get admSsoNotConfigured => 'Not set up yet.';

  @override
  String get admSsoEnabled => 'On';

  @override
  String get admSsoDisabled => 'Off';

  @override
  String get admSsoEnforced => 'Enforced';

  @override
  String get admSsoSetUp => 'Set up SSO';

  @override
  String get admSsoEdit => 'Edit connection';

  @override
  String get admSsoRemove => 'Remove connection';

  @override
  String get admSsoRemoveBody =>
      'People will sign in with passwords or email codes again.';

  @override
  String get admSsoSaved => 'SSO connection saved';

  @override
  String get admSsoStepProtocol => 'Protocol';

  @override
  String get admSsoStepIdp => 'Configure your identity provider';

  @override
  String get admSsoStepDetails => 'Identity provider details';

  @override
  String get admSsoStepReview => 'Review and save';

  @override
  String get admSsoOidcBlurb =>
      'Recommended for Entra ID, Okta, Keycloak and Google.';

  @override
  String get admSsoSamlBlurb =>
      'For identity providers that only speak SAML (ADFS, Shibboleth…).';

  @override
  String get admSsoIdpOidcIntro =>
      'Register Dayflow as a web application in your identity provider with this redirect URI:';

  @override
  String get admSsoIdpSamlIntro =>
      'Create a SAML application in your identity provider with these values, or give it the metadata URL:';

  @override
  String get admSsoRedirectUri => 'Redirect URI';

  @override
  String get admSsoScopes => 'Scopes';

  @override
  String get admSsoSpEntityId => 'Entity ID (Audience)';

  @override
  String get admSsoAcsUrl => 'Assertion Consumer Service URL';

  @override
  String get admSsoSpMetadataUrl => 'Service provider metadata';

  @override
  String get admSsoSamlAttributes =>
      'Send the email in the email or mail attribute (or as an email-shaped NameID), and sign assertions.';

  @override
  String get admSsoIssuer => 'Issuer URL';

  @override
  String get admSsoClientId => 'Client ID';

  @override
  String get admSsoClientSecret => 'Client secret';

  @override
  String get admSsoSecretKeep => 'Leave blank to keep the saved secret';

  @override
  String get admSsoOidcDiscoveryNote =>
      'The issuer is checked when you save; the client secret is stored encrypted and never shown again.';

  @override
  String get admSsoMetadataUrl => 'Metadata URL';

  @override
  String get admSsoMetadataXml => 'Metadata XML';

  @override
  String get admSsoManual => 'Manual';

  @override
  String get admSsoIdpEntityId => 'Identity provider entity ID';

  @override
  String get admSsoIdpSsoUrl => 'Single sign-on URL';

  @override
  String get admSsoCertificate => 'Signing certificate (PEM)';

  @override
  String admSsoCertInfo(String subject, String date) {
    return 'Certificate $subject, valid until $date';
  }

  @override
  String get admSsoReviewNote =>
      'Saving checks the identity provider. Nothing changes for members until SSO is on and their domain is verified.';

  @override
  String get admSsoEnableNow => 'Single sign-on on';

  @override
  String get admSsoEnableNowBlurb =>
      'People on verified domains can use \"Continue with your organisation\".';

  @override
  String get admSsoDomains => 'Email domains';

  @override
  String get admSsoDomainsBlurb =>
      'Prove you own a domain with a DNS TXT record. Only emails on verified domains sign in through your identity provider.';

  @override
  String get admSsoVerified => 'Verified';

  @override
  String get admSsoPending => 'Not verified';

  @override
  String get admSsoTxtInstructions =>
      'Add this TXT record at your DNS provider, then press Verify:';

  @override
  String get admSsoTxtName => 'Name (host)';

  @override
  String get admSsoTxtValue => 'Value';

  @override
  String get admSsoVerify => 'Verify';

  @override
  String admSsoDomainVerified(String domain) {
    return '$domain verified';
  }

  @override
  String admSsoLastChecked(String when) {
    return 'Last checked $when';
  }

  @override
  String get admSsoAddDomain => 'Add a domain';

  @override
  String admSsoRemoveDomain(String domain) {
    return 'Remove $domain?';
  }

  @override
  String get admSsoRemoveDomainBody =>
      'People with this email domain can no longer sign in through your identity provider.';

  @override
  String get admSsoOptions => 'Sign-in options';

  @override
  String get admSsoJit => 'Just-in-time provisioning';

  @override
  String get admSsoJitBlurb =>
      'Create a membership the first time someone from a verified domain signs in.';

  @override
  String get admSsoDefaultRole => 'Role for new people';

  @override
  String get admSsoEnforce => 'Require SSO';

  @override
  String get admSsoEnforceBlurb =>
      'Passwords, email codes and Telegram sign-in are refused for this organisation.';

  @override
  String get admSsoEnforceNeeds => 'Turn SSO on and verify a domain first.';

  @override
  String get admSsoEnforceConfirmTitle => 'Require single sign-on?';

  @override
  String get admSsoEnforceConfirmBody =>
      'Everyone will have to sign in through your identity provider. If it is misconfigured or down, members cannot sign in. Test a sign-in first.';

  @override
  String get admSsoBreakGlass =>
      'Break-glass: an admin can still sign in with an emailed one-time code when the identity provider fails. Each such sign-in is recorded in the audit log (auth.login.break_glass).';

  @override
  String get admScim => 'SCIM provisioning';

  @override
  String get admScimBlurb =>
      'Let your identity provider create, update and deactivate members and teams automatically.';

  @override
  String get admScimBaseUrl => 'SCIM base URL';

  @override
  String admScimActive(String hint, String when) {
    return 'Token $hint active · last used $when';
  }

  @override
  String get admScimNone => 'No SCIM token yet.';

  @override
  String get admScimCreate => 'Generate token';

  @override
  String get admScimRotate => 'Rotate token';

  @override
  String get admScimRotateBody =>
      'The current token stops working at once. Update your identity provider with the new one.';

  @override
  String get admScimTokenTitle => 'SCIM token';

  @override
  String get admScimRevokeTitle => 'Revoke the SCIM token?';

  @override
  String get admScimRevokeBody =>
      'Provisioning from your identity provider stops until you generate a new token.';

  @override
  String get admAuditActor => 'Who';

  @override
  String get admAuditAnyone => 'Anyone';

  @override
  String get admAuditAction => 'Action';

  @override
  String get admAuditPresets => 'Common actions';

  @override
  String get admAuditFrom => 'From';

  @override
  String get admAuditTo => 'To';

  @override
  String get admClearFilters => 'Clear filters';

  @override
  String get admExportCsv => 'Export CSV';

  @override
  String get admAuditEmpty => 'No entries match these filters.';

  @override
  String get admAuditTarget => 'Target';

  @override
  String get admAuditIp => 'IP address';

  @override
  String get admAuditDevice => 'Device';

  @override
  String get admAuditRequest => 'Request ID';

  @override
  String admActorToken(String name) {
    return 'API token of $name';
  }

  @override
  String get admActorScim => 'SCIM provisioning';

  @override
  String get admActorSystem => 'System';

  @override
  String get admActorUnknown => 'Unknown';

  @override
  String get admTokenCreate => 'New token';

  @override
  String get admTokenShowAll => 'Every member\'s tokens';

  @override
  String get admTokenIntro =>
      'Tokens act as their creator and never exceed that person\'s permissions. Scopes narrow them further.';

  @override
  String get admTokensEmpty => 'No API tokens yet.';

  @override
  String get admTokenPersonal => 'Personal';

  @override
  String get admTokenAccount => 'Account';

  @override
  String get admTokenPersonalBlurb => 'Acts as you, with your current role.';

  @override
  String get admTokenAccountBlurb =>
      'For organisation-wide integrations; stops working if you stop being an admin.';

  @override
  String get admTokenName => 'Name';

  @override
  String get admTokenNameHint => 'e.g. Reporting dashboard';

  @override
  String get admTokenScopes => 'Scopes';

  @override
  String get admTokenExpiry => 'Expires after';

  @override
  String get admTokenNoExpiry => 'No expiry';

  @override
  String admTokenCreated(String name) {
    return 'Token $name created';
  }

  @override
  String admTokenExpires(String date) {
    return 'Expires $date';
  }

  @override
  String admTokenLastUsed(String when, String ip) {
    return 'Last used $when from $ip';
  }

  @override
  String get admTokenExpired => 'Expired';

  @override
  String get admTokenRevoked => 'Revoked';

  @override
  String admTokenRevokeTitle(String name) {
    return 'Revoke $name?';
  }

  @override
  String get admTokenRevokeBody =>
      'Integrations using this token stop working at once.';

  @override
  String get admWebhookCreate => 'New webhook';

  @override
  String get admWebhooksEmpty => 'No webhooks yet.';

  @override
  String get admWebhookUrl => 'Endpoint URL';

  @override
  String get admWebhookChallengeNote =>
      'We first send a challenge; your endpoint must answer with the same value.';

  @override
  String get admWebhookDescription => 'Description';

  @override
  String get admWebhookAccountWide => 'Whole organisation';

  @override
  String admWebhookBoard(String name) {
    return 'Only $name';
  }

  @override
  String get admWebhookAllEvents => 'All events';

  @override
  String admWebhookEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count events',
      one: '1 event',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookDisabled => 'Disabled';

  @override
  String get admWebhookDisabledFailures =>
      'Turned off automatically after repeated failed deliveries.';

  @override
  String get admWebhookDisabledCreator =>
      'Turned off because its creator left the organisation.';

  @override
  String get admWebhookDisabledManual => 'Turned off by an admin.';

  @override
  String get admWebhookReenable => 'Turn back on';

  @override
  String get admWebhookReenabled => 'Webhook turned back on';

  @override
  String admWebhookFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count failed attempts in a row',
      one: '1 failed attempt in a row',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookSecretTitle => 'Signing secret';

  @override
  String get admWebhookSecretNote =>
      'Use it to verify the Dayflow-Signature header. It is shown only once.';

  @override
  String get admWebhookSendTest => 'Send test event';

  @override
  String admWebhookTestResult(String status, int ms) {
    return 'Test sent: $status in $ms ms';
  }

  @override
  String get admWebhookRotate => 'Rotate secret';

  @override
  String get admWebhookRotateBody =>
      'The old secret stops being used for new deliveries. Update your endpoint.';

  @override
  String get admWebhookDeleteTitle => 'Delete this webhook?';

  @override
  String get admWebhookDeleteBody => 'No more events are sent to this URL.';

  @override
  String get admWebhookDeliveries => 'Recent deliveries';

  @override
  String get admWebhookNoDeliveries => 'Nothing delivered yet.';

  @override
  String get admWebhookTest => 'test';

  @override
  String get admWebhookRedeliver => 'Redeliver';

  @override
  String get admWebhookRedelivered => 'Queued for redelivery';

  @override
  String admLatency(int ms) {
    return '$ms ms';
  }

  @override
  String admAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attempts',
      one: '1 attempt',
    );
    return '$_temp0';
  }

  @override
  String get admImportTitle => 'Import data';

  @override
  String get admImportBlurb =>
      'CSV, Excel, Jira CSV or a monday.com Excel export (up to 20 MB, 50,000 rows).';

  @override
  String get admImportStepUpload => 'Upload';

  @override
  String get admImportStepMap => 'Map columns';

  @override
  String get admImportStepConfirm => 'Confirm';

  @override
  String get admImportStepRun => 'Import';

  @override
  String get admImportFormats =>
      'The file type is detected automatically; pick one if detection gets it wrong.';

  @override
  String get admImportSource => 'File type';

  @override
  String get admImportSourceAuto => 'Detect automatically';

  @override
  String get admImportChooseFile => 'Choose file';

  @override
  String admImportDetected(String file, String source) {
    return '$file · $source';
  }

  @override
  String admImportNewBoard(String board) {
    return 'New $board';
  }

  @override
  String admImportExistingBoard(String board) {
    return 'Existing $board';
  }

  @override
  String admImportBoardName(String board) {
    return '$board name';
  }

  @override
  String admImportDefaultWorkspace(String workspace, String workspaceCap) {
    return 'Default $workspace';
  }

  @override
  String admImportNameColumn(String item) {
    return '$item name column';
  }

  @override
  String admImportGroupColumn(String groups) {
    return 'Split into $groups by';
  }

  @override
  String get admImportNoGrouping => 'No grouping';

  @override
  String get admImportColumns => 'Columns';

  @override
  String admImportDetectedType(String type) {
    return 'Detected: $type';
  }

  @override
  String admImportDateRate(int percent) {
    return '$percent% readable dates';
  }

  @override
  String admImportPeopleRate(int percent) {
    return '$percent% match members';
  }

  @override
  String admImportEmpty(int count) {
    return '$count empty';
  }

  @override
  String get admImportMappedExisting =>
      'Goes into the existing column with this name.';

  @override
  String get admImportType => 'Type';

  @override
  String get admImportColumnTitle => 'Column title';

  @override
  String admImportLabelValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count labels',
      one: '1 label',
    );
    return '$_temp0';
  }

  @override
  String get admImportLabelHint =>
      'Rename or merge labels before importing (Done, Closed and Resolved are marked done).';

  @override
  String admImportPeopleValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get admImportPeopleHint =>
      'Point names at members\' emails; unmatched names become row errors.';

  @override
  String admImportIntoNew(String name, String board, String boardCap) {
    return 'Into a new $board: $name';
  }

  @override
  String admImportIntoExisting(String name) {
    return 'Into $name';
  }

  @override
  String admImportSummary(int created, int skipped) {
    return '$created columns imported, $skipped skipped.';
  }

  @override
  String admImportValuesRemapped(int count) {
    return '$count values renamed or matched.';
  }

  @override
  String get admImportWorkflowNote =>
      'Workflow rules apply: a status the workflow refuses becomes a row error.';

  @override
  String get admImportStart => 'Start import';

  @override
  String admImportProgress(int done, int total) {
    return '$done of $total rows';
  }

  @override
  String admImportDone(
    int itemCount,
    int subitemCount,
    String items,
    String itemsCap,
    String subitems,
    String subitemsCap,
  ) {
    return 'Imported $itemCount $items and $subitemCount $subitems';
  }

  @override
  String admImportFailed(String reason) {
    return 'Failed: $reason';
  }

  @override
  String admImportRowErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count row errors',
      one: '1 row error',
    );
    return '$_temp0';
  }

  @override
  String admImportRowError(int row, String message) {
    return 'Row $row: $message';
  }

  @override
  String admImportCellError(int row, String column, String message) {
    return 'Row $row, $column: $message';
  }

  @override
  String admImportOpenBoard(String board) {
    return 'Open $board';
  }

  @override
  String get admImportAnother => 'Import another file';

  @override
  String admExportTitle(String board) {
    return 'Export a $board to Excel';
  }

  @override
  String get admExportBlurb =>
      'Same layout as monday.com exports, so it can be imported again. Files are kept for 7 days.';

  @override
  String admExportIncludeUpdates(String updates) {
    return 'Include $updates';
  }

  @override
  String get admExportStart => 'Export to Excel';

  @override
  String get admExportRunning => 'Preparing the file…';

  @override
  String admExportReady(String file, String size) {
    return '$file ($size) is ready';
  }

  @override
  String get admStorageTitle => 'Storage';

  @override
  String get admStorageStored => 'Stored';

  @override
  String get admStorageFiles => 'Files';

  @override
  String get admStorageVersions => 'Versions';

  @override
  String get admStorageAllVersions => 'All versions';

  @override
  String get admTypeText => 'Text';

  @override
  String get admTypeLongText => 'Long text';

  @override
  String get admTypeNumber => 'Number';

  @override
  String get admTypeStatus => 'Status';

  @override
  String get admTypeDropdown => 'Dropdown';

  @override
  String get admTypeTags => 'Tags';

  @override
  String get admTypePeople => 'People';

  @override
  String get admTypeDate => 'Date';

  @override
  String get admTypeTimeline => 'Timeline';

  @override
  String get admTypeCheckbox => 'Checkbox';

  @override
  String get admTypeEmail => 'Email';

  @override
  String get admTypePhone => 'Phone';

  @override
  String get admTypeLink => 'Link';

  @override
  String get admTypeLocation => 'Location';

  @override
  String get admTypeRating => 'Rating';

  @override
  String offlineBannerSince(String time) {
    return 'Offline — showing saved data, last synced $time';
  }

  @override
  String get offlineBanner => 'Offline — showing saved data';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync',
      one: '1 change waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes couldn\'t be saved',
      one: '1 change couldn\'t be saved',
    );
    return '$_temp0';
  }

  @override
  String get syncStatusSynced => 'All changes saved';

  @override
  String get syncStatusSyncing => 'Syncing…';

  @override
  String get syncStatusOffline => 'Offline';

  @override
  String get syncStatusReview => 'Review';

  @override
  String get pendingChangesTitle => 'Pending changes';

  @override
  String get pendingChangesEmpty => 'Everything is synced.';

  @override
  String get pendingChangesHint =>
      'Changes made without a connection are kept on this device and sent in order when you are back online.';

  @override
  String get pendingChangesSyncNow => 'Sync now';

  @override
  String get pendingChangesRetry => 'Retry';

  @override
  String get pendingChangesKeepMine => 'Keep mine';

  @override
  String get pendingChangesDiscard => 'Discard';

  @override
  String get pendingChangesWaiting => 'Waiting to sync';

  @override
  String get pendingChangesSending => 'Sending…';

  @override
  String pendingChangesFailed(String reason) {
    return 'Not saved: $reason';
  }

  @override
  String get pendingChangesConflictHint =>
      'Someone else changed this first. Keep mine overwrites their change; Discard shows theirs.';

  @override
  String get outboxKindCell => 'Cell edit';

  @override
  String outboxKindItemCreate(String item) {
    return 'New $item';
  }

  @override
  String get outboxKindItemRename => 'Rename';

  @override
  String get outboxKindItemMove => 'Move';

  @override
  String outboxKindUpdate(String update, String updateCap) {
    return '$updateCap';
  }

  @override
  String get outboxKindApproval => 'Approval';

  @override
  String get outboxKindUpload => 'File upload';

  @override
  String get outboxKindOther => 'Change';

  @override
  String get offlineSavedToast =>
      'Saved on this device — it will sync when you\'re back online';

  @override
  String get pendingSyncMarkPending => 'Waiting to sync';

  @override
  String get pendingSyncMarkFailed => 'Not saved — open Pending changes';

  @override
  String wsNew(Object noun) {
    return 'New $noun';
  }

  @override
  String wsCreateTitle(Object noun) {
    return 'Create $noun';
  }

  @override
  String get wsNameLabel => 'Name';

  @override
  String get wsDescriptionLabel => 'Description (optional)';

  @override
  String get wsKindOpen => 'Open';

  @override
  String wsKindOpenBlurb(Object boards) {
    return 'Everyone in the account can find it and its $boards.';
  }

  @override
  String get wsKindClosed => 'Closed';

  @override
  String wsKindClosedBlurb(Object boards) {
    return 'Only its members see it and its main $boards. Private and shareable $boards keep their own members.';
  }

  @override
  String wsClosedBadge(Object noun) {
    return 'Closed $noun';
  }

  @override
  String wsNotMemberHint(Object boards, Object noun) {
    return 'You see this $noun through $boards you were added to.';
  }

  @override
  String wsMenuOptions(Object noun) {
    return '$noun options';
  }

  @override
  String get wsMenuNewFolder => 'New folder';

  @override
  String get wsMenuSettings => 'Rename & settings';

  @override
  String get wsMenuMembers => 'Members';

  @override
  String wsMenuDelete(Object noun) {
    return 'Delete $noun';
  }

  @override
  String wsSettingsTitle(Object noun) {
    return '$noun settings';
  }

  @override
  String wsDeleteTitle(Object name) {
    return 'Delete $name?';
  }

  @override
  String wsDeleteBody(Object noun) {
    return 'The $noun and its folders are deleted. This can\'t be undone.';
  }

  @override
  String wsDeleteHasBoards(int count, Object many, Object one) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'It still holds $count $many. Choose where to move them:',
      one: 'It still holds 1 $one. Choose where to move it:',
    );
    return '$_temp0';
  }

  @override
  String wsDeleteMoveTo(Object boards) {
    return 'Move $boards to';
  }

  @override
  String wsDeleteNoTarget(Object boards, Object noun) {
    return 'Create another $noun first so its $boards have somewhere to go.';
  }

  @override
  String wsDeleted(Object name) {
    return '$name deleted';
  }

  @override
  String wsMembersTitle(Object name) {
    return 'Members of $name';
  }

  @override
  String get wsMembersAdd => 'Add members';

  @override
  String get wsMembersEmpty => 'No members yet';

  @override
  String get wsEveryoneAdded => 'Everyone is already a member';

  @override
  String get wsAddAs => 'Add as';

  @override
  String get wsRoleOwner => 'Owner';

  @override
  String get wsRoleMember => 'Member';

  @override
  String get wsMakeOwner => 'Make owner';

  @override
  String get wsMakeMember => 'Make member';

  @override
  String wsRemoveMember(Object noun) {
    return 'Remove from $noun';
  }

  @override
  String wsLeave(Object noun) {
    return 'Leave $noun';
  }

  @override
  String wsYouSuffix(Object name) {
    return '$name (you)';
  }

  @override
  String get wsFolderNew => 'New folder';

  @override
  String get wsFolderNewSub => 'New sub-folder';

  @override
  String get wsFolderRename => 'Rename folder';

  @override
  String get wsFolderDelete => 'Delete folder';

  @override
  String wsFolderDeleteTitle(Object name) {
    return 'Delete $name?';
  }

  @override
  String wsFolderDeleteBody(Object boards) {
    return 'Its $boards and sub-folders move up one level.';
  }

  @override
  String get wsFolderName => 'Folder name';

  @override
  String get wsFolderOptions => 'Folder options';

  @override
  String get wsFolderEmpty => 'Empty folder';

  @override
  String get wsTopLevel => 'Top level';

  @override
  String wsBoardOptions(Object noun) {
    return '$noun options';
  }

  @override
  String get wsMoveBoardMenu => 'Move to…';

  @override
  String wsMoveBoardTitle(Object name) {
    return 'Move $name';
  }

  @override
  String wsMoveBoardHint(Object noun) {
    return 'Pick a $noun and, optionally, a folder.';
  }

  @override
  String get wsMoveBoardSubmit => 'Move';

  @override
  String get wsMoveBoardCurrent => 'Current location';

  @override
  String wsMovedToast(Object name) {
    return '$name moved';
  }

  @override
  String get colTypeDependency => 'Dependency';

  @override
  String get boardColumnTypeDependency => 'dependency';

  @override
  String colTypeConnectBoards(String boards, String boardsCap) {
    return 'Connect $boards';
  }

  @override
  String boardColumnTypeConnectBoards(String boards, String boardsCap) {
    return 'connect $boards';
  }

  @override
  String get colTypeMirror => 'Mirror';

  @override
  String get boardColumnTypeMirror => 'mirror';

  @override
  String get colTypeFormula => 'Formula';

  @override
  String get boardColumnTypeFormula => 'formula';

  @override
  String get colTypeTimeTracking => 'Time tracking';

  @override
  String get boardColumnTypeTimeTracking => 'time tracking';

  @override
  String get colTypeProgress => 'Progress';

  @override
  String get boardColumnTypeProgress => 'progress';

  @override
  String colSettingsFooterHintTimeTracking(String group, String groupCap) {
    return 'Total time under each $group';
  }

  @override
  String colSettingsFooterHintProgress(String group, String groupCap) {
    return 'Average progress under each $group';
  }

  @override
  String colSettingsFooterHintFormula(String group, String groupCap) {
    return 'Sum of numeric results under each $group';
  }

  @override
  String colSettingsFooterHintMirror(String group, String groupCap) {
    return 'Sum of mirrored numbers under each $group';
  }

  @override
  String get dependencyColBlockedBy => 'Blocked by';

  @override
  String dependencyColConflicts(int count, String item) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blockers end after this $item starts',
      one: '1 blocker ends after this $item starts',
    );
    return '$_temp0';
  }

  @override
  String get dependencyColMode => 'Mode';

  @override
  String get dependencyColModeNone => 'No constraints';

  @override
  String get dependencyColModeNoneHint =>
      'Links only; dates are never checked.';

  @override
  String get dependencyColModeFlexible => 'Flexible';

  @override
  String get dependencyColModeFlexibleHint =>
      'Conflicts are flagged, nothing is refused.';

  @override
  String get dependencyColModeStrict => 'Strict';

  @override
  String dependencyColModeStrictHint(String items, String itemsCap) {
    return '$itemsCap can\'t start before their blockers end, and shift when a blocker moves.';
  }

  @override
  String get dependencyColDateColumn => 'Date column';

  @override
  String get dependencyColDateAuto => 'First timeline or date column';

  @override
  String dependencyColPickTitle(String item) {
    return 'Blockers of $item';
  }

  @override
  String connectColBoards(String boards, String boardsCap) {
    return 'Connected $boards';
  }

  @override
  String connectColBoardsHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Pick up to 10 $boards whose $items can be linked.';
  }

  @override
  String get connectColTwoWay => 'Two-way connection';

  @override
  String connectColTwoWayHint(String board, String boardCap) {
    return 'Adds a matching column on the connected $board so links show on both sides.';
  }

  @override
  String connectColPaired(String board, String boardCap) {
    return 'Paired with a column on the connected $board';
  }

  @override
  String connectColAllowMultiple(String items, String itemsCap) {
    return 'Allow linking several $items';
  }

  @override
  String connectColRestricted(int count) {
    return '$count restricted';
  }

  @override
  String connectColNoBoards(String boards, String boardsCap) {
    return 'Pick the connected $boards in the column settings first.';
  }

  @override
  String connectColSearchHint(String items, String itemsCap) {
    return 'Search $items';
  }

  @override
  String connectColNoResults(String items, String itemsCap) {
    return 'No matching $items';
  }

  @override
  String connectColItems(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String get mirrorColConnectColumn => 'Connect column';

  @override
  String mirrorColNoConnect(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'Add a Connect $boards column to this $board first.';
  }

  @override
  String mirrorColTarget(String board) {
    return 'Column on $board';
  }

  @override
  String get mirrorColAggregation => 'Show as';

  @override
  String get mirrorColAggSum => 'Sum';

  @override
  String get mirrorColAggAvg => 'Average';

  @override
  String get mirrorColAggMin => 'Minimum';

  @override
  String get mirrorColAggMax => 'Maximum';

  @override
  String get mirrorColAggCount => 'Count';

  @override
  String get mirrorColAggList => 'Labels';

  @override
  String get mirrorColAggBattery => 'Battery';

  @override
  String get mirrorColAggEarliest => 'Earliest';

  @override
  String get mirrorColAggLatest => 'Latest';

  @override
  String get mirrorColAggRange => 'Range';

  @override
  String get mirrorColAggUnion => 'Everyone';

  @override
  String get mirrorColAggJoin => 'Joined text';

  @override
  String mirrorColDone(int done, int total) {
    return '$done/$total done';
  }

  @override
  String get formulaColEditorTitle => 'Formula';

  @override
  String formulaColHint(String example) {
    return 'e.g. $example';
  }

  @override
  String formulaColValid(String type) {
    return 'Valid · result: $type';
  }

  @override
  String get formulaColChecking => 'Checking…';

  @override
  String get formulaColFunctions => 'Functions';

  @override
  String get formulaColColumns => 'Columns';

  @override
  String formulaColColumnsHint(String brace) {
    return 'Type $brace to reference a column.';
  }

  @override
  String get formulaColEmpty => 'Empty formula: the column stays blank.';

  @override
  String get formulaColResultNumber => 'number';

  @override
  String get formulaColResultText => 'text';

  @override
  String get formulaColResultBoolean => 'true/false';

  @override
  String get formulaColResultDate => 'date';

  @override
  String get formulaColResultAny => 'mixed';

  @override
  String get timeTrackStart => 'Start timer';

  @override
  String get timeTrackStop => 'Stop timer';

  @override
  String get timeTrackAddManual => 'Add time';

  @override
  String get timeTrackManualTitle => 'Add time manually';

  @override
  String get timeTrackEditTitle => 'Edit time entry';

  @override
  String get timeTrackHours => 'Hours';

  @override
  String get timeTrackMinutes => 'Minutes';

  @override
  String get timeTrackNote => 'Note';

  @override
  String get timeTrackDate => 'Date';

  @override
  String get timeTrackEntries => 'Entries';

  @override
  String get timeTrackNoEntries => 'No time logged yet';

  @override
  String get timeTrackRunning => 'Running';

  @override
  String get timeTrackTotal => 'Total';

  @override
  String get timeTrackManual => 'Manual';

  @override
  String get timeTrackDeleteConfirm => 'Delete this time entry?';

  @override
  String get timeTrackInvalidDuration => 'Enter a duration above zero';

  @override
  String timeTrackOthersRunning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count timers running',
      one: '1 timer running',
    );
    return '$_temp0';
  }

  @override
  String get progressColColumns => 'Status columns';

  @override
  String get progressColColumnsHint =>
      'A column counts as complete when its label is marked done. Weights set how much each one counts.';

  @override
  String get progressColWeight => 'Weight';

  @override
  String get progressColNoStatus => 'Add a Status column first.';

  @override
  String get linksTitle => 'Links';

  @override
  String get linksAdd => 'Add link';

  @override
  String get linksEmpty =>
      'No links yet. Link blockers, related work, duplicates or a parent.';

  @override
  String get linksTypeBlocks => 'Blocks';

  @override
  String get linksTypeBlockedBy => 'Blocked by';

  @override
  String get linksTypeRelates => 'Relates to';

  @override
  String get linksTypeDuplicates => 'Duplicates';

  @override
  String get linksTypeDuplicatedBy => 'Duplicated by';

  @override
  String get linksTypeClones => 'Clones';

  @override
  String get linksTypeClonedBy => 'Cloned by';

  @override
  String get linksTypeParent => 'Parent';

  @override
  String get linksTypeChild => 'Child';

  @override
  String get linksTypeChildren => 'Children';

  @override
  String linksRestricted(String item, String itemCap) {
    return 'Restricted $item';
  }

  @override
  String linksRestrictedHint(String board, String boardCap) {
    return 'On a $board you can\'t see';
  }

  @override
  String linksChildProgress(int done, int total) {
    return '$done of $total children done';
  }

  @override
  String get linksRemove => 'Remove link';

  @override
  String get linksRemoved => 'Link removed';

  @override
  String get linksAdded => 'Link added';

  @override
  String get linksType => 'Link type';

  @override
  String linksSearchHint(String boards, String boardsCap) {
    return 'Search $boards you can see';
  }

  @override
  String linksNoResults(String items, String itemsCap) {
    return 'No matching $items';
  }

  @override
  String get linksLoadFailed => 'Couldn\'t load links';

  @override
  String get errLinkCycle => 'That link would create a cycle';

  @override
  String errLinkMaxDepth(int max) {
    return 'A hierarchy can be at most $max levels deep';
  }

  @override
  String errLinkHasParent(String item, String itemCap) {
    return 'That $item already has a parent. Remove it first.';
  }

  @override
  String errLinkDuplicate(String items, String itemsCap) {
    return 'These $items are already linked that way';
  }

  @override
  String get permMenu => 'Permissions';

  @override
  String permTitle(String board, String boardCap) {
    return '$boardCap permissions';
  }

  @override
  String get permIntro =>
      'Choose what members can change. Owners and admins can always edit everything.';

  @override
  String get permModeEditEverything => 'Edit everything';

  @override
  String permModeEditEverythingBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'Members edit $items, columns, $groups, views and $board settings.';
  }

  @override
  String get permModeEditContent => 'Edit content';

  @override
  String permModeEditContentBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'Members add and edit $items. Only owners change columns, $groups, views and $board settings.';
  }

  @override
  String get permModeAssigned => 'Edit assigned rows';

  @override
  String get permModeAssignedBody =>
      'Members edit only rows assigned to them or their team. Only owners add rows or change the structure.';

  @override
  String get permModeViewOnly => 'View only';

  @override
  String permModeViewOnlyBody(String updates, String updatesCap) {
    return 'Only owners edit. Members can still read and post $updates.';
  }

  @override
  String get permAssignedColumn => 'Assigned through';

  @override
  String get permAssignedAnyPeople => 'Any People column';

  @override
  String get permAssignedNoPeople =>
      'Add a People column so rows can be assigned.';

  @override
  String get permSaved => 'Permissions updated';

  @override
  String permBannerViewOnly(String board, String boardCap) {
    return 'This $board is view-only. Only owners can make changes.';
  }

  @override
  String permBannerContent(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
  ) {
    return 'You can edit $items. Only owners change columns, $groups and views.';
  }

  @override
  String get permBannerAssigned =>
      'You can edit rows assigned to you or your team.';

  @override
  String get permColumnMenu => 'Column permissions';

  @override
  String permColumnTitle(String column) {
    return 'Permissions for $column';
  }

  @override
  String get permColumnEdit => 'Who can edit';

  @override
  String get permColumnView => 'Who can see';

  @override
  String permEveryone(String board, String boardCap) {
    return 'Everyone on the $board';
  }

  @override
  String get permOnlySelected => 'Only selected people and teams';

  @override
  String permColumnHint(String board, String boardCap) {
    return '$boardCap owners and admins are never restricted.';
  }

  @override
  String permColumnViewHint(String board, String boardCap) {
    return 'People who can\'t see this column don\'t get its values anywhere: $board, search, exports or notifications.';
  }

  @override
  String get permTeams => 'Teams';

  @override
  String get permPeople => 'People';

  @override
  String get permNoTeams => 'No teams yet';

  @override
  String get permRestricted => 'Restricted';

  @override
  String get permColumnSaved => 'Column permissions updated';

  @override
  String get permPickSomeone => 'Pick at least one person or team';

  @override
  String get boardTeamsTitle => 'Teams';

  @override
  String get boardTeamsAdd => 'Add team';

  @override
  String boardTeamsAddTitle(String board, String boardCap) {
    return 'Add a team to this $board';
  }

  @override
  String get boardTeamsRoleHint =>
      'Everyone in the team gets this role, or their own if it is higher.';

  @override
  String get boardTeamsYours => 'Your team';

  @override
  String get boardTeamsRemove => 'Remove team';

  @override
  String boardTeamsAllAdded(String board, String boardCap) {
    return 'Every team is already on this $board';
  }

  @override
  String get colTypeGeo => 'Geography';

  @override
  String get boardColumnTypeGeo => 'geography';

  @override
  String geoSummaryPoint(String lat, String lng) {
    return 'Point $lat, $lng';
  }

  @override
  String geoSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Line · $count points',
      one: 'Line · 1 point',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Polygon · $count points',
      one: 'Polygon · 1 point',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryShapes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shapes',
      one: '1 shape',
    );
    return '$_temp0';
  }

  @override
  String get geoModePoint => 'Point';

  @override
  String get geoModeLine => 'Line';

  @override
  String get geoModePolygon => 'Polygon';

  @override
  String get geoHintPoint => 'Tap the map to place the point';

  @override
  String get geoHintPointMove => 'Tap elsewhere to move the point';

  @override
  String geoHintLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '1 point · add at least one more',
      zero: 'Tap the map to add points (at least 2)',
    );
    return '$_temp0';
  }

  @override
  String geoHintPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count corners · the shape closes when you save',
      two: '2 corners · add at least one more',
      one: '1 corner · add at least 2 more',
      zero: 'Tap the map to add corners (at least 3)',
    );
    return '$_temp0';
  }

  @override
  String get geoUndo => 'Undo last point';

  @override
  String get geoLabel => 'Label';

  @override
  String get geoLabelHint => 'Optional, e.g. Site A';

  @override
  String get boardViewTypeMap => 'Map';

  @override
  String get boardViewTypeForm => 'Form';

  @override
  String mapNoGeoColumns(String board, String boardCap) {
    return 'Add a Geography column (or a Location with coordinates) to show this $board on a map.';
  }

  @override
  String get mapAddGeoColumn => 'Add Geography column';

  @override
  String get mapColorBy => 'Color by';

  @override
  String mapColorByColumn(String column) {
    return 'Color: $column';
  }

  @override
  String mapFitToItems(String items) {
    return 'Fit to $items';
  }

  @override
  String get mapWmsOverlay => 'WMS overlay';

  @override
  String get mapDrawOnItem => 'Draw a location';

  @override
  String get mapDrawPickColumn => 'Which column?';

  @override
  String mapDrawPickItem(String item) {
    return 'Which $item?';
  }

  @override
  String get mapDrawWithoutGeometry => 'Not on the map yet';

  @override
  String get mapDrawWithGeometry => 'Already on the map';

  @override
  String mapNothingPlaced(String items) {
    return 'No $items with a location in this view yet';
  }

  @override
  String get formSaved => 'Form saved';

  @override
  String get formAccepting => 'Accepting responses';

  @override
  String get formClosed => 'Closed';

  @override
  String formResponses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count responses',
      one: '1 response',
      zero: 'No responses yet',
    );
    return '$_temp0';
  }

  @override
  String formLastResponse(String date) {
    return 'Last response $date';
  }

  @override
  String get formShare => 'Share';

  @override
  String get formPreview => 'Preview';

  @override
  String get formSectionForm => 'Form';

  @override
  String get formTitle => 'Title';

  @override
  String get formDescription => 'Description';

  @override
  String get formThankYou => 'Thank-you message';

  @override
  String get formThankYouHint => 'Shown after someone submits';

  @override
  String get formTargetGroup => 'Add responses to';

  @override
  String formFirstGroup(String group) {
    return 'Default: first $group';
  }

  @override
  String get formQuestions => 'Questions';

  @override
  String get formNoQuestions =>
      'No questions yet. Add the fields people should fill in.';

  @override
  String get formAddQuestion => 'Add question';

  @override
  String get formNoMoreFields => 'Every available field is already a question';

  @override
  String get formQuestionLabel => 'Question';

  @override
  String get formQuestionHelp => 'Help text';

  @override
  String get formRequired => 'Required';

  @override
  String get formSectionSettings => 'Settings';

  @override
  String get formAcceptResponses => 'Accept responses';

  @override
  String get formCloseDate => 'Close on';

  @override
  String get formNoCloseDate => 'No close date';

  @override
  String get formRequireSignIn => 'Require sign-in';

  @override
  String get formRequireSignInHint =>
      'Only members of the organisation can respond';

  @override
  String get formAllowFiles => 'Allow file uploads';

  @override
  String formAllowFilesHint(int mb) {
    return 'Up to $mb MB per file';
  }

  @override
  String get formShareTitle => 'Share the form';

  @override
  String get formShareHint =>
      'Anyone with the link can respond in a browser, no app needed.';

  @override
  String get formLinkCopied => 'Form link copied';

  @override
  String get formOpenInBrowser => 'Open in browser';

  @override
  String get formRotate => 'Reset link';

  @override
  String get formRotateTitle => 'Reset the form link?';

  @override
  String get formRotateBody =>
      'The current link and QR code stop working. Share the new link with your respondents.';

  @override
  String get formPreviewChoose => 'Choose…';

  @override
  String get formPreviewMap => 'Pick on a map';

  @override
  String get formPreviewFiles => 'Attach files';

  @override
  String get formSubmit => 'Submit';

  @override
  String get orgFeatureMaps => 'Maps';

  @override
  String get orgFeatureForms => 'Forms';

  @override
  String get orgMaps => 'Maps';

  @override
  String get orgMapsHint =>
      'Map tiles are loaded from this server. For production, self-host the tiles so no requests leave your organisation.';

  @override
  String get orgMapsTileUrl => 'Tile URL template';

  @override
  String get orgMapsAttribution => 'Attribution';

  @override
  String get orgMapsWmsUrl => 'WMS overlay URL';

  @override
  String get orgMapsWmsLayers => 'WMS layers';

  @override
  String get orgMapsWmsLayersHint => 'Comma-separated layer names';

  @override
  String boardDuplicateInBackground(String board) {
    return 'This is a big $board, so it\'s being copied in the background. You\'ll get a notification when the copy is ready.';
  }

  @override
  String boardDuplicateProgress(String items, int done, int total) {
    return 'Copying $items… $done of $total';
  }

  @override
  String boardDuplicateFailed(String board, String reason) {
    return 'Couldn\'t copy the $board: $reason';
  }

  @override
  String get boardDuplicateKeepWorking => 'Keep working';

  @override
  String notificationsBoardCopied(String board) {
    return 'Your copy \"$board\" is ready';
  }

  @override
  String notificationsBoardCopyFailed(String board) {
    return 'Copying \"$board\" failed';
  }

  @override
  String autoTrigEveryEcMonth(String day, String time) {
    return 'Every Ethiopian month on day $day at $time';
  }

  @override
  String autoTrigLastDayOfMonth(String time) {
    return 'On the last day of every month at $time';
  }

  @override
  String autoTrigLastDayOfEcMonth(String time) {
    return 'On the last day of every Ethiopian month at $time';
  }

  @override
  String autoTrigQuarterDay(String day, String period, String time) {
    return 'On day $day of every $period at $time';
  }

  @override
  String autoTrigQuarterLastDay(String period, String time) {
    return 'On the last day of every $period at $time';
  }

  @override
  String get autoPeriodQuarter => 'quarter';

  @override
  String get autoPeriodEcQuarter => 'Ethiopian quarter';

  @override
  String get autoPeriodEfyQuarter => 'EFY quarter';

  @override
  String get boardViewTypeTimeline => 'Timeline';

  @override
  String get boardViewTypeWorkload => 'Workload';

  @override
  String scheduleNoDateBody(String items) {
    return 'This view places $items by their dates.\nAdd a date or timeline column on the table view to use it.';
  }

  @override
  String schedulePartial(String loaded, String total, String items) {
    return 'Showing $loaded of $total $items';
  }

  @override
  String get scheduleLoadAll => 'Load all';

  @override
  String get timelineZoomDay => 'Days';

  @override
  String get timelineZoomWeek => 'Weeks';

  @override
  String get timelineZoomMonth => 'Months';

  @override
  String get timelineNoDates => 'No dates';

  @override
  String get workloadNoPeopleTitle => 'No people column';

  @override
  String workloadNoPeopleBody(String items) {
    return 'Workload counts $items per person.\nAdd a people column on the table view to use it.';
  }

  @override
  String get workloadPeopleFrom => 'People from';

  @override
  String get workloadEffortFrom => 'Effort from';

  @override
  String workloadCountItems(String items) {
    return 'Count $items';
  }

  @override
  String workloadCapacity(String value) {
    return 'Capacity: $value a week';
  }

  @override
  String get workloadCapacityTitle => 'Weekly capacity per person';

  @override
  String workloadLeftOut(int unscheduled, int unassigned) {
    return 'Not counted: $unscheduled without dates, $unassigned unassigned';
  }

  @override
  String get workloadNobody => 'No one to show yet';

  @override
  String get workloadFormerMember => 'Former member';

  @override
  String get workloadOver => 'Over capacity';

  @override
  String get workloadEarlier => 'Earlier weeks';

  @override
  String get workloadLater => 'Later weeks';

  @override
  String workloadWeekOf(String date) {
    return 'Week of $date';
  }

  @override
  String get navDashboards => 'Dashboards';

  @override
  String get dashNew => 'New dashboard';

  @override
  String get dashEmptyTitle => 'No dashboards yet';

  @override
  String dashEmptyBody(String boards) {
    return 'A dashboard brings numbers from several $boards together.';
  }

  @override
  String get dashShared => 'Shared with everyone';

  @override
  String get dashShare => 'Share with everyone';

  @override
  String get dashRefresh => 'Refresh';

  @override
  String get dashAddWidget => 'Add widget';

  @override
  String get dashEditWidget => 'Edit widget';

  @override
  String dashDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String dashDeleteBody(String boards) {
    return 'The $boards it reads from are not affected.';
  }

  @override
  String get dashNoWidgetsTitle => 'Nothing here yet';

  @override
  String dashNoWidgetsBody(String boards) {
    return 'Add a widget and choose the $boards it reads from.';
  }

  @override
  String dashUnavailableBoards(int count, String boards) {
    return '$count of the chosen $boards not available to you';
  }

  @override
  String get dashUnassigned => 'Unassigned';

  @override
  String get dashOther => 'Other';

  @override
  String get dashNothing => 'Nothing to show';

  @override
  String dashMetricCount(String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get dashMetricSum => 'Sum';

  @override
  String get dashMetricAverage => 'Average';

  @override
  String get dashByPerson => 'Person';

  @override
  String get dashTypeNumber => 'Number';

  @override
  String get dashTypeChart => 'Chart';

  @override
  String get dashTypeBattery => 'Status battery';

  @override
  String get dashShow => 'Show';

  @override
  String get dashGroupBy => 'Split by';

  @override
  String get dashChartBar => 'Bars';

  @override
  String get dashChartPie => 'Ring';

  @override
  String get dashWidgetTitle => 'Title';

  @override
  String get dashWidgetTitleHint => 'Named automatically when empty';

  @override
  String get dashFullWidth => 'Full width';

  @override
  String get dashNumberColumns => 'Number columns to use';

  @override
  String get dashMoveEarlier => 'Move earlier';

  @override
  String get dashMoveLater => 'Move later';

  @override
  String get authHelpTitle => 'Trouble signing in?';

  @override
  String get authHelpBody =>
      'Enter your email and we send a 6-digit code. It works for 10 minutes.\n\nNo code? Check your spam folder and that the address is spelled correctly, then ask for a new one.\n\nInvited by your team? Use the address the invitation was sent to.';

  @override
  String get legalTerms => 'Terms of Use';

  @override
  String get legalPrivacy => 'Privacy Policy';

  @override
  String get legalDraftNotice =>
      'Draft: this text has not had a legal review yet.';

  @override
  String get statusHistoryTitle => 'Status history';

  @override
  String get statusHistoryEmpty => 'No status changes recorded yet';

  @override
  String get statusHistoryRemovedLabel => 'Deleted label';

  @override
  String get statusHistoryAutomatic => 'Automatic';

  @override
  String statusHistoryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryMinutes(int count) {
    return '$count min';
  }

  @override
  String get agileBackfill => 'Import older status history';

  @override
  String get agileBackfillHint =>
      'Fills reports with changes made before history was recorded. Safe to repeat.';

  @override
  String agileBackfillDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes added',
      one: '1 change added',
      zero: 'Nothing to add',
    );
    return '$_temp0';
  }

  @override
  String get mapGeoJsonExport => 'Export GeoJSON';

  @override
  String get mapGeoJsonImport => 'Import GeoJSON';

  @override
  String get mapGeoJsonInvalid =>
      'This file is not a GeoJSON FeatureCollection';

  @override
  String get mapGeoJsonProblems => 'Some features had problems:';

  @override
  String mapGeoJsonImported(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items created',
      one: '1 $item created',
    );
    return '$_temp0';
  }

  @override
  String get navDocuments => 'Documents';

  @override
  String get docNew => 'New document';

  @override
  String get docEmptyTitle => 'No documents yet';

  @override
  String get docEmptyBody =>
      'Write notes, plans and meeting minutes, and share them with your team.';

  @override
  String get docHint => 'Start writing. Type # for a heading, - for a list.';

  @override
  String get docParagraph => 'Text';

  @override
  String docHeading(int level) {
    return 'Heading $level';
  }

  @override
  String get docBullet => 'Bulleted list';

  @override
  String get docNumbered => 'Numbered list';

  @override
  String get docCheck => 'Checklist';

  @override
  String get docQuote => 'Quote';

  @override
  String get docCode => 'Code';

  @override
  String get docDivider => 'Divider';

  @override
  String get docBlockType => 'Kind of block';

  @override
  String get docBold => 'Bold';

  @override
  String get docItalic => 'Italic';

  @override
  String get docStrike => 'Strikethrough';

  @override
  String docAddBoard(String board) {
    return 'Link a $board';
  }

  @override
  String get docMoveUp => 'Move up';

  @override
  String get docMoveDown => 'Move down';

  @override
  String get docDeleteBlock => 'Delete block';

  @override
  String docBoardUnavailable(String board) {
    return 'A $board you cannot open';
  }

  @override
  String get docShare => 'Who can open this';

  @override
  String get docAccessPrivate => 'Only me';

  @override
  String get docAccessView => 'Everyone can read';

  @override
  String get docAccessEdit => 'Everyone can edit';

  @override
  String get docReadOnly => 'Read only';

  @override
  String get docSaving => 'Saving…';

  @override
  String get docNotSaved => 'Not saved';

  @override
  String docConflict(String name) {
    return '$name changed this document while you were writing.';
  }

  @override
  String get docUseTheirs => 'Use theirs';

  @override
  String get docKeepMine => 'Keep mine';

  @override
  String get docErrChanged =>
      'Someone else changed this document. Reload it and try again.';

  @override
  String get docHistory => 'History';

  @override
  String get docHistoryEmpty => 'No earlier versions yet.';

  @override
  String get docExport => 'Export as Markdown';

  @override
  String docDeleteTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get docDeleteBody =>
      'The document and its history are removed for everyone.';

  @override
  String get docLeaveTitle => 'Leave without saving?';

  @override
  String get docLeaveBody => 'Your latest changes are not saved.';

  @override
  String get docLeave => 'Leave';

  @override
  String get billTitle => 'Plan and billing';

  @override
  String get billBlurb => 'Your plan, seats and invoices.';

  @override
  String get billDemoNotice =>
      'Demo billing: no money is taken and no card is asked for.';

  @override
  String get billPlanFree => 'Free';

  @override
  String get billPlanPro => 'Pro';

  @override
  String get billPlanTrial => 'Pro trial';

  @override
  String get billCurrentPlan => 'Current plan';

  @override
  String billEnds(String date) {
    return 'Ends on $date. It does not renew by itself.';
  }

  @override
  String get billSeats => 'Seats';

  @override
  String get billSeatsNote => 'Viewers and guests do not use a seat.';

  @override
  String billOfLimit(String used, String limit) {
    return '$used of $limit';
  }

  @override
  String billUnlimited(String used) {
    return '$used, unlimited';
  }

  @override
  String billStartTrial(int days) {
    return 'Try Pro free for $days days';
  }

  @override
  String get billUpgrade => 'Upgrade to Pro';

  @override
  String get billRenew => 'Renew';

  @override
  String get billAddSeats => 'Add seats';

  @override
  String get billMonthly => 'Monthly';

  @override
  String get billYearly => 'Yearly';

  @override
  String billPerSeat(String price) {
    return '$price per seat';
  }

  @override
  String get billNewTotal => 'New number of seats';

  @override
  String billSeatsRange(int min, int max) {
    return 'Enter a number from $min to $max';
  }

  @override
  String billTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String get billProrated =>
      'You pay only for the rest of this period. The amount is shown before you pay.';

  @override
  String get billContinue => 'Continue';

  @override
  String billPayTitle(String amount) {
    return 'Pay $amount?';
  }

  @override
  String get billPayDemo => 'Pay (demo)';

  @override
  String get billPaidToast => 'Your plan is updated.';

  @override
  String get billInvoices => 'Invoices';

  @override
  String get billNoInvoices => 'No invoices yet.';

  @override
  String get billPaid => 'Paid';

  @override
  String get billPending => 'Not paid';

  @override
  String billInvoiceSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats',
      one: '1 seat',
    );
    return '$_temp0';
  }

  @override
  String billErrSeats(int limit) {
    return 'Your plan includes $limit seats and all are in use. An admin can add seats under Plan and billing.';
  }

  @override
  String billErrBoards(int limit, String boards) {
    return 'The Free plan includes $limit $boards. An admin can upgrade under Plan and billing.';
  }

  @override
  String get billErrTrialUsed => 'The free trial has already been used.';

  @override
  String get billErrSeatsFixed =>
      'Renewing keeps the seats you have. Add seats separately.';

  @override
  String get billErrSeatsTooFew =>
      'That is fewer seats than the people who use one.';

  @override
  String get billErrInvoiceExpired =>
      'This invoice is no longer valid. Start again.';
}
