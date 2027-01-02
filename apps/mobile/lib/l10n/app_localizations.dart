import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_am.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('am'),
    Locale('en'),
    Locale('es'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Dayflow'**
  String get appTitle;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get commonSaved;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get commonRename;

  /// No description provided for @commonDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get commonDuplicate;

  /// No description provided for @commonArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get commonArchive;

  /// No description provided for @commonRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get commonRestore;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonTryAgain;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @commonCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get commonCopy;

  /// No description provided for @commonApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get commonApply;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @commonSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get commonSelectAll;

  /// No description provided for @commonMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get commonMore;

  /// No description provided for @commonOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get commonOpen;

  /// No description provided for @commonSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get commonSend;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get commonShowMore;

  /// No description provided for @commonNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get commonNone;

  /// No description provided for @commonUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get commonUntitled;

  /// No description provided for @commonSomeone.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get commonSomeone;

  /// No description provided for @commonSomethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get commonSomethingWentWrong;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navMyWork.
  ///
  /// In en, this message translates to:
  /// **'My work'**
  String get navMyWork;

  /// No description provided for @navNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get navNotifications;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updateCap} feed'**
  String navUpdateFeed(String update, String updates, String updateCap);

  /// No description provided for @navFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get navFavorites;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{workspacesCap}'**
  String navWorkspaces(String workspacesCap);

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Device language'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get languageSpanish;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @languageSaved.
  ///
  /// In en, this message translates to:
  /// **'Language updated'**
  String get languageSaved;

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute ago} other{{count} minutes ago}}'**
  String timeMinutesAgo(int count);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String timeHoursAgo(int count);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String timeDaysAgo(int count);

  /// No description provided for @timeMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String timeMinutesShort(int count);

  /// No description provided for @timeHoursShort.
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String timeHoursShort(int count);

  /// No description provided for @timeDaysShort.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String timeDaysShort(int count);

  /// No description provided for @timeYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get timeYesterday;

  /// No description provided for @timeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timeToday;

  /// No description provided for @timeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get timeTomorrow;

  /// No description provided for @authAccountPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose an account to log in'**
  String get authAccountPickerTitle;

  /// No description provided for @authAccountPickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ve found several accounts linked to\n{email}'**
  String authAccountPickerSubtitle(String email);

  /// Relative time the account was last used, e.g. "5 minutes ago".
  ///
  /// In en, this message translates to:
  /// **'Last used: {time}'**
  String authAccountLastUsed(String time);

  /// No description provided for @authCreateAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s create your account'**
  String get authCreateAccountTitle;

  /// No description provided for @authCreateAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your name and password to create an account for\n{email}'**
  String authCreateAccountSubtitle(String email);

  /// No description provided for @authFullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your full name'**
  String get authFullNameLabel;

  /// No description provided for @authCreatePasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Create password (8+ characters)'**
  String get authCreatePasswordLabel;

  /// No description provided for @authEmailSignupTitle.
  ///
  /// In en, this message translates to:
  /// **'Create new account'**
  String get authEmailSignupTitle;

  /// No description provided for @authEmailLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to your account'**
  String get authEmailLoginTitle;

  /// No description provided for @authHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get authHelp;

  /// No description provided for @authContinueWithTelegram.
  ///
  /// In en, this message translates to:
  /// **'Continue with Telegram'**
  String get authContinueWithTelegram;

  /// No description provided for @authTelegramEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Almost there'**
  String get authTelegramEmailTitle;

  /// No description provided for @authTelegramEmailBlurb.
  ///
  /// In en, this message translates to:
  /// **'Telegram does not share your email address. Enter it once and we\'ll send a code to confirm it; after that, Telegram alone signs you in.'**
  String get authTelegramEmailBlurb;

  /// No description provided for @authTelegramOpened.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in with Telegram in your browser. You will come back here automatically.'**
  String get authTelegramOpened;

  /// Divider between social sign-in buttons and the email field.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get authOr;

  /// No description provided for @authEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get authEmailLabel;

  /// No description provided for @authEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your work email address'**
  String get authEmailHint;

  /// No description provided for @authCreateAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authCreateAccountButton;

  /// No description provided for @authContinueWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Continue with email'**
  String get authContinueWithEmail;

  /// No description provided for @authOtpTitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent you an email'**
  String get authOtpTitle;

  /// No description provided for @authOtpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter the verification code we sent to\n{email}'**
  String authOtpSubtitle(String email);

  /// Development-only echo of the one-time code.
  ///
  /// In en, this message translates to:
  /// **'Dev code: {code}'**
  String authOtpDevCode(String code);

  /// Countdown until the code can be resent; "s" abbreviates seconds.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t get an email? Send again ({seconds}s)'**
  String authOtpResendIn(int seconds);

  /// No description provided for @authOtpResend.
  ///
  /// In en, this message translates to:
  /// **'Send the code again'**
  String get authOtpResend;

  /// No description provided for @authPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get authPasswordTitle;

  /// No description provided for @authLoggingInAs.
  ///
  /// In en, this message translates to:
  /// **'Logging in as\n{email}'**
  String authLoggingInAs(String email);

  /// No description provided for @authPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPasswordLabel;

  /// No description provided for @authLogIn.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get authLogIn;

  /// No description provided for @authEmailCodeInstead.
  ///
  /// In en, this message translates to:
  /// **'Email me a one-time code instead'**
  String get authEmailCodeInstead;

  /// No description provided for @onboardingDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Done!'**
  String get onboardingDoneTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Your {workspace} is ready.\nLet’s get your work flowing.'**
  String onboardingDoneSubtitle(String workspace, String workspaceCap);

  /// No description provided for @onboardingStartExploring.
  ///
  /// In en, this message translates to:
  /// **'Start exploring'**
  String get onboardingStartExploring;

  /// No description provided for @onboardingNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications to know when you\'re mentioned'**
  String get onboardingNotificationsTitle;

  /// No description provided for @onboardingNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can pause or turn them off anytime'**
  String get onboardingNotificationsSubtitle;

  /// Persona question; {slot} is a blank line or the chosen answer (Work / Personal / School).
  ///
  /// In en, this message translates to:
  /// **'I\'m here for {slot}'**
  String onboardingHereFor(String slot);

  /// Persona question; {slot} is a blank line or the chosen category.
  ///
  /// In en, this message translates to:
  /// **'I want to manage {slot}'**
  String onboardingWantToManage(String slot);

  /// Second line after "I want to manage …"; {slot} is a blank line or the chosen work area.
  ///
  /// In en, this message translates to:
  /// **'and I mainly work on {slot}'**
  String onboardingMainlyWorkOn(String slot);

  /// No description provided for @onboardingUseForWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get onboardingUseForWork;

  /// No description provided for @onboardingUseForPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get onboardingUseForPersonal;

  /// No description provided for @onboardingUseForSchool.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get onboardingUseForSchool;

  /// No description provided for @onboardingManageMoreWorkflows.
  ///
  /// In en, this message translates to:
  /// **'More Workflows'**
  String get onboardingManageMoreWorkflows;

  /// No description provided for @onboardingManageConstruction.
  ///
  /// In en, this message translates to:
  /// **'Construction'**
  String get onboardingManageConstruction;

  /// No description provided for @onboardingManageOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get onboardingManageOperations;

  /// No description provided for @onboardingManageProductManagement.
  ///
  /// In en, this message translates to:
  /// **'Product management'**
  String get onboardingManageProductManagement;

  /// No description provided for @onboardingManageHrRecruiting.
  ///
  /// In en, this message translates to:
  /// **'HR and Recruiting'**
  String get onboardingManageHrRecruiting;

  /// No description provided for @onboardingWorkTaskManagement.
  ///
  /// In en, this message translates to:
  /// **'Task management'**
  String get onboardingWorkTaskManagement;

  /// No description provided for @onboardingWorkBusinessOperations.
  ///
  /// In en, this message translates to:
  /// **'Business operations'**
  String get onboardingWorkBusinessOperations;

  /// No description provided for @onboardingWorkClientProjects.
  ///
  /// In en, this message translates to:
  /// **'Client projects'**
  String get onboardingWorkClientProjects;

  /// No description provided for @onboardingWorkContentCalendar.
  ///
  /// In en, this message translates to:
  /// **'Content calendar'**
  String get onboardingWorkContentCalendar;

  /// No description provided for @onboardingWorkEventManagement.
  ///
  /// In en, this message translates to:
  /// **'Event management'**
  String get onboardingWorkEventManagement;

  /// No description provided for @onboardingWorkDigitalAssetManagement.
  ///
  /// In en, this message translates to:
  /// **'Digital asset management'**
  String get onboardingWorkDigitalAssetManagement;

  /// No description provided for @onboardingWorkRequestsAndApprovals.
  ///
  /// In en, this message translates to:
  /// **'Requests and approvals'**
  String get onboardingWorkRequestsAndApprovals;

  /// No description provided for @onboardingWorkResourceManagement.
  ///
  /// In en, this message translates to:
  /// **'Resource management'**
  String get onboardingWorkResourceManagement;

  /// No description provided for @onboardingWorkPortfolioManagement.
  ///
  /// In en, this message translates to:
  /// **'Portfolio management'**
  String get onboardingWorkPortfolioManagement;

  /// No description provided for @onboardingWorkGoalsAndStrategy.
  ///
  /// In en, this message translates to:
  /// **'Goals and strategy'**
  String get onboardingWorkGoalsAndStrategy;

  /// No description provided for @onboardingTermsNotice.
  ///
  /// In en, this message translates to:
  /// **'By signing up you agree to the Terms of Use and Privacy Policy'**
  String get onboardingTermsNotice;

  /// No description provided for @onboardingCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get onboardingCreateAccount;

  /// No description provided for @welcomeTagline.
  ///
  /// In en, this message translates to:
  /// **'Get your work done anytime, anywhere'**
  String get welcomeTagline;

  /// No description provided for @welcomeCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create new account'**
  String get welcomeCreateAccount;

  /// No description provided for @inviteJoining.
  ///
  /// In en, this message translates to:
  /// **'Joining the team…'**
  String get inviteJoining;

  /// No description provided for @inviteFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'This invitation could not be used'**
  String get inviteFailedTitle;

  /// No description provided for @inviteGoHome.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get inviteGoHome;

  /// No description provided for @inviteJoinedTeam.
  ///
  /// In en, this message translates to:
  /// **'You joined the team!'**
  String get inviteJoinedTeam;

  /// Name of the account (team) the user just joined.
  ///
  /// In en, this message translates to:
  /// **'Welcome to {account}!'**
  String inviteWelcomeTo(String account);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You are all set — the team\'s {boards} are waiting.'**
  String inviteAllSet(String boards, String boardsCap);

  /// No description provided for @inviteTakeMeThere.
  ///
  /// In en, this message translates to:
  /// **'Take me there'**
  String get inviteTakeMeThere;

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get supportTitle;

  /// No description provided for @supportFaqHeader.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked'**
  String get supportFaqHeader;

  /// No description provided for @supportFaqInviteQuestion.
  ///
  /// In en, this message translates to:
  /// **'How do I invite my team?'**
  String get supportFaqInviteQuestion;

  /// No description provided for @supportFaqInviteAnswer.
  ///
  /// In en, this message translates to:
  /// **'Open More → Members & invitations and enter their email. They get an invite link by email; opening it on a phone with Dayflow installed joins them straight into your account.'**
  String get supportFaqInviteAnswer;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'What is the difference between {board} types?'**
  String supportFaqBoardTypesQuestion(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Main {boards} are visible to everyone in the account. Private and shareable {boards} are visible only to their {board} members and account admins.'**
  String supportFaqBoardTypesAnswer(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  );

  /// No description provided for @supportFaqNotificationsQuestion.
  ///
  /// In en, this message translates to:
  /// **'Where do my notifications come from?'**
  String get supportFaqNotificationsQuestion;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You are notified when someone @mentions you, replies to your {update}, or assigns you to an {item}. Email delivery for these can be turned off under Settings → Notifications.'**
  String supportFaqNotificationsAnswer(
    String update,
    String updateCap,
    String item,
    String itemCap,
  );

  /// No description provided for @supportFaqMyWorkQuestion.
  ///
  /// In en, this message translates to:
  /// **'How does My Work decide its buckets?'**
  String get supportFaqMyWorkQuestion;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'My Work gathers every {item} assigned to you through a People column across all {boards} you can see, grouped by the {item}\'s date: overdue, today, this week, later, or without a date.'**
  String supportFaqMyWorkAnswer(
    String item,
    String itemCap,
    String boards,
    String boardsCap,
  );

  /// No description provided for @supportFaqOfflineQuestion.
  ///
  /// In en, this message translates to:
  /// **'Can I use Dayflow offline?'**
  String get supportFaqOfflineQuestion;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Dayflow needs a connection to load and save work. If the live-updates link drops, {boards} fall back to refreshing automatically every half minute until it recovers.'**
  String supportFaqOfflineAnswer(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'How do I export a {board}?'**
  String supportFaqExportQuestion(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Open the {board}, tap the ⋮ menu, and choose “Export to CSV”. The file includes every {group}, {item}, and column.'**
  String supportFaqExportAnswer(
    String board,
    String boardCap,
    String group,
    String groupCap,
    String item,
    String itemCap,
  );

  /// No description provided for @supportStillStuck.
  ///
  /// In en, this message translates to:
  /// **'Still stuck?'**
  String get supportStillStuck;

  /// No description provided for @supportContactUs.
  ///
  /// In en, this message translates to:
  /// **'Contact us'**
  String get supportContactUs;

  /// No description provided for @supportContactHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened or what you need'**
  String get supportContactHint;

  /// No description provided for @supportMessageSent.
  ///
  /// In en, this message translates to:
  /// **'Thanks — your message was sent'**
  String get supportMessageSent;

  /// No description provided for @supportContactSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Report a problem or ask a question — it lands with the team.'**
  String get supportContactSubtitle;

  /// Profile card line: account name and the user's role in it.
  ///
  /// In en, this message translates to:
  /// **'{account} · {role}'**
  String moreAccountRole(String account, String role);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updateCap} feed'**
  String moreUpdateFeed(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {board}'**
  String moreNewBoard(String board);

  /// No description provided for @moreMembers.
  ///
  /// In en, this message translates to:
  /// **'Members & invitations'**
  String get moreMembers;

  /// No description provided for @moreArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive & trash'**
  String get moreArchive;

  /// No description provided for @moreAcceptInvite.
  ///
  /// In en, this message translates to:
  /// **'Accept an invitation'**
  String get moreAcceptInvite;

  /// No description provided for @moreAcceptInviteBody.
  ///
  /// In en, this message translates to:
  /// **'Paste the invitation link you were sent.'**
  String get moreAcceptInviteBody;

  /// No description provided for @moreJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get moreJoin;

  /// Toast after accepting an invite; {role} is a localized role name (Admin, Member…).
  ///
  /// In en, this message translates to:
  /// **'You joined {account} as {role}'**
  String moreJoinedAs(String account, String role);

  /// No description provided for @widgetShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get widgetShowPassword;

  /// No description provided for @widgetHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get widgetHidePassword;

  /// No description provided for @settingsYourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get settingsYourName;

  /// No description provided for @settingsPhotoUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile photo updated'**
  String get settingsPhotoUpdated;

  /// No description provided for @settingsChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change profile photo'**
  String get settingsChangePhoto;

  /// No description provided for @settingsChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsChangePassword;

  /// No description provided for @settingsCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get settingsCurrentPassword;

  /// No description provided for @settingsNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password (8+ characters)'**
  String get settingsNewPassword;

  /// No description provided for @settingsChangePasswordNote.
  ///
  /// In en, this message translates to:
  /// **'Changing your password signs out your other sessions.'**
  String get settingsChangePasswordNote;

  /// No description provided for @settingsChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get settingsChange;

  /// No description provided for @settingsPasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed'**
  String get settingsPasswordChanged;

  /// No description provided for @settingsSendFeedback.
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get settingsSendFeedback;

  /// No description provided for @settingsFeedbackHint.
  ///
  /// In en, this message translates to:
  /// **'What\'s on your mind?'**
  String get settingsFeedbackHint;

  /// No description provided for @settingsFeedbackSent.
  ///
  /// In en, this message translates to:
  /// **'Your request was sent'**
  String get settingsFeedbackSent;

  /// Confirmation title; {name} is the account (team) name.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String settingsDeleteAccountTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Everything in this account — {boards}, {items}, files, and members — will be permanently deleted in {days, plural, =1{1 day} other{{days} days}}. Until then any admin can cancel from this screen.'**
  String settingsDeleteAccountBody(int days, String boards, String items);

  /// No description provided for @settingsKeepAccount.
  ///
  /// In en, this message translates to:
  /// **'Keep account'**
  String get settingsKeepAccount;

  /// No description provided for @settingsScheduleDeletion.
  ///
  /// In en, this message translates to:
  /// **'Schedule deletion'**
  String get settingsScheduleDeletion;

  /// No description provided for @settingsDeletionScheduled.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Deletion scheduled — cancel any time in the next day} other{Deletion scheduled — cancel any time in the next {days} days}}'**
  String settingsDeletionScheduled(int days);

  /// No description provided for @settingsDeletionCancelled.
  ///
  /// In en, this message translates to:
  /// **'Deletion cancelled — the account stays'**
  String get settingsDeletionCancelled;

  /// No description provided for @settingsSetStatus.
  ///
  /// In en, this message translates to:
  /// **'Set your status'**
  String get settingsSetStatus;

  /// No description provided for @settingsStatusNone.
  ///
  /// In en, this message translates to:
  /// **'No status'**
  String get settingsStatusNone;

  /// No description provided for @settingsStatusWorkingFromHome.
  ///
  /// In en, this message translates to:
  /// **'Working from home'**
  String get settingsStatusWorkingFromHome;

  /// No description provided for @settingsStatusOutSick.
  ///
  /// In en, this message translates to:
  /// **'Out sick'**
  String get settingsStatusOutSick;

  /// No description provided for @settingsStatusOnBreak.
  ///
  /// In en, this message translates to:
  /// **'On a break'**
  String get settingsStatusOnBreak;

  /// No description provided for @settingsStatusOutOfOffice.
  ///
  /// In en, this message translates to:
  /// **'Out of office'**
  String get settingsStatusOutOfOffice;

  /// No description provided for @settingsStatusWorkingOutside.
  ///
  /// In en, this message translates to:
  /// **'Working outside'**
  String get settingsStatusWorkingOutside;

  /// No description provided for @settingsStatusFamilyTime.
  ///
  /// In en, this message translates to:
  /// **'Family time'**
  String get settingsStatusFamilyTime;

  /// No description provided for @settingsStatusDoNotDisturb.
  ///
  /// In en, this message translates to:
  /// **'Do not disturb'**
  String get settingsStatusDoNotDisturb;

  /// No description provided for @settingsRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get settingsRoleAdmin;

  /// No description provided for @settingsRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get settingsRoleMember;

  /// No description provided for @settingsRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get settingsRoleViewer;

  /// No description provided for @settingsRoleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get settingsRoleGuest;

  /// No description provided for @settingsProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfile;

  /// No description provided for @settingsName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsName;

  /// No description provided for @settingsStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get settingsStatus;

  /// No description provided for @settingsEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get settingsEmail;

  /// No description provided for @settingsPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get settingsPassword;

  /// No description provided for @settingsNotificationsSection.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsSection;

  /// No description provided for @settingsPushNotifications.
  ///
  /// In en, this message translates to:
  /// **'Push notifications'**
  String get settingsPushNotifications;

  /// No description provided for @settingsPushNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Mentions, assignments and replies'**
  String get settingsPushNotificationsSubtitle;

  /// No description provided for @settingsEmailNotifications.
  ///
  /// In en, this message translates to:
  /// **'Email notifications'**
  String get settingsEmailNotifications;

  /// No description provided for @settingsEmailNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A summary when you are away'**
  String get settingsEmailNotificationsSubtitle;

  /// No description provided for @settingsPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get settingsPreferences;

  /// No description provided for @settingsSupport.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get settingsSupport;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsYourRole.
  ///
  /// In en, this message translates to:
  /// **'Your role'**
  String get settingsYourRole;

  /// No description provided for @settingsMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get settingsMembers;

  /// No description provided for @settingsManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get settingsManage;

  /// No description provided for @settingsSwitchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get settingsSwitchAccount;

  /// Toast after switching account; {name} is the account name.
  ///
  /// In en, this message translates to:
  /// **'Switched to {name}'**
  String settingsSwitchedTo(String name);

  /// No description provided for @settingsDangerZone.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get settingsDangerZone;

  /// No description provided for @settingsDeleteThisAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete this account'**
  String get settingsDeleteThisAccount;

  /// No description provided for @settingsGracePeriod.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1-day grace period} other{{days}-day grace period}}'**
  String settingsGracePeriod(int days);

  /// Already-formatted deletion date.
  ///
  /// In en, this message translates to:
  /// **'This account will be permanently deleted on {date}.'**
  String settingsDeletionDate(String date);

  /// No description provided for @settingsCancelDeletion.
  ///
  /// In en, this message translates to:
  /// **'Cancel deletion'**
  String get settingsCancelDeletion;

  /// No description provided for @settingsLogOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get settingsLogOut;

  /// No description provided for @boardViewTypeTable.
  ///
  /// In en, this message translates to:
  /// **'Table'**
  String get boardViewTypeTable;

  /// No description provided for @boardViewTypeList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get boardViewTypeList;

  /// No description provided for @boardViewTypeKanban.
  ///
  /// In en, this message translates to:
  /// **'Kanban'**
  String get boardViewTypeKanban;

  /// No description provided for @boardViewTypeCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get boardViewTypeCalendar;

  /// No description provided for @boardViewTypeDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get boardViewTypeDashboard;

  /// No description provided for @boardTableViewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Table view'**
  String get boardTableViewTooltip;

  /// No description provided for @boardBackToTable.
  ///
  /// In en, this message translates to:
  /// **'Back to table'**
  String get boardBackToTable;

  /// App bar subtitle: the view name and how many items the board has.
  ///
  /// In en, this message translates to:
  /// **'{view} · {count, plural, =1{1 {item}} other{{count} {items}}}'**
  String boardViewSubtitleItems(
    String view,
    int count,
    String item,
    String items,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You can only view this {board}'**
  String boardViewOnlyToast(String board, String boardCap);

  /// Label of a name text field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get boardFieldName;

  /// No description provided for @boardViewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Views'**
  String get boardViewsTitle;

  /// No description provided for @boardNewView.
  ///
  /// In en, this message translates to:
  /// **'New view'**
  String get boardNewView;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No saved views yet. The table shows every {item}.'**
  String boardNoSavedViews(String item, String itemCap);

  /// Tooltip of the ⋮ button next to a saved view.
  ///
  /// In en, this message translates to:
  /// **'View options'**
  String get boardViewOptions;

  /// No description provided for @boardViewSetDefault.
  ///
  /// In en, this message translates to:
  /// **'Set as default'**
  String get boardViewSetDefault;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'A {board} keeps at least one view'**
  String boardViewKeepOne(String board, String boardCap);

  /// No description provided for @boardRenameView.
  ///
  /// In en, this message translates to:
  /// **'Rename view'**
  String get boardRenameView;

  /// No description provided for @boardDeleteViewTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String boardDeleteViewTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Its filters, sort and column settings are lost. {itemsCap} are not affected.'**
  String boardDeleteViewBody(String items, String itemsCap);

  /// No description provided for @boardCreateView.
  ///
  /// In en, this message translates to:
  /// **'Create view'**
  String get boardCreateView;

  /// No description provided for @boardDuplicateModeStructure.
  ///
  /// In en, this message translates to:
  /// **'Structure only'**
  String get boardDuplicateModeStructure;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Columns, {groups} and views — no {items}'**
  String boardDuplicateModeStructureBlurb(
    String groups,
    String groupsCap,
    String items,
    String itemsCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Structure and {items}'**
  String boardDuplicateModeItems(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Everything above plus every {item} and {subitem}'**
  String boardDuplicateModeItemsBlurb(
    String item,
    String itemCap,
    String subitem,
    String subitemCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Structure, {items} and {updates}'**
  String boardDuplicateModeItemsAndUpdates(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Also copies each {item}\'s conversation'**
  String boardDuplicateModeItemsAndUpdatesBlurb(String item, String itemCap);

  /// No description provided for @boardDuplicatedAs.
  ///
  /// In en, this message translates to:
  /// **'Duplicated as \"{name}\"'**
  String boardDuplicatedAs(String name);

  /// Default name of a duplicated board.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String boardDuplicateCopyName(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Duplicate {board}'**
  String boardDuplicateTitle(String board, String boardCap);

  /// No description provided for @boardDuplicateWhatToCopy.
  ///
  /// In en, this message translates to:
  /// **'What to copy'**
  String get boardDuplicateWhatToCopy;

  /// No description provided for @boardSavedAsTemplate.
  ///
  /// In en, this message translates to:
  /// **'Saved as template'**
  String get boardSavedAsTemplate;

  /// No description provided for @boardSaveAsTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Save as template'**
  String get boardSaveAsTemplateTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Anyone in your account can start a {board} from it'**
  String boardSaveAsTemplateSubtitle(String board, String boardCap);

  /// No description provided for @boardTemplateNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Template name'**
  String get boardTemplateNameLabel;

  /// No description provided for @boardTemplateDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get boardTemplateDescriptionLabel;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Include {items}'**
  String boardTemplateIncludeItems(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This {board} has no {items} yet'**
  String boardTemplateNoItems(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copies 1 {item} as sample rows (no {subitems} or {updates})} other{Copies {count} {items} as sample rows (no {subitems} or {updates})}}'**
  String boardTemplateCopiesItems(
    int count,
    String item,
    String subitems,
    String updates,
    String items,
  );

  /// No description provided for @boardSaveTemplateButton.
  ///
  /// In en, this message translates to:
  /// **'Save template'**
  String get boardSaveTemplateButton;

  /// No description provided for @boardMovedTo.
  ///
  /// In en, this message translates to:
  /// **'Moved to {board}'**
  String boardMovedTo(String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Move to another {board}'**
  String boardMoveToAnotherBoard(String board, String boardCap);

  /// An item name shown in quotes.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\"'**
  String boardQuotedName(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Search {boards}'**
  String boardSearchBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'There is no other {board} to move this {item} to.'**
  String boardMoveNoOtherBoard(
    String board,
    String boardCap,
    String item,
    String itemCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {boards} match \"{query}\".'**
  String boardMoveNoBoardsMatch(String query, String boards, String boardsCap);

  /// No description provided for @boardMoveToTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to {board}'**
  String boardMoveToTitle(String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupCap}'**
  String boardMoveGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'That {board} has no {groups} yet.'**
  String boardMoveTargetNoGroups(
    String board,
    String boardCap,
    String groups,
    String groupsCap,
  );

  /// No description provided for @boardMoveWhatMoves.
  ///
  /// In en, this message translates to:
  /// **'What moves'**
  String get boardMoveWhatMoves;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The {item} name moves; it has no column values to carry over.'**
  String boardMoveNoValues(String item, String itemCap);

  /// No description provided for @boardMoveColumnLost.
  ///
  /// In en, this message translates to:
  /// **'{column} will be lost'**
  String boardMoveColumnLost(String column);

  /// {type} is a lower-case column type name (boardColumnType*).
  ///
  /// In en, this message translates to:
  /// **'No matching {type} column on {board}'**
  String boardMoveNoMatchingColumn(String type, String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {subitem} moves along and maps to the target {board}\'s {subitem} columns.} other{{count} {subitems} move along and map to the target {board}\'s {subitem} columns.}}'**
  String boardMoveSubitems(
    int count,
    String subitem,
    String board,
    String subitems,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updatesCap}, files and activity travel with the {item}.'**
  String boardMoveTravels(
    String updates,
    String updatesCap,
    String item,
    String itemCap,
  );

  /// No description provided for @boardMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get boardMove;

  /// Lower-case column type name used inside a sentence.
  ///
  /// In en, this message translates to:
  /// **'status'**
  String get boardColumnTypeStatus;

  /// No description provided for @boardColumnTypePeople.
  ///
  /// In en, this message translates to:
  /// **'people'**
  String get boardColumnTypePeople;

  /// No description provided for @boardColumnTypeDate.
  ///
  /// In en, this message translates to:
  /// **'date'**
  String get boardColumnTypeDate;

  /// No description provided for @boardColumnTypeTimeline.
  ///
  /// In en, this message translates to:
  /// **'timeline'**
  String get boardColumnTypeTimeline;

  /// No description provided for @boardColumnTypeText.
  ///
  /// In en, this message translates to:
  /// **'text'**
  String get boardColumnTypeText;

  /// No description provided for @boardColumnTypeLongText.
  ///
  /// In en, this message translates to:
  /// **'long text'**
  String get boardColumnTypeLongText;

  /// No description provided for @boardColumnTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'number'**
  String get boardColumnTypeNumber;

  /// No description provided for @boardColumnTypeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'checkbox'**
  String get boardColumnTypeCheckbox;

  /// No description provided for @boardColumnTypeDropdown.
  ///
  /// In en, this message translates to:
  /// **'dropdown'**
  String get boardColumnTypeDropdown;

  /// No description provided for @boardColumnTypeTags.
  ///
  /// In en, this message translates to:
  /// **'tags'**
  String get boardColumnTypeTags;

  /// No description provided for @boardColumnTypeLink.
  ///
  /// In en, this message translates to:
  /// **'link'**
  String get boardColumnTypeLink;

  /// No description provided for @boardColumnTypeEmail.
  ///
  /// In en, this message translates to:
  /// **'email'**
  String get boardColumnTypeEmail;

  /// No description provided for @boardColumnTypePhone.
  ///
  /// In en, this message translates to:
  /// **'phone'**
  String get boardColumnTypePhone;

  /// No description provided for @boardColumnTypeLocation.
  ///
  /// In en, this message translates to:
  /// **'location'**
  String get boardColumnTypeLocation;

  /// No description provided for @boardColumnTypeFiles.
  ///
  /// In en, this message translates to:
  /// **'files'**
  String get boardColumnTypeFiles;

  /// No description provided for @boardColumnTypeRating.
  ///
  /// In en, this message translates to:
  /// **'rating'**
  String get boardColumnTypeRating;

  /// No description provided for @boardColumnTypeVote.
  ///
  /// In en, this message translates to:
  /// **'vote'**
  String get boardColumnTypeVote;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{item} ID'**
  String boardColumnTypeItemId(String item, String itemCap);

  /// No description provided for @boardColumnTypeCreationLog.
  ///
  /// In en, this message translates to:
  /// **'creation log'**
  String get boardColumnTypeCreationLog;

  /// No description provided for @boardColumnTypeLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'last updated'**
  String get boardColumnTypeLastUpdated;

  /// No description provided for @boardColumnTypeAutoNumber.
  ///
  /// In en, this message translates to:
  /// **'auto number'**
  String get boardColumnTypeAutoNumber;

  /// No description provided for @boardKanbanLanesBy.
  ///
  /// In en, this message translates to:
  /// **'Lanes by'**
  String get boardKanbanLanesBy;

  /// No description provided for @boardKanbanFilteredByView.
  ///
  /// In en, this message translates to:
  /// **'Filtered by view'**
  String get boardKanbanFilteredByView;

  /// Lane for items with no value in the lane column; {column} is the column title.
  ///
  /// In en, this message translates to:
  /// **'No {column}'**
  String boardKanbanNoValueLane(String column);

  /// No description provided for @boardKanbanDropHere.
  ///
  /// In en, this message translates to:
  /// **'Drop here'**
  String get boardKanbanDropHere;

  /// An empty kanban lane.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get boardKanbanEmptyLane;

  /// No description provided for @boardKanbanNoStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'No status column'**
  String get boardKanbanNoStatusTitle;

  /// No description provided for @boardKanbanNoStatusBody.
  ///
  /// In en, this message translates to:
  /// **'Kanban lanes come from a status or dropdown column.\nAdd one on the table view to use this.'**
  String get boardKanbanNoStatusBody;

  /// No description provided for @boardCalendarDatesFrom.
  ///
  /// In en, this message translates to:
  /// **'Dates from'**
  String get boardCalendarDatesFrom;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Select a day to see its {items}'**
  String boardCalendarSelectDay(String items, String itemsCap);

  /// {date} is a formatted month and day.
  ///
  /// In en, this message translates to:
  /// **'Nothing due {date}'**
  String boardCalendarNothingDue(String date);

  /// No description provided for @boardCalendarPreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get boardCalendarPreviousMonth;

  /// No description provided for @boardCalendarNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get boardCalendarNextMonth;

  /// No description provided for @boardCalendarNoDateTitle.
  ///
  /// In en, this message translates to:
  /// **'No date column'**
  String get boardCalendarNoDateTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The calendar places {items} by their date column.\nAdd one on the table view to use this.'**
  String boardCalendarNoDateBody(String items, String itemsCap);

  /// No description provided for @boardDashboardEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to chart yet'**
  String get boardDashboardEmptyTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {items} to the {board} and this dashboard fills itself in.'**
  String boardDashboardEmptyBody(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String boardDashboardItems(String items, String itemsCap);

  /// Stat tile: share of items whose status is done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get boardDashboardDone;

  /// No description provided for @boardDashboardDoneOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String boardDashboardDoneOf(int done, int total);

  /// No description provided for @boardDashboardOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get boardDashboardOverdue;

  /// No description provided for @boardDashboardStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get boardDashboardStatus;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} per {group}'**
  String boardDashboardItemsPerGroup(
    String items,
    String itemsCap,
    String group,
    String groupCap,
  );

  /// No description provided for @boardDashboardNumbers.
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get boardDashboardNumbers;

  /// Sum of a number column; {value} is pre-formatted.
  ///
  /// In en, this message translates to:
  /// **'Σ {value}'**
  String boardDashboardSum(String value);

  /// Average of a number column; {value} is pre-formatted.
  ///
  /// In en, this message translates to:
  /// **'avg {value}'**
  String boardDashboardAverage(String value);

  /// No description provided for @boardDashboardComingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get boardDashboardComingUp;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled — {items} with a date land here.'**
  String boardDashboardNothingScheduled(String items, String itemsCap);

  /// No description provided for @boardTypeMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get boardTypeMain;

  /// No description provided for @boardTypeMainDescription.
  ///
  /// In en, this message translates to:
  /// **'Visible to everyone in your account'**
  String get boardTypeMainDescription;

  /// No description provided for @boardTypePrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get boardTypePrivate;

  /// No description provided for @boardTypePrivateDescription.
  ///
  /// In en, this message translates to:
  /// **'Only people you invite can see it'**
  String get boardTypePrivateDescription;

  /// No description provided for @boardTypeShareable.
  ///
  /// In en, this message translates to:
  /// **'Shareable'**
  String get boardTypeShareable;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Invite-only — the {board} type guests can join'**
  String boardTypeShareableDescription(String board, String boardCap);

  /// No description provided for @boardDeleteTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete template \"{name}\"?'**
  String boardDeleteTemplateTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardsCap} already created from it are not affected.'**
  String boardDeleteTemplateBody(String boards, String boardsCap);

  /// No description provided for @boardTemplateDeleted.
  ///
  /// In en, this message translates to:
  /// **'Template deleted'**
  String get boardTemplateDeleted;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {board}'**
  String boardNewBoardTitle(String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} name'**
  String boardNameLabel(String board, String boardCap);

  /// No description provided for @boardNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Campaign tracker'**
  String get boardNameHint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{workspaceCap}'**
  String boardWorkspaceLabel(String workspaceCap);

  /// No description provided for @boardPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get boardPrivacy;

  /// No description provided for @boardStartFromTemplate.
  ///
  /// In en, this message translates to:
  /// **'Start from a template'**
  String get boardStartFromTemplate;

  /// No description provided for @boardYourTemplates.
  ///
  /// In en, this message translates to:
  /// **'Your templates'**
  String get boardYourTemplates;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Saved from {boards} in this account'**
  String boardYourTemplatesSubtitle(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Create {board}'**
  String boardCreateBoard(String board);

  /// No description provided for @boardTemplateColumnCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 column} other{{count} columns}}'**
  String boardTemplateColumnCount(int count);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {group}} other{{count} {groups}}}'**
  String boardTemplateGroupCount(int count, String group, String groups);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item}} other{{count} {items}}}'**
  String boardTemplateItemCount(int count, String item, String items);

  /// Who saved a custom template.
  ///
  /// In en, this message translates to:
  /// **'by {name}'**
  String boardTemplateBy(String name);

  /// Badge on a template saved by someone in the account.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get boardTemplateCustom;

  /// No description provided for @boardTemplateOptions.
  ///
  /// In en, this message translates to:
  /// **'Template options'**
  String get boardTemplateOptions;

  /// No description provided for @boardDeleteTemplate.
  ///
  /// In en, this message translates to:
  /// **'Delete template'**
  String get boardDeleteTemplate;

  /// No description provided for @boardBatchSetStatus.
  ///
  /// In en, this message translates to:
  /// **'Set status'**
  String get boardBatchSetStatus;

  /// No description provided for @boardBatchAssign.
  ///
  /// In en, this message translates to:
  /// **'Assign'**
  String get boardBatchAssign;

  /// No description provided for @boardPeoplePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get boardPeoplePickerTitle;

  /// No description provided for @boardPeoplePickerMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get boardPeoplePickerMe;

  /// No description provided for @boardPeoplePickerMeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Whoever is looking at the view'**
  String get boardPeoplePickerMeSubtitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No one has been added to this {board} yet.'**
  String boardPeoplePickerEmpty(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {subitem}} other{{count} {subitems}}} · {done} done'**
  String boardSubitemToggle(
    int count,
    int done,
    String subitem,
    String subitems,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {subitem}'**
  String boardAddSubitem(String subitem);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{subitemCap} options'**
  String boardSubitemOptions(String subitem, String subitemCap);

  /// No description provided for @boardRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get boardRoleOwner;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Manages members, settings, and the {board} type'**
  String boardRoleOwnerDescription(String board, String boardCap);

  /// No description provided for @boardRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get boardRoleMember;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Edits everything on the {board}'**
  String boardRoleMemberDescription(String board, String boardCap);

  /// No description provided for @boardRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get boardRoleViewer;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Read-only on this {board}'**
  String boardRoleViewerDescription(String board, String boardCap);

  /// Lower-case role badge next to a board member.
  ///
  /// In en, this message translates to:
  /// **'owner'**
  String get boardRolePillOwner;

  /// No description provided for @boardRolePillMember.
  ///
  /// In en, this message translates to:
  /// **'member'**
  String get boardRolePillMember;

  /// No description provided for @boardRolePillViewer.
  ///
  /// In en, this message translates to:
  /// **'viewer'**
  String get boardRolePillViewer;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Everyone in the account is already on this {board}'**
  String boardMembersEveryoneAdded(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add to {board}'**
  String boardMembersAddToBoard(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Account viewers and guests cannot own {boards}'**
  String boardMembersCannotOwn(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Leave {board}'**
  String boardMembersLeave(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Remove from {board}'**
  String boardMembersRemove(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You left the {board}'**
  String boardMembersYouLeft(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} members'**
  String boardMembersTitle(String board, String boardCap);

  /// No description provided for @boardMembersAddSomeone.
  ///
  /// In en, this message translates to:
  /// **'Add someone'**
  String get boardMembersAddSomeone;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only {board} owners and account admins can change this list.'**
  String boardMembersManageHint(String board, String boardCap);

  /// No description provided for @boardMembersYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String boardMembersYou(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} discussion'**
  String boardDiscussionTitle(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Start the conversation about this {board}'**
  String boardDiscussionEmptyTitle(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updatesCap} here are about the {board} as a whole,\nnot a single {item}.'**
  String boardDiscussionEmptyBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
    String item,
    String itemCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Write to the {board}… (@name to mention)'**
  String boardDiscussionHint(String board, String boardCap);

  /// No description provided for @boardDiscussionReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply…'**
  String get boardDiscussionReplyHint;

  /// No description provided for @boardQuickFilters.
  ///
  /// In en, this message translates to:
  /// **'Quick filters'**
  String get boardQuickFilters;

  /// No description provided for @boardFilterPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get boardFilterPerson;

  /// No description provided for @cellEmailTooLong.
  ///
  /// In en, this message translates to:
  /// **'Email is too long'**
  String get cellEmailTooLong;

  /// No description provided for @cellEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get cellEmailInvalid;

  /// No description provided for @cellPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number'**
  String get cellPhoneInvalid;

  /// Toast when tapping a read-only column cell. {column} is the column name.
  ///
  /// In en, this message translates to:
  /// **'{column} is set automatically'**
  String cellReadOnly(String column);

  /// Date picker header. {column} is the (lower-cased) column name, e.g. 'Select due date'.
  ///
  /// In en, this message translates to:
  /// **'Select {column}'**
  String cellSelectDate(String column);

  /// No description provided for @cellEnterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get cellEnterNumber;

  /// No description provided for @cellLinkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a full http(s) URL'**
  String get cellLinkInvalid;

  /// No description provided for @cellLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Address or place'**
  String get cellLocationHint;

  /// No description provided for @cellAddOptionsFirst.
  ///
  /// In en, this message translates to:
  /// **'Add options to this column first'**
  String get cellAddOptionsFirst;

  /// No description provided for @cellSignInToVote.
  ///
  /// In en, this message translates to:
  /// **'Sign in to vote'**
  String get cellSignInToVote;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Open the {item} to manage its files'**
  String cellOpenItemForFiles(String item, String itemCap);

  /// No description provided for @cellNotEditable.
  ///
  /// In en, this message translates to:
  /// **'{column} cannot be edited yet'**
  String cellNotEditable(String column);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No one has been added to this {board} yet.'**
  String cellNoBoardMembers(String board, String boardCap);

  /// No description provided for @cellAddTime.
  ///
  /// In en, this message translates to:
  /// **'Add time'**
  String get cellAddTime;

  /// Time attached to a date cell, e.g. 'Time: 14:30'.
  ///
  /// In en, this message translates to:
  /// **'Time: {time}'**
  String cellTimeValue(String time);

  /// No description provided for @cellOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get cellOptional;

  /// No description provided for @cellRemoveTime.
  ///
  /// In en, this message translates to:
  /// **'Remove time'**
  String get cellRemoveTime;

  /// No description provided for @cellLongTextTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep it under {max} characters'**
  String cellLongTextTooLong(int max);

  /// No description provided for @cellLongTextHint.
  ///
  /// In en, this message translates to:
  /// **'Write something…'**
  String get cellLongTextHint;

  /// No description provided for @cellCountryCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a 2-letter code (e.g. US)'**
  String get cellCountryCodeInvalid;

  /// No description provided for @cellCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get cellCountry;

  /// No description provided for @cellPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get cellPhone;

  /// Tooltip of one star in the rating picker, e.g. '3 of 5'.
  ///
  /// In en, this message translates to:
  /// **'{value} of {max}'**
  String cellRatingOf(int value, int max);

  /// No description provided for @cellRatingHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a star to rate'**
  String get cellRatingHint;

  /// Current rating under the stars, e.g. '3 of 5 — tap again to clear'.
  ///
  /// In en, this message translates to:
  /// **'{value} of {max} — tap again to clear'**
  String cellRatingCurrent(int value, int max);

  /// No description provided for @cellTimelineSelectStart.
  ///
  /// In en, this message translates to:
  /// **'Select start'**
  String get cellTimelineSelectStart;

  /// No description provided for @cellTimelineSelectEnd.
  ///
  /// In en, this message translates to:
  /// **'Select end'**
  String get cellTimelineSelectEnd;

  /// No description provided for @cellTimelinePickStart.
  ///
  /// In en, this message translates to:
  /// **'Pick a start date'**
  String get cellTimelinePickStart;

  /// No description provided for @cellTimelineEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'End must be on or after start'**
  String get cellTimelineEndBeforeStart;

  /// No description provided for @cellPickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get cellPickDate;

  /// No description provided for @cellTimelineStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get cellTimelineStart;

  /// No description provided for @cellTimelineEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get cellTimelineEnd;

  /// No description provided for @cellNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files yet.'**
  String get cellNoFiles;

  /// No description provided for @cellAddFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get cellAddFile;

  /// No description provided for @cellFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String cellFileCount(int count);

  /// Chip shown in a checked checkbox cell.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get cellChecked;

  /// Bucket for items without a status label (dashboard chart).
  ///
  /// In en, this message translates to:
  /// **'No status'**
  String get cellStatusNone;

  /// No description provided for @cellColorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get cellColorBlue;

  /// No description provided for @cellColorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get cellColorPurple;

  /// No description provided for @cellColorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get cellColorGreen;

  /// No description provided for @cellColorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get cellColorPink;

  /// No description provided for @cellColorAmber.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get cellColorAmber;

  /// No description provided for @cellColorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get cellColorRed;

  /// No description provided for @cellColorTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get cellColorTeal;

  /// No description provided for @cellColorIndigo.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get cellColorIndigo;

  /// No description provided for @cellColorGrey.
  ///
  /// In en, this message translates to:
  /// **'Grey'**
  String get cellColorGrey;

  /// Accessibility label of a colour swatch button, e.g. 'Color: Green'.
  ///
  /// In en, this message translates to:
  /// **'Color: {color}'**
  String cellColorPick(String color);

  /// No description provided for @colTypeStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get colTypeStatus;

  /// No description provided for @colTypePeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get colTypePeople;

  /// No description provided for @colTypeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get colTypeDate;

  /// No description provided for @colTypeTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get colTypeTimeline;

  /// No description provided for @colTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get colTypeText;

  /// No description provided for @colTypeLongText.
  ///
  /// In en, this message translates to:
  /// **'Long text'**
  String get colTypeLongText;

  /// No description provided for @colTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get colTypeNumber;

  /// No description provided for @colTypeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'Checkbox'**
  String get colTypeCheckbox;

  /// No description provided for @colTypeDropdown.
  ///
  /// In en, this message translates to:
  /// **'Dropdown'**
  String get colTypeDropdown;

  /// No description provided for @colTypeTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get colTypeTags;

  /// No description provided for @colTypeLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get colTypeLink;

  /// No description provided for @colTypeEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get colTypeEmail;

  /// No description provided for @colTypePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get colTypePhone;

  /// No description provided for @colTypeLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get colTypeLocation;

  /// No description provided for @colTypeFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get colTypeFiles;

  /// No description provided for @colTypeRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get colTypeRating;

  /// No description provided for @colTypeVote.
  ///
  /// In en, this message translates to:
  /// **'Vote'**
  String get colTypeVote;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} ID'**
  String colTypeItemId(String item, String itemCap);

  /// No description provided for @colTypeCreationLog.
  ///
  /// In en, this message translates to:
  /// **'Creation log'**
  String get colTypeCreationLog;

  /// No description provided for @colTypeLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get colTypeLastUpdated;

  /// No description provided for @colTypeAutoNumber.
  ///
  /// In en, this message translates to:
  /// **'Auto number'**
  String get colTypeAutoNumber;

  /// Section header in the column type picker for read-only, automatically filled column types.
  ///
  /// In en, this message translates to:
  /// **'{boardCap} info'**
  String colTypeSectionBoardInfo(String board, String boardCap);

  /// No description provided for @colTypeReadOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Read-only, filled in automatically'**
  String get colTypeReadOnlyHint;

  /// No description provided for @colTypePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a column'**
  String get colTypePickerTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add a {subitem} column'**
  String colTypePickerTitleSubitem(String subitem, String subitemCap);

  /// No description provided for @colTypeColumnName.
  ///
  /// In en, this message translates to:
  /// **'Column name'**
  String get colTypeColumnName;

  /// No description provided for @columnsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get columnsSheetTitle;

  /// No description provided for @columnsSheetAddColumn.
  ///
  /// In en, this message translates to:
  /// **'Add column'**
  String get columnsSheetAddColumn;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {subitem} column'**
  String columnsSheetAddSubitemColumn(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} columns'**
  String columnsSheetItemColumns(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{subitemCap} columns'**
  String columnsSheetSubitemColumns(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder the {board}. The eye only changes this view.'**
  String columnsSheetHintEditable(String board, String boardCap);

  /// No description provided for @columnsSheetHintReadOnly.
  ///
  /// In en, this message translates to:
  /// **'The eye only changes this view.'**
  String get columnsSheetHintReadOnly;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {subitem} columns yet — they appear with the first {subitem}.'**
  String columnsSheetEmptySubitems(String subitem, String subitemCap);

  /// No description provided for @columnsSheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'No columns yet.'**
  String get columnsSheetEmpty;

  /// No description provided for @columnsSheetShowInView.
  ///
  /// In en, this message translates to:
  /// **'Show in this view'**
  String get columnsSheetShowInView;

  /// No description provided for @columnsSheetHideInView.
  ///
  /// In en, this message translates to:
  /// **'Hide in this view'**
  String get columnsSheetHideInView;

  /// No description provided for @columnsSheetRenameColumn.
  ///
  /// In en, this message translates to:
  /// **'Rename column'**
  String get columnsSheetRenameColumn;

  /// No description provided for @columnsSheetSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get columnsSheetSettings;

  /// No description provided for @columnsSheetDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String columnsSheetDeleteTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Its values are removed from every {item} on this {board}.'**
  String columnsSheetDeleteBodyItems(
    String item,
    String itemCap,
    String board,
    String boardCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Its values are removed from every {subitem} on this {board}.'**
  String columnsSheetDeleteBodySubitems(
    String subitem,
    String subitemCap,
    String board,
    String boardCap,
  );

  /// No description provided for @colSettingsNewLabel.
  ///
  /// In en, this message translates to:
  /// **'New label'**
  String get colSettingsNewLabel;

  /// No description provided for @colSettingsNewOption.
  ///
  /// In en, this message translates to:
  /// **'New option'**
  String get colSettingsNewOption;

  /// No description provided for @colSettingsNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get colSettingsNameHint;

  /// No description provided for @colSettingsDescriptionTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep the description under {max} characters'**
  String colSettingsDescriptionTooLong(int max);

  /// No description provided for @colSettingsUnitTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep the unit under {max} characters'**
  String colSettingsUnitTooLong(int max);

  /// No description provided for @colSettingsKeepOne.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one entry'**
  String get colSettingsKeepOne;

  /// No description provided for @colSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'{column} settings'**
  String colSettingsTitle(String column);

  /// No description provided for @colSettingsSection.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get colSettingsSection;

  /// No description provided for @colSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get colSettingsDescription;

  /// No description provided for @colSettingsDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'What goes in this column?'**
  String get colSettingsDescriptionHint;

  /// No description provided for @colSettingsLabels.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get colSettingsLabels;

  /// No description provided for @colSettingsOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get colSettingsOptions;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} on a \"done\" label count as complete.'**
  String colSettingsDoneHint(String items, String itemsCap);

  /// No description provided for @colSettingsAddLabel.
  ///
  /// In en, this message translates to:
  /// **'Add label'**
  String get colSettingsAddLabel;

  /// No description provided for @colSettingsAddOption.
  ///
  /// In en, this message translates to:
  /// **'Add option'**
  String get colSettingsAddOption;

  /// No description provided for @colSettingsUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get colSettingsUnit;

  /// No description provided for @colSettingsPrefix.
  ///
  /// In en, this message translates to:
  /// **'Prefix'**
  String get colSettingsPrefix;

  /// No description provided for @colSettingsSuffix.
  ///
  /// In en, this message translates to:
  /// **'Suffix'**
  String get colSettingsSuffix;

  /// No description provided for @colSettingsDecimals.
  ///
  /// In en, this message translates to:
  /// **'Decimals'**
  String get colSettingsDecimals;

  /// Decimals option: pick the number of decimals automatically.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get colSettingsAuto;

  /// No description provided for @colSettingsSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get colSettingsSummary;

  /// No description provided for @colSettingsSummarySum.
  ///
  /// In en, this message translates to:
  /// **'Sum'**
  String get colSettingsSummarySum;

  /// No description provided for @colSettingsSummaryAvg.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get colSettingsSummaryAvg;

  /// No description provided for @colSettingsSummaryMin.
  ///
  /// In en, this message translates to:
  /// **'Minimum'**
  String get colSettingsSummaryMin;

  /// No description provided for @colSettingsSummaryMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get colSettingsSummaryMax;

  /// No description provided for @colSettingsSummaryCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get colSettingsSummaryCount;

  /// No description provided for @colSettingsMaxStars.
  ///
  /// In en, this message translates to:
  /// **'Max stars'**
  String get colSettingsMaxStars;

  /// No description provided for @colSettingsShowFooterSummary.
  ///
  /// In en, this message translates to:
  /// **'Show summary in footer'**
  String get colSettingsShowFooterSummary;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Distribution of labels under each {group}'**
  String colSettingsFooterHintStatus(String group, String groupCap);

  /// No description provided for @colSettingsFooterHintCheckbox.
  ///
  /// In en, this message translates to:
  /// **'Checked out of total, e.g. 3/8'**
  String get colSettingsFooterHintCheckbox;

  /// No description provided for @colSettingsFooterHintPeople.
  ///
  /// In en, this message translates to:
  /// **'Number of distinct assignees'**
  String get colSettingsFooterHintPeople;

  /// No description provided for @colSettingsFooterHintDate.
  ///
  /// In en, this message translates to:
  /// **'Earliest to latest date'**
  String get colSettingsFooterHintDate;

  /// No description provided for @colSettingsFooterHintTimeline.
  ///
  /// In en, this message translates to:
  /// **'Earliest start to latest end'**
  String get colSettingsFooterHintTimeline;

  /// No description provided for @colSettingsCountsAsDone.
  ///
  /// In en, this message translates to:
  /// **'Counts as done'**
  String get colSettingsCountsAsDone;

  /// The item name field in filter/sort pickers.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get ruleFieldName;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupCap}'**
  String ruleFieldGroup(String group, String groupCap);

  /// No description provided for @ruleFieldDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted column'**
  String get ruleFieldDeleted;

  /// No description provided for @ruleClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get ruleClearAll;

  /// No description provided for @filterOpContains.
  ///
  /// In en, this message translates to:
  /// **'contains'**
  String get filterOpContains;

  /// No description provided for @filterOpNotContains.
  ///
  /// In en, this message translates to:
  /// **'does not contain'**
  String get filterOpNotContains;

  /// No description provided for @filterOpIs.
  ///
  /// In en, this message translates to:
  /// **'is'**
  String get filterOpIs;

  /// No description provided for @filterOpIsNot.
  ///
  /// In en, this message translates to:
  /// **'is not'**
  String get filterOpIsNot;

  /// No description provided for @filterOpIsAnyOf.
  ///
  /// In en, this message translates to:
  /// **'is any of'**
  String get filterOpIsAnyOf;

  /// No description provided for @filterOpIsNoneOf.
  ///
  /// In en, this message translates to:
  /// **'is none of'**
  String get filterOpIsNoneOf;

  /// No description provided for @filterOpIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'is empty'**
  String get filterOpIsEmpty;

  /// No description provided for @filterOpIsNotEmpty.
  ///
  /// In en, this message translates to:
  /// **'is not empty'**
  String get filterOpIsNotEmpty;

  /// No description provided for @filterOpIsBefore.
  ///
  /// In en, this message translates to:
  /// **'is before'**
  String get filterOpIsBefore;

  /// No description provided for @filterOpIsAfter.
  ///
  /// In en, this message translates to:
  /// **'is after'**
  String get filterOpIsAfter;

  /// No description provided for @filterOpIsBetween.
  ///
  /// In en, this message translates to:
  /// **'is between'**
  String get filterOpIsBetween;

  /// No description provided for @filterOpIsChecked.
  ///
  /// In en, this message translates to:
  /// **'is checked'**
  String get filterOpIsChecked;

  /// No description provided for @filterOpIsNotChecked.
  ///
  /// In en, this message translates to:
  /// **'is not checked'**
  String get filterOpIsNotChecked;

  /// No description provided for @datePresetToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get datePresetToday;

  /// No description provided for @datePresetYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get datePresetYesterday;

  /// No description provided for @datePresetTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get datePresetTomorrow;

  /// No description provided for @datePresetThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get datePresetThisWeek;

  /// No description provided for @datePresetLastWeek.
  ///
  /// In en, this message translates to:
  /// **'Last week'**
  String get datePresetLastWeek;

  /// No description provided for @datePresetNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get datePresetNextWeek;

  /// No description provided for @datePresetThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get datePresetThisMonth;

  /// No description provided for @datePresetLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get datePresetLastMonth;

  /// No description provided for @datePresetNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get datePresetNextMonth;

  /// No description provided for @datePresetPast.
  ///
  /// In en, this message translates to:
  /// **'In the past'**
  String get datePresetPast;

  /// No description provided for @datePresetFuture.
  ///
  /// In en, this message translates to:
  /// **'In the future'**
  String get datePresetFuture;

  /// Placeholder on a filter rule whose value is not set yet.
  ///
  /// In en, this message translates to:
  /// **'value'**
  String get filterSheetValuePlaceholder;

  /// No description provided for @filterSheetMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get filterSheetMe;

  /// No description provided for @filterSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filterSheetTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Show {items} that match'**
  String filterSheetMatchLabel(String items, String itemsCap);

  /// No description provided for @filterSheetMatchAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterSheetMatchAll;

  /// No description provided for @filterSheetMatchAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get filterSheetMatchAny;

  /// No description provided for @filterSheetEmpty.
  ///
  /// In en, this message translates to:
  /// **'No filters yet. Add one to narrow down what this view shows.'**
  String get filterSheetEmpty;

  /// Prefix of the first filter rule ('Where Status is Done'). Shown in a narrow column.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get filterSheetWhere;

  /// No description provided for @filterSheetAnd.
  ///
  /// In en, this message translates to:
  /// **'And'**
  String get filterSheetAnd;

  /// No description provided for @filterSheetOr.
  ///
  /// In en, this message translates to:
  /// **'Or'**
  String get filterSheetOr;

  /// No description provided for @filterSheetAddFilter.
  ///
  /// In en, this message translates to:
  /// **'Add filter'**
  String get filterSheetAddFilter;

  /// No description provided for @filterSheetAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Add another filter'**
  String get filterSheetAddAnother;

  /// No description provided for @filterSheetField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get filterSheetField;

  /// No description provided for @filterSheetCondition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get filterSheetCondition;

  /// No description provided for @filterSheetValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get filterSheetValue;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupsCap}'**
  String filterSheetGroups(String groups, String groupsCap);

  /// No description provided for @filterSheetNothingToChoose.
  ///
  /// In en, this message translates to:
  /// **'Nothing to choose from yet.'**
  String get filterSheetNothingToChoose;

  /// No description provided for @filterSheetDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get filterSheetDate;

  /// No description provided for @filterSheetPickSpecificDay.
  ///
  /// In en, this message translates to:
  /// **'Pick a specific day'**
  String get filterSheetPickSpecificDay;

  /// No description provided for @filterSheetBetween.
  ///
  /// In en, this message translates to:
  /// **'Between'**
  String get filterSheetBetween;

  /// No description provided for @filterSheetFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get filterSheetFrom;

  /// No description provided for @filterSheetTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get filterSheetTo;

  /// No description provided for @filterSheetEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end must not be before the start.'**
  String get filterSheetEndBeforeStart;

  /// No description provided for @sortSheetFieldCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get sortSheetFieldCreated;

  /// No description provided for @sortSheetFieldUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get sortSheetFieldUpdated;

  /// No description provided for @sortSheetSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortSheetSortBy;

  /// No description provided for @sortSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortSheetTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} sort by the first rule, then ties by the next.'**
  String sortSheetTieHint(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} follow the {board} order. Add a rule to sort them.'**
  String sortSheetEmpty(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  );

  /// Short label for descending sort direction.
  ///
  /// In en, this message translates to:
  /// **'Desc'**
  String get sortSheetDesc;

  /// Short label for ascending sort direction.
  ///
  /// In en, this message translates to:
  /// **'Asc'**
  String get sortSheetAsc;

  /// No description provided for @sortSheetAddSort.
  ///
  /// In en, this message translates to:
  /// **'Add sort'**
  String get sortSheetAddSort;

  /// No description provided for @sortSheetAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Add another'**
  String get sortSheetAddAnother;

  /// No description provided for @condColorsColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get condColorsColor;

  /// No description provided for @condColorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Conditional colors'**
  String get condColorsTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The first matching rule wins. Row rules tint the whole {item}.'**
  String condColorsHint(String item, String itemCap);

  /// No description provided for @condColorsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No colour rules yet. Highlight cells or rows that match a condition.'**
  String get condColorsEmpty;

  /// No description provided for @condColorsIf.
  ///
  /// In en, this message translates to:
  /// **'If'**
  String get condColorsIf;

  /// No description provided for @condColorsCell.
  ///
  /// In en, this message translates to:
  /// **'Cell'**
  String get condColorsCell;

  /// No description provided for @condColorsRow.
  ///
  /// In en, this message translates to:
  /// **'Row'**
  String get condColorsRow;

  /// No description provided for @condColorsAddRule.
  ///
  /// In en, this message translates to:
  /// **'Add rule'**
  String get condColorsAddRule;

  /// No description provided for @condColorsAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Add another rule'**
  String get condColorsAddAnother;

  /// Very short prefix before an average in a column footer, e.g. 'avg 12.5'.
  ///
  /// In en, this message translates to:
  /// **'avg'**
  String get summaryFooterAvg;

  /// No description provided for @summaryFooterMin.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get summaryFooterMin;

  /// No description provided for @summaryFooterMax.
  ///
  /// In en, this message translates to:
  /// **'max'**
  String get summaryFooterMax;

  /// No description provided for @summaryFooterPeople.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String summaryFooterPeople(int count);

  /// Tooltip line: a status label and how many items have it.
  ///
  /// In en, this message translates to:
  /// **'{label}: {count}'**
  String summaryFooterStatusCount(String label, int count);

  /// No description provided for @summaryFooterNoStatus.
  ///
  /// In en, this message translates to:
  /// **'No status: {count}'**
  String summaryFooterNoStatus(int count);

  /// No description provided for @summaryFooterDone.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} done'**
  String summaryFooterDone(int done, int total);

  /// No description provided for @shellCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get shellCreate;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {board}'**
  String shellNewBoard(String board);

  /// No description provided for @shellNewBoardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start from scratch or use a template'**
  String get shellNewBoardSubtitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Find {boards} and {items} by name'**
  String shellSearchSubtitle(String boards, String items);

  /// No description provided for @shellSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get shellSearchHint;

  /// No description provided for @shellProfileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Profile and settings'**
  String get shellProfileTooltip;

  /// No description provided for @shellSidebarCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get shellSidebarCollapse;

  /// No description provided for @shellSidebarExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get shellSidebarExpand;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {boards} yet'**
  String shellNoBoards(String boards);

  /// No description provided for @shellNavigation.
  ///
  /// In en, this message translates to:
  /// **'Main navigation'**
  String get shellNavigation;

  /// No description provided for @shortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get shortcutsTitle;

  /// No description provided for @shortcutsSectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get shortcutsSectionGeneral;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} table'**
  String shortcutsSectionTable(String board, String boardCap);

  /// No description provided for @shortcutsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get shortcutsSearch;

  /// No description provided for @shortcutsClose.
  ///
  /// In en, this message translates to:
  /// **'Close a panel or dialog'**
  String get shortcutsClose;

  /// No description provided for @shortcutsHelp.
  ///
  /// In en, this message translates to:
  /// **'Show keyboard shortcuts'**
  String get shortcutsHelp;

  /// No description provided for @shortcutsMoveCell.
  ///
  /// In en, this message translates to:
  /// **'Move between cells'**
  String get shortcutsMoveCell;

  /// No description provided for @shortcutsEditCell.
  ///
  /// In en, this message translates to:
  /// **'Edit the focused cell'**
  String get shortcutsEditCell;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Open the focused {item}'**
  String shortcutsOpenItem(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add an {item} below'**
  String shortcutsAddBelow(String item, String itemCap);

  /// No description provided for @appMisconfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'This build is misconfigured'**
  String get appMisconfiguredTitle;

  /// No description provided for @appMisconfiguredBody.
  ///
  /// In en, this message translates to:
  /// **'It was compiled without an API address. Rebuild with\n--dart-define=API_BASE_URL=https://…'**
  String get appMisconfiguredBody;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap}'**
  String boardScreenTitleFallback(String board, String boardCap);

  /// No description provided for @boardScreenCancelSelection.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get boardScreenCancelSelection;

  /// No description provided for @boardScreenSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String boardScreenSelectedCount(int count);

  /// No description provided for @boardScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{context} · {count, plural, =1{1 {item}} other{{count} {items}}}'**
  String boardScreenSubtitle(
    String context,
    int count,
    String item,
    String items,
  );

  /// No description provided for @boardScreenAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get boardScreenAddFavorite;

  /// No description provided for @boardScreenRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get boardScreenRemoveFavorite;

  /// No description provided for @boardScreenViews.
  ///
  /// In en, this message translates to:
  /// **'Views'**
  String get boardScreenViews;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} options'**
  String boardScreenOptions(String board, String boardCap);

  /// No description provided for @boardScreenLiveSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Live sync unavailable — refreshing every {seconds}s'**
  String boardScreenLiveSyncOffline(int seconds);

  /// No description provided for @boardScreenQuickFind.
  ///
  /// In en, this message translates to:
  /// **'Quick find'**
  String get boardScreenQuickFind;

  /// No description provided for @boardScreenClearQuickFind.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get boardScreenClearQuickFind;

  /// No description provided for @boardScreenQuickFilters.
  ///
  /// In en, this message translates to:
  /// **'Quick filters'**
  String get boardScreenQuickFilters;

  /// No description provided for @boardScreenFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get boardScreenFilters;

  /// No description provided for @boardScreenSorted.
  ///
  /// In en, this message translates to:
  /// **'Sorted'**
  String get boardScreenSorted;

  /// No description provided for @boardScreenViewSaved.
  ///
  /// In en, this message translates to:
  /// **'View saved'**
  String get boardScreenViewSaved;

  /// No description provided for @boardScreenUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get boardScreenUnsaved;

  /// No description provided for @boardScreenSaveToView.
  ///
  /// In en, this message translates to:
  /// **'Save to view'**
  String get boardScreenSaveToView;

  /// No description provided for @boardScreenDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get boardScreenDiscard;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Archive 1 {item}?} other{Archive {count} {items}?}}'**
  String boardScreenArchiveItemsTitle(int count, String item, String items);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'They disappear from the {board} and can be restored from Archived {items}.'**
  String boardScreenArchiveItemsBody(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 {item}?} other{Delete {count} {items}?}}'**
  String boardScreenDeleteItemsTitle(int count, String item, String items);

  /// No description provided for @boardScreenTrashBody.
  ///
  /// In en, this message translates to:
  /// **'They move to the trash and are deleted for good after 30 days.'**
  String get boardScreenTrashBody;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item} updated} other{{count} {items} updated}}'**
  String boardScreenItemsUpdated(int count, String item, String items);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {group}'**
  String boardMenuAddGroup(String group);

  /// No description provided for @boardMenuAddColumn.
  ///
  /// In en, this message translates to:
  /// **'Add column'**
  String get boardMenuAddColumn;

  /// No description provided for @boardMenuColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get boardMenuColumns;

  /// No description provided for @boardMenuSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get boardMenuSort;

  /// No description provided for @boardMenuConditionalColors.
  ///
  /// In en, this message translates to:
  /// **'Conditional colors'**
  String get boardMenuConditionalColors;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Select {items}'**
  String boardMenuSelectItems(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} members'**
  String boardMenuMembers(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} discussion'**
  String boardMenuDiscussion(String board, String boardCap);

  /// No description provided for @boardMenuActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity log'**
  String get boardMenuActivity;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Archived {items}'**
  String boardMenuArchived(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Rename {board}'**
  String boardMenuRename(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Change {board} type'**
  String boardMenuChangeType(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Duplicate {board}'**
  String boardMenuDuplicate(String board, String boardCap);

  /// No description provided for @boardMenuSaveTemplate.
  ///
  /// In en, this message translates to:
  /// **'Save as template'**
  String get boardMenuSaveTemplate;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} info'**
  String boardMenuInfo(String board, String boardCap);

  /// No description provided for @boardMenuExport.
  ///
  /// In en, this message translates to:
  /// **'Export to CSV'**
  String get boardMenuExport;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Archive {board}'**
  String boardMenuArchive(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Delete {board}'**
  String boardMenuDelete(String board, String boardCap);

  /// No description provided for @boardScreenInfoLine.
  ///
  /// In en, this message translates to:
  /// **'{workspace} · {type}'**
  String boardScreenInfoLine(String workspace, String type);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {group}} other{{count} {groups}}}'**
  String boardScreenGroupCount(int count, String group, String groups);

  /// No description provided for @boardScreenItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item}} other{{count} {items}}}'**
  String boardScreenItemCount(int count, String item, String items);

  /// No description provided for @boardScreenColumnCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 column} other{{count} columns}}'**
  String boardScreenColumnCount(int count);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {subitem} column} other{{count} {subitem} columns}}'**
  String boardScreenSubitemColumnCount(int count, String subitem);

  /// No description provided for @boardScreenViewCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 view} other{{count} views}}'**
  String boardScreenViewCount(int count);

  /// No description provided for @boardScreenCsvCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{CSV copied to clipboard (1 row)} other{CSV copied to clipboard ({count} rows)}}'**
  String boardScreenCsvCopied(int count);

  /// No description provided for @boardScreenArchiveNamed.
  ///
  /// In en, this message translates to:
  /// **'Archive \"{name}\"?'**
  String boardScreenArchiveNamed(String name);

  /// No description provided for @boardScreenDeleteNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String boardScreenDeleteNamed(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The {board} disappears from lists. Its data is kept and it can be restored any time.'**
  String boardScreenArchiveBoardBody(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{The {board} moves to the trash and is deleted for good after 30 days.} =1{The {board} and its {item} move to the trash and are deleted for good after 30 days.} other{The {board} and its {count} {items} move to the trash and are deleted for good after 30 days.}}'**
  String boardScreenDeleteBoardBody(
    int count,
    String board,
    String item,
    String items,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} type'**
  String boardScreenBoardType(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} is now visible to everyone in the account'**
  String boardScreenNowMain(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} is now private — members only'**
  String boardScreenNowPrivate(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} is now shareable — members only'**
  String boardScreenNowShareable(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {group}'**
  String boardScreenNewGroup(String group);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupCap} name'**
  String boardScreenGroupName(String group, String groupCap);

  /// No description provided for @boardScreenWhichStatus.
  ///
  /// In en, this message translates to:
  /// **'Which status column?'**
  String get boardScreenWhichStatus;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Expand {group}'**
  String boardScreenExpandGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Collapse {group}'**
  String boardScreenCollapseGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Rename {group}'**
  String boardScreenRenameGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupCap} options'**
  String boardScreenGroupOptions(String group, String groupCap);

  /// No description provided for @boardScreenChangeColor.
  ///
  /// In en, this message translates to:
  /// **'Change color'**
  String get boardScreenChangeColor;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Delete {group}'**
  String boardScreenDeleteGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The {group} will be removed.'**
  String boardScreenDeleteGroupEmpty(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This deletes the {group} and its {item}.} other{This deletes the {group} and its {count} {items}.}}'**
  String boardScreenDeleteGroupBody(
    int count,
    String group,
    String item,
    String items,
  );

  /// No description provided for @boardScreenGroupFiltered.
  ///
  /// In en, this message translates to:
  /// **'{visible} of {total}'**
  String boardScreenGroupFiltered(int visible, int total);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{groupCap} color'**
  String boardScreenGroupColor(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {update}} other{{count} {updates}}}'**
  String boardScreenUpdatesCount(int count, String update, String updates);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {subitem}'**
  String boardScreenNewSubitem(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{subitemCap} name'**
  String boardScreenSubitemName(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {item}'**
  String boardScreenNewItem(String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Open {item}'**
  String boardScreenOpenItem(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} options'**
  String boardScreenItemOptions(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Rename {item}'**
  String boardScreenRenameItem(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Rename {subitem}'**
  String boardScreenRenameSubitem(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {subitem}'**
  String boardScreenAddSubitem(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Move to {group}'**
  String boardScreenMoveToGroup(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Move to {board}'**
  String boardScreenMoveToBoard(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Hidden from the {board}, restorable any time'**
  String boardScreenArchiveSubtitle(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{It moves to the trash and is deleted for good after 30 days.} =1{It moves to the trash and is deleted for good after 30 days. Its {subitem} goes with it.} other{It moves to the trash and is deleted for good after 30 days. Its {count} {subitems} go with it.}}'**
  String boardScreenDeleteItemBody(int count, String subitem, String subitems);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'There is no other {group} to move to'**
  String boardScreenNoOtherGroup(String group, String groupCap);

  /// No description provided for @boardScreenMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get boardScreenMoveTo;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {item}'**
  String boardScreenAddItem(String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} name'**
  String boardScreenItemName(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap}'**
  String gridItemColumn(String item, String itemCap);

  /// No description provided for @gridResizeColumn.
  ///
  /// In en, this message translates to:
  /// **'Resize {column}'**
  String gridResizeColumn(String column);

  /// No description provided for @gridSelectRow.
  ///
  /// In en, this message translates to:
  /// **'Select {name}'**
  String gridSelectRow(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} table, {rows, plural, =1{1 {item}} other{{rows} {items}}}'**
  String gridLabel(
    int rows,
    String board,
    String boardCap,
    String item,
    String items,
  );

  /// Timestamp of an edited update, e.g. "5m · edited".
  ///
  /// In en, this message translates to:
  /// **'{time} · edited'**
  String itemUpdateTimeEdited(String time);

  /// No description provided for @itemUpdateBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get itemUpdateBookmark;

  /// No description provided for @itemUpdateRemoveBookmark.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get itemUpdateRemoveBookmark;

  /// Tooltip of the ⋯ menu on an update.
  ///
  /// In en, this message translates to:
  /// **'{updateCap} actions'**
  String itemUpdateActions(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Edit {update}'**
  String itemUpdateEditTitle(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Edit your {update}…'**
  String itemUpdateEditHint(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Delete this {update}?'**
  String itemUpdateDeleteTitle(String update, String updateCap);

  /// Body of the delete-update dialog; count is the number of replies.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{This cannot be undone.} =1{Its 1 reply will be deleted too.} other{Its {count} replies will be deleted too.}}'**
  String itemUpdateDeleteBody(int count);

  /// No description provided for @itemUpdateLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get itemUpdateLinkCopied;

  /// No description provided for @itemUpdateReact.
  ///
  /// In en, this message translates to:
  /// **'React'**
  String get itemUpdateReact;

  /// No description provided for @itemUpdateAddReaction.
  ///
  /// In en, this message translates to:
  /// **'Add reaction'**
  String get itemUpdateAddReaction;

  /// No description provided for @itemUpdateReply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get itemUpdateReply;

  /// No description provided for @itemComposerReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String itemComposerReplyingTo(String name);

  /// No description provided for @itemComposerCancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get itemComposerCancelReply;

  /// No description provided for @itemComposerAttach.
  ///
  /// In en, this message translates to:
  /// **'Attach a file'**
  String get itemComposerAttach;

  /// No description provided for @itemComposerBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get itemComposerBold;

  /// No description provided for @itemComposerItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get itemComposerItalic;

  /// No description provided for @itemComposerStrikethrough.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get itemComposerStrikethrough;

  /// No description provided for @itemComposerCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get itemComposerCode;

  /// No description provided for @itemComposerLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get itemComposerLink;

  /// No description provided for @itemComposerBulletList.
  ///
  /// In en, this message translates to:
  /// **'Bullet list'**
  String get itemComposerBulletList;

  /// No description provided for @itemComposerNumberedList.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get itemComposerNumberedList;

  /// Mention suggestion that notifies the whole board; also inserted as the mention label.
  ///
  /// In en, this message translates to:
  /// **'Everyone on this {board}'**
  String itemComposerMentionEveryone(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Notifies every member of this {board}'**
  String itemComposerMentionEveryoneHint(String board, String boardCap);

  /// No description provided for @homeSwitchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get homeSwitchAccount;

  /// Greeting shown above the first name on Home.
  ///
  /// In en, this message translates to:
  /// **'Good morning,'**
  String get homeGoodMorning;

  /// Greeting shown above the first name on Home.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon,'**
  String get homeGoodAfternoon;

  /// Greeting shown above the first name on Home.
  ///
  /// In en, this message translates to:
  /// **'Good evening,'**
  String get homeGoodEvening;

  /// No description provided for @homeYourAccounts.
  ///
  /// In en, this message translates to:
  /// **'Your accounts'**
  String get homeYourAccounts;

  /// No description provided for @homeSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Finish setting up'**
  String get homeSetupTitle;

  /// No description provided for @homeSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A few steps to get the most out of Dayflow'**
  String get homeSetupSubtitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Create your first {board}'**
  String homeSetupCreateFirstBoard(String board);

  /// No description provided for @homeSetupCreateFirstBoardHint.
  ///
  /// In en, this message translates to:
  /// **'Every great project starts with a plan'**
  String get homeSetupCreateFirstBoardHint;

  /// No description provided for @homeSetupGetStartedBasics.
  ///
  /// In en, this message translates to:
  /// **'Get started with basics'**
  String get homeSetupGetStartedBasics;

  /// No description provided for @homeSetupGetStartedBasicsHint.
  ///
  /// In en, this message translates to:
  /// **'Learn how to create a workflow'**
  String get homeSetupGetStartedBasicsHint;

  /// No description provided for @homeSetupUnlockFullExperience.
  ///
  /// In en, this message translates to:
  /// **'Unlock the full experience'**
  String get homeSetupUnlockFullExperience;

  /// No description provided for @homeSetupUnlockFullExperienceHint.
  ///
  /// In en, this message translates to:
  /// **'Try Dayflow on your desktop'**
  String get homeSetupUnlockFullExperienceHint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Star the {boards} you use most'**
  String homeFavoritesEmptyTitle(String boards);

  /// No description provided for @homeFavoritesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'They will show up right here for quick access'**
  String get homeFavoritesEmptyBody;

  /// No description provided for @homeRecentlyVisited.
  ///
  /// In en, this message translates to:
  /// **'Recently visited'**
  String get homeRecentlyVisited;

  /// No description provided for @homeAddToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get homeAddToFavorites;

  /// No description provided for @homeRemoveFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get homeRemoveFromFavorites;

  /// Filter chip; active while completed items are hidden.
  ///
  /// In en, this message translates to:
  /// **'Hide done {items}'**
  String myWorkHideDone(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Showing done {items}'**
  String myWorkShowingDone(String items, String itemsCap);

  /// Filter chip that opens the visible-boards picker.
  ///
  /// In en, this message translates to:
  /// **'{boardsCap}'**
  String myWorkBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardsCap} (filtered)'**
  String myWorkBoardsFiltered(String boards, String boardsCap);

  /// My Work date bucket.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get myWorkOverdue;

  /// My Work date bucket.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get myWorkToday;

  /// My Work date bucket.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get myWorkThisWeek;

  /// My Work date bucket.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get myWorkLater;

  /// My Work bucket for items without a date.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get myWorkNoDate;

  /// My Work bucket of completed items.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get myWorkDone;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Visible {boards}'**
  String myWorkVisibleBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Nothing on the visible {boards}'**
  String myWorkEmptyFilteredTitle(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Adjust the {boards} filter to see more.'**
  String myWorkEmptyFilteredBody(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Well done!\nYou don\'t have any {items} here.'**
  String myWorkEmptyTitle(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'For {items} to appear in My Work, you need a People\ncolumn in the relevant {boards}.'**
  String myWorkEmptyBody(
    String items,
    String itemsCap,
    String boards,
    String boardsCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You\'ve completed 1 {item}.\nFor {items} to appear here, you need a People column\nin the relevant {boards}.} other{You\'ve completed {count} {items}.\nFor {items} to appear here, you need a People column\nin the relevant {boards}.}}'**
  String myWorkEmptyCompletedBody(
    int count,
    String item,
    String items,
    String boards,
  );

  /// No description provided for @notificationsAssigned.
  ///
  /// In en, this message translates to:
  /// **'{actor} assigned you to \"{item}\"'**
  String notificationsAssigned(String actor, String item);

  /// No description provided for @notificationsMentioned.
  ///
  /// In en, this message translates to:
  /// **'{actor} mentioned you in \"{item}\"'**
  String notificationsMentioned(String actor, String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} replied to your {update}'**
  String notificationsReplied(String actor, String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'New {update} on \"{item}\"'**
  String notificationsNewUpdate(String item, String update, String updateCap);

  /// No description provided for @notificationsBoardInvite.
  ///
  /// In en, this message translates to:
  /// **'{actor} invited you to \"{board}\"'**
  String notificationsBoardInvite(String actor, String board);

  /// No description provided for @notificationsAccountInvite.
  ///
  /// In en, this message translates to:
  /// **'{actor} invited you to their account'**
  String notificationsAccountInvite(String actor);

  /// Notification filter chip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notificationsFilterAll;

  /// Notification filter chip.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationsFilterUnread;

  /// Notification filter chip.
  ///
  /// In en, this message translates to:
  /// **'I was mentioned'**
  String get notificationsFilterMentioned;

  /// Notification filter chip.
  ///
  /// In en, this message translates to:
  /// **'Assigned to me'**
  String get notificationsFilterAssigned;

  /// No description provided for @notificationsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notifications'**
  String get notificationsSearchHint;

  /// No description provided for @notificationsStopSearching.
  ///
  /// In en, this message translates to:
  /// **'Stop searching'**
  String get notificationsStopSearching;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsEmptyFilteredTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches'**
  String get notificationsEmptyFilteredTitle;

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready, set, get notified!'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyFilteredBody.
  ///
  /// In en, this message translates to:
  /// **'Try a different filter or search term.'**
  String get notificationsEmptyFilteredBody;

  /// No description provided for @notificationsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Here\'s where you\'ll get notified every time\nsomething important happens.'**
  String get notificationsEmptyBody;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Search {boards} and {items}'**
  String searchHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  );

  /// No description provided for @searchMinChars.
  ///
  /// In en, this message translates to:
  /// **'Type at least two characters'**
  String get searchMinChars;

  /// No description provided for @searchNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches for \"{query}\"'**
  String searchNoMatches(String query);

  /// Search results section header.
  ///
  /// In en, this message translates to:
  /// **'{boardsCap}'**
  String searchBoards(String boards, String boardsCap);

  /// Search results section header.
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String searchItems(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updateCap} feed'**
  String feedTitle(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updateCap} feed ({count})'**
  String feedTitleWithCount(int count, String update, String updateCap);

  /// No description provided for @feedShowEverything.
  ///
  /// In en, this message translates to:
  /// **'Show everything'**
  String get feedShowEverything;

  /// No description provided for @feedBookmarksOnly.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks only'**
  String get feedBookmarksOnly;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Filter by {board}'**
  String feedFilterByBoard(String board, String boardCap);

  /// No description provided for @feedNoBookmarks.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get feedNoBookmarks;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {updates} yet'**
  String feedNoUpdates(String updates, String updatesCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Bookmark an {update} to find it here later.'**
  String feedNoBookmarksBody(String update, String updateCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updatesCap} from every {board} land here.'**
  String feedNoUpdatesBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'All {boards}'**
  String feedAllBoards(String boards, String boardsCap);

  /// No description provided for @membersTitle.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get membersTitle;

  /// No description provided for @membersInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get membersInvite;

  /// No description provided for @membersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String membersCount(int count);

  /// No description provided for @membersActiveDeactivated.
  ///
  /// In en, this message translates to:
  /// **'{active} active · {deactivated} deactivated'**
  String membersActiveDeactivated(int active, int deactivated);

  /// No description provided for @membersPendingInvitations.
  ///
  /// In en, this message translates to:
  /// **'Pending invitations'**
  String get membersPendingInvitations;

  /// No description provided for @membersInviteTeammates.
  ///
  /// In en, this message translates to:
  /// **'Invite teammates'**
  String get membersInviteTeammates;

  /// No description provided for @membersInvitationSent.
  ///
  /// In en, this message translates to:
  /// **'Invitation sent to {email}'**
  String membersInvitationSent(String email);

  /// No description provided for @membersInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite a teammate'**
  String get membersInviteTitle;

  /// No description provided for @membersEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get membersEmailLabel;

  /// No description provided for @membersSendInvitation.
  ///
  /// In en, this message translates to:
  /// **'Send invitation'**
  String get membersSendInvitation;

  /// No description provided for @membersChangeRole.
  ///
  /// In en, this message translates to:
  /// **'Change role'**
  String get membersChangeRole;

  /// Shown after your own name in the member list.
  ///
  /// In en, this message translates to:
  /// **'(you)'**
  String get membersYouSuffix;

  /// Badge on a deactivated member.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get membersDeactivatedBadge;

  /// No description provided for @membersOptions.
  ///
  /// In en, this message translates to:
  /// **'Member options'**
  String get membersOptions;

  /// No description provided for @membersReactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get membersReactivate;

  /// No description provided for @membersDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get membersDeactivate;

  /// No description provided for @membersRemoveFromAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove from account'**
  String get membersRemoveFromAccount;

  /// No description provided for @membersRoleChanged.
  ///
  /// In en, this message translates to:
  /// **'{name} is now {role}'**
  String membersRoleChanged(String name, String role);

  /// No description provided for @membersDeactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Deactivate {name}?'**
  String membersDeactivateTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'They won\'t be able to sign in to this account until reactivated. Their {items} and {updates} stay.'**
  String membersDeactivateBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  );

  /// No description provided for @membersDeactivated.
  ///
  /// In en, this message translates to:
  /// **'{name} deactivated'**
  String membersDeactivated(String name);

  /// No description provided for @membersReactivated.
  ///
  /// In en, this message translates to:
  /// **'{name} reactivated'**
  String membersReactivated(String name);

  /// No description provided for @membersRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String membersRemoveTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'They lose access to this account. Their {items} and {updates} stay.'**
  String membersRemoveBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  );

  /// No description provided for @membersRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name} removed'**
  String membersRemoved(String name);

  /// No description provided for @membersInvitedAs.
  ///
  /// In en, this message translates to:
  /// **'Invited as {role} · pending'**
  String membersInvitedAs(String role);

  /// No description provided for @membersCopyInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Copy invite link'**
  String get membersCopyInviteLink;

  /// No description provided for @membersInviteLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Invite link copied'**
  String get membersInviteLinkCopied;

  /// Tooltip: revoke a pending invitation.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get membersRevoke;

  /// No description provided for @membersRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get membersRoleAdmin;

  /// No description provided for @membersRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get membersRoleMember;

  /// No description provided for @membersRoleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get membersRoleViewer;

  /// No description provided for @membersRoleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get membersRoleGuest;

  /// No description provided for @membersRoleAdminBlurb.
  ///
  /// In en, this message translates to:
  /// **'Full access, can manage members'**
  String get membersRoleAdminBlurb;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Can create and edit {boards}'**
  String membersRoleMemberBlurb(String boards, String boardsCap);

  /// No description provided for @membersRoleViewerBlurb.
  ///
  /// In en, this message translates to:
  /// **'Read-only access'**
  String get membersRoleViewerBlurb;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only sees shareable {boards} they\'re added to'**
  String membersRoleGuestBlurb(String boards, String boardsCap);

  /// No description provided for @archiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive & trash'**
  String get archiveTitle;

  /// Tab listing archived boards and items.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archiveTabArchive;

  /// Tab listing deleted boards and items.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get archiveTabTrash;

  /// No description provided for @archiveDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" permanently?'**
  String archiveDeleteTitle(String name);

  /// No description provided for @archiveDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get archiveDeleteBody;

  /// No description provided for @archiveDeletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get archiveDeletePermanently;

  /// No description provided for @archiveRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored \"{name}\"'**
  String archiveRestored(String name);

  /// No description provided for @archiveDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\" permanently'**
  String archiveDeleted(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardsCap}'**
  String archiveBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String archiveItems(String items, String itemsCap);

  /// No description provided for @archiveStampArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archiveStampArchived;

  /// No description provided for @archiveStampDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get archiveStampDeleted;

  /// No description provided for @archiveStampArchivedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Archived just now'**
  String get archiveStampArchivedJustNow;

  /// No description provided for @archiveStampDeletedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Deleted just now'**
  String get archiveStampDeletedJustNow;

  /// time is a compact duration such as "5m", "2h" or "3d".
  ///
  /// In en, this message translates to:
  /// **'Archived {time} ago'**
  String archiveStampArchivedAgo(String time);

  /// time is a compact duration such as "5m", "2h" or "3d".
  ///
  /// In en, this message translates to:
  /// **'Deleted {time} ago'**
  String archiveStampDeletedAgo(String time);

  /// No description provided for @archiveStampArchivedYesterday.
  ///
  /// In en, this message translates to:
  /// **'Archived yesterday'**
  String get archiveStampArchivedYesterday;

  /// No description provided for @archiveStampDeletedYesterday.
  ///
  /// In en, this message translates to:
  /// **'Deleted yesterday'**
  String get archiveStampDeletedYesterday;

  /// date is a short date such as "Mar 4".
  ///
  /// In en, this message translates to:
  /// **'Archived on {date}'**
  String archiveStampArchivedOn(String date);

  /// date is a short date such as "Mar 4".
  ///
  /// In en, this message translates to:
  /// **'Deleted on {date}'**
  String archiveStampDeletedOn(String date);

  /// No description provided for @archivePurgedSoon.
  ///
  /// In en, this message translates to:
  /// **'purged soon'**
  String get archivePurgedSoon;

  /// No description provided for @archivePurgedIn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{purged in 1 day} other{purged in {count} days}}'**
  String archivePurgedIn(int count);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Private {board}'**
  String archivePrivateBoard(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Shareable {board}'**
  String archiveShareableBoard(String board, String boardCap);

  /// Workspace name and item count of an archived board.
  ///
  /// In en, this message translates to:
  /// **'{workspace} · {count, plural, =1{1 {item}} other{{count} {items}}}'**
  String archiveBoardMeta(
    String workspace,
    int count,
    String item,
    String items,
  );

  /// Parent item of an archived subitem.
  ///
  /// In en, this message translates to:
  /// **'in {name}'**
  String archiveInParent(String name);

  /// No description provided for @archiveTrashEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'The trash is empty'**
  String get archiveTrashEmptyTitle;

  /// No description provided for @archiveEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the archive'**
  String get archiveEmptyTitle;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Deleted {boards} and {items} stay here for 30 days\nbefore they are purged for good.'**
  String archiveTrashEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Archived {boards} and {items} show up here,\nready to restore whenever you need them.'**
  String archiveEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  );

  /// No description provided for @activityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activityTitle;

  /// Activity filter chip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get activityGroupAll;

  /// Activity filter chip: item events.
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String activityGroupItems(String items, String itemsCap);

  /// Activity filter chip: cell value changes.
  ///
  /// In en, this message translates to:
  /// **'Values'**
  String get activityGroupValues;

  /// Activity filter chip: group/column changes.
  ///
  /// In en, this message translates to:
  /// **'Structure'**
  String get activityGroupStructure;

  /// Activity filter chip: board-level events.
  ///
  /// In en, this message translates to:
  /// **'{boardCap}'**
  String activityGroupBoard(String board, String boardCap);

  /// Activity filter chip to pick one person.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get activityPerson;

  /// No description provided for @activityFilterByPerson.
  ///
  /// In en, this message translates to:
  /// **'Filter by person'**
  String get activityFilterByPerson;

  /// No description provided for @activityAnyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone'**
  String get activityAnyone;

  /// No description provided for @activityUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo this change?'**
  String get activityUndoTitle;

  /// change is a full activity sentence, e.g. Alex renamed "A" to "B".
  ///
  /// In en, this message translates to:
  /// **'This reverts \"{change}\". The undo is logged too.'**
  String activityUndoBody(String change);

  /// No description provided for @activityUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get activityUndo;

  /// No description provided for @activityChangeUndone.
  ///
  /// In en, this message translates to:
  /// **'Change undone'**
  String get activityChangeUndone;

  /// Tag on an activity entry that was reverted.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get activityUndoneTag;

  /// No description provided for @activityLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get activityLoading;

  /// No description provided for @activityLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get activityLoadMore;

  /// No description provided for @activityBeginningOfLog.
  ///
  /// In en, this message translates to:
  /// **'Beginning of the log'**
  String get activityBeginningOfLog;

  /// No description provided for @activityEmptyFilteredTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches this filter'**
  String get activityEmptyFilteredTitle;

  /// No description provided for @activityEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No activity yet'**
  String get activityEmptyTitle;

  /// No description provided for @activityEmptyFilteredBody.
  ///
  /// In en, this message translates to:
  /// **'Try another group or person.'**
  String get activityEmptyFilteredBody;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Every change on this {board} is recorded here,\nand recent ones can be undone.'**
  String activityEmptyBody(String board, String boardCap);

  /// No description provided for @activityLoadOlder.
  ///
  /// In en, this message translates to:
  /// **'Load older activity'**
  String get activityLoadOlder;

  /// No description provided for @activityValueYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get activityValueYes;

  /// No description provided for @activityValueNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get activityValueNo;

  /// No description provided for @activityValueChecked.
  ///
  /// In en, this message translates to:
  /// **'Checked'**
  String get activityValueChecked;

  /// No description provided for @activityValueUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Unchecked'**
  String get activityValueUnchecked;

  /// No description provided for @activityValueCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 value} other{{count} values}}'**
  String activityValueCount(int count);

  /// No description provided for @activityValuePeople.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String activityValuePeople(int count);

  /// No description provided for @activityValueTags.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 tag} other{{count} tags}}'**
  String activityValueTags(int count);

  /// No description provided for @activityValueFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String activityValueFiles(int count);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} created this {item}'**
  String activityItemCreated(String actor, String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} added a {subitem}'**
  String activitySubitemAdded(String actor, String subitem, String subitemCap);

  /// No description provided for @activityItemRenamedTo.
  ///
  /// In en, this message translates to:
  /// **'{actor} renamed it to \"{name}\"'**
  String activityItemRenamedTo(String actor, String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} moved it to another {group}'**
  String activityItemMoved(String actor, String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} moved it to another {board}'**
  String activityItemMovedToBoard(String actor, String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} duplicated an {item}'**
  String activityItemDuplicated(String actor, String item, String itemCap);

  /// No description provided for @activityItemArchived.
  ///
  /// In en, this message translates to:
  /// **'{actor} archived it'**
  String activityItemArchived(String actor);

  /// No description provided for @activityItemTrashed.
  ///
  /// In en, this message translates to:
  /// **'{actor} deleted it'**
  String activityItemTrashed(String actor);

  /// No description provided for @activityItemRestored.
  ///
  /// In en, this message translates to:
  /// **'{actor} restored it'**
  String activityItemRestored(String actor);

  /// No description provided for @activityColumnValueChanged.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed {column}'**
  String activityColumnValueChanged(String actor, String column);

  /// No description provided for @activityValueChanged.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed a column value'**
  String activityValueChanged(String actor);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} created the {board}'**
  String activityBoardCreated(String actor, String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} renamed the {board} to \"{name}\"'**
  String activityBoardRenamed(
    String actor,
    String name,
    String board,
    String boardCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} archived the {board}'**
  String activityBoardArchived(String actor, String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} deleted the {board}'**
  String activityBoardTrashed(String actor, String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} restored the {board}'**
  String activityBoardRestored(String actor, String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} added a {group}'**
  String activityGroupCreated(String actor, String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} renamed a {group} to \"{name}\"'**
  String activityGroupRenamed(
    String actor,
    String name,
    String group,
    String groupCap,
  );

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} deleted a {group}'**
  String activityGroupDeleted(String actor, String group, String groupCap);

  /// No description provided for @activityColumnCreated.
  ///
  /// In en, this message translates to:
  /// **'{actor} added the column \"{name}\"'**
  String activityColumnCreated(String actor, String name);

  /// No description provided for @activityColumnRenamed.
  ///
  /// In en, this message translates to:
  /// **'{actor} renamed a column to \"{name}\"'**
  String activityColumnRenamed(String actor, String name);

  /// No description provided for @activityColumnMoved.
  ///
  /// In en, this message translates to:
  /// **'{actor} reordered columns'**
  String activityColumnMoved(String actor);

  /// No description provided for @activityColumnDeleted.
  ///
  /// In en, this message translates to:
  /// **'{actor} deleted the column \"{name}\"'**
  String activityColumnDeleted(String actor, String name);

  /// No description provided for @activityMemberAdded.
  ///
  /// In en, this message translates to:
  /// **'{actor} added a member'**
  String activityMemberAdded(String actor);

  /// No description provided for @activityMemberRemoved.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed a member'**
  String activityMemberRemoved(String actor);

  /// No description provided for @activityUndone.
  ///
  /// In en, this message translates to:
  /// **'{actor} undid a change'**
  String activityUndone(String actor);

  /// Fallback for unknown events; event is the raw event name with spaces.
  ///
  /// In en, this message translates to:
  /// **'{actor} {event}'**
  String activityOther(String actor, String event);

  /// No description provided for @activityFeedItemCreated.
  ///
  /// In en, this message translates to:
  /// **'{actor} created \"{item}\"'**
  String activityFeedItemCreated(String actor, String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} added {subitem} \"{item}\"'**
  String activityFeedSubitemAdded(
    String actor,
    String item,
    String subitem,
    String subitemCap,
  );

  /// No description provided for @activityFeedItemRenamed.
  ///
  /// In en, this message translates to:
  /// **'{actor} renamed \"{from}\" to \"{to}\"'**
  String activityFeedItemRenamed(String actor, String from, String to);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{actor} moved \"{item}\" to another {group}'**
  String activityFeedItemMoved(
    String actor,
    String item,
    String group,
    String groupCap,
  );

  /// No description provided for @activityFeedItemArchived.
  ///
  /// In en, this message translates to:
  /// **'{actor} archived \"{item}\"'**
  String activityFeedItemArchived(String actor, String item);

  /// No description provided for @activityFeedItemTrashed.
  ///
  /// In en, this message translates to:
  /// **'{actor} deleted \"{item}\"'**
  String activityFeedItemTrashed(String actor, String item);

  /// No description provided for @activityFeedItemRestored.
  ///
  /// In en, this message translates to:
  /// **'{actor} restored \"{item}\"'**
  String activityFeedItemRestored(String actor, String item);

  /// No description provided for @activityFeedItemDuplicated.
  ///
  /// In en, this message translates to:
  /// **'{actor} duplicated \"{name}\"'**
  String activityFeedItemDuplicated(String actor, String name);

  /// No description provided for @activityFeedColumnValueChanged.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed {column} on \"{item}\"'**
  String activityFeedColumnValueChanged(
    String actor,
    String column,
    String item,
  );

  /// No description provided for @activityFeedValueChanged.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed a value on \"{item}\"'**
  String activityFeedValueChanged(String actor, String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Rename {item}'**
  String itemRenameTitle(String item, String itemCap);

  /// No description provided for @itemArchivedToast.
  ///
  /// In en, this message translates to:
  /// **'Archived \"{name}\"'**
  String itemArchivedToast(String name);

  /// No description provided for @itemTrashedToast.
  ///
  /// In en, this message translates to:
  /// **'Moved \"{name}\" to the trash'**
  String itemTrashedToast(String name);

  /// No description provided for @itemDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String itemDeleteTitle(String name);

  /// Delete-item dialog body; count is the number of subitems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{It moves to the trash and is deleted for good after 30 days unless you restore it.} =1{It and its 1 {subitem} move to the trash and are deleted for good after 30 days unless you restore them.} other{It and its {count} {subitems} move to the trash and are deleted for good after 30 days unless you restore them.}}'**
  String itemDeleteBody(int count, String subitem, String subitems);

  /// Item meta line; time is a compact relative time such as "5m" or "yesterday".
  ///
  /// In en, this message translates to:
  /// **'created {time}'**
  String itemCreatedAgo(String time);

  /// App bar title while the item loads.
  ///
  /// In en, this message translates to:
  /// **'{itemCap}'**
  String itemTitleFallback(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Open {board}'**
  String itemOpenBoard(String board, String boardCap);

  /// No description provided for @itemTabColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get itemTabColumns;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updatesCap}'**
  String itemTabUpdates(String updatesCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updatesCap} ({count})'**
  String itemTabUpdatesCount(int count, String updatesCap);

  /// No description provided for @itemTabFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get itemTabFiles;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{subitemsCap} ({count})'**
  String itemTabSubitemsCount(int count, String subitemsCap);

  /// Breadcrumb on a subitem pointing at its parent item.
  ///
  /// In en, this message translates to:
  /// **'in {name}'**
  String itemInParent(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'parent {item}'**
  String itemParentFallback(String item, String itemCap);

  /// Placeholder for an empty editable cell; column is the lower-cased column title.
  ///
  /// In en, this message translates to:
  /// **'Set {column}'**
  String itemSetColumn(String column);

  /// Tag on an activity entry that was reverted.
  ///
  /// In en, this message translates to:
  /// **'undone'**
  String get itemActivityUndone;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Write the first {update} in this {item}'**
  String itemUpdatesEmptyTitle(
    String update,
    String updateCap,
    String item,
    String itemCap,
  );

  /// No description provided for @itemUpdatesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Mention someone or upload files to share\nwith your team'**
  String get itemUpdatesEmptyBody;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Write an {update}… (@name to mention)'**
  String itemWriteUpdateHint(String update, String updateCap);

  /// No description provided for @itemWriteReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply…'**
  String get itemWriteReplyHint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'There are no files in this {item}'**
  String itemFilesEmptyTitle(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Upload files to keep everything for this\n{item} in one place.'**
  String itemFilesEmptyBody(String item, String itemCap);

  /// No description provided for @itemUploadFile.
  ///
  /// In en, this message translates to:
  /// **'Upload file'**
  String get itemUploadFile;

  /// No description provided for @itemDeleteFile.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get itemDeleteFile;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {subitems} yet'**
  String itemSubitemsEmptyTitle(String subitems, String subitemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Break this {item} into smaller steps\nyou can track one by one.'**
  String itemSubitemsEmptyBody(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This {item} has not been broken into steps.'**
  String itemSubitemsEmptyReadOnly(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{subitemCap} actions'**
  String itemSubitemActions(String subitem, String subitemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add {subitem}'**
  String itemAddSubitem(String subitem, String subitemCap);

  /// Chip on an empty, editable subitem cell.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get itemSetShort;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'workspace'**
  String get termWorkspace;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'workspaces'**
  String get termWorkspaces;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'board'**
  String get termBoard;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'boards'**
  String get termBoards;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'group'**
  String get termGroup;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'groups'**
  String get termGroups;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'item'**
  String get termItem;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'items'**
  String get termItems;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'subitem'**
  String get termSubitem;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'subitems'**
  String get termSubitems;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'update'**
  String get termUpdate;

  /// Default noun (lower case) for the terminology layer; organisations can override it.
  ///
  /// In en, this message translates to:
  /// **'updates'**
  String get termUpdates;

  /// No description provided for @orgSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Organisation settings'**
  String get orgSettingsTitle;

  /// No description provided for @orgSettingsEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Branding, terminology, region and features'**
  String get orgSettingsEntrySubtitle;

  /// No description provided for @orgReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Only admins can change these settings.'**
  String get orgReadOnly;

  /// No description provided for @orgBranding.
  ///
  /// In en, this message translates to:
  /// **'Branding'**
  String get orgBranding;

  /// No description provided for @orgDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get orgDisplayName;

  /// No description provided for @orgLogo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get orgLogo;

  /// No description provided for @orgLogoUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload logo'**
  String get orgLogoUpload;

  /// No description provided for @orgLogoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get orgLogoRemove;

  /// No description provided for @orgPrimaryColor.
  ///
  /// In en, this message translates to:
  /// **'Primary colour'**
  String get orgPrimaryColor;

  /// No description provided for @orgAccentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent colour'**
  String get orgAccentColor;

  /// No description provided for @orgColorHint.
  ///
  /// In en, this message translates to:
  /// **'#RRGGBB, empty for the default'**
  String get orgColorHint;

  /// No description provided for @orgColorInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a #RRGGBB colour'**
  String get orgColorInvalid;

  /// No description provided for @orgContrastLow.
  ///
  /// In en, this message translates to:
  /// **'Contrast {ratio}:1 with white text, needs {min}:1'**
  String orgContrastLow(String ratio, String min);

  /// No description provided for @orgContrastOk.
  ///
  /// In en, this message translates to:
  /// **'Contrast {ratio}:1 with white text'**
  String orgContrastOk(String ratio);

  /// No description provided for @orgLoginMessage.
  ///
  /// In en, this message translates to:
  /// **'Login screen message'**
  String get orgLoginMessage;

  /// No description provided for @orgTerminology.
  ///
  /// In en, this message translates to:
  /// **'Terminology'**
  String get orgTerminology;

  /// No description provided for @orgTerminologyHint.
  ///
  /// In en, this message translates to:
  /// **'Rename the core nouns for everyone in this organisation. Leave a field empty to keep the default.'**
  String get orgTerminologyHint;

  /// No description provided for @orgTerminologyLanguage.
  ///
  /// In en, this message translates to:
  /// **'Terms for'**
  String get orgTerminologyLanguage;

  /// No description provided for @orgSingular.
  ///
  /// In en, this message translates to:
  /// **'Singular'**
  String get orgSingular;

  /// No description provided for @orgPlural.
  ///
  /// In en, this message translates to:
  /// **'Plural'**
  String get orgPlural;

  /// No description provided for @orgLocale.
  ///
  /// In en, this message translates to:
  /// **'Language & region'**
  String get orgLocale;

  /// No description provided for @orgDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'Default language'**
  String get orgDefaultLanguage;

  /// No description provided for @orgTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get orgTimezone;

  /// No description provided for @orgTimezoneHint.
  ///
  /// In en, this message translates to:
  /// **'IANA name, e.g. Africa/Addis_Ababa'**
  String get orgTimezoneHint;

  /// No description provided for @orgCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get orgCalendar;

  /// No description provided for @orgCalendarGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get orgCalendarGregorian;

  /// No description provided for @orgCalendarEthiopian.
  ///
  /// In en, this message translates to:
  /// **'Ethiopian'**
  String get orgCalendarEthiopian;

  /// No description provided for @orgCalendarBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get orgCalendarBoth;

  /// No description provided for @orgWeekStart.
  ///
  /// In en, this message translates to:
  /// **'Week starts on'**
  String get orgWeekStart;

  /// No description provided for @orgWeekMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get orgWeekMonday;

  /// No description provided for @orgWeekSunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get orgWeekSunday;

  /// No description provided for @orgWeekSaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get orgWeekSaturday;

  /// No description provided for @orgDateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get orgDateFormat;

  /// No description provided for @orgNumberFormat.
  ///
  /// In en, this message translates to:
  /// **'Number format'**
  String get orgNumberFormat;

  /// No description provided for @orgFormatLocale.
  ///
  /// In en, this message translates to:
  /// **'Follow the language'**
  String get orgFormatLocale;

  /// No description provided for @orgCurrency.
  ///
  /// In en, this message translates to:
  /// **'Default currency'**
  String get orgCurrency;

  /// No description provided for @orgCurrencyHint.
  ///
  /// In en, this message translates to:
  /// **'ISO 4217 code, e.g. ETB'**
  String get orgCurrencyHint;

  /// No description provided for @orgFeatures.
  ///
  /// In en, this message translates to:
  /// **'Features'**
  String get orgFeatures;

  /// No description provided for @orgFeaturesHint.
  ///
  /// In en, this message translates to:
  /// **'Modules that are off are hidden in the app and refused by the server.'**
  String get orgFeaturesHint;

  /// No description provided for @orgFeatureAutomations.
  ///
  /// In en, this message translates to:
  /// **'Automations'**
  String get orgFeatureAutomations;

  /// No description provided for @orgFeatureAgile.
  ///
  /// In en, this message translates to:
  /// **'Agile: sprints & reports'**
  String get orgFeatureAgile;

  /// No description provided for @orgFeatureTimeTracking.
  ///
  /// In en, this message translates to:
  /// **'Time tracking'**
  String get orgFeatureTimeTracking;

  /// No description provided for @orgFeatureFormulas.
  ///
  /// In en, this message translates to:
  /// **'Formulas'**
  String get orgFeatureFormulas;

  /// No description provided for @orgFeaturePublicApi.
  ///
  /// In en, this message translates to:
  /// **'Public API & tokens'**
  String get orgFeaturePublicApi;

  /// No description provided for @orgFeatureWebhooks.
  ///
  /// In en, this message translates to:
  /// **'Webhooks'**
  String get orgFeatureWebhooks;

  /// No description provided for @orgFeatureImportExport.
  ///
  /// In en, this message translates to:
  /// **'Import & export'**
  String get orgFeatureImportExport;

  /// No description provided for @orgFeatureSso.
  ///
  /// In en, this message translates to:
  /// **'Single sign-on'**
  String get orgFeatureSso;

  /// No description provided for @orgSave.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get orgSave;

  /// No description provided for @orgSaved.
  ///
  /// In en, this message translates to:
  /// **'Organisation settings saved'**
  String get orgSaved;

  /// No description provided for @languageAmharic.
  ///
  /// In en, this message translates to:
  /// **'አማርኛ (Amharic)'**
  String get languageAmharic;

  /// No description provided for @settingsTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get settingsTimezone;

  /// No description provided for @settingsCalendarDisplay.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get settingsCalendarDisplay;

  /// No description provided for @settingsFollowOrg.
  ///
  /// In en, this message translates to:
  /// **'Organisation default ({value})'**
  String settingsFollowOrg(String value);

  /// No description provided for @fileVersionBadge.
  ///
  /// In en, this message translates to:
  /// **'v{number}'**
  String fileVersionBadge(int number);

  /// No description provided for @fileVersionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Version history'**
  String get fileVersionsTitle;

  /// No description provided for @fileVersionsOpen.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get fileVersionsOpen;

  /// No description provided for @fileVersionUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload new version'**
  String get fileVersionUpload;

  /// No description provided for @fileVersionChangeNote.
  ///
  /// In en, this message translates to:
  /// **'Change note'**
  String get fileVersionChangeNote;

  /// No description provided for @fileVersionChangeNoteHint.
  ///
  /// In en, this message translates to:
  /// **'What changed in this version?'**
  String get fileVersionChangeNoteHint;

  /// No description provided for @fileVersionCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get fileVersionCurrent;

  /// No description provided for @fileVersionRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get fileVersionRestore;

  /// No description provided for @fileVersionRestored.
  ///
  /// In en, this message translates to:
  /// **'Restored v{number} as the current version'**
  String fileVersionRestored(int number);

  /// No description provided for @fileVersionRestoredFrom.
  ///
  /// In en, this message translates to:
  /// **'Restored from v{number}'**
  String fileVersionRestoredFrom(int number);

  /// No description provided for @fileVersionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete version'**
  String get fileVersionDelete;

  /// No description provided for @fileVersionDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete v{number}? This can\'t be undone.'**
  String fileVersionDeleteConfirm(int number);

  /// No description provided for @fileVersionDownload.
  ///
  /// In en, this message translates to:
  /// **'Copy download link'**
  String get fileVersionDownload;

  /// No description provided for @fileVersionEditNote.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get fileVersionEditNote;

  /// No description provided for @fileVersionUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded v{number}'**
  String fileVersionUploaded(int number);

  /// No description provided for @fileVersionMeta.
  ///
  /// In en, this message translates to:
  /// **'{name} · {date} · {size}'**
  String fileVersionMeta(String name, String date, String size);

  /// No description provided for @fileLockCheckOut.
  ///
  /// In en, this message translates to:
  /// **'Check out'**
  String get fileLockCheckOut;

  /// No description provided for @fileLockRelease.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get fileLockRelease;

  /// No description provided for @fileLockBreak.
  ///
  /// In en, this message translates to:
  /// **'Break lock'**
  String get fileLockBreak;

  /// No description provided for @fileLockedBy.
  ///
  /// In en, this message translates to:
  /// **'Checked out by {name} until {time}'**
  String fileLockedBy(String name, String time);

  /// No description provided for @fileLockedByYou.
  ///
  /// In en, this message translates to:
  /// **'You have this file checked out until {time}'**
  String fileLockedByYou(String time);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Checking out stops others on this {board} from uploading new versions until you release it.'**
  String fileLockHint(String board);

  /// No description provided for @activityFileVersionAdded.
  ///
  /// In en, this message translates to:
  /// **'{actor} uploaded v{number} of {file}'**
  String activityFileVersionAdded(String actor, int number, String file);

  /// No description provided for @activityFileVersionRestored.
  ///
  /// In en, this message translates to:
  /// **'{actor} restored v{from} of {file} as v{number}'**
  String activityFileVersionRestored(
    String actor,
    int from,
    int number,
    String file,
  );

  /// No description provided for @datePresetThisQuarter.
  ///
  /// In en, this message translates to:
  /// **'This quarter'**
  String get datePresetThisQuarter;

  /// No description provided for @datePresetLastQuarter.
  ///
  /// In en, this message translates to:
  /// **'Last quarter'**
  String get datePresetLastQuarter;

  /// No description provided for @datePresetNextQuarter.
  ///
  /// In en, this message translates to:
  /// **'Next quarter'**
  String get datePresetNextQuarter;

  /// No description provided for @datePresetThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get datePresetThisYear;

  /// No description provided for @datePresetLastYear.
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get datePresetLastYear;

  /// No description provided for @datePresetNextYear.
  ///
  /// In en, this message translates to:
  /// **'Next year'**
  String get datePresetNextYear;

  /// Date filter preset: the current Ethiopian fiscal year (Hamle 1 – Sene 30). Keep the EFY abbreviation.
  ///
  /// In en, this message translates to:
  /// **'This fiscal year (EFY)'**
  String get datePresetThisEfy;

  /// No description provided for @datePresetLastEfy.
  ///
  /// In en, this message translates to:
  /// **'Last fiscal year (EFY)'**
  String get datePresetLastEfy;

  /// No description provided for @datePresetNextEfy.
  ///
  /// In en, this message translates to:
  /// **'Next fiscal year (EFY)'**
  String get datePresetNextEfy;

  /// No description provided for @datePresetThisEfyQuarter.
  ///
  /// In en, this message translates to:
  /// **'This EFY quarter'**
  String get datePresetThisEfyQuarter;

  /// No description provided for @datePresetLastEfyQuarter.
  ///
  /// In en, this message translates to:
  /// **'Last EFY quarter'**
  String get datePresetLastEfyQuarter;

  /// No description provided for @datePresetNextEfyQuarter.
  ///
  /// In en, this message translates to:
  /// **'Next EFY quarter'**
  String get datePresetNextEfyQuarter;

  /// No description provided for @ecClockDay.
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get ecClockDay;

  /// No description provided for @ecClockNight.
  ///
  /// In en, this message translates to:
  /// **'night'**
  String get ecClockNight;

  /// No description provided for @ecPickerChooseMonth.
  ///
  /// In en, this message translates to:
  /// **'Choose month'**
  String get ecPickerChooseMonth;

  /// No description provided for @ecPickerPreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get ecPickerPreviousMonth;

  /// No description provided for @ecPickerNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get ecPickerNextMonth;

  /// No description provided for @ecPickerPreviousYear.
  ///
  /// In en, this message translates to:
  /// **'Previous year'**
  String get ecPickerPreviousYear;

  /// No description provided for @ecPickerNextYear.
  ///
  /// In en, this message translates to:
  /// **'Next year'**
  String get ecPickerNextYear;

  /// Secondary Gregorian date under the Ethiopian date picker selection.
  ///
  /// In en, this message translates to:
  /// **'Gregorian: {date}'**
  String ecPickerGregorianHint(String date);

  /// No description provided for @packsTitle.
  ///
  /// In en, this message translates to:
  /// **'Solution packs'**
  String get packsTitle;

  /// No description provided for @packsEntrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Install, upgrade and export ready-made setups'**
  String get packsEntrySubtitle;

  /// No description provided for @packsAdminOnly.
  ///
  /// In en, this message translates to:
  /// **'Only admins can manage solution packs.'**
  String get packsAdminOnly;

  /// No description provided for @packsTabGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get packsTabGallery;

  /// No description provided for @packsTabInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get packsTabInstalled;

  /// No description provided for @packsTabExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get packsTabExport;

  /// No description provided for @packsTemplateBadge.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get packsTemplateBadge;

  /// No description provided for @packsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String packsVersion(String version);

  /// No description provided for @packsNounCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {one}} other{{count} {many}}}'**
  String packsNounCount(int count, String one, String many);

  /// No description provided for @packsColumnCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 column} other{{count} columns}}'**
  String packsColumnCount(int count);

  /// No description provided for @packsViewCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 view} other{{count} views}}'**
  String packsViewCount(int count);

  /// No description provided for @packsAutomationCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 automation} other{{count} automations}}'**
  String packsAutomationCount(int count);

  /// No description provided for @packsWorkflowCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workflow} other{{count} workflows}}'**
  String packsWorkflowCount(int count);

  /// No description provided for @packsTeamCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 team} other{{count} teams}}'**
  String packsTeamCount(int count);

  /// No description provided for @packsFolderCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String packsFolderCount(int count);

  /// No description provided for @packsPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get packsPreview;

  /// No description provided for @packsInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get packsInstall;

  /// No description provided for @packsUpgradeTo.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to {version}'**
  String packsUpgradeTo(String version);

  /// No description provided for @packsImportFile.
  ///
  /// In en, this message translates to:
  /// **'Install from file…'**
  String get packsImportFile;

  /// No description provided for @packsInvalidFile.
  ///
  /// In en, this message translates to:
  /// **'This file is not a solution pack.'**
  String get packsInvalidFile;

  /// No description provided for @packsPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Install {name}?'**
  String packsPreviewTitle(String name);

  /// No description provided for @packsUpgradeTitle.
  ///
  /// In en, this message translates to:
  /// **'Upgrade {name} from {from} to {to}?'**
  String packsUpgradeTitle(String name, String from, String to);

  /// No description provided for @packsWillCreate.
  ///
  /// In en, this message translates to:
  /// **'Will create'**
  String get packsWillCreate;

  /// No description provided for @packsNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new to add.'**
  String get packsNothingNew;

  /// No description provided for @packsMissingFeatures.
  ///
  /// In en, this message translates to:
  /// **'Switched off in this organisation: {features}. Turn them on in Organisation settings first.'**
  String packsMissingFeatures(String features);

  /// No description provided for @packsConflict.
  ///
  /// In en, this message translates to:
  /// **'A {noun} named “{name}” already exists.'**
  String packsConflict(String noun, String name);

  /// No description provided for @packsRenameOnConflict.
  ///
  /// In en, this message translates to:
  /// **'Create with a new name instead'**
  String get packsRenameOnConflict;

  /// No description provided for @packsRenamedTo.
  ///
  /// In en, this message translates to:
  /// **'Will be created as “{name}”.'**
  String packsRenamedTo(String name);

  /// No description provided for @packsIncludeSampleItems.
  ///
  /// In en, this message translates to:
  /// **'Add sample {items}'**
  String packsIncludeSampleItems(String items);

  /// No description provided for @packsSettingsChange.
  ///
  /// In en, this message translates to:
  /// **'Changes organisation settings: {sections}'**
  String packsSettingsChange(String sections);

  /// No description provided for @packsUpgradeNote.
  ///
  /// In en, this message translates to:
  /// **'An upgrade only adds what is new. Everything you changed, and all your data, stays as it is.'**
  String get packsUpgradeNote;

  /// No description provided for @packsSkipped.
  ///
  /// In en, this message translates to:
  /// **'Deleted since the last install, not recreated: {list}'**
  String packsSkipped(String list);

  /// No description provided for @packsInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get packsInstalling;

  /// No description provided for @packsInstalledToast.
  ///
  /// In en, this message translates to:
  /// **'{name} installed'**
  String packsInstalledToast(String name);

  /// No description provided for @packsNoneInstalled.
  ///
  /// In en, this message translates to:
  /// **'No packs installed yet.'**
  String get packsNoneInstalled;

  /// No description provided for @packsInstalledOn.
  ///
  /// In en, this message translates to:
  /// **'Installed {date}'**
  String packsInstalledOn(String date);

  /// No description provided for @packsUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get packsUpToDate;

  /// No description provided for @packsExportHint.
  ///
  /// In en, this message translates to:
  /// **'Choose {workspaces} and {boards} to package as a pack another organisation can install. People, files and links between {items} are not included.'**
  String packsExportHint(String workspaces, String boards, String items);

  /// No description provided for @packsExportName.
  ///
  /// In en, this message translates to:
  /// **'Pack name'**
  String get packsExportName;

  /// No description provided for @packsExportVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get packsExportVersion;

  /// No description provided for @packsExportIncludeItems.
  ///
  /// In en, this message translates to:
  /// **'Include {items}'**
  String packsExportIncludeItems(String items);

  /// No description provided for @packsExportIncludeSettings.
  ///
  /// In en, this message translates to:
  /// **'Include terminology, region and feature settings'**
  String get packsExportIncludeSettings;

  /// No description provided for @packsExportButton.
  ///
  /// In en, this message translates to:
  /// **'Export pack'**
  String get packsExportButton;

  /// No description provided for @packsExportSaved.
  ///
  /// In en, this message translates to:
  /// **'Pack saved'**
  String get packsExportSaved;

  /// No description provided for @packsExportCopied.
  ///
  /// In en, this message translates to:
  /// **'Pack copied to the clipboard'**
  String get packsExportCopied;

  /// No description provided for @packsExportNothing.
  ///
  /// In en, this message translates to:
  /// **'Select at least one {workspace} or {board}.'**
  String packsExportNothing(String workspace, String board);

  /// No description provided for @packsExportDone.
  ///
  /// In en, this message translates to:
  /// **'Exported {boards}'**
  String packsExportDone(String boards);

  /// No description provided for @packsRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get packsRetry;

  /// No description provided for @colTypeApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval'**
  String get colTypeApproval;

  /// No description provided for @boardColumnTypeApproval.
  ///
  /// In en, this message translates to:
  /// **'approval'**
  String get boardColumnTypeApproval;

  /// No description provided for @colTypeCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get colTypeCurrency;

  /// No description provided for @boardColumnTypeCurrency.
  ///
  /// In en, this message translates to:
  /// **'currency'**
  String get boardColumnTypeCurrency;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Total per currency under each {group}'**
  String colSettingsFooterHintCurrency(String group, String groupCap);

  /// No description provided for @approvalStateNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get approvalStateNotStarted;

  /// No description provided for @approvalStatePending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get approvalStatePending;

  /// No description provided for @approvalStateApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approvalStateApproved;

  /// No description provided for @approvalStateRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get approvalStateRejected;

  /// No description provided for @approvalStateWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get approvalStateWithdrawn;

  /// No description provided for @approvalStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {count}'**
  String approvalStepOf(int step, int count);

  /// No description provided for @approvalChipPending.
  ///
  /// In en, this message translates to:
  /// **'{step}/{count} · {name}'**
  String approvalChipPending(int step, int count, String name);

  /// No description provided for @approvalSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for approval'**
  String get approvalSubmit;

  /// No description provided for @approvalSubmitHint.
  ///
  /// In en, this message translates to:
  /// **'Submit this {item} for approval'**
  String approvalSubmitHint(String item);

  /// No description provided for @approvalResubmit.
  ///
  /// In en, this message translates to:
  /// **'Resubmit'**
  String get approvalResubmit;

  /// No description provided for @approvalApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approvalApprove;

  /// No description provided for @approvalReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get approvalReject;

  /// No description provided for @approvalWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get approvalWithdraw;

  /// No description provided for @approvalReassign.
  ///
  /// In en, this message translates to:
  /// **'Reassign'**
  String get approvalReassign;

  /// No description provided for @approvalReassignTitle.
  ///
  /// In en, this message translates to:
  /// **'Reassign approvers of this step'**
  String get approvalReassignTitle;

  /// No description provided for @approvalCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get approvalCommentHint;

  /// No description provided for @approvalCommentRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a comment to reject'**
  String get approvalCommentRequired;

  /// No description provided for @approvalRuleAny.
  ///
  /// In en, this message translates to:
  /// **'Any one approver'**
  String get approvalRuleAny;

  /// No description provided for @approvalRuleAll.
  ///
  /// In en, this message translates to:
  /// **'All approvers'**
  String get approvalRuleAll;

  /// No description provided for @approvalRound.
  ///
  /// In en, this message translates to:
  /// **'Round {round}'**
  String approvalRound(int round);

  /// No description provided for @approvalDecisionApproved.
  ///
  /// In en, this message translates to:
  /// **'{name} approved'**
  String approvalDecisionApproved(String name);

  /// No description provided for @approvalDecisionRejected.
  ///
  /// In en, this message translates to:
  /// **'{name} rejected'**
  String approvalDecisionRejected(String name);

  /// No description provided for @approvalWaitingFor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {names}'**
  String approvalWaitingFor(String names);

  /// No description provided for @approvalSubmittedBy.
  ///
  /// In en, this message translates to:
  /// **'Submitted by {name}'**
  String approvalSubmittedBy(String name);

  /// No description provided for @approvalDue.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String approvalDue(String date);

  /// No description provided for @approvalOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get approvalOverdue;

  /// No description provided for @approvalHistory.
  ///
  /// In en, this message translates to:
  /// **'Previous rounds'**
  String get approvalHistory;

  /// No description provided for @approvalNoSteps.
  ///
  /// In en, this message translates to:
  /// **'Add approval steps in the column settings first.'**
  String get approvalNoSteps;

  /// No description provided for @approvalLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked while the approval is pending'**
  String get approvalLocked;

  /// No description provided for @approvalSettingsSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get approvalSettingsSteps;

  /// No description provided for @approvalSettingsAddStep.
  ///
  /// In en, this message translates to:
  /// **'Add step'**
  String get approvalSettingsAddStep;

  /// No description provided for @approvalSettingsStepName.
  ///
  /// In en, this message translates to:
  /// **'Step name'**
  String get approvalSettingsStepName;

  /// No description provided for @approvalSettingsApprovers.
  ///
  /// In en, this message translates to:
  /// **'Approvers'**
  String get approvalSettingsApprovers;

  /// No description provided for @approvalSettingsTeams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get approvalSettingsTeams;

  /// No description provided for @approvalSettingsPeopleColumns.
  ///
  /// In en, this message translates to:
  /// **'People columns of the {item}'**
  String approvalSettingsPeopleColumns(String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} roles'**
  String approvalSettingsRoles(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} owners'**
  String approvalSettingsRoleOwners(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} members'**
  String approvalSettingsRoleMembers(String board, String boardCap);

  /// No description provided for @approvalSettingsRule.
  ///
  /// In en, this message translates to:
  /// **'Rule'**
  String get approvalSettingsRule;

  /// No description provided for @approvalSettingsDueDays.
  ///
  /// In en, this message translates to:
  /// **'Due in days (optional)'**
  String get approvalSettingsDueDays;

  /// No description provided for @approvalSettingsOnReject.
  ///
  /// In en, this message translates to:
  /// **'When rejected'**
  String get approvalSettingsOnReject;

  /// No description provided for @approvalSettingsOnRejectStop.
  ///
  /// In en, this message translates to:
  /// **'Stop until resubmitted'**
  String get approvalSettingsOnRejectStop;

  /// No description provided for @approvalSettingsOnRejectRestart.
  ///
  /// In en, this message translates to:
  /// **'Back to step 1'**
  String get approvalSettingsOnRejectRestart;

  /// No description provided for @approvalSettingsLockColumns.
  ///
  /// In en, this message translates to:
  /// **'Lock columns while pending'**
  String get approvalSettingsLockColumns;

  /// No description provided for @approvalSettingsRequireComment.
  ///
  /// In en, this message translates to:
  /// **'Require a comment to reject'**
  String get approvalSettingsRequireComment;

  /// No description provided for @approvalSettingsAllowSelf.
  ///
  /// In en, this message translates to:
  /// **'Submitter may approve their own request'**
  String get approvalSettingsAllowSelf;

  /// No description provided for @approvalSettingsNeedApprover.
  ///
  /// In en, this message translates to:
  /// **'Every step needs a name and at least one approver'**
  String get approvalSettingsNeedApprover;

  /// No description provided for @myWorkAwaitingApproval.
  ///
  /// In en, this message translates to:
  /// **'Awaiting my approval'**
  String get myWorkAwaitingApproval;

  /// No description provided for @notificationsApprovalRequested.
  ///
  /// In en, this message translates to:
  /// **'{actor} asks for your approval of \"{item}\"'**
  String notificationsApprovalRequested(String actor, String item);

  /// No description provided for @notificationsApprovalReminder.
  ///
  /// In en, this message translates to:
  /// **'Your approval of \"{item}\" is overdue'**
  String notificationsApprovalReminder(String item);

  /// No description provided for @notificationsApprovalApproved.
  ///
  /// In en, this message translates to:
  /// **'\"{item}\" was approved'**
  String notificationsApprovalApproved(String item);

  /// No description provided for @notificationsApprovalRejected.
  ///
  /// In en, this message translates to:
  /// **'{actor} rejected \"{item}\"'**
  String notificationsApprovalRejected(String actor, String item);

  /// No description provided for @activityApprovalSubmit.
  ///
  /// In en, this message translates to:
  /// **'{actor} submitted {column} for approval'**
  String activityApprovalSubmit(String actor, String column);

  /// No description provided for @activityApprovalResubmit.
  ///
  /// In en, this message translates to:
  /// **'{actor} resubmitted {column}'**
  String activityApprovalResubmit(String actor, String column);

  /// No description provided for @activityApprovalApprove.
  ///
  /// In en, this message translates to:
  /// **'{actor} approved {column}'**
  String activityApprovalApprove(String actor, String column);

  /// No description provided for @activityApprovalReject.
  ///
  /// In en, this message translates to:
  /// **'{actor} rejected {column}'**
  String activityApprovalReject(String actor, String column);

  /// No description provided for @activityApprovalWithdraw.
  ///
  /// In en, this message translates to:
  /// **'{actor} withdrew {column}'**
  String activityApprovalWithdraw(String actor, String column);

  /// No description provided for @activityApprovalReassign.
  ///
  /// In en, this message translates to:
  /// **'{actor} reassigned approvers of {column}'**
  String activityApprovalReassign(String actor, String column);

  /// No description provided for @currencyEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount, e.g. 1250.50'**
  String get currencyEnterAmount;

  /// No description provided for @currencySettingsCode.
  ///
  /// In en, this message translates to:
  /// **'Currency (ISO 4217)'**
  String get currencySettingsCode;

  /// No description provided for @currencySettingsCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a 3-letter code such as ETB'**
  String get currencySettingsCodeInvalid;

  /// No description provided for @currencySettingsDisplay.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get currencySettingsDisplay;

  /// No description provided for @currencyDisplaySymbol.
  ///
  /// In en, this message translates to:
  /// **'Symbol'**
  String get currencyDisplaySymbol;

  /// No description provided for @currencyDisplayCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get currencyDisplayCode;

  /// No description provided for @currencySettingsBudgetRole.
  ///
  /// In en, this message translates to:
  /// **'Budget reporting'**
  String get currencySettingsBudgetRole;

  /// No description provided for @budgetRoleNone.
  ///
  /// In en, this message translates to:
  /// **'Not reported'**
  String get budgetRoleNone;

  /// No description provided for @budgetRoleBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budgetRoleBudget;

  /// No description provided for @budgetRoleCommitted.
  ///
  /// In en, this message translates to:
  /// **'Committed'**
  String get budgetRoleCommitted;

  /// No description provided for @budgetRoleActual.
  ///
  /// In en, this message translates to:
  /// **'Actual'**
  String get budgetRoleActual;

  /// No description provided for @budgetAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get budgetAvailable;

  /// No description provided for @budgetPerGroup.
  ///
  /// In en, this message translates to:
  /// **'Per {group}'**
  String budgetPerGroup(String group);

  /// No description provided for @budgetEmpty.
  ///
  /// In en, this message translates to:
  /// **'Mark currency columns as Budget, Committed or Actual to see the roll-up.'**
  String get budgetEmpty;

  /// No description provided for @boardMenuAgile.
  ///
  /// In en, this message translates to:
  /// **'Backlog & sprints'**
  String get boardMenuAgile;

  /// No description provided for @colTypeSprint.
  ///
  /// In en, this message translates to:
  /// **'Sprint'**
  String get colTypeSprint;

  /// No description provided for @boardColumnTypeSprint.
  ///
  /// In en, this message translates to:
  /// **'sprint'**
  String get boardColumnTypeSprint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} type'**
  String colTypeItemType(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{item} type'**
  String boardColumnTypeItemType(String item, String itemCap);

  /// No description provided for @agileTitle.
  ///
  /// In en, this message translates to:
  /// **'Agile'**
  String get agileTitle;

  /// No description provided for @agileBacklog.
  ///
  /// In en, this message translates to:
  /// **'Backlog'**
  String get agileBacklog;

  /// No description provided for @agileReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get agileReleases;

  /// No description provided for @agileReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get agileReports;

  /// No description provided for @agileFeatureOff.
  ///
  /// In en, this message translates to:
  /// **'Agile features are turned off for your organisation.'**
  String get agileFeatureOff;

  /// No description provided for @agileOwnersOnly.
  ///
  /// In en, this message translates to:
  /// **'Only {board} owners can change the agile setup.'**
  String agileOwnersOnly(String board);

  /// No description provided for @agileSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Agile setup'**
  String get agileSetupTitle;

  /// No description provided for @agileSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Agile settings saved'**
  String get agileSettingsSaved;

  /// No description provided for @agileSprintsSection.
  ///
  /// In en, this message translates to:
  /// **'Sprints'**
  String get agileSprintsSection;

  /// No description provided for @agileEnableSprints.
  ///
  /// In en, this message translates to:
  /// **'Enable sprints'**
  String get agileEnableSprints;

  /// No description provided for @agileEnableSprintsHint.
  ///
  /// In en, this message translates to:
  /// **'Adds a Sprint column and the sprint planning backlog.'**
  String get agileEnableSprintsHint;

  /// No description provided for @agileEstimateColumn.
  ///
  /// In en, this message translates to:
  /// **'Estimate (story points) column'**
  String get agileEstimateColumn;

  /// No description provided for @agileEstimateColumnHint.
  ///
  /// In en, this message translates to:
  /// **'A Number column; drives capacity and reports in points.'**
  String get agileEstimateColumnHint;

  /// No description provided for @agileStatusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status column for reports'**
  String get agileStatusColumn;

  /// No description provided for @agileStatusColumnHint.
  ///
  /// In en, this message translates to:
  /// **'Its done labels decide what counts as finished.'**
  String get agileStatusColumnHint;

  /// No description provided for @agileFirstStatusColumn.
  ///
  /// In en, this message translates to:
  /// **'First status column'**
  String get agileFirstStatusColumn;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} types'**
  String agileItemTypes(String item, String itemCap);

  /// No description provided for @agileItemTypesHint.
  ///
  /// In en, this message translates to:
  /// **'Types such as Story or Bug. Required columns must be filled before {items} can take the type.'**
  String agileItemTypesHint(String items);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No {item} types yet.'**
  String agileNoItemTypes(String item, String itemCap);

  /// No description provided for @agileAddItemType.
  ///
  /// In en, this message translates to:
  /// **'Add type'**
  String get agileAddItemType;

  /// No description provided for @agileEditItemType.
  ///
  /// In en, this message translates to:
  /// **'Edit type'**
  String get agileEditItemType;

  /// No description provided for @agileItemTypeName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get agileItemTypeName;

  /// No description provided for @agileItemTypeNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get agileItemTypeNameRequired;

  /// No description provided for @agileItemTypeIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get agileItemTypeIcon;

  /// No description provided for @agileItemTypeColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get agileItemTypeColor;

  /// No description provided for @agileRequiredColumns.
  ///
  /// In en, this message translates to:
  /// **'Required columns'**
  String get agileRequiredColumns;

  /// No description provided for @agileRequiredColumnsHint.
  ///
  /// In en, this message translates to:
  /// **'Must be filled to set this type.'**
  String get agileRequiredColumnsHint;

  /// No description provided for @agileRequires.
  ///
  /// In en, this message translates to:
  /// **'Requires: {columns}'**
  String agileRequires(String columns);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Default type for new {items}'**
  String agileDefaultType(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 grandfathered {item}} other{{count} grandfathered {items}}}'**
  String agileFlaggedTitle(int count, String item, String items);

  /// No description provided for @agileFlaggedHint.
  ///
  /// In en, this message translates to:
  /// **'These were created before a rule was added and still miss a required column. They are not blocked.'**
  String get agileFlaggedHint;

  /// No description provided for @agileMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing: {columns}'**
  String agileMissing(String columns);

  /// No description provided for @agileMissingRequired.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Missing 1 required column} other{Missing {count} required columns}}'**
  String agileMissingRequired(int count);

  /// No description provided for @agileClearType.
  ///
  /// In en, this message translates to:
  /// **'Clear type'**
  String get agileClearType;

  /// No description provided for @agileNoType.
  ///
  /// In en, this message translates to:
  /// **'No type'**
  String get agileNoType;

  /// No description provided for @agileOtherType.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get agileOtherType;

  /// No description provided for @agileBacklogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No {items} here. Drag {items} in to plan them.'**
  String agileBacklogEmpty(String items);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Drag {items} here to plan this sprint.'**
  String agileSprintEmpty(String items, String itemsCap);

  /// No description provided for @agileCountAndPoints.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item}} other{{count} {items}}} · {points} pts'**
  String agileCountAndPoints(
    int count,
    String item,
    String items,
    String points,
  );

  /// No description provided for @agileCreateSprint.
  ///
  /// In en, this message translates to:
  /// **'Create sprint'**
  String get agileCreateSprint;

  /// No description provided for @agileFilterAssignee.
  ///
  /// In en, this message translates to:
  /// **'Assignee'**
  String get agileFilterAssignee;

  /// No description provided for @agileFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get agileFilterLabel;

  /// No description provided for @agileClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get agileClearFilters;

  /// No description provided for @agileDragToRank.
  ///
  /// In en, this message translates to:
  /// **'Drag to rank'**
  String get agileDragToRank;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemCap} options'**
  String agileItemOptions(String item, String itemCap);

  /// No description provided for @agileNotEstimated.
  ///
  /// In en, this message translates to:
  /// **'Not estimated'**
  String get agileNotEstimated;

  /// No description provided for @agileEstimateLabel.
  ///
  /// In en, this message translates to:
  /// **'Estimate {points}'**
  String agileEstimateLabel(String points);

  /// No description provided for @agileMoveToTop.
  ///
  /// In en, this message translates to:
  /// **'Move to top'**
  String get agileMoveToTop;

  /// No description provided for @agileMoveToBottom.
  ///
  /// In en, this message translates to:
  /// **'Move to bottom'**
  String get agileMoveToBottom;

  /// No description provided for @agileMoveToBacklog.
  ///
  /// In en, this message translates to:
  /// **'Move to backlog'**
  String get agileMoveToBacklog;

  /// No description provided for @agileMoveToSprint.
  ///
  /// In en, this message translates to:
  /// **'Move to {name}'**
  String agileMoveToSprint(String name);

  /// No description provided for @agileFixVersions.
  ///
  /// In en, this message translates to:
  /// **'Fix versions'**
  String get agileFixVersions;

  /// No description provided for @agileSprintActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get agileSprintActive;

  /// No description provided for @agileSprintPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get agileSprintPlanned;

  /// No description provided for @agileSprintOptions.
  ///
  /// In en, this message translates to:
  /// **'Sprint options'**
  String get agileSprintOptions;

  /// No description provided for @agileNewSprint.
  ///
  /// In en, this message translates to:
  /// **'New sprint'**
  String get agileNewSprint;

  /// No description provided for @agileEditSprint.
  ///
  /// In en, this message translates to:
  /// **'Edit sprint'**
  String get agileEditSprint;

  /// No description provided for @agileSprintName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get agileSprintName;

  /// No description provided for @agileSprintNameHint.
  ///
  /// In en, this message translates to:
  /// **'Sprint 1'**
  String get agileSprintNameHint;

  /// No description provided for @agileSprintGoal.
  ///
  /// In en, this message translates to:
  /// **'Sprint goal'**
  String get agileSprintGoal;

  /// No description provided for @agileSprintStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get agileSprintStartDate;

  /// No description provided for @agileSprintEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get agileSprintEndDate;

  /// No description provided for @agileSprintCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity (points)'**
  String get agileSprintCapacity;

  /// No description provided for @agileSprintCapacityHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. Warns when the committed points exceed it.'**
  String get agileSprintCapacityHint;

  /// No description provided for @agileCapacityInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of points'**
  String get agileCapacityInvalid;

  /// No description provided for @agileSprintDatesOrder.
  ///
  /// In en, this message translates to:
  /// **'The start date must not be after the end date.'**
  String get agileSprintDatesOrder;

  /// No description provided for @agileSprintDatesRequired.
  ///
  /// In en, this message translates to:
  /// **'Set a start and an end date to start the sprint.'**
  String get agileSprintDatesRequired;

  /// No description provided for @agileNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get agileNoDate;

  /// No description provided for @agileStartSprint.
  ///
  /// In en, this message translates to:
  /// **'Start sprint'**
  String get agileStartSprint;

  /// No description provided for @agileCompleteSprint.
  ///
  /// In en, this message translates to:
  /// **'Complete sprint'**
  String get agileCompleteSprint;

  /// No description provided for @agileCannotStartSprint.
  ///
  /// In en, this message translates to:
  /// **'Can\'t start this sprint'**
  String get agileCannotStartSprint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Another sprint is already active on this {board}. Complete it before starting a new one.'**
  String agileSprintAlreadyActive(String board, String boardCap);

  /// No description provided for @agileSprintAlreadyActiveNamed.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is already active. Only one sprint can run at a time — complete it first.'**
  String agileSprintAlreadyActiveNamed(String name);

  /// No description provided for @agileSprintStarted.
  ///
  /// In en, this message translates to:
  /// **'{name} started'**
  String agileSprintStarted(String name);

  /// No description provided for @agileSprintCompleted.
  ///
  /// In en, this message translates to:
  /// **'{name} completed'**
  String agileSprintCompleted(String name);

  /// No description provided for @agileDeleteSprintTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String agileDeleteSprintTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Its {items} go back to the backlog.'**
  String agileDeleteSprintBody(String items, String itemsCap);

  /// No description provided for @agileCompleteSprintTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete {name}'**
  String agileCompleteSprintTitle(String name);

  /// No description provided for @agileCompleteSummary.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done · {donePoints} of {points} points'**
  String agileCompleteSummary(
    int done,
    int total,
    String donePoints,
    String points,
  );

  /// No description provided for @agileCompleteAllDone.
  ///
  /// In en, this message translates to:
  /// **'Everything in this sprint is done.'**
  String get agileCompleteAllDone;

  /// No description provided for @agileCompleteMoveOpen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Move the unfinished {item} to:} other{Move the {count} unfinished {items} to:}}'**
  String agileCompleteMoveOpen(int count, String item, String items);

  /// No description provided for @agileMoveToNewSprint.
  ///
  /// In en, this message translates to:
  /// **'A new sprint'**
  String get agileMoveToNewSprint;

  /// No description provided for @agileDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day left} other{{count} days left}}'**
  String agileDaysLeft(int count);

  /// No description provided for @agileEndsToday.
  ///
  /// In en, this message translates to:
  /// **'Ends today'**
  String get agileEndsToday;

  /// No description provided for @agileOverdueDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day overdue} other{{count} days overdue}}'**
  String agileOverdueDays(int count);

  /// No description provided for @agileProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'{percent}% done'**
  String agileProgressLabel(int percent);

  /// No description provided for @agilePointsDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} points done'**
  String agilePointsDone(String done, String total);

  /// No description provided for @agileItemsDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String agileItemsDone(int done, int total);

  /// No description provided for @agileCommittedPoints.
  ///
  /// In en, this message translates to:
  /// **'Committed {points} pts'**
  String agileCommittedPoints(String points);

  /// No description provided for @agileCommittedOfCapacity.
  ///
  /// In en, this message translates to:
  /// **'Committed {points} / capacity {capacity} pts'**
  String agileCommittedOfCapacity(String points, String capacity);

  /// No description provided for @agileOverCapacity.
  ///
  /// In en, this message translates to:
  /// **'{points} pts over capacity'**
  String agileOverCapacity(String points);

  /// No description provided for @agileUnestimated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 not estimated} other{{count} not estimated}}'**
  String agileUnestimated(int count);

  /// No description provided for @agileNewRelease.
  ///
  /// In en, this message translates to:
  /// **'New release'**
  String get agileNewRelease;

  /// No description provided for @agileEditRelease.
  ///
  /// In en, this message translates to:
  /// **'Edit release'**
  String get agileEditRelease;

  /// No description provided for @agileReleaseName.
  ///
  /// In en, this message translates to:
  /// **'Version name'**
  String get agileReleaseName;

  /// No description provided for @agileReleaseNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a version name'**
  String get agileReleaseNameRequired;

  /// No description provided for @agileReleaseDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get agileReleaseDescription;

  /// No description provided for @agileReleaseStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get agileReleaseStartDate;

  /// No description provided for @agileReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release date'**
  String get agileReleaseDate;

  /// No description provided for @agileNoReleases.
  ///
  /// In en, this message translates to:
  /// **'No releases yet. Create one, then add it to {items} as a fix version.'**
  String agileNoReleases(String items);

  /// No description provided for @agileReleased.
  ///
  /// In en, this message translates to:
  /// **'Released'**
  String get agileReleased;

  /// No description provided for @agileUnreleased.
  ///
  /// In en, this message translates to:
  /// **'Unreleased'**
  String get agileUnreleased;

  /// No description provided for @agileRelease.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get agileRelease;

  /// No description provided for @agileUnrelease.
  ///
  /// In en, this message translates to:
  /// **'Mark unreleased'**
  String get agileUnrelease;

  /// No description provided for @agileReleaseOptions.
  ///
  /// In en, this message translates to:
  /// **'Release options'**
  String get agileReleaseOptions;

  /// No description provided for @agileReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get agileReleaseNotes;

  /// No description provided for @agileReleaseDone.
  ///
  /// In en, this message translates to:
  /// **'{name} released'**
  String agileReleaseDone(String name);

  /// No description provided for @agileDeleteReleaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String agileDeleteReleaseTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} keep their other fix versions.'**
  String agileDeleteReleaseBody(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unresolved {item}} other{{count} unresolved {items}}}'**
  String agileUnresolvedTitle(int count, String item, String items);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'These {items} in {name} are not done. What should happen to them?'**
  String agileUnresolvedBody(String name, String items, String itemsCap);

  /// No description provided for @agileUnresolvedMove.
  ///
  /// In en, this message translates to:
  /// **'Move them to another version'**
  String get agileUnresolvedMove;

  /// No description provided for @agileUnresolvedRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove them from this version'**
  String get agileUnresolvedRemove;

  /// No description provided for @agileUnresolvedKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep them in this version'**
  String get agileUnresolvedKeep;

  /// No description provided for @agileAndMore.
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String agileAndMore(int count);

  /// No description provided for @agileCopyText.
  ///
  /// In en, this message translates to:
  /// **'Copy as text'**
  String get agileCopyText;

  /// No description provided for @agileCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy as Markdown'**
  String get agileCopyMarkdown;

  /// No description provided for @agileCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to the clipboard'**
  String get agileCopied;

  /// No description provided for @agileReleaseNoItems.
  ///
  /// In en, this message translates to:
  /// **'No {items} in this release yet.'**
  String agileReleaseNoItems(String items);

  /// No description provided for @agileDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get agileDone;

  /// No description provided for @agileNotDone.
  ///
  /// In en, this message translates to:
  /// **'Not done'**
  String get agileNotDone;

  /// No description provided for @agileReportPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get agileReportPeriod;

  /// No description provided for @agileLastDays.
  ///
  /// In en, this message translates to:
  /// **'{days} d'**
  String agileLastDays(int days);

  /// No description provided for @agileUnitPoints.
  ///
  /// In en, this message translates to:
  /// **'points'**
  String get agileUnitPoints;

  /// No description provided for @agileUnitPointsCap.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get agileUnitPointsCap;

  /// No description provided for @agileReportBurndown.
  ///
  /// In en, this message translates to:
  /// **'Burndown'**
  String get agileReportBurndown;

  /// No description provided for @agileReportBurnup.
  ///
  /// In en, this message translates to:
  /// **'Burnup'**
  String get agileReportBurnup;

  /// No description provided for @agileReportVelocity.
  ///
  /// In en, this message translates to:
  /// **'Velocity'**
  String get agileReportVelocity;

  /// No description provided for @agileReportCumulativeFlow.
  ///
  /// In en, this message translates to:
  /// **'Cumulative flow'**
  String get agileReportCumulativeFlow;

  /// No description provided for @agileReportCreatedResolved.
  ///
  /// In en, this message translates to:
  /// **'Created vs resolved'**
  String get agileReportCreatedResolved;

  /// No description provided for @agileCycleTime.
  ///
  /// In en, this message translates to:
  /// **'Cycle time'**
  String get agileCycleTime;

  /// No description provided for @agileLeadTime.
  ///
  /// In en, this message translates to:
  /// **'Lead time'**
  String get agileLeadTime;

  /// No description provided for @agileGroupDay.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get agileGroupDay;

  /// No description provided for @agileGroupMonth.
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get agileGroupMonth;

  /// No description provided for @agileGroupQuarter.
  ///
  /// In en, this message translates to:
  /// **'By quarter'**
  String get agileGroupQuarter;

  /// No description provided for @agileGroupEcMonth.
  ///
  /// In en, this message translates to:
  /// **'By Ethiopian month'**
  String get agileGroupEcMonth;

  /// No description provided for @agileGroupEfyQuarter.
  ///
  /// In en, this message translates to:
  /// **'By EFY quarter'**
  String get agileGroupEfyQuarter;

  /// No description provided for @agileReportNoStartedSprint.
  ///
  /// In en, this message translates to:
  /// **'Start a sprint to see its burndown.'**
  String get agileReportNoStartedSprint;

  /// No description provided for @agileReportNoSprintData.
  ///
  /// In en, this message translates to:
  /// **'No data for this sprint yet.'**
  String get agileReportNoSprintData;

  /// No description provided for @agileReportNoClosedSprints.
  ///
  /// In en, this message translates to:
  /// **'Complete a sprint to see velocity.'**
  String get agileReportNoClosedSprints;

  /// No description provided for @agileReportNoData.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this period.'**
  String get agileReportNoData;

  /// No description provided for @agileReportNoDoneItems.
  ///
  /// In en, this message translates to:
  /// **'Nothing was finished in this period.'**
  String get agileReportNoDoneItems;

  /// No description provided for @agileSeriesRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get agileSeriesRemaining;

  /// No description provided for @agileSeriesIdeal.
  ///
  /// In en, this message translates to:
  /// **'Ideal'**
  String get agileSeriesIdeal;

  /// No description provided for @agileSeriesScope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get agileSeriesScope;

  /// No description provided for @agileSeriesCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get agileSeriesCompleted;

  /// No description provided for @agileSeriesCommitted.
  ///
  /// In en, this message translates to:
  /// **'Committed'**
  String get agileSeriesCommitted;

  /// No description provided for @agileSeriesScopeChange.
  ///
  /// In en, this message translates to:
  /// **'Scope change'**
  String get agileSeriesScopeChange;

  /// No description provided for @agileSeriesAverage.
  ///
  /// In en, this message translates to:
  /// **'Average {value}'**
  String agileSeriesAverage(String value);

  /// No description provided for @agileSeriesCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get agileSeriesCreated;

  /// No description provided for @agileSeriesResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get agileSeriesResolved;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} by days to done'**
  String agileSeriesItemsByDays(String items, String itemsCap);

  /// No description provided for @agileSeriesAboveP85.
  ///
  /// In en, this message translates to:
  /// **'Slower than p85'**
  String get agileSeriesAboveP85;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{items}'**
  String agileStatItems(String items, String itemsCap);

  /// No description provided for @agileNoStatus.
  ///
  /// In en, this message translates to:
  /// **'No status'**
  String get agileNoStatus;

  /// No description provided for @agileDays.
  ///
  /// In en, this message translates to:
  /// **'{days} d'**
  String agileDays(String days);

  /// No description provided for @agileScopeChanges.
  ///
  /// In en, this message translates to:
  /// **'Scope changes: +{added} / −{removed} {unit}'**
  String agileScopeChanges(String added, String removed, String unit);

  /// No description provided for @agileBurndownSummary.
  ///
  /// In en, this message translates to:
  /// **'Burndown chart: {remaining} of {committed} {unit} remaining.'**
  String agileBurndownSummary(String remaining, String committed, String unit);

  /// No description provided for @agileBurnupSummary.
  ///
  /// In en, this message translates to:
  /// **'Burnup chart: {completed} of {scope} {unit} completed.'**
  String agileBurnupSummary(String completed, String scope, String unit);

  /// No description provided for @agileVelocitySummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Velocity chart: 1 sprint} other{Velocity chart: {count} sprints}}, average {average} {unit} completed.'**
  String agileVelocitySummary(int count, String average, String unit);

  /// No description provided for @agileFlowSummary.
  ///
  /// In en, this message translates to:
  /// **'Cumulative flow chart. Now: {counts}.'**
  String agileFlowSummary(String counts);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{kind} of {count} {items}: median {p50}, 85th percentile {p85}, 95th percentile {p95}.'**
  String agileCycleSummary(
    String kind,
    int count,
    String p50,
    String p85,
    String p95,
    String items,
    String itemsCap,
  );

  /// No description provided for @agileCreatedResolvedSummary.
  ///
  /// In en, this message translates to:
  /// **'Created vs resolved: {created} created, {resolved} resolved.'**
  String agileCreatedResolvedSummary(int created, int resolved);

  /// No description provided for @errStaleVersion.
  ///
  /// In en, this message translates to:
  /// **'Someone else changed this — reloaded'**
  String get errStaleVersion;

  /// No description provided for @errFileLocked.
  ///
  /// In en, this message translates to:
  /// **'This file is checked out by someone else'**
  String get errFileLocked;

  /// No description provided for @errFeatureDisabled.
  ///
  /// In en, this message translates to:
  /// **'This feature is turned off for your organization'**
  String get errFeatureDisabled;

  /// No description provided for @errApprovalLocked.
  ///
  /// In en, this message translates to:
  /// **'{columns} is locked while its approval is pending'**
  String errApprovalLocked(String columns);

  /// No description provided for @errApprovalNotApprover.
  ///
  /// In en, this message translates to:
  /// **'You are not an approver for this step'**
  String get errApprovalNotApprover;

  /// No description provided for @errApprovalSelfApproval.
  ///
  /// In en, this message translates to:
  /// **'You can\'t approve your own request'**
  String get errApprovalSelfApproval;

  /// No description provided for @errApprovalForbidden.
  ///
  /// In en, this message translates to:
  /// **'Only the requester or an owner can do that'**
  String get errApprovalForbidden;

  /// No description provided for @errApprovalInvalidState.
  ///
  /// In en, this message translates to:
  /// **'This approval has already moved on — refresh to see where it is'**
  String get errApprovalInvalidState;

  /// No description provided for @errApprovalNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'This approval column has no steps yet'**
  String get errApprovalNotConfigured;

  /// No description provided for @errApprovalNoApprovers.
  ///
  /// In en, this message translates to:
  /// **'Nobody can approve this step yet'**
  String get errApprovalNoApprovers;

  /// No description provided for @errApprovalCommentRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a comment to continue'**
  String get errApprovalCommentRequired;

  /// No description provided for @errWorkflowTransition.
  ///
  /// In en, this message translates to:
  /// **'The workflow doesn\'t allow moving from {from} to {to}'**
  String errWorkflowTransition(String from, String to);

  /// No description provided for @errWorkflowConditionFailed.
  ///
  /// In en, this message translates to:
  /// **'This status change doesn\'t meet the workflow\'s conditions'**
  String get errWorkflowConditionFailed;

  /// No description provided for @errRequiredColumns.
  ///
  /// In en, this message translates to:
  /// **'Fill in {columns} first.'**
  String errRequiredColumns(String columns);

  /// No description provided for @errAccountReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Your account role can only view'**
  String get errAccountReadOnly;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You can only view this {board}'**
  String errBoardViewer(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only owners can edit this {board} right now'**
  String errBoardViewOnly(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only owners can change columns, {groups} and views here'**
  String errBoardStructureLocked(String groups, String groupsCap);

  /// No description provided for @errBoardAssignedRowsOnly.
  ///
  /// In en, this message translates to:
  /// **'You can only edit rows assigned to you or your team'**
  String get errBoardAssignedRowsOnly;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only {board} owners can do that'**
  String errBoardOwnerRequired(String board, String boardCap);

  /// No description provided for @errColumnEditRestricted.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to edit this column'**
  String get errColumnEditRestricted;

  /// No description provided for @errColumnViewRestricted.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to see this column'**
  String get errColumnViewRestricted;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This {workspace} is closed to non-members'**
  String errWorkspaceClosed(String workspace, String workspaceCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only {workspace} owners can do that'**
  String errWorkspaceOwnerRequired(String workspace, String workspaceCap);

  /// No description provided for @errTeamManagerRequired.
  ///
  /// In en, this message translates to:
  /// **'Only team owners can do that'**
  String get errTeamManagerRequired;

  /// No description provided for @errAdminRequired.
  ///
  /// In en, this message translates to:
  /// **'Only admins can do that'**
  String get errAdminRequired;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The automation\'s owner can no longer edit this {board}'**
  String errAutomationCreatorLostAccess(String board, String boardCap);

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests — try again in a moment'**
  String get errRateLimited;

  /// No description provided for @errWorkflowOnlyAssignees.
  ///
  /// In en, this message translates to:
  /// **'Only the assignees can make this change.'**
  String get errWorkflowOnlyAssignees;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only {board} owners can make this change.'**
  String errWorkflowOnlyOwners(String board, String boardCap);

  /// No description provided for @errWorkflowBlocked.
  ///
  /// In en, this message translates to:
  /// **'This is blocked by unfinished work.'**
  String get errWorkflowBlocked;

  /// No description provided for @errWorkflowApprovalRequired.
  ///
  /// In en, this message translates to:
  /// **'{columns} must be approved first.'**
  String errWorkflowApprovalRequired(String columns);

  /// No description provided for @errUnknownColumn.
  ///
  /// In en, this message translates to:
  /// **'a column'**
  String get errUnknownColumn;

  /// No description provided for @errNoStatus.
  ///
  /// In en, this message translates to:
  /// **'no status'**
  String get errNoStatus;

  /// No description provided for @presenceViewingNow.
  ///
  /// In en, this message translates to:
  /// **'Viewing now: {names}'**
  String presenceViewingNow(String names);

  /// No description provided for @workflowPickerHint.
  ///
  /// In en, this message translates to:
  /// **'Only the moves this workflow allows are shown'**
  String get workflowPickerHint;

  /// No description provided for @workflowPickerNoMoves.
  ///
  /// In en, this message translates to:
  /// **'The workflow allows no other status from here'**
  String get workflowPickerNoMoves;

  /// No description provided for @autoMissingColumn.
  ///
  /// In en, this message translates to:
  /// **'a deleted column'**
  String get autoMissingColumn;

  /// No description provided for @autoMissingLabel.
  ///
  /// In en, this message translates to:
  /// **'a deleted label'**
  String get autoMissingLabel;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'a deleted {group}'**
  String autoMissingGroup(String group, String groupCap);

  /// No description provided for @autoValueEmpty.
  ///
  /// In en, this message translates to:
  /// **'empty'**
  String get autoValueEmpty;

  /// No description provided for @autoValueChecked.
  ///
  /// In en, this message translates to:
  /// **'checked'**
  String get autoValueChecked;

  /// No description provided for @autoValueSet.
  ///
  /// In en, this message translates to:
  /// **'a value'**
  String get autoValueSet;

  /// No description provided for @autoAnd.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get autoAnd;

  /// No description provided for @autoTrigItemCreated.
  ///
  /// In en, this message translates to:
  /// **'When a new {item} is created'**
  String autoTrigItemCreated(String item);

  /// No description provided for @autoTrigColumnChanged.
  ///
  /// In en, this message translates to:
  /// **'When {column} changes'**
  String autoTrigColumnChanged(String column);

  /// No description provided for @autoTrigColumnCleared.
  ///
  /// In en, this message translates to:
  /// **'When {column} is cleared'**
  String autoTrigColumnCleared(String column);

  /// No description provided for @autoTrigColumnChangedTo.
  ///
  /// In en, this message translates to:
  /// **'When {column} changes to {value}'**
  String autoTrigColumnChangedTo(String column, String value);

  /// No description provided for @autoTrigStatusFromTo.
  ///
  /// In en, this message translates to:
  /// **'When {column} changes from {from} to {to}'**
  String autoTrigStatusFromTo(String column, String from, String to);

  /// No description provided for @autoTrigStatusFrom.
  ///
  /// In en, this message translates to:
  /// **'When {column} changes from {from}'**
  String autoTrigStatusFrom(String column, String from);

  /// No description provided for @autoTrigMovedAnyGroup.
  ///
  /// In en, this message translates to:
  /// **'When the {item} moves to another {group}'**
  String autoTrigMovedAnyGroup(String item, String group);

  /// No description provided for @autoTrigMovedToGroup.
  ///
  /// In en, this message translates to:
  /// **'When the {item} moves to {group}'**
  String autoTrigMovedToGroup(String item, String group);

  /// No description provided for @autoTrigPersonAssigned.
  ///
  /// In en, this message translates to:
  /// **'When someone is assigned in {column}'**
  String autoTrigPersonAssigned(String column);

  /// No description provided for @autoTrigUserAssigned.
  ///
  /// In en, this message translates to:
  /// **'When {user} is assigned in {column}'**
  String autoTrigUserAssigned(String user, String column);

  /// No description provided for @autoTrigUpdatePosted.
  ///
  /// In en, this message translates to:
  /// **'When a new {update} is posted'**
  String autoTrigUpdatePosted(String update);

  /// No description provided for @autoTrigDateArrives.
  ///
  /// In en, this message translates to:
  /// **'When {column} arrives'**
  String autoTrigDateArrives(String column);

  /// No description provided for @autoTrigDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}} before {column}'**
  String autoTrigDaysBefore(int count, String column);

  /// No description provided for @autoTrigDaysAfter.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}} after {column}'**
  String autoTrigDaysAfter(int count, String column);

  /// No description provided for @autoAtTime.
  ///
  /// In en, this message translates to:
  /// **'{sentence} at {time}'**
  String autoAtTime(String sentence, String time);

  /// No description provided for @autoTrigEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Every day at {time}'**
  String autoTrigEveryDay(String time);

  /// No description provided for @autoTrigEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week on {days} at {time}'**
  String autoTrigEveryWeek(String days, String time);

  /// No description provided for @autoTrigEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month on day {day} at {time}'**
  String autoTrigEveryMonth(String day, String time);

  /// No description provided for @autoTrigItemArchived.
  ///
  /// In en, this message translates to:
  /// **'When the {item} is archived'**
  String autoTrigItemArchived(String item);

  /// No description provided for @autoTrigFileVersion.
  ///
  /// In en, this message translates to:
  /// **'When a new file version is uploaded'**
  String get autoTrigFileVersion;

  /// No description provided for @autoTrigFileVersionIn.
  ///
  /// In en, this message translates to:
  /// **'When a new file version is uploaded in {column}'**
  String autoTrigFileVersionIn(String column);

  /// No description provided for @autoTrigApproved.
  ///
  /// In en, this message translates to:
  /// **'When {column} is approved'**
  String autoTrigApproved(String column);

  /// No description provided for @autoTrigRejected.
  ///
  /// In en, this message translates to:
  /// **'When {column} is rejected'**
  String autoTrigRejected(String column);

  /// No description provided for @autoTrigAnyStep.
  ///
  /// In en, this message translates to:
  /// **'When {column} reaches any step'**
  String autoTrigAnyStep(String column);

  /// No description provided for @autoTrigStep.
  ///
  /// In en, this message translates to:
  /// **'When {column} reaches step {step}'**
  String autoTrigStep(String column, int step);

  /// No description provided for @autoActNotify.
  ///
  /// In en, this message translates to:
  /// **'notify {recipients}'**
  String autoActNotify(String recipients);

  /// No description provided for @autoActSetToday.
  ///
  /// In en, this message translates to:
  /// **'set {column} to today'**
  String autoActSetToday(String column);

  /// No description provided for @autoActSetTodayPlus.
  ///
  /// In en, this message translates to:
  /// **'set {column} to today + {count, plural, =1{1 day} other{{count} days}}'**
  String autoActSetTodayPlus(String column, int count);

  /// No description provided for @autoActSetTodayMinus.
  ///
  /// In en, this message translates to:
  /// **'set {column} to today − {count, plural, =1{1 day} other{{count} days}}'**
  String autoActSetTodayMinus(String column, int count);

  /// No description provided for @autoActAssignTriggerUser.
  ///
  /// In en, this message translates to:
  /// **'assign the person who triggered it in {column}'**
  String autoActAssignTriggerUser(String column);

  /// No description provided for @autoActAssignCreator.
  ///
  /// In en, this message translates to:
  /// **'assign the {item}\'s creator in {column}'**
  String autoActAssignCreator(String item, String column);

  /// No description provided for @autoActSetColumn.
  ///
  /// In en, this message translates to:
  /// **'set {column} to {value}'**
  String autoActSetColumn(String column, String value);

  /// No description provided for @autoActClear.
  ///
  /// In en, this message translates to:
  /// **'clear {column}'**
  String autoActClear(String column);

  /// No description provided for @autoActMoveToGroup.
  ///
  /// In en, this message translates to:
  /// **'move the {item} to {group}'**
  String autoActMoveToGroup(String item, String group);

  /// No description provided for @autoActMoveToBoard.
  ///
  /// In en, this message translates to:
  /// **'move the {item} to {board}'**
  String autoActMoveToBoard(String item, String board);

  /// No description provided for @autoAnotherBoard.
  ///
  /// In en, this message translates to:
  /// **'another {board}'**
  String autoAnotherBoard(String board);

  /// No description provided for @autoActDuplicate.
  ///
  /// In en, this message translates to:
  /// **'duplicate the {item}'**
  String autoActDuplicate(String item);

  /// No description provided for @autoActCreateItem.
  ///
  /// In en, this message translates to:
  /// **'create a new {item} in {group}'**
  String autoActCreateItem(String item, String group);

  /// No description provided for @autoActCreateSubitem.
  ///
  /// In en, this message translates to:
  /// **'create a new {subitem}'**
  String autoActCreateSubitem(String subitem);

  /// No description provided for @autoActArchive.
  ///
  /// In en, this message translates to:
  /// **'archive the {item}'**
  String autoActArchive(String item);

  /// No description provided for @autoActDelete.
  ///
  /// In en, this message translates to:
  /// **'delete the {item}'**
  String autoActDelete(String item);

  /// No description provided for @autoActPostUpdate.
  ///
  /// In en, this message translates to:
  /// **'post a new {update}'**
  String autoActPostUpdate(String update);

  /// No description provided for @autoActSubmitApproval.
  ///
  /// In en, this message translates to:
  /// **'submit {column} for approval'**
  String autoActSubmitApproval(String column);

  /// No description provided for @autoRecipientColumn.
  ///
  /// In en, this message translates to:
  /// **'the people in {column}'**
  String autoRecipientColumn(String column);

  /// No description provided for @autoRecipientCreator.
  ///
  /// In en, this message translates to:
  /// **'the {item}\'s creator'**
  String autoRecipientCreator(String item);

  /// No description provided for @autoRecipientTriggerUser.
  ///
  /// In en, this message translates to:
  /// **'the person who triggered it'**
  String get autoRecipientTriggerUser;

  /// No description provided for @autoRecipientNobody.
  ///
  /// In en, this message translates to:
  /// **'nobody yet'**
  String get autoRecipientNobody;

  /// No description provided for @autoRuleSentence.
  ///
  /// In en, this message translates to:
  /// **'{when}, {then}'**
  String autoRuleSentence(String when, String then);

  /// No description provided for @autoRuleSentenceIf.
  ///
  /// In en, this message translates to:
  /// **'{when}, if {count, plural, =1{1 condition matches} other{{count} conditions match}}, {then}'**
  String autoRuleSentenceIf(String when, int count, String then);

  /// No description provided for @autoErrPickColumn.
  ///
  /// In en, this message translates to:
  /// **'Choose a column of the right type'**
  String get autoErrPickColumn;

  /// No description provided for @autoErrColumnGone.
  ///
  /// In en, this message translates to:
  /// **'This column no longer exists'**
  String get autoErrColumnGone;

  /// No description provided for @autoErrLabelGone.
  ///
  /// In en, this message translates to:
  /// **'This label no longer exists'**
  String get autoErrLabelGone;

  /// No description provided for @autoErrPickGroup.
  ///
  /// In en, this message translates to:
  /// **'Choose a {group}'**
  String autoErrPickGroup(String group);

  /// No description provided for @autoErrGroupGone.
  ///
  /// In en, this message translates to:
  /// **'This {group} no longer exists'**
  String autoErrGroupGone(String group);

  /// No description provided for @autoErrText.
  ///
  /// In en, this message translates to:
  /// **'Write something here'**
  String get autoErrText;

  /// No description provided for @autoErrTooLong.
  ///
  /// In en, this message translates to:
  /// **'This is too long'**
  String get autoErrTooLong;

  /// No description provided for @autoErrReadOnlyColumn.
  ///
  /// In en, this message translates to:
  /// **'An automation can\'t change this column'**
  String get autoErrReadOnlyColumn;

  /// No description provided for @autoErrOffset.
  ///
  /// In en, this message translates to:
  /// **'Use a number of days between −365 and 365'**
  String get autoErrOffset;

  /// No description provided for @autoErrTime.
  ///
  /// In en, this message translates to:
  /// **'Use a time like 09:00'**
  String get autoErrTime;

  /// No description provided for @autoErrValue.
  ///
  /// In en, this message translates to:
  /// **'Choose a value'**
  String get autoErrValue;

  /// No description provided for @autoErrWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one weekday'**
  String get autoErrWeekdays;

  /// No description provided for @autoErrDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'Pick a day between 1 and 31'**
  String get autoErrDayOfMonth;

  /// No description provided for @autoErrStep.
  ///
  /// In en, this message translates to:
  /// **'This approval has no such step'**
  String get autoErrStep;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Scheduled rules without an {item} can\'t have conditions'**
  String autoErrNoConditions(String item, String itemCap);

  /// No description provided for @autoErrTooMany.
  ///
  /// In en, this message translates to:
  /// **'You can add at most {count}'**
  String autoErrTooMany(int count);

  /// No description provided for @autoErrNoActions.
  ///
  /// In en, this message translates to:
  /// **'Add at least one action'**
  String get autoErrNoActions;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Nothing can follow the previous action — the {item} has left the {board}'**
  String autoErrAfterTerminal(String item, String board, String boardCap);

  /// No description provided for @autoErrNeedsItem.
  ///
  /// In en, this message translates to:
  /// **'Add a “create {item}” action before this one'**
  String autoErrNeedsItem(String item);

  /// No description provided for @autoErrArchived.
  ///
  /// In en, this message translates to:
  /// **'This can\'t act on an archived {item}'**
  String autoErrArchived(String item);

  /// No description provided for @autoErrNoTriggerUser.
  ///
  /// In en, this message translates to:
  /// **'Scheduled rules have no “person who triggered”'**
  String get autoErrNoTriggerUser;

  /// No description provided for @autoErrNoItemYet.
  ///
  /// In en, this message translates to:
  /// **'There\'s no {item} to take recipients from yet'**
  String autoErrNoItemYet(String item);

  /// No description provided for @autoErrRecipients.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one recipient'**
  String get autoErrRecipients;

  /// No description provided for @autoErrSubitemMove.
  ///
  /// In en, this message translates to:
  /// **'{subitems} move with their parent'**
  String autoErrSubitemMove(String subitems);

  /// No description provided for @autoErrPickBoard.
  ///
  /// In en, this message translates to:
  /// **'Choose a {board}'**
  String autoErrPickBoard(String board);

  /// No description provided for @autoErrSameBoard.
  ///
  /// In en, this message translates to:
  /// **'The {item} is already on this {board}'**
  String autoErrSameBoard(String item, String board);

  /// No description provided for @autoErrNestedSubitems.
  ///
  /// In en, this message translates to:
  /// **'{subitems} can\'t be nested'**
  String autoErrNestedSubitems(String subitems);

  /// No description provided for @recipeStatusChangeNotify.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, notify {people}'**
  String recipeStatusChangeNotify(String status, String label, String people);

  /// No description provided for @recipeStatusChangeMoveGroup.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, move the {item} to {group}'**
  String recipeStatusChangeMoveGroup(
    String status,
    String label,
    String item,
    String group,
  );

  /// No description provided for @recipeStatusChangeNotifyAndMove.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, notify {people} and move the {item} to {group}'**
  String recipeStatusChangeNotifyAndMove(
    String status,
    String label,
    String people,
    String item,
    String group,
  );

  /// No description provided for @recipeStatusChangeArchive.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, archive the {item}'**
  String recipeStatusChangeArchive(String status, String label, String item);

  /// No description provided for @recipeStatusChangeMoveBoard.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, move the {item} to {target}'**
  String recipeStatusChangeMoveBoard(
    String status,
    String label,
    String item,
    String target,
  );

  /// No description provided for @recipeStatusFromToNotify.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes from {from} to {to}, notify {people}'**
  String recipeStatusFromToNotify(
    String status,
    String from,
    String to,
    String people,
  );

  /// No description provided for @recipeStatusChangeCreateItem.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, create a new {item} in {group}'**
  String recipeStatusChangeCreateItem(
    String status,
    String label,
    String item,
    String group,
  );

  /// No description provided for @recipeStatusChangeDuplicate.
  ///
  /// In en, this message translates to:
  /// **'When {status} changes to {label}, duplicate the {item}'**
  String recipeStatusChangeDuplicate(String status, String label, String item);

  /// No description provided for @recipeItemCreatedAssignCreator.
  ///
  /// In en, this message translates to:
  /// **'When a new {item} is created, assign its creator in {peopleColumn}'**
  String recipeItemCreatedAssignCreator(String item, String peopleColumn);

  /// No description provided for @recipeItemCreatedNotify.
  ///
  /// In en, this message translates to:
  /// **'When a new {item} is created, notify {people}'**
  String recipeItemCreatedNotify(String item, String people);

  /// No description provided for @recipeItemCreatedSetStatus.
  ///
  /// In en, this message translates to:
  /// **'When a new {item} is created, set {status} to {label}'**
  String recipeItemCreatedSetStatus(String item, String status, String label);

  /// No description provided for @recipeItemCreatedSetDate.
  ///
  /// In en, this message translates to:
  /// **'When a new {item} is created, set {date} to today plus {days} days'**
  String recipeItemCreatedSetDate(String item, String date, String days);

  /// No description provided for @recipePersonAssignedNotify.
  ///
  /// In en, this message translates to:
  /// **'When someone is assigned in {peopleColumn}, notify them'**
  String recipePersonAssignedNotify(String peopleColumn);

  /// No description provided for @recipeDateArrivesNotify.
  ///
  /// In en, this message translates to:
  /// **'When {date} arrives, notify {peopleColumn}'**
  String recipeDateArrivesNotify(String date, String peopleColumn);

  /// No description provided for @recipeDateBeforeNotify.
  ///
  /// In en, this message translates to:
  /// **'{days} days before {date} at {time}, notify {peopleColumn}'**
  String recipeDateBeforeNotify(
    String days,
    String date,
    String time,
    String peopleColumn,
  );

  /// No description provided for @recipeDatePassedNotDoneNotify.
  ///
  /// In en, this message translates to:
  /// **'When {date} has passed and {status} is not {label}, notify {peopleColumn}'**
  String recipeDatePassedNotDoneNotify(
    String date,
    String status,
    String label,
    String peopleColumn,
  );

  /// No description provided for @recipeDateArrivesSetStatus.
  ///
  /// In en, this message translates to:
  /// **'When {date} arrives, set {status} to {label}'**
  String recipeDateArrivesSetStatus(String date, String status, String label);

  /// No description provided for @recipeRecurringCreateItem.
  ///
  /// In en, this message translates to:
  /// **'Every {frequency} at {time}, create a new {item} in {group} named {name}'**
  String recipeRecurringCreateItem(
    String frequency,
    String time,
    String item,
    String group,
    String name,
  );

  /// No description provided for @recipeMovedToGroupSetStatus.
  ///
  /// In en, this message translates to:
  /// **'When the {item} moves to {group}, set {status} to {label}'**
  String recipeMovedToGroupSetStatus(
    String item,
    String group,
    String status,
    String label,
  );

  /// No description provided for @recipeMovedToGroupNotify.
  ///
  /// In en, this message translates to:
  /// **'When the {item} moves to {group}, notify {people}'**
  String recipeMovedToGroupNotify(String item, String group, String people);

  /// No description provided for @recipeSubitemCreatedNotify.
  ///
  /// In en, this message translates to:
  /// **'When a new {subitem} is created, notify {people}'**
  String recipeSubitemCreatedNotify(String subitem, String people);

  /// No description provided for @recipeUpdatePostedNotify.
  ///
  /// In en, this message translates to:
  /// **'When a new {update} is posted, notify {peopleColumn}'**
  String recipeUpdatePostedNotify(String update, String peopleColumn);

  /// No description provided for @recipeColumnChangeNotify.
  ///
  /// In en, this message translates to:
  /// **'When {column} changes, notify {people}'**
  String recipeColumnChangeNotify(String column, String people);

  /// No description provided for @recipeCheckboxCheckedSetStatus.
  ///
  /// In en, this message translates to:
  /// **'When {checkbox} is checked, set {status} to {label}'**
  String recipeCheckboxCheckedSetStatus(
    String checkbox,
    String status,
    String label,
  );

  /// No description provided for @recipeItemArchivedNotify.
  ///
  /// In en, this message translates to:
  /// **'When the {item} is archived, notify {people}'**
  String recipeItemArchivedNotify(String item, String people);

  /// No description provided for @autoPickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to choose from yet'**
  String get autoPickerEmpty;

  /// No description provided for @autoPickColumn.
  ///
  /// In en, this message translates to:
  /// **'Choose a column'**
  String get autoPickColumn;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This {board} has no column of the right type yet'**
  String autoPickColumnNone(String board, String boardCap);

  /// No description provided for @autoPickLabel.
  ///
  /// In en, this message translates to:
  /// **'Choose a label'**
  String get autoPickLabel;

  /// No description provided for @autoPickLabelFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose the status column first'**
  String get autoPickLabelFirst;

  /// No description provided for @autoPickGroup.
  ///
  /// In en, this message translates to:
  /// **'Choose a {group}'**
  String autoPickGroup(String group);

  /// No description provided for @autoPickPeople.
  ///
  /// In en, this message translates to:
  /// **'Choose people'**
  String get autoPickPeople;

  /// No description provided for @autoPickTeams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get autoPickTeams;

  /// No description provided for @autoPickTeamHint.
  ///
  /// In en, this message translates to:
  /// **'Adds everyone on the team'**
  String get autoPickTeamHint;

  /// No description provided for @autoTeamLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the team'**
  String get autoTeamLoadFailed;

  /// No description provided for @autoErrRange.
  ///
  /// In en, this message translates to:
  /// **'Use a whole number from {min} to {max}'**
  String autoErrRange(int min, int max);

  /// No description provided for @autoPickWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Choose weekdays'**
  String get autoPickWeekdays;

  /// No description provided for @autoPickFrequency.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get autoPickFrequency;

  /// No description provided for @autoFreqDaily.
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get autoFreqDaily;

  /// No description provided for @autoFreqWeekly.
  ///
  /// In en, this message translates to:
  /// **'week'**
  String get autoFreqWeekly;

  /// No description provided for @autoFreqMonthly.
  ///
  /// In en, this message translates to:
  /// **'month'**
  String get autoFreqMonthly;

  /// No description provided for @autoPickBoard.
  ///
  /// In en, this message translates to:
  /// **'Choose a {board}'**
  String autoPickBoard(String board);

  /// No description provided for @autoCatStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get autoCatStatus;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String autoCatItems(String items, String itemsCap);

  /// No description provided for @autoCatDates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get autoCatDates;

  /// No description provided for @autoCatRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get autoCatRecurring;

  /// No description provided for @autoCatNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get autoCatNotifications;

  /// No description provided for @autoCatAssignments.
  ///
  /// In en, this message translates to:
  /// **'Assignments'**
  String get autoCatAssignments;

  /// No description provided for @autoCatAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get autoCatAll;

  /// No description provided for @recipeFieldMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get recipeFieldMessage;

  /// No description provided for @recipeFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get recipeFieldName;

  /// No description provided for @recipeFieldTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get recipeFieldTime;

  /// No description provided for @recipeFieldWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Weekdays'**
  String get recipeFieldWeekdays;

  /// No description provided for @recipeFieldDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'Day of the month'**
  String get recipeFieldDayOfMonth;

  /// No description provided for @recipeFieldDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get recipeFieldDays;

  /// No description provided for @recipeOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get recipeOptions;

  /// No description provided for @recipeDefaultHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the default'**
  String get recipeDefaultHint;

  /// No description provided for @recipeUse.
  ///
  /// In en, this message translates to:
  /// **'Use this recipe'**
  String get recipeUse;

  /// No description provided for @recipeCreate.
  ///
  /// In en, this message translates to:
  /// **'Create automation'**
  String get recipeCreate;

  /// No description provided for @recipeFillBlanks.
  ///
  /// In en, this message translates to:
  /// **'Tap each blank to fill it in'**
  String get recipeFillBlanks;

  /// No description provided for @recipeSearch.
  ///
  /// In en, this message translates to:
  /// **'Search recipes'**
  String get recipeSearch;

  /// No description provided for @autoBlankColumn.
  ///
  /// In en, this message translates to:
  /// **'column'**
  String get autoBlankColumn;

  /// No description provided for @autoBlankLabel.
  ///
  /// In en, this message translates to:
  /// **'something'**
  String get autoBlankLabel;

  /// No description provided for @autoBlankSomeone.
  ///
  /// In en, this message translates to:
  /// **'someone'**
  String get autoBlankSomeone;

  /// No description provided for @autoBlankStatus.
  ///
  /// In en, this message translates to:
  /// **'status'**
  String get autoBlankStatus;

  /// No description provided for @autoBlankPerson.
  ///
  /// In en, this message translates to:
  /// **'person'**
  String get autoBlankPerson;

  /// No description provided for @autoBlankDate.
  ///
  /// In en, this message translates to:
  /// **'date'**
  String get autoBlankDate;

  /// No description provided for @autoBlankCheckbox.
  ///
  /// In en, this message translates to:
  /// **'checkbox'**
  String get autoBlankCheckbox;

  /// No description provided for @autoFixFields.
  ///
  /// In en, this message translates to:
  /// **'Fix the highlighted fields to continue'**
  String get autoFixFields;

  /// No description provided for @autoWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get autoWhen;

  /// No description provided for @autoIf.
  ///
  /// In en, this message translates to:
  /// **'If'**
  String get autoIf;

  /// No description provided for @autoThen.
  ///
  /// In en, this message translates to:
  /// **'Then'**
  String get autoThen;

  /// No description provided for @autoAnyColumn.
  ///
  /// In en, this message translates to:
  /// **'any column'**
  String get autoAnyColumn;

  /// No description provided for @autoAnyLabel.
  ///
  /// In en, this message translates to:
  /// **'anything'**
  String get autoAnyLabel;

  /// No description provided for @autoChangesTo.
  ///
  /// In en, this message translates to:
  /// **'Changes to'**
  String get autoChangesTo;

  /// No description provided for @autoAnyChange.
  ///
  /// In en, this message translates to:
  /// **'any change'**
  String get autoAnyChange;

  /// No description provided for @autoIsCleared.
  ///
  /// In en, this message translates to:
  /// **'is cleared'**
  String get autoIsCleared;

  /// No description provided for @autoSpecificValue.
  ///
  /// In en, this message translates to:
  /// **'a specific value…'**
  String get autoSpecificValue;

  /// No description provided for @autoWhenExactly.
  ///
  /// In en, this message translates to:
  /// **'When exactly'**
  String get autoWhenExactly;

  /// No description provided for @autoCustomDays.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get autoCustomDays;

  /// No description provided for @autoCustomDaysHint.
  ///
  /// In en, this message translates to:
  /// **'Days (negative = before)'**
  String get autoCustomDaysHint;

  /// No description provided for @autoTimeFromCell.
  ///
  /// In en, this message translates to:
  /// **'the date\'s own time, else 09:00'**
  String get autoTimeFromCell;

  /// No description provided for @autoTimePick.
  ///
  /// In en, this message translates to:
  /// **'Choose a time…'**
  String get autoTimePick;

  /// No description provided for @autoPickStep.
  ///
  /// In en, this message translates to:
  /// **'Step'**
  String get autoPickStep;

  /// No description provided for @autoAnyStep.
  ///
  /// In en, this message translates to:
  /// **'any step'**
  String get autoAnyStep;

  /// No description provided for @autoStepN.
  ///
  /// In en, this message translates to:
  /// **'step {n}'**
  String autoStepN(int n);

  /// No description provided for @autoFieldColumn.
  ///
  /// In en, this message translates to:
  /// **'Column'**
  String get autoFieldColumn;

  /// No description provided for @autoFieldStatusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status column'**
  String get autoFieldStatusColumn;

  /// No description provided for @autoFieldFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get autoFieldFrom;

  /// No description provided for @autoFieldTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get autoFieldTo;

  /// No description provided for @autoAnyGroup.
  ///
  /// In en, this message translates to:
  /// **'any {group}'**
  String autoAnyGroup(String group);

  /// No description provided for @autoFieldPeopleColumn.
  ///
  /// In en, this message translates to:
  /// **'People column'**
  String get autoFieldPeopleColumn;

  /// No description provided for @autoFieldPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get autoFieldPerson;

  /// No description provided for @autoAnyone.
  ///
  /// In en, this message translates to:
  /// **'anyone'**
  String get autoAnyone;

  /// No description provided for @autoFieldDateColumn.
  ///
  /// In en, this message translates to:
  /// **'Date column'**
  String get autoFieldDateColumn;

  /// No description provided for @autoFieldFilesColumn.
  ///
  /// In en, this message translates to:
  /// **'Files column'**
  String get autoFieldFilesColumn;

  /// No description provided for @autoFieldApprovalColumn.
  ///
  /// In en, this message translates to:
  /// **'Approval column'**
  String get autoFieldApprovalColumn;

  /// No description provided for @autoDefaultMessage.
  ///
  /// In en, this message translates to:
  /// **'“{token}” needs your attention'**
  String autoDefaultMessage(String token);

  /// No description provided for @autoDefaultItemName.
  ///
  /// In en, this message translates to:
  /// **'Follow up: {token}'**
  String autoDefaultItemName(String token);

  /// No description provided for @autoFieldValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get autoFieldValue;

  /// No description provided for @autoValueToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get autoValueToday;

  /// No description provided for @autoValueTodayPlus.
  ///
  /// In en, this message translates to:
  /// **'today plus some days…'**
  String get autoValueTodayPlus;

  /// No description provided for @autoValueFixed.
  ///
  /// In en, this message translates to:
  /// **'a specific date…'**
  String get autoValueFixed;

  /// No description provided for @autoValuePeople.
  ///
  /// In en, this message translates to:
  /// **'specific people…'**
  String get autoValuePeople;

  /// No description provided for @autoValueTodayOffset.
  ///
  /// In en, this message translates to:
  /// **'today {offset} days'**
  String autoValueTodayOffset(String offset);

  /// No description provided for @autoTemplateHint.
  ///
  /// In en, this message translates to:
  /// **'You can use {tokens}'**
  String autoTemplateHint(String tokens);

  /// No description provided for @autoFieldRecipients.
  ///
  /// In en, this message translates to:
  /// **'Recipients'**
  String get autoFieldRecipients;

  /// No description provided for @autoAddPeopleMode.
  ///
  /// In en, this message translates to:
  /// **'Add to the people already there'**
  String get autoAddPeopleMode;

  /// No description provided for @autoFieldBody.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get autoFieldBody;

  /// No description provided for @autoTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get autoTimezone;

  /// No description provided for @autoName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get autoName;

  /// No description provided for @autoNameHint.
  ///
  /// In en, this message translates to:
  /// **'Optional — defaults to the sentence'**
  String get autoNameHint;

  /// No description provided for @autoNoConditions.
  ///
  /// In en, this message translates to:
  /// **'No conditions — runs every time'**
  String get autoNoConditions;

  /// No description provided for @autoAddCondition.
  ///
  /// In en, this message translates to:
  /// **'Add condition'**
  String get autoAddCondition;

  /// No description provided for @autoAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add action'**
  String get autoAddAction;

  /// No description provided for @autoEnabled.
  ///
  /// In en, this message translates to:
  /// **'Turned on'**
  String get autoEnabled;

  /// No description provided for @autoTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get autoTest;

  /// No description provided for @autoPickTrigStatus.
  ///
  /// In en, this message translates to:
  /// **'When a status changes'**
  String get autoPickTrigStatus;

  /// No description provided for @autoPickTrigColumn.
  ///
  /// In en, this message translates to:
  /// **'When a column changes'**
  String get autoPickTrigColumn;

  /// No description provided for @autoPickTrigPerson.
  ///
  /// In en, this message translates to:
  /// **'When someone is assigned'**
  String get autoPickTrigPerson;

  /// No description provided for @autoPickTrigDate.
  ///
  /// In en, this message translates to:
  /// **'When a date arrives'**
  String get autoPickTrigDate;

  /// No description provided for @autoPickTrigSchedule.
  ///
  /// In en, this message translates to:
  /// **'On a schedule'**
  String get autoPickTrigSchedule;

  /// No description provided for @autoPickTrigApproved.
  ///
  /// In en, this message translates to:
  /// **'When an approval is approved'**
  String get autoPickTrigApproved;

  /// No description provided for @autoPickTrigRejected.
  ///
  /// In en, this message translates to:
  /// **'When an approval is rejected'**
  String get autoPickTrigRejected;

  /// No description provided for @autoPickTrigStep.
  ///
  /// In en, this message translates to:
  /// **'When an approval step starts'**
  String get autoPickTrigStep;

  /// No description provided for @autoPickActNotify.
  ///
  /// In en, this message translates to:
  /// **'Notify'**
  String get autoPickActNotify;

  /// No description provided for @autoPickActSet.
  ///
  /// In en, this message translates to:
  /// **'Set a column'**
  String get autoPickActSet;

  /// No description provided for @autoPickActClear.
  ///
  /// In en, this message translates to:
  /// **'Clear a column'**
  String get autoPickActClear;

  /// No description provided for @autoPickActAssignCreator.
  ///
  /// In en, this message translates to:
  /// **'Assign the creator'**
  String get autoPickActAssignCreator;

  /// No description provided for @autoPickActMoveGroup.
  ///
  /// In en, this message translates to:
  /// **'Move to a {group}'**
  String autoPickActMoveGroup(String group);

  /// No description provided for @autoPickActMoveBoard.
  ///
  /// In en, this message translates to:
  /// **'Move to another {board}'**
  String autoPickActMoveBoard(String board);

  /// No description provided for @autoPickActCreate.
  ///
  /// In en, this message translates to:
  /// **'Create a new {item}'**
  String autoPickActCreate(String item);

  /// No description provided for @autoPickActSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit for approval'**
  String get autoPickActSubmit;

  /// No description provided for @autoOnTheDay.
  ///
  /// In en, this message translates to:
  /// **'on the day'**
  String get autoOnTheDay;

  /// No description provided for @autoDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day before} other{{count} days before}}'**
  String autoDaysBefore(int count);

  /// No description provided for @autoDaysAfter.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day after} other{{count} days after}}'**
  String autoDaysAfter(int count);

  /// No description provided for @autoEveryDay.
  ///
  /// In en, this message translates to:
  /// **'every day'**
  String get autoEveryDay;

  /// No description provided for @autoEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'every week'**
  String get autoEveryWeek;

  /// No description provided for @autoEveryMonth.
  ///
  /// In en, this message translates to:
  /// **'every month'**
  String get autoEveryMonth;

  /// No description provided for @autoMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get autoMoveUp;

  /// No description provided for @autoMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get autoMoveDown;

  /// No description provided for @autoDryRunTitle.
  ///
  /// In en, this message translates to:
  /// **'Test run'**
  String get autoDryRunTitle;

  /// No description provided for @autoDryRunPick.
  ///
  /// In en, this message translates to:
  /// **'Pick an {item} to see what would happen. Nothing is changed.'**
  String autoDryRunPick(String item);

  /// No description provided for @autoDryRunFor.
  ///
  /// In en, this message translates to:
  /// **'Test on “{name}”'**
  String autoDryRunFor(String name);

  /// No description provided for @autoDryRunNothingWritten.
  ///
  /// In en, this message translates to:
  /// **'This is a preview — nothing was changed or sent.'**
  String get autoDryRunNothingWritten;

  /// No description provided for @autoDryRunWouldRun.
  ///
  /// In en, this message translates to:
  /// **'The conditions match — these actions would run'**
  String get autoDryRunWouldRun;

  /// No description provided for @autoDryRunWouldSkip.
  ///
  /// In en, this message translates to:
  /// **'The conditions don\'t match — the rule would be skipped'**
  String get autoDryRunWouldSkip;

  /// No description provided for @autoDryRunFireAt.
  ///
  /// In en, this message translates to:
  /// **'Would fire on {date} at {time}'**
  String autoDryRunFireAt(String date, String time);

  /// No description provided for @autoDryRunRecipients.
  ///
  /// In en, this message translates to:
  /// **'To: {names}'**
  String autoDryRunRecipients(String names);

  /// No description provided for @autoRunSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Succeeded'**
  String get autoRunSucceeded;

  /// No description provided for @autoRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get autoRunFailed;

  /// No description provided for @autoRunSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get autoRunSkipped;

  /// No description provided for @autoRunStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get autoRunStopped;

  /// No description provided for @autoRunRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get autoRunRunning;

  /// No description provided for @autoReasonCondition.
  ///
  /// In en, this message translates to:
  /// **'conditions not met'**
  String get autoReasonCondition;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'the {item} was gone'**
  String autoReasonItemGone(String item, String itemCap);

  /// No description provided for @autoReasonLoop.
  ///
  /// In en, this message translates to:
  /// **'automation loop prevented'**
  String get autoReasonLoop;

  /// No description provided for @autoReasonRateLimited.
  ///
  /// In en, this message translates to:
  /// **'too many runs this minute'**
  String get autoReasonRateLimited;

  /// No description provided for @autoReasonCreatorLost.
  ///
  /// In en, this message translates to:
  /// **'the owner lost access, so it was turned off'**
  String get autoReasonCreatorLost;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'the rule no longer fits the {board}, so it was turned off'**
  String autoReasonInvalidConfig(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'the {board} is archived or deleted'**
  String autoReasonBoardInactive(String board, String boardCap);

  /// No description provided for @autoReasonActionFailed.
  ///
  /// In en, this message translates to:
  /// **'an action was refused'**
  String get autoReasonActionFailed;

  /// No description provided for @autoRunsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No runs yet'**
  String get autoRunsEmpty;

  /// No description provided for @autoRunNoItem.
  ///
  /// In en, this message translates to:
  /// **'no {item}'**
  String autoRunNoItem(String item);

  /// No description provided for @autoRunItemGone.
  ///
  /// In en, this message translates to:
  /// **'a removed {item}'**
  String autoRunItemGone(String item);

  /// No description provided for @autoRunNoActions.
  ///
  /// In en, this message translates to:
  /// **'No actions ran'**
  String get autoRunNoActions;

  /// No description provided for @autoTitle.
  ///
  /// In en, this message translates to:
  /// **'Automations'**
  String get autoTitle;

  /// No description provided for @autoFeatureOff.
  ///
  /// In en, this message translates to:
  /// **'Automations are turned off'**
  String get autoFeatureOff;

  /// No description provided for @autoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load automations'**
  String get autoLoadFailed;

  /// No description provided for @autoNew.
  ///
  /// In en, this message translates to:
  /// **'New automation'**
  String get autoNew;

  /// No description provided for @autoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit automation'**
  String get autoEdit;

  /// No description provided for @autoRunLog.
  ///
  /// In en, this message translates to:
  /// **'Run log'**
  String get autoRunLog;

  /// No description provided for @autoSaved.
  ///
  /// In en, this message translates to:
  /// **'Automation saved'**
  String get autoSaved;

  /// No description provided for @autoDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this automation?'**
  String get autoDeleteTitle;

  /// No description provided for @autoTabRules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get autoTabRules;

  /// No description provided for @autoTabRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get autoTabRecipes;

  /// No description provided for @autoEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No automations yet'**
  String get autoEmptyTitle;

  /// No description provided for @autoEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Let this {board} do the busywork: start from a recipe or build your own rule.'**
  String autoEmptyBody(String board);

  /// No description provided for @autoBrowseRecipes.
  ///
  /// In en, this message translates to:
  /// **'Browse recipes'**
  String get autoBrowseRecipes;

  /// No description provided for @autoRunCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Never ran} =1{Ran once} other{Ran {count} times}}'**
  String autoRunCount(int count);

  /// No description provided for @autoLastRun.
  ///
  /// In en, this message translates to:
  /// **'last {when}'**
  String autoLastRun(String when);

  /// No description provided for @autoNextRun.
  ///
  /// In en, this message translates to:
  /// **'next {when}'**
  String autoNextRun(String when);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Turned off: its owner can no longer edit this {board}. Turning it on makes you the owner.'**
  String autoDisabledCreator(String board, String boardCap);

  /// No description provided for @autoDisabledInvalid.
  ///
  /// In en, this message translates to:
  /// **'Turned off: {message} Edit it to fix.'**
  String autoDisabledInvalid(String message);

  /// No description provided for @wfMenu.
  ///
  /// In en, this message translates to:
  /// **'Workflow'**
  String get wfMenu;

  /// No description provided for @wfTitle.
  ///
  /// In en, this message translates to:
  /// **'Workflow · {column}'**
  String wfTitle(String column);

  /// No description provided for @wfIntro.
  ///
  /// In en, this message translates to:
  /// **'Decide which status can follow which, and who may move {items} along.'**
  String wfIntro(String items);

  /// No description provided for @wfEnforce.
  ///
  /// In en, this message translates to:
  /// **'Enforce this workflow'**
  String get wfEnforce;

  /// No description provided for @wfStartLabels.
  ///
  /// In en, this message translates to:
  /// **'Start labels'**
  String get wfStartLabels;

  /// No description provided for @wfStartHint.
  ///
  /// In en, this message translates to:
  /// **'Open from no status; new {items} start at the first. None selected = any label.'**
  String wfStartHint(String items);

  /// No description provided for @wfDoneLabels.
  ///
  /// In en, this message translates to:
  /// **'Done labels'**
  String get wfDoneLabels;

  /// No description provided for @wfDoneHint.
  ///
  /// In en, this message translates to:
  /// **'Used by reports and \"done\" checks.'**
  String get wfDoneHint;

  /// No description provided for @wfAllowClear.
  ///
  /// In en, this message translates to:
  /// **'Allow clearing the status'**
  String get wfAllowClear;

  /// No description provided for @wfTransitions.
  ///
  /// In en, this message translates to:
  /// **'Allowed moves'**
  String get wfTransitions;

  /// No description provided for @wfNoTransitions.
  ///
  /// In en, this message translates to:
  /// **'No moves allowed yet — only start labels can be set.'**
  String get wfNoTransitions;

  /// No description provided for @wfAddTransition.
  ///
  /// In en, this message translates to:
  /// **'Add move'**
  String get wfAddTransition;

  /// No description provided for @wfRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove workflow'**
  String get wfRemove;

  /// No description provided for @wfRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this workflow?'**
  String get wfRemoveTitle;

  /// No description provided for @wfRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Anyone who can edit will be able to set any status again.'**
  String get wfRemoveBody;

  /// No description provided for @wfSaved.
  ///
  /// In en, this message translates to:
  /// **'Workflow saved'**
  String get wfSaved;

  /// No description provided for @wfErrEmptyTargets.
  ///
  /// In en, this message translates to:
  /// **'Each move needs at least one target label'**
  String get wfErrEmptyTargets;

  /// No description provided for @wfAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get wfAny;

  /// No description provided for @wfAnyIncludingEmpty.
  ///
  /// In en, this message translates to:
  /// **'Any (including no status)'**
  String get wfAnyIncludingEmpty;

  /// No description provided for @wfFromTo.
  ///
  /// In en, this message translates to:
  /// **'From ↓ / To →'**
  String get wfFromTo;

  /// No description provided for @wfTransition.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get wfTransition;

  /// No description provided for @wfFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get wfFrom;

  /// No description provided for @wfTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get wfTo;

  /// No description provided for @wfConditions.
  ///
  /// In en, this message translates to:
  /// **'Only when'**
  String get wfConditions;

  /// No description provided for @wfOnlyAssignees.
  ///
  /// In en, this message translates to:
  /// **'Only assignees'**
  String get wfOnlyAssignees;

  /// No description provided for @wfOnlyAssigneesIn.
  ///
  /// In en, this message translates to:
  /// **'Only people in {columns}'**
  String wfOnlyAssigneesIn(String columns);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only {board} owners'**
  String wfOnlyOwners(String board, String boardCap);

  /// No description provided for @wfRequiredFilled.
  ///
  /// In en, this message translates to:
  /// **'{columns} filled in'**
  String wfRequiredFilled(String columns);

  /// No description provided for @wfApprovedFirst.
  ///
  /// In en, this message translates to:
  /// **'{columns} approved'**
  String wfApprovedFirst(String columns);

  /// No description provided for @wfNotBlocked.
  ///
  /// In en, this message translates to:
  /// **'Not blocked'**
  String get wfNotBlocked;

  /// No description provided for @wfNotBlockedHint.
  ///
  /// In en, this message translates to:
  /// **'Refused while an {item} blocking this one is unfinished'**
  String wfNotBlockedHint(String item);

  /// No description provided for @wfNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get wfNone;

  /// No description provided for @wfAssigneeColumn.
  ///
  /// In en, this message translates to:
  /// **'Assignees column'**
  String get wfAssigneeColumn;

  /// No description provided for @wfAnyPeopleColumn.
  ///
  /// In en, this message translates to:
  /// **'Any people column'**
  String get wfAnyPeopleColumn;

  /// No description provided for @wfRequiredColumns.
  ///
  /// In en, this message translates to:
  /// **'Required columns filled'**
  String get wfRequiredColumns;

  /// No description provided for @wfRequiresApproval.
  ///
  /// In en, this message translates to:
  /// **'Requires approval approved'**
  String get wfRequiresApproval;

  /// No description provided for @acctSecurityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security & sign-in'**
  String get acctSecurityTitle;

  /// No description provided for @acct2faTitle.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication'**
  String get acct2faTitle;

  /// No description provided for @acct2faBlurb.
  ///
  /// In en, this message translates to:
  /// **'Ask for a code from an authenticator app when you sign in with a password.'**
  String get acct2faBlurb;

  /// No description provided for @acct2faTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on two-factor authentication'**
  String get acct2faTurnOn;

  /// No description provided for @acct2faDisable.
  ///
  /// In en, this message translates to:
  /// **'Turn off two-factor authentication'**
  String get acct2faDisable;

  /// No description provided for @acct2faDisabled.
  ///
  /// In en, this message translates to:
  /// **'Two-factor authentication is off'**
  String get acct2faDisabled;

  /// No description provided for @acct2faScan.
  ///
  /// In en, this message translates to:
  /// **'Scan this QR code with an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password…), or enter the key by hand.'**
  String get acct2faScan;

  /// No description provided for @acct2faManualKey.
  ///
  /// In en, this message translates to:
  /// **'Setup key'**
  String get acct2faManualKey;

  /// No description provided for @acct2faCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get acct2faCodeLabel;

  /// No description provided for @acct2faConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm and turn on'**
  String get acct2faConfirm;

  /// No description provided for @acct2faVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get acct2faVerify;

  /// No description provided for @acct2faSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up two-factor authentication'**
  String get acct2faSetupTitle;

  /// No description provided for @acct2faRequiredByOrg.
  ///
  /// In en, this message translates to:
  /// **'Your organisation requires two-factor authentication. Set it up to finish signing in.'**
  String get acct2faRequiredByOrg;

  /// No description provided for @acct2faEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your authenticator app.'**
  String get acct2faEnterCode;

  /// No description provided for @acct2faEnterRecovery.
  ///
  /// In en, this message translates to:
  /// **'Enter one of your recovery codes. Each code works once.'**
  String get acct2faEnterRecovery;

  /// No description provided for @acct2faUseRecovery.
  ///
  /// In en, this message translates to:
  /// **'Use a recovery code'**
  String get acct2faUseRecovery;

  /// No description provided for @acct2faUseApp.
  ///
  /// In en, this message translates to:
  /// **'Use the authenticator app'**
  String get acct2faUseApp;

  /// No description provided for @acct2faExpired.
  ///
  /// In en, this message translates to:
  /// **'This sign-in step has expired. Start again.'**
  String get acct2faExpired;

  /// No description provided for @acctRecoveryCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get acctRecoveryCodeLabel;

  /// No description provided for @acctRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Recovery codes'**
  String get acctRecoveryTitle;

  /// No description provided for @acctRecoveryIntro.
  ///
  /// In en, this message translates to:
  /// **'Save these codes somewhere safe. Each one signs you in once if you lose your phone. They will not be shown again.'**
  String get acctRecoveryIntro;

  /// No description provided for @acctRecoverySaved.
  ///
  /// In en, this message translates to:
  /// **'I\'ve saved my codes'**
  String get acctRecoverySaved;

  /// No description provided for @acctRecoveryRegenerate.
  ///
  /// In en, this message translates to:
  /// **'New recovery codes'**
  String get acctRecoveryRegenerate;

  /// No description provided for @acctRecoveryRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recovery code left} other{{count} recovery codes left}}'**
  String acctRecoveryRemaining(int count);

  /// No description provided for @acctCodeOrRecovery.
  ///
  /// In en, this message translates to:
  /// **'Authenticator or recovery code'**
  String get acctCodeOrRecovery;

  /// No description provided for @acctUsePasswordInstead.
  ///
  /// In en, this message translates to:
  /// **'Use my password instead'**
  String get acctUsePasswordInstead;

  /// No description provided for @acctUseCodeInstead.
  ///
  /// In en, this message translates to:
  /// **'Use a code instead'**
  String get acctUseCodeInstead;

  /// No description provided for @acctSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Where you are signed in'**
  String get acctSessionsTitle;

  /// No description provided for @acctSessionsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Sign out devices you do not recognise.'**
  String get acctSessionsBlurb;

  /// No description provided for @acctSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get acctSignOut;

  /// No description provided for @acctSignOutSession.
  ///
  /// In en, this message translates to:
  /// **'Sign out this session?'**
  String get acctSignOutSession;

  /// No description provided for @acctSignOutOthers.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere else'**
  String get acctSignOutOthers;

  /// No description provided for @acctSignOutOthersBody.
  ///
  /// In en, this message translates to:
  /// **'Every other device will be signed out on its next request. This one stays signed in.'**
  String get acctSignOutOthersBody;

  /// No description provided for @acctThisSession.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get acctThisSession;

  /// No description provided for @acctUnknownDevice.
  ///
  /// In en, this message translates to:
  /// **'Unknown device'**
  String get acctUnknownDevice;

  /// No description provided for @acctMethodPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get acctMethodPassword;

  /// No description provided for @acctMethodOtp.
  ///
  /// In en, this message translates to:
  /// **'Email code'**
  String get acctMethodOtp;

  /// No description provided for @acctMethodGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get acctMethodGoogle;

  /// No description provided for @acctMethodTelegram.
  ///
  /// In en, this message translates to:
  /// **'Telegram'**
  String get acctMethodTelegram;

  /// No description provided for @acctMethodSsoOidc.
  ///
  /// In en, this message translates to:
  /// **'SSO (OIDC)'**
  String get acctMethodSsoOidc;

  /// No description provided for @acctMethodSsoSaml.
  ///
  /// In en, this message translates to:
  /// **'SSO (SAML)'**
  String get acctMethodSsoSaml;

  /// No description provided for @acctMethodSignup.
  ///
  /// In en, this message translates to:
  /// **'Sign-up'**
  String get acctMethodSignup;

  /// No description provided for @acctMethodOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get acctMethodOther;

  /// No description provided for @acctErrInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Try again.'**
  String get acctErrInvalidCode;

  /// No description provided for @acctErr2faLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes. Wait 15 minutes and try again.'**
  String get acctErr2faLocked;

  /// No description provided for @acctErrInvalidPassword.
  ///
  /// In en, this message translates to:
  /// **'Your current password is not right.'**
  String get acctErrInvalidPassword;

  /// No description provided for @loginSsoTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your organisation'**
  String get loginSsoTitle;

  /// No description provided for @loginSsoBlurb.
  ///
  /// In en, this message translates to:
  /// **'Enter your work email. We\'ll send you to your organisation\'s sign-in page.'**
  String get loginSsoBlurb;

  /// No description provided for @loginSsoRequired.
  ///
  /// In en, this message translates to:
  /// **'Your organisation requires single sign-on. Continue with your organisation account.'**
  String get loginSsoRequired;

  /// No description provided for @loginSsoContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue with your organisation'**
  String get loginSsoContinue;

  /// No description provided for @loginSsoOpened.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in to {name} in your browser. You will come back here automatically.'**
  String loginSsoOpened(String name);

  /// No description provided for @loginSsoNotUsed.
  ///
  /// In en, this message translates to:
  /// **'This email\'s organisation does not use single sign-on.'**
  String get loginSsoNotUsed;

  /// No description provided for @loginSsoUsePassword.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a password instead'**
  String get loginSsoUsePassword;

  /// No description provided for @loginSsoBrowserFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser.'**
  String get loginSsoBrowserFailed;

  /// No description provided for @loginSsoSigningIn.
  ///
  /// In en, this message translates to:
  /// **'Signing you in…'**
  String get loginSsoSigningIn;

  /// No description provided for @loginSsoFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not finish'**
  String get loginSsoFailed;

  /// No description provided for @loginSsoTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get loginSsoTryAgain;

  /// No description provided for @loginSsoErrDomain.
  ///
  /// In en, this message translates to:
  /// **'Your email\'s domain is not verified for this organisation.'**
  String get loginSsoErrDomain;

  /// No description provided for @loginSsoErrNotProvisioned.
  ///
  /// In en, this message translates to:
  /// **'You do not have an account in this organisation yet. Ask an admin to add you.'**
  String get loginSsoErrNotProvisioned;

  /// No description provided for @loginSsoErrInactive.
  ///
  /// In en, this message translates to:
  /// **'Your access to this organisation has been turned off.'**
  String get loginSsoErrInactive;

  /// No description provided for @loginSsoErrDisabled.
  ///
  /// In en, this message translates to:
  /// **'Single sign-on is turned off for this organisation.'**
  String get loginSsoErrDisabled;

  /// No description provided for @loginSsoErrExpired.
  ///
  /// In en, this message translates to:
  /// **'The sign-in took too long. Start again.'**
  String get loginSsoErrExpired;

  /// No description provided for @loginSsoErrGeneric.
  ///
  /// In en, this message translates to:
  /// **'Your identity provider refused the sign-in.'**
  String get loginSsoErrGeneric;

  /// No description provided for @admTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admTitle;

  /// No description provided for @admAdminOnly.
  ///
  /// In en, this message translates to:
  /// **'Only admins can open the admin console.'**
  String get admAdminOnly;

  /// No description provided for @admSectionMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get admSectionMembers;

  /// No description provided for @admSectionMembersBlurb.
  ///
  /// In en, this message translates to:
  /// **'Roles, status, last activity, invitations'**
  String get admSectionMembersBlurb;

  /// No description provided for @admSectionTeams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get admSectionTeams;

  /// No description provided for @admSectionTeamsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Create teams and manage members and owners'**
  String get admSectionTeamsBlurb;

  /// No description provided for @admSectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get admSectionSecurity;

  /// No description provided for @admSectionSecurityBlurb.
  ///
  /// In en, this message translates to:
  /// **'Two-factor policy, IP allowlist, sessions'**
  String get admSectionSecurityBlurb;

  /// No description provided for @admSectionSso.
  ///
  /// In en, this message translates to:
  /// **'Single sign-on'**
  String get admSectionSso;

  /// No description provided for @admSectionSsoBlurb.
  ///
  /// In en, this message translates to:
  /// **'OIDC / SAML, domains, provisioning, SCIM'**
  String get admSectionSsoBlurb;

  /// No description provided for @admSectionAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get admSectionAudit;

  /// No description provided for @admSectionAuditBlurb.
  ///
  /// In en, this message translates to:
  /// **'Who did what, when, and from where'**
  String get admSectionAuditBlurb;

  /// No description provided for @admSectionApi.
  ///
  /// In en, this message translates to:
  /// **'API tokens'**
  String get admSectionApi;

  /// No description provided for @admSectionApiBlurb.
  ///
  /// In en, this message translates to:
  /// **'Personal and account tokens for integrations'**
  String get admSectionApiBlurb;

  /// No description provided for @admSectionWebhooks.
  ///
  /// In en, this message translates to:
  /// **'Webhooks'**
  String get admSectionWebhooks;

  /// No description provided for @admSectionWebhooksBlurb.
  ///
  /// In en, this message translates to:
  /// **'Send events to other systems'**
  String get admSectionWebhooksBlurb;

  /// No description provided for @admSectionData.
  ///
  /// In en, this message translates to:
  /// **'Import & export'**
  String get admSectionData;

  /// No description provided for @admSectionDataBlurb.
  ///
  /// In en, this message translates to:
  /// **'Bring data in, export a {board} to Excel, storage'**
  String admSectionDataBlurb(String board);

  /// No description provided for @admAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get admAdd;

  /// No description provided for @admCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get admCreate;

  /// No description provided for @admNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get admNext;

  /// No description provided for @admBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get admBack;

  /// No description provided for @admRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get admRename;

  /// No description provided for @admRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get admRevoke;

  /// No description provided for @admRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get admRefresh;

  /// No description provided for @admDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get admDownload;

  /// No description provided for @admTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get admTurnOn;

  /// No description provided for @admLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get admLoadMore;

  /// No description provided for @admCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get admCopied;

  /// No description provided for @admSecret.
  ///
  /// In en, this message translates to:
  /// **'Secret'**
  String get admSecret;

  /// No description provided for @admSecretShownOnce.
  ///
  /// In en, this message translates to:
  /// **'Copy it now: it is shown only once and cannot be recovered.'**
  String get admSecretShownOnce;

  /// No description provided for @admSecretSaved.
  ///
  /// In en, this message translates to:
  /// **'I\'ve copied it'**
  String get admSecretSaved;

  /// No description provided for @admFileSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {name}'**
  String admFileSaved(String name);

  /// No description provided for @admFileCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to the clipboard'**
  String get admFileCopied;

  /// No description provided for @admStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get admStatusActive;

  /// No description provided for @adm2faOn.
  ///
  /// In en, this message translates to:
  /// **'2FA'**
  String get adm2faOn;

  /// No description provided for @admNeverActive.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get admNeverActive;

  /// No description provided for @admNeverUsed.
  ///
  /// In en, this message translates to:
  /// **'Never used'**
  String get admNeverUsed;

  /// No description provided for @admLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active {when}'**
  String admLastActive(String when);

  /// No description provided for @admDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String admDays(int count);

  /// No description provided for @admErrInvalidCidr.
  ///
  /// In en, this message translates to:
  /// **'Not a valid IP address or CIDR block: {list}'**
  String admErrInvalidCidr(String list);

  /// No description provided for @admErrExcludesYou.
  ///
  /// In en, this message translates to:
  /// **'This list would lock you out: your current address {ip} is not in it.'**
  String admErrExcludesYou(String ip);

  /// No description provided for @admErrOidcDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Could not read the issuer\'s OpenID configuration. Check the issuer URL.'**
  String get admErrOidcDiscovery;

  /// No description provided for @admErrSamlMetadata.
  ///
  /// In en, this message translates to:
  /// **'The SAML metadata could not be read.'**
  String get admErrSamlMetadata;

  /// No description provided for @admErrNoVerifiedDomain.
  ///
  /// In en, this message translates to:
  /// **'Verify at least one email domain before enforcing SSO.'**
  String get admErrNoVerifiedDomain;

  /// No description provided for @admErrTxtNotFound.
  ///
  /// In en, this message translates to:
  /// **'The DNS TXT record was not found yet. DNS changes can take a while; try again later.'**
  String get admErrTxtNotFound;

  /// No description provided for @admErrDomainClaimed.
  ///
  /// In en, this message translates to:
  /// **'Another organisation has already verified this domain.'**
  String get admErrDomainClaimed;

  /// No description provided for @admErrLastVerifiedDomain.
  ///
  /// In en, this message translates to:
  /// **'This is the last verified domain while SSO is enforced. Turn off enforcement first.'**
  String get admErrLastVerifiedDomain;

  /// No description provided for @admErrWebhookChallenge.
  ///
  /// In en, this message translates to:
  /// **'The URL did not answer the verification challenge. It must echo the challenge within 10 seconds.'**
  String get admErrWebhookChallenge;

  /// No description provided for @admErrInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid https URL.'**
  String get admErrInvalidUrl;

  /// No description provided for @admErrFeatureDisabled.
  ///
  /// In en, this message translates to:
  /// **'This feature is turned off for your organisation.'**
  String get admErrFeatureDisabled;

  /// No description provided for @admSearchMembers.
  ///
  /// In en, this message translates to:
  /// **'Search members'**
  String get admSearchMembers;

  /// No description provided for @admFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get admFilterAll;

  /// No description provided for @admFilterActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get admFilterActive;

  /// No description provided for @admFilterDeactivated.
  ///
  /// In en, this message translates to:
  /// **'Deactivated ({count})'**
  String admFilterDeactivated(int count);

  /// No description provided for @admRevokeSessions.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere'**
  String get admRevokeSessions;

  /// No description provided for @admRevokeSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign {name} out everywhere?'**
  String admRevokeSessionsTitle(String name);

  /// No description provided for @admRevokeSessionsBody.
  ///
  /// In en, this message translates to:
  /// **'Every device will be signed out of this organisation at once. They can sign in again.'**
  String get admRevokeSessionsBody;

  /// No description provided for @admSessionsRevoked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No sessions to sign out} =1{1 session signed out} other{{count} sessions signed out}}'**
  String admSessionsRevoked(int count);

  /// No description provided for @admTeamCreate.
  ///
  /// In en, this message translates to:
  /// **'New team'**
  String get admTeamCreate;

  /// No description provided for @admTeamName.
  ///
  /// In en, this message translates to:
  /// **'Team name'**
  String get admTeamName;

  /// No description provided for @admTeamDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get admTeamDescription;

  /// No description provided for @admTeamCreated.
  ///
  /// In en, this message translates to:
  /// **'Team {name} created'**
  String admTeamCreated(String name);

  /// No description provided for @admTeamsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No teams yet.'**
  String get admTeamsEmpty;

  /// No description provided for @admTeamMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String admTeamMemberCount(int count);

  /// No description provided for @admTeamOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get admTeamOwner;

  /// No description provided for @admTeamMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get admTeamMember;

  /// No description provided for @admTeamMakeOwner.
  ///
  /// In en, this message translates to:
  /// **'Make owner'**
  String get admTeamMakeOwner;

  /// No description provided for @admTeamMakeMember.
  ///
  /// In en, this message translates to:
  /// **'Make member'**
  String get admTeamMakeMember;

  /// No description provided for @admTeamAddMembers.
  ///
  /// In en, this message translates to:
  /// **'Add members'**
  String get admTeamAddMembers;

  /// No description provided for @admTeamDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String admTeamDeleteTitle(String name);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'The team and its {board} access are removed. Its members stay in the organisation.'**
  String admTeamDeleteBody(String board, String boardCap);

  /// No description provided for @admNobodyToAdd.
  ///
  /// In en, this message translates to:
  /// **'Everyone is already in this team.'**
  String get admNobodyToAdd;

  /// No description provided for @admRequire2fa.
  ///
  /// In en, this message translates to:
  /// **'Require two-factor authentication'**
  String get admRequire2fa;

  /// No description provided for @admRequire2faBlurb.
  ///
  /// In en, this message translates to:
  /// **'Password sign-ins need a code from an authenticator app.'**
  String get admRequire2faBlurb;

  /// No description provided for @admRequire2faNote.
  ///
  /// In en, this message translates to:
  /// **'Members without 2FA set it up the next time they sign in with a password. SSO sign-ins follow your identity provider.'**
  String get admRequire2faNote;

  /// No description provided for @admRequire2faConfirm.
  ///
  /// In en, this message translates to:
  /// **'Members without two-factor authentication will have to set it up on their next password sign-in.'**
  String get admRequire2faConfirm;

  /// No description provided for @admPasswordPolicy.
  ///
  /// In en, this message translates to:
  /// **'Password policy'**
  String get admPasswordPolicy;

  /// No description provided for @admPasswordPolicyBlurb.
  ///
  /// In en, this message translates to:
  /// **'Set by the server operator; applies to every new password.'**
  String get admPasswordPolicyBlurb;

  /// No description provided for @admPasswordMinLength.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters'**
  String admPasswordMinLength(int count);

  /// No description provided for @admPasswordHistory.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Earlier passwords may be reused} =1{The last password cannot be reused} other{The last {count} passwords cannot be reused}}'**
  String admPasswordHistory(int count);

  /// No description provided for @admPasswordBreachOn.
  ///
  /// In en, this message translates to:
  /// **'Passwords found in known data breaches are refused'**
  String get admPasswordBreachOn;

  /// No description provided for @admPasswordBreachOff.
  ///
  /// In en, this message translates to:
  /// **'Breached-password check is off'**
  String get admPasswordBreachOff;

  /// No description provided for @admIpAllowlist.
  ///
  /// In en, this message translates to:
  /// **'IP allowlist'**
  String get admIpAllowlist;

  /// No description provided for @admIpAllowlistBlurb.
  ///
  /// In en, this message translates to:
  /// **'Only these addresses or CIDR blocks can use the organisation: sign-in, apps, API tokens and SCIM.'**
  String get admIpAllowlistBlurb;

  /// No description provided for @admIpAllowlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No restriction: every address is allowed.'**
  String get admIpAllowlistEmpty;

  /// No description provided for @admIpHint.
  ///
  /// In en, this message translates to:
  /// **'203.0.113.0/24 or 2001:db8::/32'**
  String get admIpHint;

  /// No description provided for @admYourIp.
  ///
  /// In en, this message translates to:
  /// **'Your current address: {ip}'**
  String admYourIp(String ip);

  /// No description provided for @admAddMyIp.
  ///
  /// In en, this message translates to:
  /// **'Add my address'**
  String get admAddMyIp;

  /// No description provided for @admOrgSessions.
  ///
  /// In en, this message translates to:
  /// **'Active sessions'**
  String get admOrgSessions;

  /// No description provided for @admOrgSessionsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Every signed-in device in this organisation.'**
  String get admOrgSessionsBlurb;

  /// No description provided for @admNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No active sessions.'**
  String get admNoSessions;

  /// No description provided for @admRevokeOneBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be signed out on this device at once.'**
  String admRevokeOneBody(String name);

  /// No description provided for @admSsoConnection.
  ///
  /// In en, this message translates to:
  /// **'Identity provider'**
  String get admSsoConnection;

  /// No description provided for @admSsoConnectionBlurb.
  ///
  /// In en, this message translates to:
  /// **'Let people sign in with your organisation accounts (Microsoft Entra ID, Okta, Keycloak, Google Workspace…).'**
  String get admSsoConnectionBlurb;

  /// No description provided for @admSsoNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not set up yet.'**
  String get admSsoNotConfigured;

  /// No description provided for @admSsoEnabled.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get admSsoEnabled;

  /// No description provided for @admSsoDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get admSsoDisabled;

  /// No description provided for @admSsoEnforced.
  ///
  /// In en, this message translates to:
  /// **'Enforced'**
  String get admSsoEnforced;

  /// No description provided for @admSsoSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up SSO'**
  String get admSsoSetUp;

  /// No description provided for @admSsoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit connection'**
  String get admSsoEdit;

  /// No description provided for @admSsoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove connection'**
  String get admSsoRemove;

  /// No description provided for @admSsoRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'People will sign in with passwords or email codes again.'**
  String get admSsoRemoveBody;

  /// No description provided for @admSsoSaved.
  ///
  /// In en, this message translates to:
  /// **'SSO connection saved'**
  String get admSsoSaved;

  /// No description provided for @admSsoStepProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get admSsoStepProtocol;

  /// No description provided for @admSsoStepIdp.
  ///
  /// In en, this message translates to:
  /// **'Configure your identity provider'**
  String get admSsoStepIdp;

  /// No description provided for @admSsoStepDetails.
  ///
  /// In en, this message translates to:
  /// **'Identity provider details'**
  String get admSsoStepDetails;

  /// No description provided for @admSsoStepReview.
  ///
  /// In en, this message translates to:
  /// **'Review and save'**
  String get admSsoStepReview;

  /// No description provided for @admSsoOidcBlurb.
  ///
  /// In en, this message translates to:
  /// **'Recommended for Entra ID, Okta, Keycloak and Google.'**
  String get admSsoOidcBlurb;

  /// No description provided for @admSsoSamlBlurb.
  ///
  /// In en, this message translates to:
  /// **'For identity providers that only speak SAML (ADFS, Shibboleth…).'**
  String get admSsoSamlBlurb;

  /// No description provided for @admSsoIdpOidcIntro.
  ///
  /// In en, this message translates to:
  /// **'Register Dayflow as a web application in your identity provider with this redirect URI:'**
  String get admSsoIdpOidcIntro;

  /// No description provided for @admSsoIdpSamlIntro.
  ///
  /// In en, this message translates to:
  /// **'Create a SAML application in your identity provider with these values, or give it the metadata URL:'**
  String get admSsoIdpSamlIntro;

  /// No description provided for @admSsoRedirectUri.
  ///
  /// In en, this message translates to:
  /// **'Redirect URI'**
  String get admSsoRedirectUri;

  /// No description provided for @admSsoScopes.
  ///
  /// In en, this message translates to:
  /// **'Scopes'**
  String get admSsoScopes;

  /// No description provided for @admSsoSpEntityId.
  ///
  /// In en, this message translates to:
  /// **'Entity ID (Audience)'**
  String get admSsoSpEntityId;

  /// No description provided for @admSsoAcsUrl.
  ///
  /// In en, this message translates to:
  /// **'Assertion Consumer Service URL'**
  String get admSsoAcsUrl;

  /// No description provided for @admSsoSpMetadataUrl.
  ///
  /// In en, this message translates to:
  /// **'Service provider metadata'**
  String get admSsoSpMetadataUrl;

  /// No description provided for @admSsoSamlAttributes.
  ///
  /// In en, this message translates to:
  /// **'Send the email in the email or mail attribute (or as an email-shaped NameID), and sign assertions.'**
  String get admSsoSamlAttributes;

  /// No description provided for @admSsoIssuer.
  ///
  /// In en, this message translates to:
  /// **'Issuer URL'**
  String get admSsoIssuer;

  /// No description provided for @admSsoClientId.
  ///
  /// In en, this message translates to:
  /// **'Client ID'**
  String get admSsoClientId;

  /// No description provided for @admSsoClientSecret.
  ///
  /// In en, this message translates to:
  /// **'Client secret'**
  String get admSsoClientSecret;

  /// No description provided for @admSsoSecretKeep.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to keep the saved secret'**
  String get admSsoSecretKeep;

  /// No description provided for @admSsoOidcDiscoveryNote.
  ///
  /// In en, this message translates to:
  /// **'The issuer is checked when you save; the client secret is stored encrypted and never shown again.'**
  String get admSsoOidcDiscoveryNote;

  /// No description provided for @admSsoMetadataUrl.
  ///
  /// In en, this message translates to:
  /// **'Metadata URL'**
  String get admSsoMetadataUrl;

  /// No description provided for @admSsoMetadataXml.
  ///
  /// In en, this message translates to:
  /// **'Metadata XML'**
  String get admSsoMetadataXml;

  /// No description provided for @admSsoManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get admSsoManual;

  /// No description provided for @admSsoIdpEntityId.
  ///
  /// In en, this message translates to:
  /// **'Identity provider entity ID'**
  String get admSsoIdpEntityId;

  /// No description provided for @admSsoIdpSsoUrl.
  ///
  /// In en, this message translates to:
  /// **'Single sign-on URL'**
  String get admSsoIdpSsoUrl;

  /// No description provided for @admSsoCertificate.
  ///
  /// In en, this message translates to:
  /// **'Signing certificate (PEM)'**
  String get admSsoCertificate;

  /// No description provided for @admSsoCertInfo.
  ///
  /// In en, this message translates to:
  /// **'Certificate {subject}, valid until {date}'**
  String admSsoCertInfo(String subject, String date);

  /// No description provided for @admSsoReviewNote.
  ///
  /// In en, this message translates to:
  /// **'Saving checks the identity provider. Nothing changes for members until SSO is on and their domain is verified.'**
  String get admSsoReviewNote;

  /// No description provided for @admSsoEnableNow.
  ///
  /// In en, this message translates to:
  /// **'Single sign-on on'**
  String get admSsoEnableNow;

  /// No description provided for @admSsoEnableNowBlurb.
  ///
  /// In en, this message translates to:
  /// **'People on verified domains can use \"Continue with your organisation\".'**
  String get admSsoEnableNowBlurb;

  /// No description provided for @admSsoDomains.
  ///
  /// In en, this message translates to:
  /// **'Email domains'**
  String get admSsoDomains;

  /// No description provided for @admSsoDomainsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Prove you own a domain with a DNS TXT record. Only emails on verified domains sign in through your identity provider.'**
  String get admSsoDomainsBlurb;

  /// No description provided for @admSsoVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get admSsoVerified;

  /// No description provided for @admSsoPending.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get admSsoPending;

  /// No description provided for @admSsoTxtInstructions.
  ///
  /// In en, this message translates to:
  /// **'Add this TXT record at your DNS provider, then press Verify:'**
  String get admSsoTxtInstructions;

  /// No description provided for @admSsoTxtName.
  ///
  /// In en, this message translates to:
  /// **'Name (host)'**
  String get admSsoTxtName;

  /// No description provided for @admSsoTxtValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get admSsoTxtValue;

  /// No description provided for @admSsoVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get admSsoVerify;

  /// No description provided for @admSsoDomainVerified.
  ///
  /// In en, this message translates to:
  /// **'{domain} verified'**
  String admSsoDomainVerified(String domain);

  /// No description provided for @admSsoLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked {when}'**
  String admSsoLastChecked(String when);

  /// No description provided for @admSsoAddDomain.
  ///
  /// In en, this message translates to:
  /// **'Add a domain'**
  String get admSsoAddDomain;

  /// No description provided for @admSsoRemoveDomain.
  ///
  /// In en, this message translates to:
  /// **'Remove {domain}?'**
  String admSsoRemoveDomain(String domain);

  /// No description provided for @admSsoRemoveDomainBody.
  ///
  /// In en, this message translates to:
  /// **'People with this email domain can no longer sign in through your identity provider.'**
  String get admSsoRemoveDomainBody;

  /// No description provided for @admSsoOptions.
  ///
  /// In en, this message translates to:
  /// **'Sign-in options'**
  String get admSsoOptions;

  /// No description provided for @admSsoJit.
  ///
  /// In en, this message translates to:
  /// **'Just-in-time provisioning'**
  String get admSsoJit;

  /// No description provided for @admSsoJitBlurb.
  ///
  /// In en, this message translates to:
  /// **'Create a membership the first time someone from a verified domain signs in.'**
  String get admSsoJitBlurb;

  /// No description provided for @admSsoDefaultRole.
  ///
  /// In en, this message translates to:
  /// **'Role for new people'**
  String get admSsoDefaultRole;

  /// No description provided for @admSsoEnforce.
  ///
  /// In en, this message translates to:
  /// **'Require SSO'**
  String get admSsoEnforce;

  /// No description provided for @admSsoEnforceBlurb.
  ///
  /// In en, this message translates to:
  /// **'Passwords, email codes and Telegram sign-in are refused for this organisation.'**
  String get admSsoEnforceBlurb;

  /// No description provided for @admSsoEnforceNeeds.
  ///
  /// In en, this message translates to:
  /// **'Turn SSO on and verify a domain first.'**
  String get admSsoEnforceNeeds;

  /// No description provided for @admSsoEnforceConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Require single sign-on?'**
  String get admSsoEnforceConfirmTitle;

  /// No description provided for @admSsoEnforceConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Everyone will have to sign in through your identity provider. If it is misconfigured or down, members cannot sign in. Test a sign-in first.'**
  String get admSsoEnforceConfirmBody;

  /// No description provided for @admSsoBreakGlass.
  ///
  /// In en, this message translates to:
  /// **'Break-glass: an admin can still sign in with an emailed one-time code when the identity provider fails. Each such sign-in is recorded in the audit log (auth.login.break_glass).'**
  String get admSsoBreakGlass;

  /// No description provided for @admScim.
  ///
  /// In en, this message translates to:
  /// **'SCIM provisioning'**
  String get admScim;

  /// No description provided for @admScimBlurb.
  ///
  /// In en, this message translates to:
  /// **'Let your identity provider create, update and deactivate members and teams automatically.'**
  String get admScimBlurb;

  /// No description provided for @admScimBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'SCIM base URL'**
  String get admScimBaseUrl;

  /// No description provided for @admScimActive.
  ///
  /// In en, this message translates to:
  /// **'Token {hint} active · last used {when}'**
  String admScimActive(String hint, String when);

  /// No description provided for @admScimNone.
  ///
  /// In en, this message translates to:
  /// **'No SCIM token yet.'**
  String get admScimNone;

  /// No description provided for @admScimCreate.
  ///
  /// In en, this message translates to:
  /// **'Generate token'**
  String get admScimCreate;

  /// No description provided for @admScimRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate token'**
  String get admScimRotate;

  /// No description provided for @admScimRotateBody.
  ///
  /// In en, this message translates to:
  /// **'The current token stops working at once. Update your identity provider with the new one.'**
  String get admScimRotateBody;

  /// No description provided for @admScimTokenTitle.
  ///
  /// In en, this message translates to:
  /// **'SCIM token'**
  String get admScimTokenTitle;

  /// No description provided for @admScimRevokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke the SCIM token?'**
  String get admScimRevokeTitle;

  /// No description provided for @admScimRevokeBody.
  ///
  /// In en, this message translates to:
  /// **'Provisioning from your identity provider stops until you generate a new token.'**
  String get admScimRevokeBody;

  /// No description provided for @admAuditActor.
  ///
  /// In en, this message translates to:
  /// **'Who'**
  String get admAuditActor;

  /// No description provided for @admAuditAnyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone'**
  String get admAuditAnyone;

  /// No description provided for @admAuditAction.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get admAuditAction;

  /// No description provided for @admAuditPresets.
  ///
  /// In en, this message translates to:
  /// **'Common actions'**
  String get admAuditPresets;

  /// No description provided for @admAuditFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get admAuditFrom;

  /// No description provided for @admAuditTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get admAuditTo;

  /// No description provided for @admClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get admClearFilters;

  /// No description provided for @admExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get admExportCsv;

  /// No description provided for @admAuditEmpty.
  ///
  /// In en, this message translates to:
  /// **'No entries match these filters.'**
  String get admAuditEmpty;

  /// No description provided for @admAuditTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get admAuditTarget;

  /// No description provided for @admAuditIp.
  ///
  /// In en, this message translates to:
  /// **'IP address'**
  String get admAuditIp;

  /// No description provided for @admAuditDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get admAuditDevice;

  /// No description provided for @admAuditRequest.
  ///
  /// In en, this message translates to:
  /// **'Request ID'**
  String get admAuditRequest;

  /// No description provided for @admActorToken.
  ///
  /// In en, this message translates to:
  /// **'API token of {name}'**
  String admActorToken(String name);

  /// No description provided for @admActorScim.
  ///
  /// In en, this message translates to:
  /// **'SCIM provisioning'**
  String get admActorScim;

  /// No description provided for @admActorSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get admActorSystem;

  /// No description provided for @admActorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get admActorUnknown;

  /// No description provided for @admTokenCreate.
  ///
  /// In en, this message translates to:
  /// **'New token'**
  String get admTokenCreate;

  /// No description provided for @admTokenShowAll.
  ///
  /// In en, this message translates to:
  /// **'Every member\'s tokens'**
  String get admTokenShowAll;

  /// No description provided for @admTokenIntro.
  ///
  /// In en, this message translates to:
  /// **'Tokens act as their creator and never exceed that person\'s permissions. Scopes narrow them further.'**
  String get admTokenIntro;

  /// No description provided for @admTokensEmpty.
  ///
  /// In en, this message translates to:
  /// **'No API tokens yet.'**
  String get admTokensEmpty;

  /// No description provided for @admTokenPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get admTokenPersonal;

  /// No description provided for @admTokenAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get admTokenAccount;

  /// No description provided for @admTokenPersonalBlurb.
  ///
  /// In en, this message translates to:
  /// **'Acts as you, with your current role.'**
  String get admTokenPersonalBlurb;

  /// No description provided for @admTokenAccountBlurb.
  ///
  /// In en, this message translates to:
  /// **'For organisation-wide integrations; stops working if you stop being an admin.'**
  String get admTokenAccountBlurb;

  /// No description provided for @admTokenName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get admTokenName;

  /// No description provided for @admTokenNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Reporting dashboard'**
  String get admTokenNameHint;

  /// No description provided for @admTokenScopes.
  ///
  /// In en, this message translates to:
  /// **'Scopes'**
  String get admTokenScopes;

  /// No description provided for @admTokenExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expires after'**
  String get admTokenExpiry;

  /// No description provided for @admTokenNoExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry'**
  String get admTokenNoExpiry;

  /// No description provided for @admTokenCreated.
  ///
  /// In en, this message translates to:
  /// **'Token {name} created'**
  String admTokenCreated(String name);

  /// No description provided for @admTokenExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String admTokenExpires(String date);

  /// No description provided for @admTokenLastUsed.
  ///
  /// In en, this message translates to:
  /// **'Last used {when} from {ip}'**
  String admTokenLastUsed(String when, String ip);

  /// No description provided for @admTokenExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get admTokenExpired;

  /// No description provided for @admTokenRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get admTokenRevoked;

  /// No description provided for @admTokenRevokeTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke {name}?'**
  String admTokenRevokeTitle(String name);

  /// No description provided for @admTokenRevokeBody.
  ///
  /// In en, this message translates to:
  /// **'Integrations using this token stop working at once.'**
  String get admTokenRevokeBody;

  /// No description provided for @admWebhookCreate.
  ///
  /// In en, this message translates to:
  /// **'New webhook'**
  String get admWebhookCreate;

  /// No description provided for @admWebhooksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No webhooks yet.'**
  String get admWebhooksEmpty;

  /// No description provided for @admWebhookUrl.
  ///
  /// In en, this message translates to:
  /// **'Endpoint URL'**
  String get admWebhookUrl;

  /// No description provided for @admWebhookChallengeNote.
  ///
  /// In en, this message translates to:
  /// **'We first send a challenge; your endpoint must answer with the same value.'**
  String get admWebhookChallengeNote;

  /// No description provided for @admWebhookDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get admWebhookDescription;

  /// No description provided for @admWebhookAccountWide.
  ///
  /// In en, this message translates to:
  /// **'Whole organisation'**
  String get admWebhookAccountWide;

  /// No description provided for @admWebhookBoard.
  ///
  /// In en, this message translates to:
  /// **'Only {name}'**
  String admWebhookBoard(String name);

  /// No description provided for @admWebhookAllEvents.
  ///
  /// In en, this message translates to:
  /// **'All events'**
  String get admWebhookAllEvents;

  /// No description provided for @admWebhookEventCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 event} other{{count} events}}'**
  String admWebhookEventCount(int count);

  /// No description provided for @admWebhookDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get admWebhookDisabled;

  /// No description provided for @admWebhookDisabledFailures.
  ///
  /// In en, this message translates to:
  /// **'Turned off automatically after repeated failed deliveries.'**
  String get admWebhookDisabledFailures;

  /// No description provided for @admWebhookDisabledCreator.
  ///
  /// In en, this message translates to:
  /// **'Turned off because its creator left the organisation.'**
  String get admWebhookDisabledCreator;

  /// No description provided for @admWebhookDisabledManual.
  ///
  /// In en, this message translates to:
  /// **'Turned off by an admin.'**
  String get admWebhookDisabledManual;

  /// No description provided for @admWebhookReenable.
  ///
  /// In en, this message translates to:
  /// **'Turn back on'**
  String get admWebhookReenable;

  /// No description provided for @admWebhookReenabled.
  ///
  /// In en, this message translates to:
  /// **'Webhook turned back on'**
  String get admWebhookReenabled;

  /// No description provided for @admWebhookFailing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 failed attempt in a row} other{{count} failed attempts in a row}}'**
  String admWebhookFailing(int count);

  /// No description provided for @admWebhookSecretTitle.
  ///
  /// In en, this message translates to:
  /// **'Signing secret'**
  String get admWebhookSecretTitle;

  /// No description provided for @admWebhookSecretNote.
  ///
  /// In en, this message translates to:
  /// **'Use it to verify the Dayflow-Signature header. It is shown only once.'**
  String get admWebhookSecretNote;

  /// No description provided for @admWebhookSendTest.
  ///
  /// In en, this message translates to:
  /// **'Send test event'**
  String get admWebhookSendTest;

  /// No description provided for @admWebhookTestResult.
  ///
  /// In en, this message translates to:
  /// **'Test sent: {status} in {ms} ms'**
  String admWebhookTestResult(String status, int ms);

  /// No description provided for @admWebhookRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate secret'**
  String get admWebhookRotate;

  /// No description provided for @admWebhookRotateBody.
  ///
  /// In en, this message translates to:
  /// **'The old secret stops being used for new deliveries. Update your endpoint.'**
  String get admWebhookRotateBody;

  /// No description provided for @admWebhookDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this webhook?'**
  String get admWebhookDeleteTitle;

  /// No description provided for @admWebhookDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'No more events are sent to this URL.'**
  String get admWebhookDeleteBody;

  /// No description provided for @admWebhookDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Recent deliveries'**
  String get admWebhookDeliveries;

  /// No description provided for @admWebhookNoDeliveries.
  ///
  /// In en, this message translates to:
  /// **'Nothing delivered yet.'**
  String get admWebhookNoDeliveries;

  /// No description provided for @admWebhookTest.
  ///
  /// In en, this message translates to:
  /// **'test'**
  String get admWebhookTest;

  /// No description provided for @admWebhookRedeliver.
  ///
  /// In en, this message translates to:
  /// **'Redeliver'**
  String get admWebhookRedeliver;

  /// No description provided for @admWebhookRedelivered.
  ///
  /// In en, this message translates to:
  /// **'Queued for redelivery'**
  String get admWebhookRedelivered;

  /// No description provided for @admLatency.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms'**
  String admLatency(int ms);

  /// No description provided for @admAttempts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 attempt} other{{count} attempts}}'**
  String admAttempts(int count);

  /// No description provided for @admImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import data'**
  String get admImportTitle;

  /// No description provided for @admImportBlurb.
  ///
  /// In en, this message translates to:
  /// **'CSV, Excel, Jira CSV or a monday.com Excel export (up to 20 MB, 50,000 rows).'**
  String get admImportBlurb;

  /// No description provided for @admImportStepUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get admImportStepUpload;

  /// No description provided for @admImportStepMap.
  ///
  /// In en, this message translates to:
  /// **'Map columns'**
  String get admImportStepMap;

  /// No description provided for @admImportStepConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get admImportStepConfirm;

  /// No description provided for @admImportStepRun.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get admImportStepRun;

  /// No description provided for @admImportFormats.
  ///
  /// In en, this message translates to:
  /// **'The file type is detected automatically; pick one if detection gets it wrong.'**
  String get admImportFormats;

  /// No description provided for @admImportSource.
  ///
  /// In en, this message translates to:
  /// **'File type'**
  String get admImportSource;

  /// No description provided for @admImportSourceAuto.
  ///
  /// In en, this message translates to:
  /// **'Detect automatically'**
  String get admImportSourceAuto;

  /// No description provided for @admImportChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get admImportChooseFile;

  /// No description provided for @admImportDetected.
  ///
  /// In en, this message translates to:
  /// **'{file} · {source}'**
  String admImportDetected(String file, String source);

  /// No description provided for @admImportNewBoard.
  ///
  /// In en, this message translates to:
  /// **'New {board}'**
  String admImportNewBoard(String board);

  /// No description provided for @admImportExistingBoard.
  ///
  /// In en, this message translates to:
  /// **'Existing {board}'**
  String admImportExistingBoard(String board);

  /// No description provided for @admImportBoardName.
  ///
  /// In en, this message translates to:
  /// **'{board} name'**
  String admImportBoardName(String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Default {workspace}'**
  String admImportDefaultWorkspace(String workspace, String workspaceCap);

  /// No description provided for @admImportNameColumn.
  ///
  /// In en, this message translates to:
  /// **'{item} name column'**
  String admImportNameColumn(String item);

  /// No description provided for @admImportGroupColumn.
  ///
  /// In en, this message translates to:
  /// **'Split into {groups} by'**
  String admImportGroupColumn(String groups);

  /// No description provided for @admImportNoGrouping.
  ///
  /// In en, this message translates to:
  /// **'No grouping'**
  String get admImportNoGrouping;

  /// No description provided for @admImportColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get admImportColumns;

  /// No description provided for @admImportDetectedType.
  ///
  /// In en, this message translates to:
  /// **'Detected: {type}'**
  String admImportDetectedType(String type);

  /// No description provided for @admImportDateRate.
  ///
  /// In en, this message translates to:
  /// **'{percent}% readable dates'**
  String admImportDateRate(int percent);

  /// No description provided for @admImportPeopleRate.
  ///
  /// In en, this message translates to:
  /// **'{percent}% match members'**
  String admImportPeopleRate(int percent);

  /// No description provided for @admImportEmpty.
  ///
  /// In en, this message translates to:
  /// **'{count} empty'**
  String admImportEmpty(int count);

  /// No description provided for @admImportMappedExisting.
  ///
  /// In en, this message translates to:
  /// **'Goes into the existing column with this name.'**
  String get admImportMappedExisting;

  /// No description provided for @admImportType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get admImportType;

  /// No description provided for @admImportColumnTitle.
  ///
  /// In en, this message translates to:
  /// **'Column title'**
  String get admImportColumnTitle;

  /// No description provided for @admImportLabelValues.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 label} other{{count} labels}}'**
  String admImportLabelValues(int count);

  /// No description provided for @admImportLabelHint.
  ///
  /// In en, this message translates to:
  /// **'Rename or merge labels before importing (Done, Closed and Resolved are marked done).'**
  String get admImportLabelHint;

  /// No description provided for @admImportPeopleValues.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String admImportPeopleValues(int count);

  /// No description provided for @admImportPeopleHint.
  ///
  /// In en, this message translates to:
  /// **'Point names at members\' emails; unmatched names become row errors.'**
  String get admImportPeopleHint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Into a new {board}: {name}'**
  String admImportIntoNew(String name, String board, String boardCap);

  /// No description provided for @admImportIntoExisting.
  ///
  /// In en, this message translates to:
  /// **'Into {name}'**
  String admImportIntoExisting(String name);

  /// No description provided for @admImportSummary.
  ///
  /// In en, this message translates to:
  /// **'{created} columns imported, {skipped} skipped.'**
  String admImportSummary(int created, int skipped);

  /// No description provided for @admImportValuesRemapped.
  ///
  /// In en, this message translates to:
  /// **'{count} values renamed or matched.'**
  String admImportValuesRemapped(int count);

  /// No description provided for @admImportWorkflowNote.
  ///
  /// In en, this message translates to:
  /// **'Workflow rules apply: a status the workflow refuses becomes a row error.'**
  String get admImportWorkflowNote;

  /// No description provided for @admImportStart.
  ///
  /// In en, this message translates to:
  /// **'Start import'**
  String get admImportStart;

  /// No description provided for @admImportProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} rows'**
  String admImportProgress(int done, int total);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Imported {itemCount} {items} and {subitemCount} {subitems}'**
  String admImportDone(
    int itemCount,
    int subitemCount,
    String items,
    String itemsCap,
    String subitems,
    String subitemsCap,
  );

  /// No description provided for @admImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {reason}'**
  String admImportFailed(String reason);

  /// No description provided for @admImportRowErrors.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row error} other{{count} row errors}}'**
  String admImportRowErrors(int count);

  /// No description provided for @admImportRowError.
  ///
  /// In en, this message translates to:
  /// **'Row {row}: {message}'**
  String admImportRowError(int row, String message);

  /// No description provided for @admImportCellError.
  ///
  /// In en, this message translates to:
  /// **'Row {row}, {column}: {message}'**
  String admImportCellError(int row, String column, String message);

  /// No description provided for @admImportOpenBoard.
  ///
  /// In en, this message translates to:
  /// **'Open {board}'**
  String admImportOpenBoard(String board);

  /// No description provided for @admImportAnother.
  ///
  /// In en, this message translates to:
  /// **'Import another file'**
  String get admImportAnother;

  /// No description provided for @admExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export a {board} to Excel'**
  String admExportTitle(String board);

  /// No description provided for @admExportBlurb.
  ///
  /// In en, this message translates to:
  /// **'Same layout as monday.com exports, so it can be imported again. Files are kept for 7 days.'**
  String get admExportBlurb;

  /// No description provided for @admExportIncludeUpdates.
  ///
  /// In en, this message translates to:
  /// **'Include {updates}'**
  String admExportIncludeUpdates(String updates);

  /// No description provided for @admExportStart.
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get admExportStart;

  /// No description provided for @admExportRunning.
  ///
  /// In en, this message translates to:
  /// **'Preparing the file…'**
  String get admExportRunning;

  /// No description provided for @admExportReady.
  ///
  /// In en, this message translates to:
  /// **'{file} ({size}) is ready'**
  String admExportReady(String file, String size);

  /// No description provided for @admStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get admStorageTitle;

  /// No description provided for @admStorageStored.
  ///
  /// In en, this message translates to:
  /// **'Stored'**
  String get admStorageStored;

  /// No description provided for @admStorageFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get admStorageFiles;

  /// No description provided for @admStorageVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get admStorageVersions;

  /// No description provided for @admStorageAllVersions.
  ///
  /// In en, this message translates to:
  /// **'All versions'**
  String get admStorageAllVersions;

  /// No description provided for @admTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get admTypeText;

  /// No description provided for @admTypeLongText.
  ///
  /// In en, this message translates to:
  /// **'Long text'**
  String get admTypeLongText;

  /// No description provided for @admTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get admTypeNumber;

  /// No description provided for @admTypeStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get admTypeStatus;

  /// No description provided for @admTypeDropdown.
  ///
  /// In en, this message translates to:
  /// **'Dropdown'**
  String get admTypeDropdown;

  /// No description provided for @admTypeTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get admTypeTags;

  /// No description provided for @admTypePeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get admTypePeople;

  /// No description provided for @admTypeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get admTypeDate;

  /// No description provided for @admTypeTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get admTypeTimeline;

  /// No description provided for @admTypeCheckbox.
  ///
  /// In en, this message translates to:
  /// **'Checkbox'**
  String get admTypeCheckbox;

  /// No description provided for @admTypeEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get admTypeEmail;

  /// No description provided for @admTypePhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get admTypePhone;

  /// No description provided for @admTypeLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get admTypeLink;

  /// No description provided for @admTypeLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get admTypeLocation;

  /// No description provided for @admTypeRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get admTypeRating;

  /// No description provided for @offlineBannerSince.
  ///
  /// In en, this message translates to:
  /// **'Offline — showing saved data, last synced {time}'**
  String offlineBannerSince(String time);

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'Offline — showing saved data'**
  String get offlineBanner;

  /// No description provided for @syncPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to sync} other{{count} changes waiting to sync}}'**
  String syncPendingCount(int count);

  /// No description provided for @syncFailedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change couldn\'t be saved} other{{count} changes couldn\'t be saved}}'**
  String syncFailedCount(int count);

  /// No description provided for @syncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'All changes saved'**
  String get syncStatusSynced;

  /// No description provided for @syncStatusSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncStatusSyncing;

  /// No description provided for @syncStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get syncStatusOffline;

  /// No description provided for @syncStatusReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get syncStatusReview;

  /// No description provided for @pendingChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending changes'**
  String get pendingChangesTitle;

  /// No description provided for @pendingChangesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Everything is synced.'**
  String get pendingChangesEmpty;

  /// No description provided for @pendingChangesHint.
  ///
  /// In en, this message translates to:
  /// **'Changes made without a connection are kept on this device and sent in order when you are back online.'**
  String get pendingChangesHint;

  /// No description provided for @pendingChangesSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get pendingChangesSyncNow;

  /// No description provided for @pendingChangesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get pendingChangesRetry;

  /// No description provided for @pendingChangesKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get pendingChangesKeepMine;

  /// No description provided for @pendingChangesDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get pendingChangesDiscard;

  /// No description provided for @pendingChangesWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get pendingChangesWaiting;

  /// No description provided for @pendingChangesSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get pendingChangesSending;

  /// No description provided for @pendingChangesFailed.
  ///
  /// In en, this message translates to:
  /// **'Not saved: {reason}'**
  String pendingChangesFailed(String reason);

  /// No description provided for @pendingChangesConflictHint.
  ///
  /// In en, this message translates to:
  /// **'Someone else changed this first. Keep mine overwrites their change; Discard shows theirs.'**
  String get pendingChangesConflictHint;

  /// No description provided for @outboxKindCell.
  ///
  /// In en, this message translates to:
  /// **'Cell edit'**
  String get outboxKindCell;

  /// No description provided for @outboxKindItemCreate.
  ///
  /// In en, this message translates to:
  /// **'New {item}'**
  String outboxKindItemCreate(String item);

  /// No description provided for @outboxKindItemRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get outboxKindItemRename;

  /// No description provided for @outboxKindItemMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get outboxKindItemMove;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{updateCap}'**
  String outboxKindUpdate(String update, String updateCap);

  /// No description provided for @outboxKindApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval'**
  String get outboxKindApproval;

  /// No description provided for @outboxKindUpload.
  ///
  /// In en, this message translates to:
  /// **'File upload'**
  String get outboxKindUpload;

  /// No description provided for @outboxKindOther.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get outboxKindOther;

  /// No description provided for @offlineSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device — it will sync when you\'re back online'**
  String get offlineSavedToast;

  /// No description provided for @pendingSyncMarkPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get pendingSyncMarkPending;

  /// No description provided for @pendingSyncMarkFailed.
  ///
  /// In en, this message translates to:
  /// **'Not saved — open Pending changes'**
  String get pendingSyncMarkFailed;

  /// No description provided for @wsNew.
  ///
  /// In en, this message translates to:
  /// **'New {noun}'**
  String wsNew(Object noun);

  /// No description provided for @wsCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create {noun}'**
  String wsCreateTitle(Object noun);

  /// No description provided for @wsNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get wsNameLabel;

  /// No description provided for @wsDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get wsDescriptionLabel;

  /// No description provided for @wsKindOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get wsKindOpen;

  /// No description provided for @wsKindOpenBlurb.
  ///
  /// In en, this message translates to:
  /// **'Everyone in the account can find it and its {boards}.'**
  String wsKindOpenBlurb(Object boards);

  /// No description provided for @wsKindClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get wsKindClosed;

  /// No description provided for @wsKindClosedBlurb.
  ///
  /// In en, this message translates to:
  /// **'Only its members see it and its main {boards}. Private and shareable {boards} keep their own members.'**
  String wsKindClosedBlurb(Object boards);

  /// No description provided for @wsClosedBadge.
  ///
  /// In en, this message translates to:
  /// **'Closed {noun}'**
  String wsClosedBadge(Object noun);

  /// No description provided for @wsNotMemberHint.
  ///
  /// In en, this message translates to:
  /// **'You see this {noun} through {boards} you were added to.'**
  String wsNotMemberHint(Object boards, Object noun);

  /// No description provided for @wsMenuOptions.
  ///
  /// In en, this message translates to:
  /// **'{noun} options'**
  String wsMenuOptions(Object noun);

  /// No description provided for @wsMenuNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get wsMenuNewFolder;

  /// No description provided for @wsMenuSettings.
  ///
  /// In en, this message translates to:
  /// **'Rename & settings'**
  String get wsMenuSettings;

  /// No description provided for @wsMenuMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get wsMenuMembers;

  /// No description provided for @wsMenuDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete {noun}'**
  String wsMenuDelete(Object noun);

  /// No description provided for @wsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'{noun} settings'**
  String wsSettingsTitle(Object noun);

  /// No description provided for @wsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String wsDeleteTitle(Object name);

  /// No description provided for @wsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The {noun} and its folders are deleted. This can\'t be undone.'**
  String wsDeleteBody(Object noun);

  /// No description provided for @wsDeleteHasBoards.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It still holds 1 {one}. Choose where to move it:} other{It still holds {count} {many}. Choose where to move them:}}'**
  String wsDeleteHasBoards(int count, Object many, Object one);

  /// No description provided for @wsDeleteMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move {boards} to'**
  String wsDeleteMoveTo(Object boards);

  /// No description provided for @wsDeleteNoTarget.
  ///
  /// In en, this message translates to:
  /// **'Create another {noun} first so its {boards} have somewhere to go.'**
  String wsDeleteNoTarget(Object boards, Object noun);

  /// No description provided for @wsDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String wsDeleted(Object name);

  /// No description provided for @wsMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'Members of {name}'**
  String wsMembersTitle(Object name);

  /// No description provided for @wsMembersAdd.
  ///
  /// In en, this message translates to:
  /// **'Add members'**
  String get wsMembersAdd;

  /// No description provided for @wsMembersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No members yet'**
  String get wsMembersEmpty;

  /// No description provided for @wsEveryoneAdded.
  ///
  /// In en, this message translates to:
  /// **'Everyone is already a member'**
  String get wsEveryoneAdded;

  /// No description provided for @wsAddAs.
  ///
  /// In en, this message translates to:
  /// **'Add as'**
  String get wsAddAs;

  /// No description provided for @wsRoleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get wsRoleOwner;

  /// No description provided for @wsRoleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get wsRoleMember;

  /// No description provided for @wsMakeOwner.
  ///
  /// In en, this message translates to:
  /// **'Make owner'**
  String get wsMakeOwner;

  /// No description provided for @wsMakeMember.
  ///
  /// In en, this message translates to:
  /// **'Make member'**
  String get wsMakeMember;

  /// No description provided for @wsRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Remove from {noun}'**
  String wsRemoveMember(Object noun);

  /// No description provided for @wsLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave {noun}'**
  String wsLeave(Object noun);

  /// No description provided for @wsYouSuffix.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String wsYouSuffix(Object name);

  /// No description provided for @wsFolderNew.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get wsFolderNew;

  /// No description provided for @wsFolderNewSub.
  ///
  /// In en, this message translates to:
  /// **'New sub-folder'**
  String get wsFolderNewSub;

  /// No description provided for @wsFolderRename.
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get wsFolderRename;

  /// No description provided for @wsFolderDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete folder'**
  String get wsFolderDelete;

  /// No description provided for @wsFolderDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String wsFolderDeleteTitle(Object name);

  /// No description provided for @wsFolderDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its {boards} and sub-folders move up one level.'**
  String wsFolderDeleteBody(Object boards);

  /// No description provided for @wsFolderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get wsFolderName;

  /// No description provided for @wsFolderOptions.
  ///
  /// In en, this message translates to:
  /// **'Folder options'**
  String get wsFolderOptions;

  /// No description provided for @wsFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty folder'**
  String get wsFolderEmpty;

  /// No description provided for @wsTopLevel.
  ///
  /// In en, this message translates to:
  /// **'Top level'**
  String get wsTopLevel;

  /// No description provided for @wsBoardOptions.
  ///
  /// In en, this message translates to:
  /// **'{noun} options'**
  String wsBoardOptions(Object noun);

  /// No description provided for @wsMoveBoardMenu.
  ///
  /// In en, this message translates to:
  /// **'Move to…'**
  String get wsMoveBoardMenu;

  /// No description provided for @wsMoveBoardTitle.
  ///
  /// In en, this message translates to:
  /// **'Move {name}'**
  String wsMoveBoardTitle(Object name);

  /// No description provided for @wsMoveBoardHint.
  ///
  /// In en, this message translates to:
  /// **'Pick a {noun} and, optionally, a folder.'**
  String wsMoveBoardHint(Object noun);

  /// No description provided for @wsMoveBoardSubmit.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get wsMoveBoardSubmit;

  /// No description provided for @wsMoveBoardCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get wsMoveBoardCurrent;

  /// No description provided for @wsMovedToast.
  ///
  /// In en, this message translates to:
  /// **'{name} moved'**
  String wsMovedToast(Object name);

  /// No description provided for @colTypeDependency.
  ///
  /// In en, this message translates to:
  /// **'Dependency'**
  String get colTypeDependency;

  /// No description provided for @boardColumnTypeDependency.
  ///
  /// In en, this message translates to:
  /// **'dependency'**
  String get boardColumnTypeDependency;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Connect {boards}'**
  String colTypeConnectBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'connect {boards}'**
  String boardColumnTypeConnectBoards(String boards, String boardsCap);

  /// No description provided for @colTypeMirror.
  ///
  /// In en, this message translates to:
  /// **'Mirror'**
  String get colTypeMirror;

  /// No description provided for @boardColumnTypeMirror.
  ///
  /// In en, this message translates to:
  /// **'mirror'**
  String get boardColumnTypeMirror;

  /// No description provided for @colTypeFormula.
  ///
  /// In en, this message translates to:
  /// **'Formula'**
  String get colTypeFormula;

  /// No description provided for @boardColumnTypeFormula.
  ///
  /// In en, this message translates to:
  /// **'formula'**
  String get boardColumnTypeFormula;

  /// No description provided for @colTypeTimeTracking.
  ///
  /// In en, this message translates to:
  /// **'Time tracking'**
  String get colTypeTimeTracking;

  /// No description provided for @boardColumnTypeTimeTracking.
  ///
  /// In en, this message translates to:
  /// **'time tracking'**
  String get boardColumnTypeTimeTracking;

  /// No description provided for @colTypeProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get colTypeProgress;

  /// No description provided for @boardColumnTypeProgress.
  ///
  /// In en, this message translates to:
  /// **'progress'**
  String get boardColumnTypeProgress;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Total time under each {group}'**
  String colSettingsFooterHintTimeTracking(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Average progress under each {group}'**
  String colSettingsFooterHintProgress(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Sum of numeric results under each {group}'**
  String colSettingsFooterHintFormula(String group, String groupCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Sum of mirrored numbers under each {group}'**
  String colSettingsFooterHintMirror(String group, String groupCap);

  /// No description provided for @dependencyColBlockedBy.
  ///
  /// In en, this message translates to:
  /// **'Blocked by'**
  String get dependencyColBlockedBy;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 blocker ends after this {item} starts} other{{count} blockers end after this {item} starts}}'**
  String dependencyColConflicts(int count, String item);

  /// No description provided for @dependencyColMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get dependencyColMode;

  /// No description provided for @dependencyColModeNone.
  ///
  /// In en, this message translates to:
  /// **'No constraints'**
  String get dependencyColModeNone;

  /// No description provided for @dependencyColModeNoneHint.
  ///
  /// In en, this message translates to:
  /// **'Links only; dates are never checked.'**
  String get dependencyColModeNoneHint;

  /// No description provided for @dependencyColModeFlexible.
  ///
  /// In en, this message translates to:
  /// **'Flexible'**
  String get dependencyColModeFlexible;

  /// No description provided for @dependencyColModeFlexibleHint.
  ///
  /// In en, this message translates to:
  /// **'Conflicts are flagged, nothing is refused.'**
  String get dependencyColModeFlexibleHint;

  /// No description provided for @dependencyColModeStrict.
  ///
  /// In en, this message translates to:
  /// **'Strict'**
  String get dependencyColModeStrict;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{itemsCap} can\'t start before their blockers end, and shift when a blocker moves.'**
  String dependencyColModeStrictHint(String items, String itemsCap);

  /// No description provided for @dependencyColDateColumn.
  ///
  /// In en, this message translates to:
  /// **'Date column'**
  String get dependencyColDateColumn;

  /// No description provided for @dependencyColDateAuto.
  ///
  /// In en, this message translates to:
  /// **'First timeline or date column'**
  String get dependencyColDateAuto;

  /// No description provided for @dependencyColPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Blockers of {item}'**
  String dependencyColPickTitle(String item);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Connected {boards}'**
  String connectColBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Pick up to 10 {boards} whose {items} can be linked.'**
  String connectColBoardsHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  );

  /// No description provided for @connectColTwoWay.
  ///
  /// In en, this message translates to:
  /// **'Two-way connection'**
  String get connectColTwoWay;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Adds a matching column on the connected {board} so links show on both sides.'**
  String connectColTwoWayHint(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Paired with a column on the connected {board}'**
  String connectColPaired(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Allow linking several {items}'**
  String connectColAllowMultiple(String items, String itemsCap);

  /// No description provided for @connectColRestricted.
  ///
  /// In en, this message translates to:
  /// **'{count} restricted'**
  String connectColRestricted(int count);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Pick the connected {boards} in the column settings first.'**
  String connectColNoBoards(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Search {items}'**
  String connectColSearchHint(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No matching {items}'**
  String connectColNoResults(String items, String itemsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item}} other{{count} {items}}}'**
  String connectColItems(int count, String item, String items);

  /// No description provided for @mirrorColConnectColumn.
  ///
  /// In en, this message translates to:
  /// **'Connect column'**
  String get mirrorColConnectColumn;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add a Connect {boards} column to this {board} first.'**
  String mirrorColNoConnect(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  );

  /// No description provided for @mirrorColTarget.
  ///
  /// In en, this message translates to:
  /// **'Column on {board}'**
  String mirrorColTarget(String board);

  /// No description provided for @mirrorColAggregation.
  ///
  /// In en, this message translates to:
  /// **'Show as'**
  String get mirrorColAggregation;

  /// No description provided for @mirrorColAggSum.
  ///
  /// In en, this message translates to:
  /// **'Sum'**
  String get mirrorColAggSum;

  /// No description provided for @mirrorColAggAvg.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get mirrorColAggAvg;

  /// No description provided for @mirrorColAggMin.
  ///
  /// In en, this message translates to:
  /// **'Minimum'**
  String get mirrorColAggMin;

  /// No description provided for @mirrorColAggMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum'**
  String get mirrorColAggMax;

  /// No description provided for @mirrorColAggCount.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get mirrorColAggCount;

  /// No description provided for @mirrorColAggList.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get mirrorColAggList;

  /// No description provided for @mirrorColAggBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get mirrorColAggBattery;

  /// No description provided for @mirrorColAggEarliest.
  ///
  /// In en, this message translates to:
  /// **'Earliest'**
  String get mirrorColAggEarliest;

  /// No description provided for @mirrorColAggLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get mirrorColAggLatest;

  /// No description provided for @mirrorColAggRange.
  ///
  /// In en, this message translates to:
  /// **'Range'**
  String get mirrorColAggRange;

  /// No description provided for @mirrorColAggUnion.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get mirrorColAggUnion;

  /// No description provided for @mirrorColAggJoin.
  ///
  /// In en, this message translates to:
  /// **'Joined text'**
  String get mirrorColAggJoin;

  /// No description provided for @mirrorColDone.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} done'**
  String mirrorColDone(int done, int total);

  /// No description provided for @formulaColEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Formula'**
  String get formulaColEditorTitle;

  /// No description provided for @formulaColHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. {example}'**
  String formulaColHint(String example);

  /// No description provided for @formulaColValid.
  ///
  /// In en, this message translates to:
  /// **'Valid · result: {type}'**
  String formulaColValid(String type);

  /// No description provided for @formulaColChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get formulaColChecking;

  /// No description provided for @formulaColFunctions.
  ///
  /// In en, this message translates to:
  /// **'Functions'**
  String get formulaColFunctions;

  /// No description provided for @formulaColColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get formulaColColumns;

  /// No description provided for @formulaColColumnsHint.
  ///
  /// In en, this message translates to:
  /// **'Type {brace} to reference a column.'**
  String formulaColColumnsHint(String brace);

  /// No description provided for @formulaColEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty formula: the column stays blank.'**
  String get formulaColEmpty;

  /// No description provided for @formulaColResultNumber.
  ///
  /// In en, this message translates to:
  /// **'number'**
  String get formulaColResultNumber;

  /// No description provided for @formulaColResultText.
  ///
  /// In en, this message translates to:
  /// **'text'**
  String get formulaColResultText;

  /// No description provided for @formulaColResultBoolean.
  ///
  /// In en, this message translates to:
  /// **'true/false'**
  String get formulaColResultBoolean;

  /// No description provided for @formulaColResultDate.
  ///
  /// In en, this message translates to:
  /// **'date'**
  String get formulaColResultDate;

  /// No description provided for @formulaColResultAny.
  ///
  /// In en, this message translates to:
  /// **'mixed'**
  String get formulaColResultAny;

  /// No description provided for @timeTrackStart.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get timeTrackStart;

  /// No description provided for @timeTrackStop.
  ///
  /// In en, this message translates to:
  /// **'Stop timer'**
  String get timeTrackStop;

  /// No description provided for @timeTrackAddManual.
  ///
  /// In en, this message translates to:
  /// **'Add time'**
  String get timeTrackAddManual;

  /// No description provided for @timeTrackManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Add time manually'**
  String get timeTrackManualTitle;

  /// No description provided for @timeTrackEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit time entry'**
  String get timeTrackEditTitle;

  /// No description provided for @timeTrackHours.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get timeTrackHours;

  /// No description provided for @timeTrackMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get timeTrackMinutes;

  /// No description provided for @timeTrackNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get timeTrackNote;

  /// No description provided for @timeTrackDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get timeTrackDate;

  /// No description provided for @timeTrackEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries'**
  String get timeTrackEntries;

  /// No description provided for @timeTrackNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No time logged yet'**
  String get timeTrackNoEntries;

  /// No description provided for @timeTrackRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get timeTrackRunning;

  /// No description provided for @timeTrackTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get timeTrackTotal;

  /// No description provided for @timeTrackManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get timeTrackManual;

  /// No description provided for @timeTrackDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this time entry?'**
  String get timeTrackDeleteConfirm;

  /// No description provided for @timeTrackInvalidDuration.
  ///
  /// In en, this message translates to:
  /// **'Enter a duration above zero'**
  String get timeTrackInvalidDuration;

  /// No description provided for @timeTrackOthersRunning.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 timer running} other{{count} timers running}}'**
  String timeTrackOthersRunning(int count);

  /// No description provided for @progressColColumns.
  ///
  /// In en, this message translates to:
  /// **'Status columns'**
  String get progressColColumns;

  /// No description provided for @progressColColumnsHint.
  ///
  /// In en, this message translates to:
  /// **'A column counts as complete when its label is marked done. Weights set how much each one counts.'**
  String get progressColColumnsHint;

  /// No description provided for @progressColWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get progressColWeight;

  /// No description provided for @progressColNoStatus.
  ///
  /// In en, this message translates to:
  /// **'Add a Status column first.'**
  String get progressColNoStatus;

  /// No description provided for @linksTitle.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get linksTitle;

  /// No description provided for @linksAdd.
  ///
  /// In en, this message translates to:
  /// **'Add link'**
  String get linksAdd;

  /// No description provided for @linksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No links yet. Link blockers, related work, duplicates or a parent.'**
  String get linksEmpty;

  /// No description provided for @linksTypeBlocks.
  ///
  /// In en, this message translates to:
  /// **'Blocks'**
  String get linksTypeBlocks;

  /// No description provided for @linksTypeBlockedBy.
  ///
  /// In en, this message translates to:
  /// **'Blocked by'**
  String get linksTypeBlockedBy;

  /// No description provided for @linksTypeRelates.
  ///
  /// In en, this message translates to:
  /// **'Relates to'**
  String get linksTypeRelates;

  /// No description provided for @linksTypeDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get linksTypeDuplicates;

  /// No description provided for @linksTypeDuplicatedBy.
  ///
  /// In en, this message translates to:
  /// **'Duplicated by'**
  String get linksTypeDuplicatedBy;

  /// No description provided for @linksTypeClones.
  ///
  /// In en, this message translates to:
  /// **'Clones'**
  String get linksTypeClones;

  /// No description provided for @linksTypeClonedBy.
  ///
  /// In en, this message translates to:
  /// **'Cloned by'**
  String get linksTypeClonedBy;

  /// No description provided for @linksTypeParent.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get linksTypeParent;

  /// No description provided for @linksTypeChild.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get linksTypeChild;

  /// No description provided for @linksTypeChildren.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get linksTypeChildren;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Restricted {item}'**
  String linksRestricted(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'On a {board} you can\'t see'**
  String linksRestrictedHint(String board, String boardCap);

  /// No description provided for @linksChildProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} children done'**
  String linksChildProgress(int done, int total);

  /// No description provided for @linksRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove link'**
  String get linksRemove;

  /// No description provided for @linksRemoved.
  ///
  /// In en, this message translates to:
  /// **'Link removed'**
  String get linksRemoved;

  /// No description provided for @linksAdded.
  ///
  /// In en, this message translates to:
  /// **'Link added'**
  String get linksAdded;

  /// No description provided for @linksType.
  ///
  /// In en, this message translates to:
  /// **'Link type'**
  String get linksType;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Search {boards} you can see'**
  String linksSearchHint(String boards, String boardsCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'No matching {items}'**
  String linksNoResults(String items, String itemsCap);

  /// No description provided for @linksLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load links'**
  String get linksLoadFailed;

  /// No description provided for @errLinkCycle.
  ///
  /// In en, this message translates to:
  /// **'That link would create a cycle'**
  String get errLinkCycle;

  /// No description provided for @errLinkMaxDepth.
  ///
  /// In en, this message translates to:
  /// **'A hierarchy can be at most {max} levels deep'**
  String errLinkMaxDepth(int max);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'That {item} already has a parent. Remove it first.'**
  String errLinkHasParent(String item, String itemCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'These {items} are already linked that way'**
  String errLinkDuplicate(String items, String itemsCap);

  /// No description provided for @permMenu.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permMenu;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} permissions'**
  String permTitle(String board, String boardCap);

  /// No description provided for @permIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose what members can change. Owners and admins can always edit everything.'**
  String get permIntro;

  /// No description provided for @permModeEditEverything.
  ///
  /// In en, this message translates to:
  /// **'Edit everything'**
  String get permModeEditEverything;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Members edit {items}, columns, {groups}, views and {board} settings.'**
  String permModeEditEverythingBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  );

  /// No description provided for @permModeEditContent.
  ///
  /// In en, this message translates to:
  /// **'Edit content'**
  String get permModeEditContent;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Members add and edit {items}. Only owners change columns, {groups}, views and {board} settings.'**
  String permModeEditContentBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  );

  /// No description provided for @permModeAssigned.
  ///
  /// In en, this message translates to:
  /// **'Edit assigned rows'**
  String get permModeAssigned;

  /// No description provided for @permModeAssignedBody.
  ///
  /// In en, this message translates to:
  /// **'Members edit only rows assigned to them or their team. Only owners add rows or change the structure.'**
  String get permModeAssignedBody;

  /// No description provided for @permModeViewOnly.
  ///
  /// In en, this message translates to:
  /// **'View only'**
  String get permModeViewOnly;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Only owners edit. Members can still read and post {updates}.'**
  String permModeViewOnlyBody(String updates, String updatesCap);

  /// No description provided for @permAssignedColumn.
  ///
  /// In en, this message translates to:
  /// **'Assigned through'**
  String get permAssignedColumn;

  /// No description provided for @permAssignedAnyPeople.
  ///
  /// In en, this message translates to:
  /// **'Any People column'**
  String get permAssignedAnyPeople;

  /// No description provided for @permAssignedNoPeople.
  ///
  /// In en, this message translates to:
  /// **'Add a People column so rows can be assigned.'**
  String get permAssignedNoPeople;

  /// No description provided for @permSaved.
  ///
  /// In en, this message translates to:
  /// **'Permissions updated'**
  String get permSaved;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This {board} is view-only. Only owners can make changes.'**
  String permBannerViewOnly(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'You can edit {items}. Only owners change columns, {groups} and views.'**
  String permBannerContent(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
  );

  /// No description provided for @permBannerAssigned.
  ///
  /// In en, this message translates to:
  /// **'You can edit rows assigned to you or your team.'**
  String get permBannerAssigned;

  /// No description provided for @permColumnMenu.
  ///
  /// In en, this message translates to:
  /// **'Column permissions'**
  String get permColumnMenu;

  /// No description provided for @permColumnTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions for {column}'**
  String permColumnTitle(String column);

  /// No description provided for @permColumnEdit.
  ///
  /// In en, this message translates to:
  /// **'Who can edit'**
  String get permColumnEdit;

  /// No description provided for @permColumnView.
  ///
  /// In en, this message translates to:
  /// **'Who can see'**
  String get permColumnView;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Everyone on the {board}'**
  String permEveryone(String board, String boardCap);

  /// No description provided for @permOnlySelected.
  ///
  /// In en, this message translates to:
  /// **'Only selected people and teams'**
  String get permOnlySelected;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'{boardCap} owners and admins are never restricted.'**
  String permColumnHint(String board, String boardCap);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'People who can\'t see this column don\'t get its values anywhere: {board}, search, exports or notifications.'**
  String permColumnViewHint(String board, String boardCap);

  /// No description provided for @permTeams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get permTeams;

  /// No description provided for @permPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get permPeople;

  /// No description provided for @permNoTeams.
  ///
  /// In en, this message translates to:
  /// **'No teams yet'**
  String get permNoTeams;

  /// No description provided for @permRestricted.
  ///
  /// In en, this message translates to:
  /// **'Restricted'**
  String get permRestricted;

  /// No description provided for @permColumnSaved.
  ///
  /// In en, this message translates to:
  /// **'Column permissions updated'**
  String get permColumnSaved;

  /// No description provided for @permPickSomeone.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one person or team'**
  String get permPickSomeone;

  /// No description provided for @boardTeamsTitle.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get boardTeamsTitle;

  /// No description provided for @boardTeamsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add team'**
  String get boardTeamsAdd;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add a team to this {board}'**
  String boardTeamsAddTitle(String board, String boardCap);

  /// No description provided for @boardTeamsRoleHint.
  ///
  /// In en, this message translates to:
  /// **'Everyone in the team gets this role, or their own if it is higher.'**
  String get boardTeamsRoleHint;

  /// No description provided for @boardTeamsYours.
  ///
  /// In en, this message translates to:
  /// **'Your team'**
  String get boardTeamsYours;

  /// No description provided for @boardTeamsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove team'**
  String get boardTeamsRemove;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Every team is already on this {board}'**
  String boardTeamsAllAdded(String board, String boardCap);

  /// No description provided for @colTypeGeo.
  ///
  /// In en, this message translates to:
  /// **'Geography'**
  String get colTypeGeo;

  /// No description provided for @boardColumnTypeGeo.
  ///
  /// In en, this message translates to:
  /// **'geography'**
  String get boardColumnTypeGeo;

  /// Chip text of a point geometry: latitude and longitude.
  ///
  /// In en, this message translates to:
  /// **'Point {lat}, {lng}'**
  String geoSummaryPoint(String lat, String lng);

  /// No description provided for @geoSummaryLine.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Line · 1 point} other{Line · {count} points}}'**
  String geoSummaryLine(int count);

  /// No description provided for @geoSummaryPolygon.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Polygon · 1 point} other{Polygon · {count} points}}'**
  String geoSummaryPolygon(int count);

  /// No description provided for @geoSummaryShapes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shape} other{{count} shapes}}'**
  String geoSummaryShapes(int count);

  /// No description provided for @geoModePoint.
  ///
  /// In en, this message translates to:
  /// **'Point'**
  String get geoModePoint;

  /// No description provided for @geoModeLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get geoModeLine;

  /// No description provided for @geoModePolygon.
  ///
  /// In en, this message translates to:
  /// **'Polygon'**
  String get geoModePolygon;

  /// No description provided for @geoHintPoint.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to place the point'**
  String get geoHintPoint;

  /// No description provided for @geoHintPointMove.
  ///
  /// In en, this message translates to:
  /// **'Tap elsewhere to move the point'**
  String get geoHintPointMove;

  /// No description provided for @geoHintLine.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Tap the map to add points (at least 2)} =1{1 point · add at least one more} other{{count} points}}'**
  String geoHintLine(int count);

  /// No description provided for @geoHintPolygon.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Tap the map to add corners (at least 3)} =1{1 corner · add at least 2 more} =2{2 corners · add at least one more} other{{count} corners · the shape closes when you save}}'**
  String geoHintPolygon(int count);

  /// No description provided for @geoUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo last point'**
  String get geoUndo;

  /// No description provided for @geoLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get geoLabel;

  /// No description provided for @geoLabelHint.
  ///
  /// In en, this message translates to:
  /// **'Optional, e.g. Site A'**
  String get geoLabelHint;

  /// No description provided for @boardViewTypeMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get boardViewTypeMap;

  /// No description provided for @boardViewTypeForm.
  ///
  /// In en, this message translates to:
  /// **'Form'**
  String get boardViewTypeForm;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Add a Geography column (or a Location with coordinates) to show this {board} on a map.'**
  String mapNoGeoColumns(String board, String boardCap);

  /// No description provided for @mapAddGeoColumn.
  ///
  /// In en, this message translates to:
  /// **'Add Geography column'**
  String get mapAddGeoColumn;

  /// No description provided for @mapColorBy.
  ///
  /// In en, this message translates to:
  /// **'Color by'**
  String get mapColorBy;

  /// Chip naming the column whose label colours the map shapes.
  ///
  /// In en, this message translates to:
  /// **'Color: {column}'**
  String mapColorByColumn(String column);

  /// {items} is the organisation's plural noun for items.
  ///
  /// In en, this message translates to:
  /// **'Fit to {items}'**
  String mapFitToItems(String items);

  /// No description provided for @mapWmsOverlay.
  ///
  /// In en, this message translates to:
  /// **'WMS overlay'**
  String get mapWmsOverlay;

  /// No description provided for @mapDrawOnItem.
  ///
  /// In en, this message translates to:
  /// **'Draw a location'**
  String get mapDrawOnItem;

  /// No description provided for @mapDrawPickColumn.
  ///
  /// In en, this message translates to:
  /// **'Which column?'**
  String get mapDrawPickColumn;

  /// {item} is the organisation's singular noun for an item.
  ///
  /// In en, this message translates to:
  /// **'Which {item}?'**
  String mapDrawPickItem(String item);

  /// No description provided for @mapDrawWithoutGeometry.
  ///
  /// In en, this message translates to:
  /// **'Not on the map yet'**
  String get mapDrawWithoutGeometry;

  /// No description provided for @mapDrawWithGeometry.
  ///
  /// In en, this message translates to:
  /// **'Already on the map'**
  String get mapDrawWithGeometry;

  /// {items} is the organisation's plural noun for items.
  ///
  /// In en, this message translates to:
  /// **'No {items} with a location in this view yet'**
  String mapNothingPlaced(String items);

  /// No description provided for @formSaved.
  ///
  /// In en, this message translates to:
  /// **'Form saved'**
  String get formSaved;

  /// No description provided for @formAccepting.
  ///
  /// In en, this message translates to:
  /// **'Accepting responses'**
  String get formAccepting;

  /// No description provided for @formClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get formClosed;

  /// No description provided for @formResponses.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No responses yet} =1{1 response} other{{count} responses}}'**
  String formResponses(int count);

  /// {date} is a formatted date.
  ///
  /// In en, this message translates to:
  /// **'Last response {date}'**
  String formLastResponse(String date);

  /// No description provided for @formShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get formShare;

  /// No description provided for @formPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get formPreview;

  /// No description provided for @formSectionForm.
  ///
  /// In en, this message translates to:
  /// **'Form'**
  String get formSectionForm;

  /// No description provided for @formTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get formTitle;

  /// No description provided for @formDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get formDescription;

  /// No description provided for @formThankYou.
  ///
  /// In en, this message translates to:
  /// **'Thank-you message'**
  String get formThankYou;

  /// No description provided for @formThankYouHint.
  ///
  /// In en, this message translates to:
  /// **'Shown after someone submits'**
  String get formThankYouHint;

  /// No description provided for @formTargetGroup.
  ///
  /// In en, this message translates to:
  /// **'Add responses to'**
  String get formTargetGroup;

  /// {group} is the organisation's singular noun for a group.
  ///
  /// In en, this message translates to:
  /// **'Default: first {group}'**
  String formFirstGroup(String group);

  /// No description provided for @formQuestions.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get formQuestions;

  /// No description provided for @formNoQuestions.
  ///
  /// In en, this message translates to:
  /// **'No questions yet. Add the fields people should fill in.'**
  String get formNoQuestions;

  /// No description provided for @formAddQuestion.
  ///
  /// In en, this message translates to:
  /// **'Add question'**
  String get formAddQuestion;

  /// No description provided for @formNoMoreFields.
  ///
  /// In en, this message translates to:
  /// **'Every available field is already a question'**
  String get formNoMoreFields;

  /// No description provided for @formQuestionLabel.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get formQuestionLabel;

  /// No description provided for @formQuestionHelp.
  ///
  /// In en, this message translates to:
  /// **'Help text'**
  String get formQuestionHelp;

  /// No description provided for @formRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get formRequired;

  /// No description provided for @formSectionSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get formSectionSettings;

  /// No description provided for @formAcceptResponses.
  ///
  /// In en, this message translates to:
  /// **'Accept responses'**
  String get formAcceptResponses;

  /// No description provided for @formCloseDate.
  ///
  /// In en, this message translates to:
  /// **'Close on'**
  String get formCloseDate;

  /// No description provided for @formNoCloseDate.
  ///
  /// In en, this message translates to:
  /// **'No close date'**
  String get formNoCloseDate;

  /// No description provided for @formRequireSignIn.
  ///
  /// In en, this message translates to:
  /// **'Require sign-in'**
  String get formRequireSignIn;

  /// No description provided for @formRequireSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Only members of the organisation can respond'**
  String get formRequireSignInHint;

  /// No description provided for @formAllowFiles.
  ///
  /// In en, this message translates to:
  /// **'Allow file uploads'**
  String get formAllowFiles;

  /// No description provided for @formAllowFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Up to {mb} MB per file'**
  String formAllowFilesHint(int mb);

  /// No description provided for @formShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share the form'**
  String get formShareTitle;

  /// No description provided for @formShareHint.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the link can respond in a browser, no app needed.'**
  String get formShareHint;

  /// No description provided for @formLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Form link copied'**
  String get formLinkCopied;

  /// No description provided for @formOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get formOpenInBrowser;

  /// No description provided for @formRotate.
  ///
  /// In en, this message translates to:
  /// **'Reset link'**
  String get formRotate;

  /// No description provided for @formRotateTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset the form link?'**
  String get formRotateTitle;

  /// No description provided for @formRotateBody.
  ///
  /// In en, this message translates to:
  /// **'The current link and QR code stop working. Share the new link with your respondents.'**
  String get formRotateBody;

  /// No description provided for @formPreviewChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose…'**
  String get formPreviewChoose;

  /// No description provided for @formPreviewMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on a map'**
  String get formPreviewMap;

  /// No description provided for @formPreviewFiles.
  ///
  /// In en, this message translates to:
  /// **'Attach files'**
  String get formPreviewFiles;

  /// No description provided for @formSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get formSubmit;

  /// No description provided for @orgFeatureMaps.
  ///
  /// In en, this message translates to:
  /// **'Maps'**
  String get orgFeatureMaps;

  /// No description provided for @orgFeatureForms.
  ///
  /// In en, this message translates to:
  /// **'Forms'**
  String get orgFeatureForms;

  /// No description provided for @orgMaps.
  ///
  /// In en, this message translates to:
  /// **'Maps'**
  String get orgMaps;

  /// No description provided for @orgMapsHint.
  ///
  /// In en, this message translates to:
  /// **'Map tiles are loaded from this server. For production, self-host the tiles so no requests leave your organisation.'**
  String get orgMapsHint;

  /// No description provided for @orgMapsTileUrl.
  ///
  /// In en, this message translates to:
  /// **'Tile URL template'**
  String get orgMapsTileUrl;

  /// No description provided for @orgMapsAttribution.
  ///
  /// In en, this message translates to:
  /// **'Attribution'**
  String get orgMapsAttribution;

  /// No description provided for @orgMapsWmsUrl.
  ///
  /// In en, this message translates to:
  /// **'WMS overlay URL'**
  String get orgMapsWmsUrl;

  /// No description provided for @orgMapsWmsLayers.
  ///
  /// In en, this message translates to:
  /// **'WMS layers'**
  String get orgMapsWmsLayers;

  /// No description provided for @orgMapsWmsLayersHint.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated layer names'**
  String get orgMapsWmsLayersHint;

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'This is a big {board}, so it\'s being copied in the background. You\'ll get a notification when the copy is ready.'**
  String boardDuplicateInBackground(String board);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Copying {items}… {done} of {total}'**
  String boardDuplicateProgress(String items, int done, int total);

  /// Nouns come from the organisation terminology (context.term).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy the {board}: {reason}'**
  String boardDuplicateFailed(String board, String reason);

  /// No description provided for @boardDuplicateKeepWorking.
  ///
  /// In en, this message translates to:
  /// **'Keep working'**
  String get boardDuplicateKeepWorking;

  /// No description provided for @notificationsBoardCopied.
  ///
  /// In en, this message translates to:
  /// **'Your copy \"{board}\" is ready'**
  String notificationsBoardCopied(String board);

  /// No description provided for @notificationsBoardCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Copying \"{board}\" failed'**
  String notificationsBoardCopyFailed(String board);

  /// No description provided for @autoTrigEveryEcMonth.
  ///
  /// In en, this message translates to:
  /// **'Every Ethiopian month on day {day} at {time}'**
  String autoTrigEveryEcMonth(String day, String time);

  /// No description provided for @autoTrigLastDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'On the last day of every month at {time}'**
  String autoTrigLastDayOfMonth(String time);

  /// No description provided for @autoTrigLastDayOfEcMonth.
  ///
  /// In en, this message translates to:
  /// **'On the last day of every Ethiopian month at {time}'**
  String autoTrigLastDayOfEcMonth(String time);

  /// No description provided for @autoTrigQuarterDay.
  ///
  /// In en, this message translates to:
  /// **'On day {day} of every {period} at {time}'**
  String autoTrigQuarterDay(String day, String period, String time);

  /// No description provided for @autoTrigQuarterLastDay.
  ///
  /// In en, this message translates to:
  /// **'On the last day of every {period} at {time}'**
  String autoTrigQuarterLastDay(String period, String time);

  /// No description provided for @autoPeriodQuarter.
  ///
  /// In en, this message translates to:
  /// **'quarter'**
  String get autoPeriodQuarter;

  /// No description provided for @autoPeriodEcQuarter.
  ///
  /// In en, this message translates to:
  /// **'Ethiopian quarter'**
  String get autoPeriodEcQuarter;

  /// No description provided for @autoPeriodEfyQuarter.
  ///
  /// In en, this message translates to:
  /// **'EFY quarter'**
  String get autoPeriodEfyQuarter;

  /// No description provided for @boardViewTypeTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get boardViewTypeTimeline;

  /// No description provided for @boardViewTypeWorkload.
  ///
  /// In en, this message translates to:
  /// **'Workload'**
  String get boardViewTypeWorkload;

  /// No description provided for @scheduleNoDateBody.
  ///
  /// In en, this message translates to:
  /// **'This view places {items} by their dates.\nAdd a date or timeline column on the table view to use it.'**
  String scheduleNoDateBody(String items);

  /// No description provided for @schedulePartial.
  ///
  /// In en, this message translates to:
  /// **'Showing {loaded} of {total} {items}'**
  String schedulePartial(String loaded, String total, String items);

  /// No description provided for @scheduleLoadAll.
  ///
  /// In en, this message translates to:
  /// **'Load all'**
  String get scheduleLoadAll;

  /// No description provided for @timelineZoomDay.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get timelineZoomDay;

  /// No description provided for @timelineZoomWeek.
  ///
  /// In en, this message translates to:
  /// **'Weeks'**
  String get timelineZoomWeek;

  /// No description provided for @timelineZoomMonth.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get timelineZoomMonth;

  /// No description provided for @timelineNoDates.
  ///
  /// In en, this message translates to:
  /// **'No dates'**
  String get timelineNoDates;

  /// No description provided for @workloadNoPeopleTitle.
  ///
  /// In en, this message translates to:
  /// **'No people column'**
  String get workloadNoPeopleTitle;

  /// No description provided for @workloadNoPeopleBody.
  ///
  /// In en, this message translates to:
  /// **'Workload counts {items} per person.\nAdd a people column on the table view to use it.'**
  String workloadNoPeopleBody(String items);

  /// No description provided for @workloadPeopleFrom.
  ///
  /// In en, this message translates to:
  /// **'People from'**
  String get workloadPeopleFrom;

  /// No description provided for @workloadEffortFrom.
  ///
  /// In en, this message translates to:
  /// **'Effort from'**
  String get workloadEffortFrom;

  /// No description provided for @workloadCountItems.
  ///
  /// In en, this message translates to:
  /// **'Count {items}'**
  String workloadCountItems(String items);

  /// No description provided for @workloadCapacity.
  ///
  /// In en, this message translates to:
  /// **'Capacity: {value} a week'**
  String workloadCapacity(String value);

  /// No description provided for @workloadCapacityTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly capacity per person'**
  String get workloadCapacityTitle;

  /// No description provided for @workloadLeftOut.
  ///
  /// In en, this message translates to:
  /// **'Not counted: {unscheduled} without dates, {unassigned} unassigned'**
  String workloadLeftOut(int unscheduled, int unassigned);

  /// No description provided for @workloadNobody.
  ///
  /// In en, this message translates to:
  /// **'No one to show yet'**
  String get workloadNobody;

  /// No description provided for @workloadFormerMember.
  ///
  /// In en, this message translates to:
  /// **'Former member'**
  String get workloadFormerMember;

  /// No description provided for @workloadOver.
  ///
  /// In en, this message translates to:
  /// **'Over capacity'**
  String get workloadOver;

  /// No description provided for @workloadEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier weeks'**
  String get workloadEarlier;

  /// No description provided for @workloadLater.
  ///
  /// In en, this message translates to:
  /// **'Later weeks'**
  String get workloadLater;

  /// No description provided for @workloadWeekOf.
  ///
  /// In en, this message translates to:
  /// **'Week of {date}'**
  String workloadWeekOf(String date);

  /// No description provided for @navDashboards.
  ///
  /// In en, this message translates to:
  /// **'Dashboards'**
  String get navDashboards;

  /// No description provided for @dashNew.
  ///
  /// In en, this message translates to:
  /// **'New dashboard'**
  String get dashNew;

  /// No description provided for @dashEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No dashboards yet'**
  String get dashEmptyTitle;

  /// No description provided for @dashEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'A dashboard brings numbers from several {boards} together.'**
  String dashEmptyBody(String boards);

  /// No description provided for @dashShared.
  ///
  /// In en, this message translates to:
  /// **'Shared with everyone'**
  String get dashShared;

  /// No description provided for @dashShare.
  ///
  /// In en, this message translates to:
  /// **'Share with everyone'**
  String get dashShare;

  /// No description provided for @dashRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get dashRefresh;

  /// No description provided for @dashAddWidget.
  ///
  /// In en, this message translates to:
  /// **'Add widget'**
  String get dashAddWidget;

  /// No description provided for @dashEditWidget.
  ///
  /// In en, this message translates to:
  /// **'Edit widget'**
  String get dashEditWidget;

  /// No description provided for @dashDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String dashDeleteTitle(String name);

  /// No description provided for @dashDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The {boards} it reads from are not affected.'**
  String dashDeleteBody(String boards);

  /// No description provided for @dashNoWidgetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get dashNoWidgetsTitle;

  /// No description provided for @dashNoWidgetsBody.
  ///
  /// In en, this message translates to:
  /// **'Add a widget and choose the {boards} it reads from.'**
  String dashNoWidgetsBody(String boards);

  /// No description provided for @dashUnavailableBoards.
  ///
  /// In en, this message translates to:
  /// **'{count} of the chosen {boards} not available to you'**
  String dashUnavailableBoards(int count, String boards);

  /// No description provided for @dashUnassigned.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get dashUnassigned;

  /// No description provided for @dashOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get dashOther;

  /// No description provided for @dashNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show'**
  String get dashNothing;

  /// No description provided for @dashMetricCount.
  ///
  /// In en, this message translates to:
  /// **'{itemsCap}'**
  String dashMetricCount(String itemsCap);

  /// No description provided for @dashMetricSum.
  ///
  /// In en, this message translates to:
  /// **'Sum'**
  String get dashMetricSum;

  /// No description provided for @dashMetricAverage.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get dashMetricAverage;

  /// No description provided for @dashByPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get dashByPerson;

  /// No description provided for @dashTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get dashTypeNumber;

  /// No description provided for @dashTypeChart.
  ///
  /// In en, this message translates to:
  /// **'Chart'**
  String get dashTypeChart;

  /// No description provided for @dashTypeBattery.
  ///
  /// In en, this message translates to:
  /// **'Status battery'**
  String get dashTypeBattery;

  /// No description provided for @dashShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get dashShow;

  /// No description provided for @dashGroupBy.
  ///
  /// In en, this message translates to:
  /// **'Split by'**
  String get dashGroupBy;

  /// No description provided for @dashChartBar.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get dashChartBar;

  /// No description provided for @dashChartPie.
  ///
  /// In en, this message translates to:
  /// **'Ring'**
  String get dashChartPie;

  /// No description provided for @dashWidgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get dashWidgetTitle;

  /// No description provided for @dashWidgetTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Named automatically when empty'**
  String get dashWidgetTitleHint;

  /// No description provided for @dashFullWidth.
  ///
  /// In en, this message translates to:
  /// **'Full width'**
  String get dashFullWidth;

  /// No description provided for @dashNumberColumns.
  ///
  /// In en, this message translates to:
  /// **'Number columns to use'**
  String get dashNumberColumns;

  /// No description provided for @dashMoveEarlier.
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get dashMoveEarlier;

  /// No description provided for @dashMoveLater.
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get dashMoveLater;

  /// No description provided for @authHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Trouble signing in?'**
  String get authHelpTitle;

  /// No description provided for @authHelpBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we send a 6-digit code. It works for 10 minutes.\n\nNo code? Check your spam folder and that the address is spelled correctly, then ask for a new one.\n\nInvited by your team? Use the address the invitation was sent to.'**
  String get authHelpBody;

  /// No description provided for @legalTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get legalTerms;

  /// No description provided for @legalPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get legalPrivacy;

  /// No description provided for @legalDraftNotice.
  ///
  /// In en, this message translates to:
  /// **'Draft: this text has not had a legal review yet.'**
  String get legalDraftNotice;

  /// No description provided for @statusHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Status history'**
  String get statusHistoryTitle;

  /// No description provided for @statusHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No status changes recorded yet'**
  String get statusHistoryEmpty;

  /// No description provided for @statusHistoryRemovedLabel.
  ///
  /// In en, this message translates to:
  /// **'Deleted label'**
  String get statusHistoryRemovedLabel;

  /// No description provided for @statusHistoryAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get statusHistoryAutomatic;

  /// No description provided for @statusHistoryDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String statusHistoryDays(int count);

  /// No description provided for @statusHistoryHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String statusHistoryHours(int count);

  /// No description provided for @statusHistoryMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String statusHistoryMinutes(int count);

  /// No description provided for @agileBackfill.
  ///
  /// In en, this message translates to:
  /// **'Import older status history'**
  String get agileBackfill;

  /// No description provided for @agileBackfillHint.
  ///
  /// In en, this message translates to:
  /// **'Fills reports with changes made before history was recorded. Safe to repeat.'**
  String get agileBackfillHint;

  /// No description provided for @agileBackfillDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to add} =1{1 change added} other{{count} changes added}}'**
  String agileBackfillDone(int count);

  /// No description provided for @mapGeoJsonExport.
  ///
  /// In en, this message translates to:
  /// **'Export GeoJSON'**
  String get mapGeoJsonExport;

  /// No description provided for @mapGeoJsonImport.
  ///
  /// In en, this message translates to:
  /// **'Import GeoJSON'**
  String get mapGeoJsonImport;

  /// No description provided for @mapGeoJsonInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file is not a GeoJSON FeatureCollection'**
  String get mapGeoJsonInvalid;

  /// No description provided for @mapGeoJsonProblems.
  ///
  /// In en, this message translates to:
  /// **'Some features had problems:'**
  String get mapGeoJsonProblems;

  /// No description provided for @mapGeoJsonImported.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 {item} created} other{{count} {items} created}}'**
  String mapGeoJsonImported(int count, String item, String items);

  /// No description provided for @navDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get navDocuments;

  /// No description provided for @docNew.
  ///
  /// In en, this message translates to:
  /// **'New document'**
  String get docNew;

  /// No description provided for @docEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No documents yet'**
  String get docEmptyTitle;

  /// No description provided for @docEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Write notes, plans and meeting minutes, and share them with your team.'**
  String get docEmptyBody;

  /// No description provided for @docHint.
  ///
  /// In en, this message translates to:
  /// **'Start writing. Type # for a heading, - for a list.'**
  String get docHint;

  /// No description provided for @docParagraph.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get docParagraph;

  /// No description provided for @docHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading {level}'**
  String docHeading(int level);

  /// No description provided for @docBullet.
  ///
  /// In en, this message translates to:
  /// **'Bulleted list'**
  String get docBullet;

  /// No description provided for @docNumbered.
  ///
  /// In en, this message translates to:
  /// **'Numbered list'**
  String get docNumbered;

  /// No description provided for @docCheck.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get docCheck;

  /// No description provided for @docQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get docQuote;

  /// No description provided for @docCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get docCode;

  /// No description provided for @docDivider.
  ///
  /// In en, this message translates to:
  /// **'Divider'**
  String get docDivider;

  /// No description provided for @docBlockType.
  ///
  /// In en, this message translates to:
  /// **'Kind of block'**
  String get docBlockType;

  /// No description provided for @docBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get docBold;

  /// No description provided for @docItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get docItalic;

  /// No description provided for @docStrike.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get docStrike;

  /// No description provided for @docAddBoard.
  ///
  /// In en, this message translates to:
  /// **'Link a {board}'**
  String docAddBoard(String board);

  /// No description provided for @docMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get docMoveUp;

  /// No description provided for @docMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get docMoveDown;

  /// No description provided for @docDeleteBlock.
  ///
  /// In en, this message translates to:
  /// **'Delete block'**
  String get docDeleteBlock;

  /// No description provided for @docBoardUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A {board} you cannot open'**
  String docBoardUnavailable(String board);

  /// No description provided for @docShare.
  ///
  /// In en, this message translates to:
  /// **'Who can open this'**
  String get docShare;

  /// No description provided for @docAccessPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only me'**
  String get docAccessPrivate;

  /// No description provided for @docAccessView.
  ///
  /// In en, this message translates to:
  /// **'Everyone can read'**
  String get docAccessView;

  /// No description provided for @docAccessEdit.
  ///
  /// In en, this message translates to:
  /// **'Everyone can edit'**
  String get docAccessEdit;

  /// No description provided for @docReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get docReadOnly;

  /// No description provided for @docSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get docSaving;

  /// No description provided for @docNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get docNotSaved;

  /// No description provided for @docConflict.
  ///
  /// In en, this message translates to:
  /// **'{name} changed this document while you were writing.'**
  String docConflict(String name);

  /// No description provided for @docUseTheirs.
  ///
  /// In en, this message translates to:
  /// **'Use theirs'**
  String get docUseTheirs;

  /// No description provided for @docKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get docKeepMine;

  /// No description provided for @docErrChanged.
  ///
  /// In en, this message translates to:
  /// **'Someone else changed this document. Reload it and try again.'**
  String get docErrChanged;

  /// No description provided for @docHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get docHistory;

  /// No description provided for @docHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No earlier versions yet.'**
  String get docHistoryEmpty;

  /// No description provided for @docExport.
  ///
  /// In en, this message translates to:
  /// **'Export as Markdown'**
  String get docExport;

  /// No description provided for @docDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{title}”?'**
  String docDeleteTitle(String title);

  /// No description provided for @docDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The document and its history are removed for everyone.'**
  String get docDeleteBody;

  /// No description provided for @docLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get docLeaveTitle;

  /// No description provided for @docLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'Your latest changes are not saved.'**
  String get docLeaveBody;

  /// No description provided for @docLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get docLeave;

  /// No description provided for @billTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan and billing'**
  String get billTitle;

  /// No description provided for @billBlurb.
  ///
  /// In en, this message translates to:
  /// **'Your plan, seats and invoices.'**
  String get billBlurb;

  /// No description provided for @billDemoNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo billing: no money is taken and no card is asked for.'**
  String get billDemoNotice;

  /// No description provided for @billPlanFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get billPlanFree;

  /// No description provided for @billPlanPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get billPlanPro;

  /// No description provided for @billPlanTrial.
  ///
  /// In en, this message translates to:
  /// **'Pro trial'**
  String get billPlanTrial;

  /// No description provided for @billCurrentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get billCurrentPlan;

  /// No description provided for @billEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends on {date}. It does not renew by itself.'**
  String billEnds(String date);

  /// No description provided for @billSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get billSeats;

  /// No description provided for @billSeatsNote.
  ///
  /// In en, this message translates to:
  /// **'Viewers and guests do not use a seat.'**
  String get billSeatsNote;

  /// No description provided for @billOfLimit.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit}'**
  String billOfLimit(String used, String limit);

  /// No description provided for @billUnlimited.
  ///
  /// In en, this message translates to:
  /// **'{used}, unlimited'**
  String billUnlimited(String used);

  /// No description provided for @billStartTrial.
  ///
  /// In en, this message translates to:
  /// **'Try Pro free for {days} days'**
  String billStartTrial(int days);

  /// No description provided for @billUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get billUpgrade;

  /// No description provided for @billRenew.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get billRenew;

  /// No description provided for @billAddSeats.
  ///
  /// In en, this message translates to:
  /// **'Add seats'**
  String get billAddSeats;

  /// No description provided for @billMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get billMonthly;

  /// No description provided for @billYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get billYearly;

  /// No description provided for @billPerSeat.
  ///
  /// In en, this message translates to:
  /// **'{price} per seat'**
  String billPerSeat(String price);

  /// No description provided for @billNewTotal.
  ///
  /// In en, this message translates to:
  /// **'New number of seats'**
  String get billNewTotal;

  /// No description provided for @billSeatsRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {min} to {max}'**
  String billSeatsRange(int min, int max);

  /// No description provided for @billTotal.
  ///
  /// In en, this message translates to:
  /// **'Total: {amount}'**
  String billTotal(String amount);

  /// No description provided for @billProrated.
  ///
  /// In en, this message translates to:
  /// **'You pay only for the rest of this period. The amount is shown before you pay.'**
  String get billProrated;

  /// No description provided for @billContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get billContinue;

  /// No description provided for @billPayTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}?'**
  String billPayTitle(String amount);

  /// No description provided for @billPayDemo.
  ///
  /// In en, this message translates to:
  /// **'Pay (demo)'**
  String get billPayDemo;

  /// No description provided for @billPaidToast.
  ///
  /// In en, this message translates to:
  /// **'Your plan is updated.'**
  String get billPaidToast;

  /// No description provided for @billInvoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get billInvoices;

  /// No description provided for @billNoInvoices.
  ///
  /// In en, this message translates to:
  /// **'No invoices yet.'**
  String get billNoInvoices;

  /// No description provided for @billPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billPaid;

  /// No description provided for @billPending.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get billPending;

  /// No description provided for @billInvoiceSeats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 seat} other{{count} seats}}'**
  String billInvoiceSeats(int count);

  /// No description provided for @billErrSeats.
  ///
  /// In en, this message translates to:
  /// **'Your plan includes {limit} seats and all are in use. An admin can add seats under Plan and billing.'**
  String billErrSeats(int limit);

  /// No description provided for @billErrBoards.
  ///
  /// In en, this message translates to:
  /// **'The Free plan includes {limit} {boards}. An admin can upgrade under Plan and billing.'**
  String billErrBoards(int limit, String boards);

  /// No description provided for @billErrTrialUsed.
  ///
  /// In en, this message translates to:
  /// **'The free trial has already been used.'**
  String get billErrTrialUsed;

  /// No description provided for @billErrSeatsFixed.
  ///
  /// In en, this message translates to:
  /// **'Renewing keeps the seats you have. Add seats separately.'**
  String get billErrSeatsFixed;

  /// No description provided for @billErrSeatsTooFew.
  ///
  /// In en, this message translates to:
  /// **'That is fewer seats than the people who use one.'**
  String get billErrSeatsTooFew;

  /// No description provided for @billErrInvoiceExpired.
  ///
  /// In en, this message translates to:
  /// **'This invoice is no longer valid. Start again.'**
  String get billErrInvoiceExpired;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['am', 'en', 'es', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'am':
      return AppLocalizationsAm();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
