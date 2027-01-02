// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Amharic (`am`).
class AppLocalizationsAm extends AppLocalizations {
  AppLocalizationsAm([String locale = 'am']) : super(locale);

  @override
  String get appTitle => 'Dayflow';

  @override
  String get commonCancel => 'ይቅር';

  @override
  String get commonSave => 'አስቀምጥ';

  @override
  String get commonSaved => 'ተቀምጧል';

  @override
  String get commonDelete => 'ሰርዝ';

  @override
  String get commonConfirm => 'አረጋግጥ';

  @override
  String get commonDone => 'ተጠናቋል';

  @override
  String get commonAdd => 'አክል';

  @override
  String get commonCreate => 'ፍጠር';

  @override
  String get commonRename => 'እንደገና ሰይም';

  @override
  String get commonDuplicate => 'አባዛ';

  @override
  String get commonArchive => 'በማህደር አስቀምጥ';

  @override
  String get commonRestore => 'መልስ';

  @override
  String get commonClose => 'ዝጋ';

  @override
  String get commonTryAgain => 'እንደገና ሞክር';

  @override
  String get commonNext => 'ቀጣይ';

  @override
  String get commonBack => 'ተመለስ';

  @override
  String get commonEdit => 'አርትዕ';

  @override
  String get commonSearch => 'ፈልግ';

  @override
  String get commonOk => 'እሺ';

  @override
  String get commonRemove => 'አስወግድ';

  @override
  String get commonCopy => 'ቅዳ';

  @override
  String get commonApply => 'ተግብር';

  @override
  String get commonClear => 'አጽዳ';

  @override
  String get commonSelectAll => 'ሁሉንም ምረጥ';

  @override
  String get commonMore => 'ተጨማሪ';

  @override
  String get commonOpen => 'ክፈት';

  @override
  String get commonSend => 'ላክ';

  @override
  String get commonSkip => 'ዝለል';

  @override
  String get commonContinue => 'ቀጥል';

  @override
  String get commonShowMore => 'ተጨማሪ አሳይ';

  @override
  String get commonNone => 'ምንም';

  @override
  String get commonUntitled => 'ርዕስ የሌለው';

  @override
  String get commonSomeone => 'አንድ ሰው';

  @override
  String get commonSomethingWentWrong => 'የሆነ ችግር ተፈጥሯል። እባክዎ እንደገና ይሞክሩ።';

  @override
  String get navHome => 'መነሻ';

  @override
  String get navMyWork => 'የእኔ ሥራ';

  @override
  String get navNotifications => 'ማሳወቂያዎች';

  @override
  String get navMore => 'ተጨማሪ';

  @override
  String get navSearch => 'ፈልግ';

  @override
  String navUpdateFeed(String update, String updates, String updateCap) {
    return 'የ$updateCap ፍሰት';
  }

  @override
  String get navFavorites => 'ተወዳጆች';

  @override
  String navWorkspaces(String workspacesCap) {
    return '$workspacesCap';
  }

  @override
  String get navSettings => 'ቅንብሮች';

  @override
  String get languageTitle => 'ቋንቋ';

  @override
  String get languageSystem => 'የመሣሪያው ቋንቋ';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageChinese => '中文';

  @override
  String get languageSaved => 'ቋንቋ ተቀይሯል';

  @override
  String get timeJustNow => 'አሁን';

  @override
  String timeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ከ$count ደቂቃዎች በፊት',
      one: 'ከ1 ደቂቃ በፊት',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ከ$count ሰዓታት በፊት',
      one: 'ከ1 ሰዓት በፊት',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ከ$count ቀናት በፊት',
      one: 'ከ1 ቀን በፊት',
    );
    return '$_temp0';
  }

  @override
  String timeMinutesShort(int count) {
    return '$count ደቂቃ';
  }

  @override
  String timeHoursShort(int count) {
    return '$count ሰዓት';
  }

  @override
  String timeDaysShort(int count) {
    return '$count ቀን';
  }

  @override
  String get timeYesterday => 'ትናንት';

  @override
  String get timeToday => 'ዛሬ';

  @override
  String get timeTomorrow => 'ነገ';

  @override
  String get authAccountPickerTitle => 'ለመግባት መለያ ይምረጡ';

  @override
  String authAccountPickerSubtitle(String email) {
    return 'ከሚከተለው ኢሜይል ጋር የተገናኙ በርካታ መለያዎች አግኝተናል፦\n$email';
  }

  @override
  String authAccountLastUsed(String time) {
    return 'ለመጨረሻ ጊዜ የተጠቀሙት፦ $time';
  }

  @override
  String get authCreateAccountTitle => 'መለያዎን እንፍጠር';

  @override
  String authCreateAccountSubtitle(String email) {
    return 'ለሚከተለው ኢሜይል መለያ ለመፍጠር ስምዎን እና የይለፍ ቃልዎን ያስገቡ፦\n$email';
  }

  @override
  String get authFullNameLabel => 'ሙሉ ስምዎ';

  @override
  String get authCreatePasswordLabel => 'የይለፍ ቃል ይፍጠሩ (8+ ቁምፊዎች)';

  @override
  String get authEmailSignupTitle => 'አዲስ መለያ ይፍጠሩ';

  @override
  String get authEmailLoginTitle => 'ወደ መለያዎ ይግቡ';

  @override
  String get authHelp => 'እገዛ';

  @override
  String get authContinueWithTelegram => 'በTelegram ቀጥል';

  @override
  String get authTelegramEmailTitle => 'ሊጨርሱ ነው';

  @override
  String get authTelegramEmailBlurb =>
      'Telegram የኢሜይል አድራሻዎን አያጋራም። አንድ ጊዜ ያስገቡት፤ ለማረጋገጥ ኮድ እንልካለን። ከዚያ በኋላ በTelegram ብቻ ይገባሉ።';

  @override
  String get authTelegramOpened =>
      'በአሳሽዎ ውስጥ በTelegram መግባቱን ይጨርሱ። ወደዚህ በራስ-ሰር ይመለሳሉ።';

  @override
  String get authOr => 'ወይም';

  @override
  String get authEmailLabel => 'የኢሜይል አድራሻ';

  @override
  String get authEmailHint => 'የሥራ ኢሜይል አድራሻዎን ያስገቡ';

  @override
  String get authCreateAccountButton => 'መለያ ፍጠር';

  @override
  String get authContinueWithEmail => 'በኢሜይል ቀጥል';

  @override
  String get authOtpTitle => 'ኢሜይል ልከንልዎታል';

  @override
  String authOtpSubtitle(String email) {
    return 'እባክዎ ወደሚከተለው ኢሜይል የላክነውን የማረጋገጫ ኮድ ያስገቡ፦\n$email';
  }

  @override
  String authOtpDevCode(String code) {
    return 'የገንቢ ኮድ፦ $code';
  }

  @override
  String authOtpResendIn(int seconds) {
    return 'ኢሜይል አልደረሰዎትም? እንደገና ይላኩ ($seconds ሰከንድ)';
  }

  @override
  String get authOtpResend => 'ኮዱን እንደገና ላክ';

  @override
  String get authPasswordTitle => 'የይለፍ ቃልዎን ያስገቡ';

  @override
  String authLoggingInAs(String email) {
    return 'በሚከተለው መለያ እየገቡ ነው፦\n$email';
  }

  @override
  String get authPasswordLabel => 'የይለፍ ቃል';

  @override
  String get authLogIn => 'ግባ';

  @override
  String get authEmailCodeInstead => 'በምትኩ የአንድ ጊዜ ኮድ በኢሜይል ላክልኝ';

  @override
  String get onboardingDoneTitle => 'ተጠናቋል!';

  @override
  String onboardingDoneSubtitle(String workspace, String workspaceCap) {
    return 'የእርስዎ $workspace ዝግጁ ነው።\nሥራዎን እናስጀምር።';
  }

  @override
  String get onboardingStartExploring => 'ማሰስ ጀምር';

  @override
  String get onboardingNotificationsTitle => 'ሲጠቀሱ እንዲያውቁ ማሳወቂያዎችን ይፍቀዱ';

  @override
  String get onboardingNotificationsSubtitle =>
      'በማንኛውም ጊዜ ለአፍታ ማቆም ወይም ማጥፋት ይችላሉ';

  @override
  String onboardingHereFor(String slot) {
    return 'የምጠቀምበት ዓላማ፦ $slot';
  }

  @override
  String onboardingWantToManage(String slot) {
    return 'ማስተዳደር የምፈልገው፦ $slot';
  }

  @override
  String onboardingMainlyWorkOn(String slot) {
    return 'በዋናነት የምሠራው፦ $slot';
  }

  @override
  String get onboardingUseForWork => 'ሥራ';

  @override
  String get onboardingUseForPersonal => 'የግል';

  @override
  String get onboardingUseForSchool => 'ትምህርት ቤት';

  @override
  String get onboardingManageMoreWorkflows => 'ተጨማሪ የሥራ ፍሰቶች';

  @override
  String get onboardingManageConstruction => 'ግንባታ';

  @override
  String get onboardingManageOperations => 'የሥራ ክንውኖች';

  @override
  String get onboardingManageProductManagement => 'የምርት አስተዳደር';

  @override
  String get onboardingManageHrRecruiting => 'የሰው ሀብት እና ቅጥር';

  @override
  String get onboardingWorkTaskManagement => 'የተግባር አስተዳደር';

  @override
  String get onboardingWorkBusinessOperations => 'የንግድ ሥራ ክንውኖች';

  @override
  String get onboardingWorkClientProjects => 'የደንበኛ ፕሮጀክቶች';

  @override
  String get onboardingWorkContentCalendar => 'የይዘት የቀን መቁጠሪያ';

  @override
  String get onboardingWorkEventManagement => 'የዝግጅት አስተዳደር';

  @override
  String get onboardingWorkDigitalAssetManagement => 'የዲጂታል ሀብት አስተዳደር';

  @override
  String get onboardingWorkRequestsAndApprovals => 'ጥያቄዎች እና ይሁንታዎች';

  @override
  String get onboardingWorkResourceManagement => 'የሀብት አስተዳደር';

  @override
  String get onboardingWorkPortfolioManagement => 'የፖርትፎሊዮ አስተዳደር';

  @override
  String get onboardingWorkGoalsAndStrategy => 'ግቦች እና ስትራቴጂ';

  @override
  String get onboardingTermsNotice => 'በመመዝገብ የአጠቃቀም ውሎችን እና የግላዊነት ፖሊሲን ይቀበላሉ';

  @override
  String get onboardingCreateAccount => 'መለያዎን ይፍጠሩ';

  @override
  String get welcomeTagline => 'ሥራዎን በማንኛውም ጊዜ፣ በየትኛውም ቦታ ያከናውኑ';

  @override
  String get welcomeCreateAccount => 'አዲስ መለያ ፍጠር';

  @override
  String get inviteJoining => 'ቡድኑን እየተቀላቀሉ ነው…';

  @override
  String get inviteFailedTitle => 'ይህን ግብዣ መጠቀም አልተቻለም';

  @override
  String get inviteGoHome => 'ወደ መነሻ ሂድ';

  @override
  String get inviteJoinedTeam => 'ቡድኑን ተቀላቅለዋል!';

  @override
  String inviteWelcomeTo(String account) {
    return 'እንኳን ወደ $account በደህና መጡ!';
  }

  @override
  String inviteAllSet(String boards, String boardsCap) {
    return 'ሁሉም ዝግጁ ነው — የቡድኑ $boards እየጠበቁዎት ነው።';
  }

  @override
  String get inviteTakeMeThere => 'ወደዚያ ውሰደኝ';

  @override
  String get supportTitle => 'እገዛ እና ድጋፍ';

  @override
  String get supportFaqHeader => 'በተደጋጋሚ የሚጠየቁ';

  @override
  String get supportFaqInviteQuestion => 'ቡድኔን እንዴት እጋብዛለሁ?';

  @override
  String get supportFaqInviteAnswer =>
      'ተጨማሪ → አባላት እና ግብዣዎች የሚለውን ይክፈቱና ኢሜይላቸውን ያስገቡ። የግብዣ አገናኝ በኢሜይል ይደርሳቸዋል፤ Dayflow በተጫነበት ስልክ ላይ ሲከፍቱት በቀጥታ መለያዎን ይቀላቀላሉ።';

  @override
  String supportFaqBoardTypesQuestion(String board, String boardCap) {
    return 'በ$board ዓይነቶች መካከል ያለው ልዩነት ምንድን ነው?';
  }

  @override
  String supportFaqBoardTypesAnswer(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'ዋና $boards በመለያው ውስጥ ላሉ ሁሉ ይታያሉ። የግል እና ሊጋሩ የሚችሉ $boards የሚታዩት ለ$board አባላት እና ለመለያው አስተዳዳሪዎች ብቻ ነው።';
  }

  @override
  String get supportFaqNotificationsQuestion => 'ማሳወቂያዎቼ ከየት ነው የሚመጡት?';

  @override
  String supportFaqNotificationsAnswer(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'አንድ ሰው በ@ ሲጠቅስዎ፣ ለእርስዎ $update ምላሽ ሲሰጥ ወይም ለአንድ $item ሲመድብዎ ማሳወቂያ ይደርስዎታል። የእነዚህን የኢሜይል መልእክቶች በቅንብሮች → ማሳወቂያዎች ውስጥ ማጥፋት ይችላሉ።';
  }

  @override
  String get supportFaqMyWorkQuestion => 'የእኔ ሥራ ክፍሎቹን እንዴት ይወስናል?';

  @override
  String supportFaqMyWorkAnswer(
    String item,
    String itemCap,
    String boards,
    String boardsCap,
  ) {
    return 'የእኔ ሥራ ሊያዩዋቸው በሚችሉ ሁሉም $boards ውስጥ በሰዎች ዓምድ በኩል ለእርስዎ የተመደበውን እያንዳንዱን $item ይሰበስባል፤ በ$item ቀን መሠረትም ያደራጃቸዋል፦ ጊዜው ያለፈበት፣ ዛሬ፣ በዚህ ሳምንት፣ በኋላ ወይም ቀን የሌለው።';
  }

  @override
  String get supportFaqOfflineQuestion => 'Dayflowን ከመስመር ውጭ መጠቀም እችላለሁ?';

  @override
  String supportFaqOfflineAnswer(String boards, String boardsCap) {
    return 'Dayflow ሥራን ለመጫን እና ለማስቀመጥ ግንኙነት ያስፈልገዋል። የቀጥታ ዝማኔዎች ግንኙነት ከተቋረጠ፣ ግንኙነቱ እስኪመለስ ድረስ $boards በየግማሽ ደቂቃው በራስ-ሰር ይታደሳሉ።';
  }

  @override
  String supportFaqExportQuestion(String board, String boardCap) {
    return '$board እንዴት ወደ ውጭ መላክ እችላለሁ?';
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
    return 'የሚፈልጉትን $board ይክፈቱ፣ የ⋮ ምናሌውን ይንኩ እና “ወደ CSV ላክ” የሚለውን ይምረጡ። ፋይሉ እያንዳንዱን $group፣ $item እና ዓምድ ያካትታል።';
  }

  @override
  String get supportStillStuck => 'አሁንም እገዛ ያስፈልግዎታል?';

  @override
  String get supportContactUs => 'ያግኙን';

  @override
  String get supportContactHint => 'ምን እንደተፈጠረ ወይም ምን እንደሚያስፈልግዎ ይንገሩን';

  @override
  String get supportMessageSent => 'እናመሰግናለን — መልእክትዎ ተልኳል';

  @override
  String get supportContactSubtitle => 'ችግር ያሳውቁ ወይም ጥያቄ ይጠይቁ — ለቡድኑ ይደርሳል።';

  @override
  String moreAccountRole(String account, String role) {
    return '$account · $role';
  }

  @override
  String moreUpdateFeed(String update, String updateCap) {
    return 'የ$updateCap ፍሰት';
  }

  @override
  String moreNewBoard(String board) {
    return 'አዲስ $board';
  }

  @override
  String get moreMembers => 'አባላት እና ግብዣዎች';

  @override
  String get moreArchive => 'ማህደር እና መጣያ';

  @override
  String get moreAcceptInvite => 'ግብዣ ተቀበል';

  @override
  String get moreAcceptInviteBody => 'የተላከልዎትን የግብዣ አገናኝ ይለጥፉ።';

  @override
  String get moreJoin => 'ተቀላቀል';

  @override
  String moreJoinedAs(String account, String role) {
    return 'በ$role ሚና ወደ $account ተቀላቅለዋል';
  }

  @override
  String get widgetShowPassword => 'የይለፍ ቃል አሳይ';

  @override
  String get widgetHidePassword => 'የይለፍ ቃል ደብቅ';

  @override
  String get settingsYourName => 'ስምዎ';

  @override
  String get settingsPhotoUpdated => 'የመገለጫ ፎቶ ተቀይሯል';

  @override
  String get settingsChangePhoto => 'የመገለጫ ፎቶ ቀይር';

  @override
  String get settingsChangePassword => 'የይለፍ ቃል ቀይር';

  @override
  String get settingsCurrentPassword => 'የአሁኑ የይለፍ ቃል';

  @override
  String get settingsNewPassword => 'አዲስ የይለፍ ቃል (8+ ቁምፊዎች)';

  @override
  String get settingsChangePasswordNote =>
      'የይለፍ ቃልዎን መቀየር ከሌሎች ክፍለ-ጊዜዎችዎ ያስወጣዎታል።';

  @override
  String get settingsChange => 'ቀይር';

  @override
  String get settingsPasswordChanged => 'የይለፍ ቃል ተቀይሯል';

  @override
  String get settingsSendFeedback => 'አስተያየት ላክ';

  @override
  String get settingsFeedbackHint => 'ምን ማለት ይፈልጋሉ?';

  @override
  String get settingsFeedbackSent => 'ጥያቄዎ ተልኳል';

  @override
  String settingsDeleteAccountTitle(String name) {
    return '$name ይሰረዝ?';
  }

  @override
  String settingsDeleteAccountBody(int days, String boards, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'በ$days ቀናት',
      one: 'በ1 ቀን',
    );
    return 'በዚህ መለያ ውስጥ ያለው ሁሉ — $boards፣ $items፣ ፋይሎች እና አባላት — $_temp0 ውስጥ እስከመጨረሻው ይሰረዛል። እስከዚያ ድረስ ማንኛውም አስተዳዳሪ ከዚህ ገጽ ስረዛውን ማስቀረት ይችላል።';
  }

  @override
  String get settingsKeepAccount => 'መለያውን አቆይ';

  @override
  String get settingsScheduleDeletion => 'ስረዛ ቀጠሮ አስይዝ';

  @override
  String settingsDeletionScheduled(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'ስረዛ ቀጠሮ ተይዟል — በሚቀጥሉት $days ቀናት ውስጥ በማንኛውም ጊዜ ማስቀረት ይችላሉ',
      one: 'ስረዛ ቀጠሮ ተይዟል — በሚቀጥለው 1 ቀን ውስጥ በማንኛውም ጊዜ ማስቀረት ይችላሉ',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeletionCancelled => 'ስረዛው ቀርቷል — መለያው ይቆያል';

  @override
  String get settingsSetStatus => 'ሁኔታዎን ያዘጋጁ';

  @override
  String get settingsStatusNone => 'ሁኔታ የለም';

  @override
  String get settingsStatusWorkingFromHome => 'ከቤት በመሥራት ላይ';

  @override
  String get settingsStatusOutSick => 'በሕመም ላይ';

  @override
  String get settingsStatusOnBreak => 'በእረፍት ላይ';

  @override
  String get settingsStatusOutOfOffice => 'ከቢሮ ውጭ';

  @override
  String get settingsStatusWorkingOutside => 'በመስክ ሥራ ላይ';

  @override
  String get settingsStatusFamilyTime => 'የቤተሰብ ጊዜ';

  @override
  String get settingsStatusDoNotDisturb => 'አይረብሹኝ';

  @override
  String get settingsRoleAdmin => 'አስተዳዳሪ';

  @override
  String get settingsRoleMember => 'አባል';

  @override
  String get settingsRoleViewer => 'ተመልካች';

  @override
  String get settingsRoleGuest => 'እንግዳ';

  @override
  String get settingsProfile => 'መገለጫ';

  @override
  String get settingsName => 'ስም';

  @override
  String get settingsStatus => 'ሁኔታ';

  @override
  String get settingsEmail => 'ኢሜይል';

  @override
  String get settingsPassword => 'የይለፍ ቃል';

  @override
  String get settingsNotificationsSection => 'ማሳወቂያዎች';

  @override
  String get settingsPushNotifications => 'የፑሽ ማሳወቂያዎች';

  @override
  String get settingsPushNotificationsSubtitle => 'መጠቀሶች፣ ምደባዎች እና ምላሾች';

  @override
  String get settingsEmailNotifications => 'የኢሜይል ማሳወቂያዎች';

  @override
  String get settingsEmailNotificationsSubtitle => 'በማይኖሩበት ጊዜ ማጠቃለያ';

  @override
  String get settingsPreferences => 'ምርጫዎች';

  @override
  String get settingsSupport => 'ድጋፍ';

  @override
  String get settingsAccount => 'መለያ';

  @override
  String get settingsYourRole => 'የእርስዎ ሚና';

  @override
  String get settingsMembers => 'አባላት';

  @override
  String get settingsManage => 'አስተዳድር';

  @override
  String get settingsSwitchAccount => 'መለያ ቀይር';

  @override
  String settingsSwitchedTo(String name) {
    return 'ወደ $name ተቀይሯል';
  }

  @override
  String get settingsDangerZone => 'አደገኛ ቀጠና';

  @override
  String get settingsDeleteThisAccount => 'ይህን መለያ ሰርዝ';

  @override
  String settingsGracePeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'የ$days ቀናት የእፎይታ ጊዜ',
      one: 'የ1 ቀን የእፎይታ ጊዜ',
    );
    return '$_temp0';
  }

  @override
  String settingsDeletionDate(String date) {
    return 'ይህ መለያ በ$date እስከመጨረሻው ይሰረዛል።';
  }

  @override
  String get settingsCancelDeletion => 'ስረዛን አስቀር';

  @override
  String get settingsLogOut => 'ውጣ';

  @override
  String get boardViewTypeTable => 'ሰንጠረዥ';

  @override
  String get boardViewTypeList => 'ዝርዝር';

  @override
  String get boardViewTypeKanban => 'ካንባን';

  @override
  String get boardViewTypeCalendar => 'የቀን መቁጠሪያ';

  @override
  String get boardViewTypeDashboard => 'ዳሽቦርድ';

  @override
  String get boardTableViewTooltip => 'የሰንጠረዥ እይታ';

  @override
  String get boardBackToTable => 'ወደ ሰንጠረዥ ተመለስ';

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
    return 'ይህን $board ማየት ብቻ ነው የሚችሉት';
  }

  @override
  String get boardFieldName => 'ስም';

  @override
  String get boardViewsTitle => 'እይታዎች';

  @override
  String get boardNewView => 'አዲስ እይታ';

  @override
  String boardNoSavedViews(String item, String itemCap) {
    return 'እስካሁን የተቀመጡ እይታዎች የሉም። ሰንጠረዡ እያንዳንዱን $item ያሳያል።';
  }

  @override
  String get boardViewOptions => 'የእይታ አማራጮች';

  @override
  String get boardViewSetDefault => 'ነባሪ አድርግ';

  @override
  String boardViewKeepOne(String board, String boardCap) {
    return 'አንድ $board ቢያንስ አንድ እይታ ሊኖረው ይገባል';
  }

  @override
  String get boardRenameView => 'እይታን እንደገና ሰይም';

  @override
  String boardDeleteViewTitle(String name) {
    return '\"$name\" ይሰረዝ?';
  }

  @override
  String boardDeleteViewBody(String items, String itemsCap) {
    return 'ማጣሪያዎቹ፣ ድርደራው እና የዓምድ ቅንብሮቹ ይጠፋሉ። $itemsCap አይነኩም።';
  }

  @override
  String get boardCreateView => 'እይታ ፍጠር';

  @override
  String get boardDuplicateModeStructure => 'መዋቅር ብቻ';

  @override
  String boardDuplicateModeStructureBlurb(
    String groups,
    String groupsCap,
    String items,
    String itemsCap,
  ) {
    return 'ዓምዶች፣ $groups እና እይታዎች — $items አይካተቱም';
  }

  @override
  String boardDuplicateModeItems(String items, String itemsCap) {
    return 'መዋቅር እና $items';
  }

  @override
  String boardDuplicateModeItemsBlurb(
    String item,
    String itemCap,
    String subitem,
    String subitemCap,
  ) {
    return 'ከላይ ያሉት ሁሉ እና እያንዳንዱ $item እና $subitem';
  }

  @override
  String boardDuplicateModeItemsAndUpdates(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'መዋቅር፣ $items እና $updates';
  }

  @override
  String boardDuplicateModeItemsAndUpdatesBlurb(String item, String itemCap) {
    return 'የእያንዳንዱን $item ውይይትም ይቀዳል';
  }

  @override
  String boardDuplicatedAs(String name) {
    return '\"$name\" በሚል ስም ተባዝቷል';
  }

  @override
  String boardDuplicateCopyName(String name) {
    return '$name (ቅጂ)';
  }

  @override
  String boardDuplicateTitle(String board, String boardCap) {
    return '$board አባዛ';
  }

  @override
  String get boardDuplicateWhatToCopy => 'ምን ይቀዳ';

  @override
  String get boardSavedAsTemplate => 'እንደ አብነት ተቀምጧል';

  @override
  String get boardSaveAsTemplateTitle => 'እንደ አብነት አስቀምጥ';

  @override
  String boardSaveAsTemplateSubtitle(String board, String boardCap) {
    return 'በመለያዎ ውስጥ ያለ ማንኛውም ሰው ከዚህ አብነት $board መፍጠር ይችላል';
  }

  @override
  String get boardTemplateNameLabel => 'የአብነት ስም';

  @override
  String get boardTemplateDescriptionLabel => 'መግለጫ (አማራጭ)';

  @override
  String boardTemplateIncludeItems(String items, String itemsCap) {
    return '$items አካትት';
  }

  @override
  String boardTemplateNoItems(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return 'ይህ $board እስካሁን $items የሉትም';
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
      other: '$count $items እንደ ናሙና ረድፎች ይቀዳሉ ($subitems ወይም $updates አይካተቱም)',
      one: '1 $item እንደ ናሙና ረድፍ ይቀዳል ($subitems ወይም $updates አይካተቱም)',
    );
    return '$_temp0';
  }

  @override
  String get boardSaveTemplateButton => 'አብነት አስቀምጥ';

  @override
  String boardMovedTo(String board) {
    return 'ወደ $board ተዛውሯል';
  }

  @override
  String boardMoveToAnotherBoard(String board, String boardCap) {
    return 'ወደ ሌላ $board አዛውር';
  }

  @override
  String boardQuotedName(String name) {
    return '\"$name\"';
  }

  @override
  String boardSearchBoards(String boards, String boardsCap) {
    return '$boards ፈልግ';
  }

  @override
  String boardMoveNoOtherBoard(
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return 'ይህን $item የሚያዛውሩበት ሌላ $board የለም።';
  }

  @override
  String boardMoveNoBoardsMatch(String query, String boards, String boardsCap) {
    return 'ከ\"$query\" ጋር የሚዛመዱ $boards የሉም።';
  }

  @override
  String boardMoveToTitle(String board) {
    return 'ወደ $board አዛውር';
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
    return 'ያ $board እስካሁን $groups የሉትም።';
  }

  @override
  String get boardMoveWhatMoves => 'ምን ይዛወራል';

  @override
  String boardMoveNoValues(String item, String itemCap) {
    return 'የ$item ስም ይዛወራል፤ የሚተላለፉ የዓምድ እሴቶች የሉትም።';
  }

  @override
  String boardMoveColumnLost(String column) {
    return '$column ይጠፋል';
  }

  @override
  String boardMoveNoMatchingColumn(String type, String board) {
    return 'በ$board ላይ ተዛማጅ $type ዓምድ የለም';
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
          '$count $subitems አብረው ይዛወራሉ፤ ከመድረሻው $board የ$subitem ዓምዶች ጋር ይዛመዳሉ።',
      one: '1 $subitem አብሮ ይዛወራል፤ ከመድረሻው $board የ$subitem ዓምዶች ጋር ይዛመዳል።',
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
    return '$updatesCap፣ ፋይሎች እና እንቅስቃሴዎች ከ$item ጋር አብረው ይዛወራሉ።';
  }

  @override
  String get boardMove => 'አዛውር';

  @override
  String get boardColumnTypeStatus => 'ሁኔታ';

  @override
  String get boardColumnTypePeople => 'ሰዎች';

  @override
  String get boardColumnTypeDate => 'ቀን';

  @override
  String get boardColumnTypeTimeline => 'የጊዜ መስመር';

  @override
  String get boardColumnTypeText => 'ጽሑፍ';

  @override
  String get boardColumnTypeLongText => 'ረጅም ጽሑፍ';

  @override
  String get boardColumnTypeNumber => 'ቁጥር';

  @override
  String get boardColumnTypeCheckbox => 'ምልክት ሳጥን';

  @override
  String get boardColumnTypeDropdown => 'ተቆልቋይ';

  @override
  String get boardColumnTypeTags => 'መለያ ቃላት';

  @override
  String get boardColumnTypeLink => 'አገናኝ';

  @override
  String get boardColumnTypeEmail => 'ኢሜይል';

  @override
  String get boardColumnTypePhone => 'ስልክ';

  @override
  String get boardColumnTypeLocation => 'አካባቢ';

  @override
  String get boardColumnTypeFiles => 'ፋይሎች';

  @override
  String get boardColumnTypeRating => 'ደረጃ';

  @override
  String get boardColumnTypeVote => 'ድምፅ';

  @override
  String boardColumnTypeItemId(String item, String itemCap) {
    return 'የ$item መታወቂያ';
  }

  @override
  String get boardColumnTypeCreationLog => 'የአፈጣጠር መዝገብ';

  @override
  String get boardColumnTypeLastUpdated => 'መጨረሻ የተሻሻለበት';

  @override
  String get boardColumnTypeAutoNumber => 'ራስ-ሰር ቁጥር';

  @override
  String get boardKanbanLanesBy => 'መስመሮች በ፦';

  @override
  String get boardKanbanFilteredByView => 'በእይታ ተጣርቷል';

  @override
  String boardKanbanNoValueLane(String column) {
    return '$column የሌላቸው';
  }

  @override
  String get boardKanbanDropHere => 'እዚህ ጣል';

  @override
  String get boardKanbanEmptyLane => 'ባዶ';

  @override
  String get boardKanbanNoStatusTitle => 'የሁኔታ ዓምድ የለም';

  @override
  String get boardKanbanNoStatusBody =>
      'የካንባን መስመሮች ከሁኔታ ወይም ከተቆልቋይ ዓምድ ይመጣሉ።\nይህን ለመጠቀም በሰንጠረዥ እይታ ላይ አንዱን ያክሉ።';

  @override
  String get boardCalendarDatesFrom => 'ቀኖች ከ፦';

  @override
  String boardCalendarSelectDay(String items, String itemsCap) {
    return 'የዕለቱን $items ለማየት ቀን ይምረጡ';
  }

  @override
  String boardCalendarNothingDue(String date) {
    return '$date የማብቂያ ቀን ያለው ምንም የለም';
  }

  @override
  String get boardCalendarPreviousMonth => 'ያለፈው ወር';

  @override
  String get boardCalendarNextMonth => 'የሚቀጥለው ወር';

  @override
  String get boardCalendarNoDateTitle => 'የቀን ዓምድ የለም';

  @override
  String boardCalendarNoDateBody(String items, String itemsCap) {
    return 'የቀን መቁጠሪያው $items በቀን ዓምዳቸው መሠረት ያስቀምጣል።\nይህን ለመጠቀም በሰንጠረዥ እይታ ላይ አንዱን ያክሉ።';
  }

  @override
  String get boardDashboardEmptyTitle => 'እስካሁን በገበታ የሚታይ ምንም የለም';

  @override
  String boardDashboardEmptyBody(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return 'ወደ $board $items ያክሉ፤ ይህ ዳሽቦርድ በራሱ ይሞላል።';
  }

  @override
  String boardDashboardItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get boardDashboardDone => 'ተጠናቋል';

  @override
  String boardDashboardDoneOf(int done, int total) {
    return 'ከ$total ውስጥ $done';
  }

  @override
  String get boardDashboardOverdue => 'ጊዜው ያለፈበት';

  @override
  String get boardDashboardStatus => 'ሁኔታ';

  @override
  String boardDashboardItemsPerGroup(
    String items,
    String itemsCap,
    String group,
    String groupCap,
  ) {
    return '$itemsCap በየ$group';
  }

  @override
  String get boardDashboardNumbers => 'ቁጥሮች';

  @override
  String boardDashboardSum(String value) {
    return 'Σ $value';
  }

  @override
  String boardDashboardAverage(String value) {
    return 'አማካይ $value';
  }

  @override
  String get boardDashboardComingUp => 'በቅርቡ የሚመጡ';

  @override
  String boardDashboardNothingScheduled(String items, String itemsCap) {
    return 'የታቀደ ምንም የለም — ቀን ያላቸው $items እዚህ ይታያሉ።';
  }

  @override
  String get boardTypeMain => 'ዋና';

  @override
  String get boardTypeMainDescription => 'በመለያዎ ውስጥ ላሉ ሁሉ ይታያል';

  @override
  String get boardTypePrivate => 'የግል';

  @override
  String get boardTypePrivateDescription => 'የሚጋብዟቸው ሰዎች ብቻ ማየት ይችላሉ';

  @override
  String get boardTypeShareable => 'ሊጋራ የሚችል';

  @override
  String boardTypeShareableDescription(String board, String boardCap) {
    return 'በግብዣ ብቻ — እንግዶች ሊቀላቀሉት የሚችሉት የ$board ዓይነት';
  }

  @override
  String boardDeleteTemplateTitle(String name) {
    return '\"$name\" አብነት ይሰረዝ?';
  }

  @override
  String boardDeleteTemplateBody(String boards, String boardsCap) {
    return 'ከዚህ አብነት አስቀድመው የተፈጠሩ $boardsCap አይነኩም።';
  }

  @override
  String get boardTemplateDeleted => 'አብነቱ ተሰርዟል';

  @override
  String boardNewBoardTitle(String board) {
    return 'አዲስ $board';
  }

  @override
  String boardNameLabel(String board, String boardCap) {
    return 'የ$boardCap ስም';
  }

  @override
  String get boardNameHint => 'ለምሳሌ፦ የዘመቻ መከታተያ';

  @override
  String boardWorkspaceLabel(String workspaceCap) {
    return '$workspaceCap';
  }

  @override
  String get boardPrivacy => 'ግላዊነት';

  @override
  String get boardStartFromTemplate => 'ከአብነት ጀምር';

  @override
  String get boardYourTemplates => 'የእርስዎ አብነቶች';

  @override
  String boardYourTemplatesSubtitle(String boards, String boardsCap) {
    return 'በዚህ መለያ ካሉ $boards የተቀመጡ';
  }

  @override
  String boardCreateBoard(String board) {
    return '$board ፍጠር';
  }

  @override
  String boardTemplateColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ዓምዶች',
      one: '1 ዓምድ',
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
    return 'በ$name የተዘጋጀ';
  }

  @override
  String get boardTemplateCustom => 'ብጁ';

  @override
  String get boardTemplateOptions => 'የአብነት አማራጮች';

  @override
  String get boardDeleteTemplate => 'አብነት ሰርዝ';

  @override
  String get boardBatchSetStatus => 'ሁኔታ ወስን';

  @override
  String get boardBatchAssign => 'መድብ';

  @override
  String get boardPeoplePickerTitle => 'ሰዎች';

  @override
  String get boardPeoplePickerMe => 'እኔ';

  @override
  String get boardPeoplePickerMeSubtitle => 'እይታውን የሚመለከተው ማንኛውም ሰው';

  @override
  String boardPeoplePickerEmpty(String board, String boardCap) {
    return 'እስካሁን ወደዚህ $board የታከለ ሰው የለም።';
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
    return '$_temp0 · $done ተጠናቋል';
  }

  @override
  String boardAddSubitem(String subitem) {
    return '$subitem አክል';
  }

  @override
  String boardSubitemOptions(String subitem, String subitemCap) {
    return 'የ$subitemCap አማራጮች';
  }

  @override
  String get boardRoleOwner => 'ባለቤት';

  @override
  String boardRoleOwnerDescription(String board, String boardCap) {
    return 'አባላትን፣ ቅንብሮችን እና የ$board ዓይነቱን ያስተዳድራል';
  }

  @override
  String get boardRoleMember => 'አባል';

  @override
  String boardRoleMemberDescription(String board, String boardCap) {
    return 'በ$board ላይ ያለውን ሁሉ ያርትዓል';
  }

  @override
  String get boardRoleViewer => 'ተመልካች';

  @override
  String boardRoleViewerDescription(String board, String boardCap) {
    return 'በዚህ $board ላይ ማየት ብቻ';
  }

  @override
  String get boardRolePillOwner => 'ባለቤት';

  @override
  String get boardRolePillMember => 'አባል';

  @override
  String get boardRolePillViewer => 'ተመልካች';

  @override
  String boardMembersEveryoneAdded(String board, String boardCap) {
    return 'በመለያው ውስጥ ያሉ ሁሉም አስቀድመው በዚህ $board ውስጥ አሉ';
  }

  @override
  String boardMembersAddToBoard(String board, String boardCap) {
    return 'ወደ $board አክል';
  }

  @override
  String boardMembersCannotOwn(String boards, String boardsCap) {
    return 'የመለያ ተመልካቾች እና እንግዶች የ$boards ባለቤት መሆን አይችሉም';
  }

  @override
  String boardMembersLeave(String board, String boardCap) {
    return 'ከ$board ውጣ';
  }

  @override
  String boardMembersRemove(String board, String boardCap) {
    return 'ከ$board አስወግድ';
  }

  @override
  String boardMembersYouLeft(String board, String boardCap) {
    return 'ከ$board ወጥተዋል';
  }

  @override
  String boardMembersTitle(String board, String boardCap) {
    return 'የ$boardCap አባላት';
  }

  @override
  String get boardMembersAddSomeone => 'ሰው አክል';

  @override
  String boardMembersManageHint(String board, String boardCap) {
    return 'ይህን ዝርዝር መቀየር የሚችሉት የ$board ባለቤቶች እና የመለያ አስተዳዳሪዎች ብቻ ናቸው።';
  }

  @override
  String boardMembersYou(String name) {
    return '$name (እርስዎ)';
  }

  @override
  String boardDiscussionTitle(String board, String boardCap) {
    return 'የ$boardCap ውይይት';
  }

  @override
  String boardDiscussionEmptyTitle(String board, String boardCap) {
    return 'ስለዚህ $board ውይይት ይጀምሩ';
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
    return 'እዚህ ያሉት $updatesCap ስለ አንድ $item ሳይሆን\nስለ $board በአጠቃላይ ናቸው።';
  }

  @override
  String boardDiscussionHint(String board, String boardCap) {
    return 'ለ$board ይጻፉ… (ለመጥቀስ @name)';
  }

  @override
  String get boardDiscussionReplyHint => 'ምላሽ ይጻፉ…';

  @override
  String get boardQuickFilters => 'ፈጣን ማጣሪያዎች';

  @override
  String get boardFilterPerson => 'ሰው';

  @override
  String get cellEmailTooLong => 'ኢሜይሉ በጣም ረጅም ነው';

  @override
  String get cellEmailInvalid => 'ትክክለኛ የኢሜይል አድራሻ ያስገቡ';

  @override
  String get cellPhoneInvalid => 'ትክክለኛ የስልክ ቁጥር ያስገቡ';

  @override
  String cellReadOnly(String column) {
    return '$column በራስ-ሰር ይሞላል';
  }

  @override
  String cellSelectDate(String column) {
    return '$column ይምረጡ';
  }

  @override
  String get cellEnterNumber => 'ቁጥር ያስገቡ';

  @override
  String get cellLinkInvalid => 'ሙሉ http(s) URL ያስገቡ';

  @override
  String get cellLocationHint => 'አድራሻ ወይም ቦታ';

  @override
  String get cellAddOptionsFirst => 'መጀመሪያ ለዚህ ዓምድ አማራጮችን ያክሉ';

  @override
  String get cellSignInToVote => 'ድምፅ ለመስጠት ይግቡ';

  @override
  String cellOpenItemForFiles(String item, String itemCap) {
    return 'ፋይሎቹን ለማስተዳደር $item ይክፈቱ';
  }

  @override
  String cellNotEditable(String column) {
    return '$column እስካሁን ሊታረም አይችልም';
  }

  @override
  String cellNoBoardMembers(String board, String boardCap) {
    return 'እስካሁን ወደዚህ $board የታከለ ሰው የለም።';
  }

  @override
  String get cellAddTime => 'ሰዓት አክል';

  @override
  String cellTimeValue(String time) {
    return 'ሰዓት፦ $time';
  }

  @override
  String get cellOptional => 'አማራጭ';

  @override
  String get cellRemoveTime => 'ሰዓት አስወግድ';

  @override
  String cellLongTextTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'ከ$maxString ቁምፊዎች በታች ያድርጉት';
  }

  @override
  String get cellLongTextHint => 'የሆነ ነገር ይጻፉ…';

  @override
  String get cellCountryCodeInvalid => 'ባለ 2 ፊደል ኮድ ይጠቀሙ (ለምሳሌ US)';

  @override
  String get cellCountry => 'አገር';

  @override
  String get cellPhone => 'ስልክ';

  @override
  String cellRatingOf(int value, int max) {
    return '$value ከ$max';
  }

  @override
  String get cellRatingHint => 'ደረጃ ለመስጠት ኮከብ ይንኩ';

  @override
  String cellRatingCurrent(int value, int max) {
    return '$value ከ$max — ለማጽዳት እንደገና ይንኩ';
  }

  @override
  String get cellTimelineSelectStart => 'መጀመሪያ ምረጥ';

  @override
  String get cellTimelineSelectEnd => 'መጨረሻ ምረጥ';

  @override
  String get cellTimelinePickStart => 'የመጀመሪያ ቀን ምረጥ';

  @override
  String get cellTimelineEndBeforeStart =>
      'መጨረሻው ከመጀመሪያው ጋር ተመሳሳይ ወይም ከዚያ በኋላ መሆን አለበት';

  @override
  String get cellPickDate => 'ቀን ምረጥ';

  @override
  String get cellTimelineStart => 'መጀመሪያ';

  @override
  String get cellTimelineEnd => 'መጨረሻ';

  @override
  String get cellNoFiles => 'እስካሁን ምንም ፋይል የለም።';

  @override
  String get cellAddFile => 'ፋይል አክል';

  @override
  String cellFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ፋይሎች',
      one: '1 ፋይል',
    );
    return '$_temp0';
  }

  @override
  String get cellChecked => 'ተጠናቋል';

  @override
  String get cellStatusNone => 'ሁኔታ የለም';

  @override
  String get cellColorBlue => 'ሰማያዊ';

  @override
  String get cellColorPurple => 'ወይን ጠጅ';

  @override
  String get cellColorGreen => 'አረንጓዴ';

  @override
  String get cellColorPink => 'ሮዝ';

  @override
  String get cellColorAmber => 'ብርቱካናማ ቢጫ';

  @override
  String get cellColorRed => 'ቀይ';

  @override
  String get cellColorTeal => 'አረንጓዴ ሰማያዊ';

  @override
  String get cellColorIndigo => 'ጥቁር ሰማያዊ';

  @override
  String get cellColorGrey => 'ግራጫ';

  @override
  String cellColorPick(String color) {
    return 'ቀለም: $color';
  }

  @override
  String get colTypeStatus => 'ሁኔታ';

  @override
  String get colTypePeople => 'ሰዎች';

  @override
  String get colTypeDate => 'ቀን';

  @override
  String get colTypeTimeline => 'የጊዜ መስመር';

  @override
  String get colTypeText => 'ጽሑፍ';

  @override
  String get colTypeLongText => 'ረጅም ጽሑፍ';

  @override
  String get colTypeNumber => 'ቁጥር';

  @override
  String get colTypeCheckbox => 'አመልካች ሳጥን';

  @override
  String get colTypeDropdown => 'ተቆልቋይ ዝርዝር';

  @override
  String get colTypeTags => 'መለያ ቃላት';

  @override
  String get colTypeLink => 'አገናኝ';

  @override
  String get colTypeEmail => 'ኢሜይል';

  @override
  String get colTypePhone => 'ስልክ';

  @override
  String get colTypeLocation => 'አካባቢ';

  @override
  String get colTypeFiles => 'ፋይሎች';

  @override
  String get colTypeRating => 'ደረጃ';

  @override
  String get colTypeVote => 'ድምፅ';

  @override
  String colTypeItemId(String item, String itemCap) {
    return 'የ$itemCap መታወቂያ';
  }

  @override
  String get colTypeCreationLog => 'የተፈጠረበት መዝገብ';

  @override
  String get colTypeLastUpdated => 'ለመጨረሻ ጊዜ የተዘመነበት';

  @override
  String get colTypeAutoNumber => 'ራስ-ሰር ቁጥር';

  @override
  String colTypeSectionBoardInfo(String board, String boardCap) {
    return 'የ$boardCap መረጃ';
  }

  @override
  String get colTypeReadOnlyHint => 'ለንባብ ብቻ፣ በራስ-ሰር ይሞላል';

  @override
  String get colTypePickerTitle => 'ዓምድ አክል';

  @override
  String colTypePickerTitleSubitem(String subitem, String subitemCap) {
    return 'የ$subitem ዓምድ አክል';
  }

  @override
  String get colTypeColumnName => 'የዓምድ ስም';

  @override
  String get columnsSheetTitle => 'ዓምዶች';

  @override
  String get columnsSheetAddColumn => 'ዓምድ አክል';

  @override
  String columnsSheetAddSubitemColumn(String subitem, String subitemCap) {
    return 'የ$subitem ዓምድ አክል';
  }

  @override
  String columnsSheetItemColumns(String item, String itemCap) {
    return 'የ$itemCap ዓምዶች';
  }

  @override
  String columnsSheetSubitemColumns(String subitem, String subitemCap) {
    return 'የ$subitemCap ዓምዶች';
  }

  @override
  String columnsSheetHintEditable(String board, String boardCap) {
    return 'በ$board ላይ ያለውን ቅደም ተከተል ለመቀየር ይጎትቱ። የዓይን ምልክቱ ይህን እይታ ብቻ ይቀይራል።';
  }

  @override
  String get columnsSheetHintReadOnly => 'የዓይን ምልክቱ ይህን እይታ ብቻ ይቀይራል።';

  @override
  String columnsSheetEmptySubitems(String subitem, String subitemCap) {
    return 'እስካሁን የ$subitem ዓምዶች የሉም — የመጀመሪያው $subitem ሲፈጠር ይታያሉ።';
  }

  @override
  String get columnsSheetEmpty => 'እስካሁን ምንም ዓምድ የለም።';

  @override
  String get columnsSheetShowInView => 'በዚህ እይታ አሳይ';

  @override
  String get columnsSheetHideInView => 'በዚህ እይታ ደብቅ';

  @override
  String get columnsSheetRenameColumn => 'ዓምዱን እንደገና ሰይም';

  @override
  String get columnsSheetSettings => 'ቅንብሮች';

  @override
  String columnsSheetDeleteTitle(String name) {
    return '\"$name\" ይሰረዝ?';
  }

  @override
  String columnsSheetDeleteBodyItems(
    String item,
    String itemCap,
    String board,
    String boardCap,
  ) {
    return 'እሴቶቹ በዚህ $board ላይ ካለው እያንዳንዱ $item ይወገዳሉ።';
  }

  @override
  String columnsSheetDeleteBodySubitems(
    String subitem,
    String subitemCap,
    String board,
    String boardCap,
  ) {
    return 'እሴቶቹ በዚህ $board ላይ ካለው እያንዳንዱ $subitem ይወገዳሉ።';
  }

  @override
  String get colSettingsNewLabel => 'አዲስ ስያሜ';

  @override
  String get colSettingsNewOption => 'አዲስ አማራጭ';

  @override
  String get colSettingsNameHint => 'ስም';

  @override
  String colSettingsDescriptionTooLong(int max) {
    return 'መግለጫው ከ$max ቁምፊዎች ያነሰ መሆን አለበት';
  }

  @override
  String colSettingsUnitTooLong(int max) {
    return 'አሃዱ ከ$max ቁምፊዎች ያነሰ መሆን አለበት';
  }

  @override
  String get colSettingsKeepOne => 'ቢያንስ አንድ ግቤት መኖር አለበት';

  @override
  String colSettingsTitle(String column) {
    return 'የ$column ቅንብሮች';
  }

  @override
  String get colSettingsSection => 'ቅንብሮች';

  @override
  String get colSettingsDescription => 'መግለጫ';

  @override
  String get colSettingsDescriptionHint => 'በዚህ ዓምድ ውስጥ ምን ይገባል?';

  @override
  String get colSettingsLabels => 'ስያሜዎች';

  @override
  String get colSettingsOptions => 'አማራጮች';

  @override
  String colSettingsDoneHint(String items, String itemsCap) {
    return '\"ተጠናቋል\" ስያሜ ያላቸው $itemsCap እንደተጠናቀቁ ይቆጠራሉ።';
  }

  @override
  String get colSettingsAddLabel => 'ስያሜ አክል';

  @override
  String get colSettingsAddOption => 'አማራጭ አክል';

  @override
  String get colSettingsUnit => 'አሃድ';

  @override
  String get colSettingsPrefix => 'ቅድመ ቅጥያ';

  @override
  String get colSettingsSuffix => 'ድህረ ቅጥያ';

  @override
  String get colSettingsDecimals => 'የአስርዮሽ ቦታዎች';

  @override
  String get colSettingsAuto => 'ራስ-ሰር';

  @override
  String get colSettingsSummary => 'ማጠቃለያ';

  @override
  String get colSettingsSummarySum => 'ድምር';

  @override
  String get colSettingsSummaryAvg => 'አማካይ';

  @override
  String get colSettingsSummaryMin => 'ዝቅተኛ';

  @override
  String get colSettingsSummaryMax => 'ከፍተኛ';

  @override
  String get colSettingsSummaryCount => 'ብዛት';

  @override
  String get colSettingsMaxStars => 'ከፍተኛ የኮከብ ብዛት';

  @override
  String get colSettingsShowFooterSummary => 'ማጠቃለያን በግርጌ አሳይ';

  @override
  String colSettingsFooterHintStatus(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር ያሉ ስያሜዎች ስርጭት';
  }

  @override
  String get colSettingsFooterHintCheckbox => 'ከጠቅላላው ምልክት የተደረገባቸው፣ ለምሳሌ 3/8';

  @override
  String get colSettingsFooterHintPeople => 'የተመደቡ የተለያዩ ሰዎች ብዛት';

  @override
  String get colSettingsFooterHintDate => 'ከመጀመሪያው እስከ መጨረሻው ቀን';

  @override
  String get colSettingsFooterHintTimeline => 'ከቀደመው መጀመሪያ እስከ የመጨረሻው ማብቂያ';

  @override
  String get colSettingsCountsAsDone => 'እንደተጠናቀቀ ይቆጠራል';

  @override
  String get ruleFieldName => 'ስም';

  @override
  String ruleFieldGroup(String group, String groupCap) {
    return '$groupCap';
  }

  @override
  String get ruleFieldDeleted => 'የተሰረዘ ዓምድ';

  @override
  String get ruleClearAll => 'ሁሉንም አጽዳ';

  @override
  String get filterOpContains => 'ይይዛል';

  @override
  String get filterOpNotContains => 'አይይዝም';

  @override
  String get filterOpIs => 'ነው';

  @override
  String get filterOpIsNot => 'አይደለም';

  @override
  String get filterOpIsAnyOf => 'ከእነዚህ አንዱ ነው';

  @override
  String get filterOpIsNoneOf => 'ከእነዚህ አንዱም አይደለም';

  @override
  String get filterOpIsEmpty => 'ባዶ ነው';

  @override
  String get filterOpIsNotEmpty => 'ባዶ አይደለም';

  @override
  String get filterOpIsBefore => 'በፊት ነው';

  @override
  String get filterOpIsAfter => 'በኋላ ነው';

  @override
  String get filterOpIsBetween => 'መካከል ነው';

  @override
  String get filterOpIsChecked => 'ምልክት ተደርጎበታል';

  @override
  String get filterOpIsNotChecked => 'ምልክት አልተደረገበትም';

  @override
  String get datePresetToday => 'ዛሬ';

  @override
  String get datePresetYesterday => 'ትናንት';

  @override
  String get datePresetTomorrow => 'ነገ';

  @override
  String get datePresetThisWeek => 'በዚህ ሳምንት';

  @override
  String get datePresetLastWeek => 'ባለፈው ሳምንት';

  @override
  String get datePresetNextWeek => 'በሚቀጥለው ሳምንት';

  @override
  String get datePresetThisMonth => 'በዚህ ወር';

  @override
  String get datePresetLastMonth => 'ባለፈው ወር';

  @override
  String get datePresetNextMonth => 'በሚቀጥለው ወር';

  @override
  String get datePresetPast => 'ያለፈ ጊዜ';

  @override
  String get datePresetFuture => 'ወደፊት';

  @override
  String get filterSheetValuePlaceholder => 'እሴት';

  @override
  String get filterSheetMe => 'እኔ';

  @override
  String get filterSheetTitle => 'ማጣሪያዎች';

  @override
  String filterSheetMatchLabel(String items, String itemsCap) {
    return 'የሚዛመዱ $items አሳይ';
  }

  @override
  String get filterSheetMatchAll => 'ሁሉም';

  @override
  String get filterSheetMatchAny => 'ማንኛውም';

  @override
  String get filterSheetEmpty =>
      'እስካሁን ምንም ማጣሪያ የለም። ይህ እይታ የሚያሳየውን ለማጥበብ ማጣሪያ ያክሉ።';

  @override
  String get filterSheetWhere => 'ሲሆን';

  @override
  String get filterSheetAnd => 'እና';

  @override
  String get filterSheetOr => 'ወይም';

  @override
  String get filterSheetAddFilter => 'ማጣሪያ አክል';

  @override
  String get filterSheetAddAnother => 'ሌላ ማጣሪያ አክል';

  @override
  String get filterSheetField => 'መስክ';

  @override
  String get filterSheetCondition => 'መስፈርት';

  @override
  String get filterSheetValue => 'እሴት';

  @override
  String filterSheetGroups(String groups, String groupsCap) {
    return '$groupsCap';
  }

  @override
  String get filterSheetNothingToChoose => 'እስካሁን የሚመረጥ ነገር የለም።';

  @override
  String get filterSheetDate => 'ቀን';

  @override
  String get filterSheetPickSpecificDay => 'የተወሰነ ቀን ምረጥ';

  @override
  String get filterSheetBetween => 'መካከል';

  @override
  String get filterSheetFrom => 'ከ';

  @override
  String get filterSheetTo => 'እስከ';

  @override
  String get filterSheetEndBeforeStart => 'መጨረሻው ከመጀመሪያው በፊት መሆን የለበትም።';

  @override
  String get sortSheetFieldCreated => 'የተፈጠረበት';

  @override
  String get sortSheetFieldUpdated => 'የተዘመነበት';

  @override
  String get sortSheetSortBy => 'በሚከተለው ደርድር';

  @override
  String get sortSheetTitle => 'ደርድር';

  @override
  String sortSheetTieHint(String items, String itemsCap) {
    return '$itemsCap በመጀመሪያው ደንብ ይደረደራሉ፤ እኩል የሆኑት ደግሞ በቀጣዩ ደንብ።';
  }

  @override
  String sortSheetEmpty(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return '$itemsCap የ$board ቅደም ተከተልን ይከተላሉ። ለመደርደር ደንብ ያክሉ።';
  }

  @override
  String get sortSheetDesc => 'ቁልቁል';

  @override
  String get sortSheetAsc => 'ሽቅብ';

  @override
  String get sortSheetAddSort => 'የመደርደር ደንብ አክል';

  @override
  String get sortSheetAddAnother => 'ሌላ አክል';

  @override
  String get condColorsColor => 'ቀለም';

  @override
  String get condColorsTitle => 'ሁኔታዊ ቀለሞች';

  @override
  String condColorsHint(String item, String itemCap) {
    return 'የመጀመሪያው የሚዛመድ ደንብ ተፈጻሚ ይሆናል። የረድፍ ደንቦች ሙሉውን $item ቀለም ይቀባሉ።';
  }

  @override
  String get condColorsEmpty =>
      'እስካሁን የቀለም ደንቦች የሉም። መስፈርትን የሚያሟሉ ሕዋሶችን ወይም ረድፎችን ያድምቁ።';

  @override
  String get condColorsIf => 'ከሆነ';

  @override
  String get condColorsCell => 'ሕዋስ';

  @override
  String get condColorsRow => 'ረድፍ';

  @override
  String get condColorsAddRule => 'ደንብ አክል';

  @override
  String get condColorsAddAnother => 'ሌላ ደንብ አክል';

  @override
  String get summaryFooterAvg => 'አማካይ';

  @override
  String get summaryFooterMin => 'ዝቅተኛ';

  @override
  String get summaryFooterMax => 'ከፍተኛ';

  @override
  String summaryFooterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሰዎች',
      one: '1 ሰው',
    );
    return '$_temp0';
  }

  @override
  String summaryFooterStatusCount(String label, int count) {
    return '$label: $count';
  }

  @override
  String summaryFooterNoStatus(int count) {
    return 'ሁኔታ የለም: $count';
  }

  @override
  String summaryFooterDone(int done, int total) {
    return '$done/$total ተጠናቋል';
  }

  @override
  String get shellCreate => 'ፍጠር';

  @override
  String shellNewBoard(String board) {
    return 'አዲስ $board';
  }

  @override
  String get shellNewBoardSubtitle => 'ከባዶ ይጀምሩ ወይም አብነት ይጠቀሙ';

  @override
  String shellSearchSubtitle(String boards, String items) {
    return '$boards እና $items በስም ይፈልጉ';
  }

  @override
  String get shellSearchHint => 'ሁሉንም ፈልግ';

  @override
  String get shellProfileTooltip => 'መገለጫ እና ቅንብሮች';

  @override
  String get shellSidebarCollapse => 'የጎን አሞሌን ሰብስብ';

  @override
  String get shellSidebarExpand => 'የጎን አሞሌን ዘርጋ';

  @override
  String shellNoBoards(String boards) {
    return 'እስካሁን ምንም $boards የሉም';
  }

  @override
  String get shellNavigation => 'ዋና ማውጫ';

  @override
  String get shortcutsTitle => 'የቁልፍ ሰሌዳ አቋራጮች';

  @override
  String get shortcutsSectionGeneral => 'አጠቃላይ';

  @override
  String shortcutsSectionTable(String board, String boardCap) {
    return 'የ$boardCap ሰንጠረዥ';
  }

  @override
  String get shortcutsSearch => 'ፈልግ';

  @override
  String get shortcutsClose => 'ፓነል ወይም የንግግር ሳጥን ዝጋ';

  @override
  String get shortcutsHelp => 'የቁልፍ ሰሌዳ አቋራጮችን አሳይ';

  @override
  String get shortcutsMoveCell => 'በሕዋሶች መካከል ተንቀሳቀስ';

  @override
  String get shortcutsEditCell => 'የተመረጠውን ሕዋስ አርትዕ';

  @override
  String shortcutsOpenItem(String item, String itemCap) {
    return 'የተመረጠውን $item ክፈት';
  }

  @override
  String shortcutsAddBelow(String item, String itemCap) {
    return 'ከታች $item አክል';
  }

  @override
  String get appMisconfiguredTitle => 'ይህ ግንባታ በትክክል አልተዋቀረም';

  @override
  String get appMisconfiguredBody =>
      'ያለ API አድራሻ ተጠናቅሯል። በሚከተለው እንደገና ይገንቡ\n--dart-define=API_BASE_URL=https://…';

  @override
  String boardScreenTitleFallback(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get boardScreenCancelSelection => 'ምርጫውን ይቅር';

  @override
  String boardScreenSelectedCount(int count) {
    return '$count ተመርጠዋል';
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
  String get boardScreenAddFavorite => 'ወደ ተወዳጆች አክል';

  @override
  String get boardScreenRemoveFavorite => 'ከተወዳጆች አስወግድ';

  @override
  String get boardScreenViews => 'እይታዎች';

  @override
  String boardScreenOptions(String board, String boardCap) {
    return 'የ$boardCap አማራጮች';
  }

  @override
  String boardScreenLiveSyncOffline(int seconds) {
    return 'ቀጥታ ማመሳሰል አይገኝም — በየ$seconds ሰከንዱ እየታደሰ ነው';
  }

  @override
  String get boardScreenQuickFind => 'ፈጣን ፍለጋ';

  @override
  String get boardScreenClearQuickFind => 'ፍለጋን አጽዳ';

  @override
  String get boardScreenQuickFilters => 'ፈጣን ማጣሪያዎች';

  @override
  String get boardScreenFilters => 'ማጣሪያዎች';

  @override
  String get boardScreenSorted => 'ተደርድሯል';

  @override
  String get boardScreenViewSaved => 'እይታው ተቀምጧል';

  @override
  String get boardScreenUnsaved => 'ያልተቀመጡ ለውጦች';

  @override
  String get boardScreenSaveToView => 'በእይታው አስቀምጥ';

  @override
  String get boardScreenDiscard => 'ተው';

  @override
  String boardScreenArchiveItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items በማህደር ይቀመጡ?',
      one: '1 $item በማህደር ይቀመጥ?',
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
    return 'ከ$board ይሰወራሉ፤ በማህደር ከተቀመጡ $items ውስጥ መልሰው ማምጣት ይቻላል።';
  }

  @override
  String boardScreenDeleteItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items ይሰረዙ?',
      one: '1 $item ይሰረዝ?',
    );
    return '$_temp0';
  }

  @override
  String get boardScreenTrashBody =>
      'ወደ መጣያ ይዛወራሉ፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛሉ።';

  @override
  String boardScreenItemsUpdated(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items ተዘምነዋል',
      one: '1 $item ተዘምኗል',
    );
    return '$_temp0';
  }

  @override
  String boardMenuAddGroup(String group) {
    return '$group አክል';
  }

  @override
  String get boardMenuAddColumn => 'ዓምድ አክል';

  @override
  String get boardMenuColumns => 'ዓምዶች';

  @override
  String get boardMenuSort => 'ደርድር';

  @override
  String get boardMenuConditionalColors => 'ሁኔታዊ ቀለሞች';

  @override
  String boardMenuSelectItems(String items, String itemsCap) {
    return '$items ምረጥ';
  }

  @override
  String boardMenuMembers(String board, String boardCap) {
    return 'የ$boardCap አባላት';
  }

  @override
  String boardMenuDiscussion(String board, String boardCap) {
    return 'የ$boardCap ውይይት';
  }

  @override
  String get boardMenuActivity => 'የእንቅስቃሴ መዝገብ';

  @override
  String boardMenuArchived(String items, String itemsCap) {
    return 'በማህደር የተቀመጡ $items';
  }

  @override
  String boardMenuRename(String board, String boardCap) {
    return '$board እንደገና ሰይም';
  }

  @override
  String boardMenuChangeType(String board, String boardCap) {
    return 'የ$board ዓይነት ቀይር';
  }

  @override
  String boardMenuDuplicate(String board, String boardCap) {
    return '$board አባዛ';
  }

  @override
  String get boardMenuSaveTemplate => 'እንደ አብነት አስቀምጥ';

  @override
  String boardMenuInfo(String board, String boardCap) {
    return 'የ$boardCap መረጃ';
  }

  @override
  String get boardMenuExport => 'ወደ CSV ላክ';

  @override
  String boardMenuArchive(String board, String boardCap) {
    return '$board በማህደር አስቀምጥ';
  }

  @override
  String boardMenuDelete(String board, String boardCap) {
    return '$board ሰርዝ';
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
      other: '$count ዓምዶች',
      one: '1 ዓምድ',
    );
    return '$_temp0';
  }

  @override
  String boardScreenSubitemColumnCount(int count, String subitem) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count የ$subitem ዓምዶች',
      one: '1 የ$subitem ዓምድ',
    );
    return '$_temp0';
  }

  @override
  String boardScreenViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count እይታዎች',
      one: '1 እይታ',
    );
    return '$_temp0';
  }

  @override
  String boardScreenCsvCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'CSV ወደ ቅንጥብ ሰሌዳ ተቀድቷል ($count ረድፎች)',
      one: 'CSV ወደ ቅንጥብ ሰሌዳ ተቀድቷል (1 ረድፍ)',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveNamed(String name) {
    return '\"$name\" በማህደር ይቀመጥ?';
  }

  @override
  String boardScreenDeleteNamed(String name) {
    return '\"$name\" ይሰረዝ?';
  }

  @override
  String boardScreenArchiveBoardBody(String board, String boardCap) {
    return 'ይህ $board ከዝርዝሮች ይሰወራል። መረጃው ይጠበቃል፤ በማንኛውም ጊዜ መመለስ ይቻላል።';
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
          'ይህ $board እና በውስጡ ያሉት $count $items ወደ መጣያ ይዛወራሉ፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛሉ።',
      one:
          'ይህ $board እና በውስጡ ያለው $item ወደ መጣያ ይዛወራሉ፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛሉ።',
      zero: 'ይህ $board ወደ መጣያ ይዛወራል፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛል።',
    );
    return '$_temp0';
  }

  @override
  String boardScreenBoardType(String board, String boardCap) {
    return 'የ$boardCap ዓይነት';
  }

  @override
  String boardScreenNowMain(String board, String boardCap) {
    return '$boardCap አሁን በመለያው ውስጥ ላሉ ሁሉ ይታያል';
  }

  @override
  String boardScreenNowPrivate(String board, String boardCap) {
    return '$boardCap አሁን የግል ነው — ለአባላት ብቻ';
  }

  @override
  String boardScreenNowShareable(String board, String boardCap) {
    return '$boardCap አሁን ሊጋራ የሚችል ነው — ለአባላት ብቻ';
  }

  @override
  String boardScreenNewGroup(String group) {
    return 'አዲስ $group';
  }

  @override
  String boardScreenGroupName(String group, String groupCap) {
    return 'የ$groupCap ስም';
  }

  @override
  String get boardScreenWhichStatus => 'የትኛው የሁኔታ ዓምድ?';

  @override
  String boardScreenExpandGroup(String group, String groupCap) {
    return '$group ዘርጋ';
  }

  @override
  String boardScreenCollapseGroup(String group, String groupCap) {
    return '$group ሰብስብ';
  }

  @override
  String boardScreenRenameGroup(String group, String groupCap) {
    return '$group እንደገና ሰይም';
  }

  @override
  String boardScreenGroupOptions(String group, String groupCap) {
    return 'የ$groupCap አማራጮች';
  }

  @override
  String get boardScreenChangeColor => 'ቀለም ቀይር';

  @override
  String boardScreenDeleteGroup(String group, String groupCap) {
    return '$group ሰርዝ';
  }

  @override
  String boardScreenDeleteGroupEmpty(String group, String groupCap) {
    return 'ይህ $group ይወገዳል።';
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
      other: 'ይህ $group እና በውስጡ ያሉት $count $items ይሰረዛሉ።',
      one: 'ይህ $group እና በውስጡ ያለው $item ይሰረዛሉ።',
    );
    return '$_temp0';
  }

  @override
  String boardScreenGroupFiltered(int visible, int total) {
    return '$visible ከ$total';
  }

  @override
  String boardScreenGroupColor(String group, String groupCap) {
    return 'የ$groupCap ቀለም';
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
    return 'አዲስ $subitem';
  }

  @override
  String boardScreenSubitemName(String subitem, String subitemCap) {
    return 'የ$subitemCap ስም';
  }

  @override
  String boardScreenNewItem(String item) {
    return 'አዲስ $item';
  }

  @override
  String boardScreenOpenItem(String item, String itemCap) {
    return '$item ክፈት';
  }

  @override
  String boardScreenItemOptions(String item, String itemCap) {
    return 'የ$itemCap አማራጮች';
  }

  @override
  String boardScreenRenameItem(String item, String itemCap) {
    return '$item እንደገና ሰይም';
  }

  @override
  String boardScreenRenameSubitem(String subitem, String subitemCap) {
    return '$subitem እንደገና ሰይም';
  }

  @override
  String boardScreenAddSubitem(String subitem, String subitemCap) {
    return '$subitem አክል';
  }

  @override
  String boardScreenMoveToGroup(String group, String groupCap) {
    return 'ወደ $group አንቀሳቅስ';
  }

  @override
  String boardScreenMoveToBoard(String board, String boardCap) {
    return 'ወደ $board አንቀሳቅስ';
  }

  @override
  String boardScreenArchiveSubtitle(String board, String boardCap) {
    return 'ከ$board ይደበቃል፤ በማንኛውም ጊዜ መመለስ ይቻላል';
  }

  @override
  String boardScreenDeleteItemBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'ወደ መጣያ ይዛወራል፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛል። በውስጡ ያሉት $count $subitems አብረው ይሄዳሉ።',
      one:
          'ወደ መጣያ ይዛወራል፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛል። በውስጡ ያለው $subitem አብሮ ይሄዳል።',
      zero: 'ወደ መጣያ ይዛወራል፤ ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛል።',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNoOtherGroup(String group, String groupCap) {
    return 'የሚዛወርበት ሌላ $group የለም';
  }

  @override
  String get boardScreenMoveTo => 'አንቀሳቅስ ወደ';

  @override
  String boardScreenAddItem(String item) {
    return '$item አክል';
  }

  @override
  String boardScreenItemName(String item, String itemCap) {
    return 'የ$itemCap ስም';
  }

  @override
  String gridItemColumn(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String gridResizeColumn(String column) {
    return 'የ$column መጠን ቀይር';
  }

  @override
  String gridSelectRow(String name) {
    return '$name ምረጥ';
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
    return 'የ$boardCap ሰንጠረዥ፣ $_temp0';
  }

  @override
  String itemUpdateTimeEdited(String time) {
    return '$time · ተስተካክሏል';
  }

  @override
  String get itemUpdateBookmark => 'ዕልባት አድርግ';

  @override
  String get itemUpdateRemoveBookmark => 'ዕልባት አስወግድ';

  @override
  String itemUpdateActions(String update, String updateCap) {
    return 'የ$updateCap ተግባራት';
  }

  @override
  String itemUpdateEditTitle(String update, String updateCap) {
    return '$update አርትዕ';
  }

  @override
  String itemUpdateEditHint(String update, String updateCap) {
    return 'የእርስዎን $update ያርትዑ…';
  }

  @override
  String itemUpdateDeleteTitle(String update, String updateCap) {
    return 'ይህ $update ይሰረዝ?';
  }

  @override
  String itemUpdateDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ምላሾቹም አብረው ይሰረዛሉ።',
      one: '1 ምላሹም አብሮ ይሰረዛል።',
      zero: 'ይህ ሊቀለበስ አይችልም።',
    );
    return '$_temp0';
  }

  @override
  String get itemUpdateLinkCopied => 'አገናኙ ተቀድቷል';

  @override
  String get itemUpdateReact => 'ስሜት ግለጽ';

  @override
  String get itemUpdateAddReaction => 'ስሜት ገላጭ አክል';

  @override
  String get itemUpdateReply => 'ምላሽ ስጥ';

  @override
  String itemComposerReplyingTo(String name) {
    return 'ለ$name ምላሽ እየሰጡ ነው';
  }

  @override
  String get itemComposerCancelReply => 'ምላሹን ይቅር';

  @override
  String get itemComposerAttach => 'ፋይል አያይዝ';

  @override
  String get itemComposerBold => 'ደማቅ';

  @override
  String get itemComposerItalic => 'ሰያፍ';

  @override
  String get itemComposerStrikethrough => 'በመስመር የተሰረዘ';

  @override
  String get itemComposerCode => 'ኮድ';

  @override
  String get itemComposerLink => 'አገናኝ';

  @override
  String get itemComposerBulletList => 'ነጥብ ያለው ዝርዝር';

  @override
  String get itemComposerNumberedList => 'ቁጥር ያለው ዝርዝር';

  @override
  String itemComposerMentionEveryone(String board, String boardCap) {
    return 'በዚህ $board ላይ ያሉ ሁሉ';
  }

  @override
  String itemComposerMentionEveryoneHint(String board, String boardCap) {
    return 'ለዚህ $board አባላት በሙሉ ያሳውቃል';
  }

  @override
  String get homeSwitchAccount => 'መለያ ቀይር';

  @override
  String get homeGoodMorning => 'እንደምን አደሩ፣';

  @override
  String get homeGoodAfternoon => 'እንደምን ዋሉ፣';

  @override
  String get homeGoodEvening => 'እንደምን አመሹ፣';

  @override
  String get homeYourAccounts => 'የእርስዎ መለያዎች';

  @override
  String get homeSetupTitle => 'ማዋቀሩን ያጠናቅቁ';

  @override
  String get homeSetupSubtitle => 'ከDayflow ምርጡን ለማግኘት ጥቂት ደረጃዎች';

  @override
  String homeSetupCreateFirstBoard(String board) {
    return 'የመጀመሪያ $board ይፍጠሩ';
  }

  @override
  String get homeSetupCreateFirstBoardHint => 'እያንዳንዱ ታላቅ ፕሮጀክት በዕቅድ ይጀምራል';

  @override
  String get homeSetupGetStartedBasics => 'በመሠረታዊ ነገሮች ይጀምሩ';

  @override
  String get homeSetupGetStartedBasicsHint => 'የሥራ ፍሰት እንዴት እንደሚፈጠር ይማሩ';

  @override
  String get homeSetupUnlockFullExperience => 'ሙሉ አገልግሎቱን ይክፈቱ';

  @override
  String get homeSetupUnlockFullExperienceHint => 'Dayflow በኮምፒውተርዎ ላይ ይሞክሩ';

  @override
  String homeFavoritesEmptyTitle(String boards) {
    return 'በብዛት የሚጠቀሙባቸውን $boards ኮከብ ያድርጉ';
  }

  @override
  String get homeFavoritesEmptyBody => 'በፍጥነት ለማግኘት እዚሁ ይታያሉ';

  @override
  String get homeRecentlyVisited => 'በቅርቡ የተጎበኙ';

  @override
  String get homeAddToFavorites => 'ወደ ተወዳጆች አክል';

  @override
  String get homeRemoveFromFavorites => 'ከተወዳጆች አስወግድ';

  @override
  String myWorkHideDone(String items, String itemsCap) {
    return 'የተጠናቀቁ $items ደብቅ';
  }

  @override
  String myWorkShowingDone(String items, String itemsCap) {
    return 'የተጠናቀቁ $items እየታዩ ነው';
  }

  @override
  String myWorkBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String myWorkBoardsFiltered(String boards, String boardsCap) {
    return '$boardsCap (የተጣሩ)';
  }

  @override
  String get myWorkOverdue => 'ጊዜው ያለፈበት';

  @override
  String get myWorkToday => 'ዛሬ';

  @override
  String get myWorkThisWeek => 'በዚህ ሳምንት';

  @override
  String get myWorkLater => 'በኋላ';

  @override
  String get myWorkNoDate => 'ቀን የለም';

  @override
  String get myWorkDone => 'ተጠናቋል';

  @override
  String myWorkVisibleBoards(String boards, String boardsCap) {
    return 'የሚታዩ $boards';
  }

  @override
  String myWorkEmptyFilteredTitle(String boards, String boardsCap) {
    return 'በሚታዩት $boards ላይ ምንም የለም';
  }

  @override
  String myWorkEmptyFilteredBody(String boards, String boardsCap) {
    return 'ተጨማሪ ለማየት የ$boards ማጣሪያውን ያስተካክሉ።';
  }

  @override
  String myWorkEmptyTitle(String items, String itemsCap) {
    return 'በጣም ጥሩ!\nእዚህ ምንም $items የሉዎትም።';
  }

  @override
  String myWorkEmptyBody(
    String items,
    String itemsCap,
    String boards,
    String boardsCap,
  ) {
    return '$items በ\"የእኔ ሥራ\" ውስጥ እንዲታዩ፣ በሚመለከታቸው $boards ውስጥ የሰዎች\nዓምድ ያስፈልግዎታል።';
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
          '$count $items አጠናቀዋል።\n$items እዚህ እንዲታዩ፣ በሚመለከታቸው $boards ውስጥ\nየሰዎች ዓምድ ያስፈልግዎታል።',
      one:
          '1 $item አጠናቀዋል።\n$items እዚህ እንዲታዩ፣ በሚመለከታቸው $boards ውስጥ\nየሰዎች ዓምድ ያስፈልግዎታል።',
    );
    return '$_temp0';
  }

  @override
  String notificationsAssigned(String actor, String item) {
    return '$actor በ\"$item\" ላይ መድቦዎታል';
  }

  @override
  String notificationsMentioned(String actor, String item) {
    return '$actor በ\"$item\" ውስጥ ጠቅሶዎታል';
  }

  @override
  String notificationsReplied(String actor, String update, String updateCap) {
    return '$actor ለእርስዎ $update ምላሽ ሰጥቷል';
  }

  @override
  String notificationsNewUpdate(String item, String update, String updateCap) {
    return 'በ\"$item\" ላይ አዲስ $update';
  }

  @override
  String notificationsBoardInvite(String actor, String board) {
    return '$actor ወደ \"$board\" ጋብዞዎታል';
  }

  @override
  String notificationsAccountInvite(String actor) {
    return '$actor ወደ መለያቸው ጋብዞዎታል';
  }

  @override
  String get notificationsFilterAll => 'ሁሉም';

  @override
  String get notificationsFilterUnread => 'ያልተነበቡ';

  @override
  String get notificationsFilterMentioned => 'የተጠቀስኩባቸው';

  @override
  String get notificationsFilterAssigned => 'ለእኔ የተመደቡ';

  @override
  String get notificationsSearchHint => 'ማሳወቂያዎችን ፈልግ';

  @override
  String get notificationsStopSearching => 'ፍለጋ አቁም';

  @override
  String get notificationsMarkAllRead => 'ሁሉንም እንደተነበበ ምልክት አድርግ';

  @override
  String get notificationsEmptyFilteredTitle => 'ምንም የሚዛመድ የለም';

  @override
  String get notificationsEmptyTitle => 'ማሳወቂያዎችን ለመቀበል ዝግጁ ነዎት!';

  @override
  String get notificationsEmptyFilteredBody => 'የተለየ ማጣሪያ ወይም የፍለጋ ቃል ይሞክሩ።';

  @override
  String get notificationsEmptyBody =>
      'አስፈላጊ ነገር በተከሰተ ቁጥር\nማሳወቂያ የሚደርስዎት እዚህ ነው።';

  @override
  String searchHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '$boards እና $items ፈልግ';
  }

  @override
  String get searchMinChars => 'ቢያንስ ሁለት ቁምፊዎች ይተይቡ';

  @override
  String searchNoMatches(String query) {
    return 'ለ\"$query\" ምንም ውጤት የለም';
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
    return 'የ$updateCap ፍሰት';
  }

  @override
  String feedTitleWithCount(int count, String update, String updateCap) {
    return 'የ$updateCap ፍሰት ($count)';
  }

  @override
  String get feedShowEverything => 'ሁሉንም አሳይ';

  @override
  String get feedBookmarksOnly => 'ዕልባቶች ብቻ';

  @override
  String feedFilterByBoard(String board, String boardCap) {
    return 'በ$board አጣራ';
  }

  @override
  String get feedNoBookmarks => 'እስካሁን ዕልባቶች የሉም';

  @override
  String feedNoUpdates(String updates, String updatesCap) {
    return 'እስካሁን ምንም $updates የሉም';
  }

  @override
  String feedNoBookmarksBody(String update, String updateCap) {
    return 'በኋላ እዚህ ለማግኘት $update ዕልባት ያድርጉ።';
  }

  @override
  String feedNoUpdatesBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
  ) {
    return 'ከእያንዳንዱ $board የሚመጡ $updatesCap እዚህ ይታያሉ።';
  }

  @override
  String feedAllBoards(String boards, String boardsCap) {
    return 'ሁሉም $boards';
  }

  @override
  String get membersTitle => 'አባላት';

  @override
  String get membersInvite => 'ጋብዝ';

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አባላት',
      one: '1 አባል',
    );
    return '$_temp0';
  }

  @override
  String membersActiveDeactivated(int active, int deactivated) {
    return '$active ንቁ · $deactivated የተሰናከሉ';
  }

  @override
  String get membersPendingInvitations => 'በመጠባበቅ ላይ ያሉ ግብዣዎች';

  @override
  String get membersInviteTeammates => 'የሥራ ባልደረቦችን ጋብዝ';

  @override
  String membersInvitationSent(String email) {
    return 'ግብዣ ወደ $email ተልኳል';
  }

  @override
  String get membersInviteTitle => 'የሥራ ባልደረባ ጋብዝ';

  @override
  String get membersEmailLabel => 'የኢሜይል አድራሻ';

  @override
  String get membersSendInvitation => 'ግብዣ ላክ';

  @override
  String get membersChangeRole => 'ሚና ቀይር';

  @override
  String get membersYouSuffix => '(እርስዎ)';

  @override
  String get membersDeactivatedBadge => 'የቦዘነ';

  @override
  String get membersOptions => 'የአባል አማራጮች';

  @override
  String get membersReactivate => 'እንደገና አንቃ';

  @override
  String get membersDeactivate => 'አቦዝን';

  @override
  String get membersRemoveFromAccount => 'ከመለያው አስወግድ';

  @override
  String membersRoleChanged(String name, String role) {
    return 'የ$name ሚና ወደ $role ተቀይሯል';
  }

  @override
  String membersDeactivateTitle(String name) {
    return 'የ$name መለያ ይቦዝን?';
  }

  @override
  String membersDeactivateBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'እንደገና እስኪነቃ ድረስ ወደዚህ መለያ መግባት አይችሉም። የእርሳቸው $items እና $updates እንዳሉ ይቆያሉ።';
  }

  @override
  String membersDeactivated(String name) {
    return 'የ$name መለያ ቦዝኗል';
  }

  @override
  String membersReactivated(String name) {
    return 'የ$name መለያ እንደገና ነቅቷል';
  }

  @override
  String membersRemoveTitle(String name) {
    return '$name ይወገዱ?';
  }

  @override
  String membersRemoveBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'የዚህን መለያ መዳረሻ ያጣሉ። የእርሳቸው $items እና $updates እንዳሉ ይቆያሉ።';
  }

  @override
  String membersRemoved(String name) {
    return '$name ተወግደዋል';
  }

  @override
  String membersInvitedAs(String role) {
    return 'እንደ $role ተጋብዘዋል · በመጠባበቅ ላይ';
  }

  @override
  String get membersCopyInviteLink => 'የግብዣ አገናኝ ቅዳ';

  @override
  String get membersInviteLinkCopied => 'የግብዣ አገናኝ ተቀድቷል';

  @override
  String get membersRevoke => 'ሻር';

  @override
  String get membersRoleAdmin => 'አስተዳዳሪ';

  @override
  String get membersRoleMember => 'አባል';

  @override
  String get membersRoleViewer => 'ተመልካች';

  @override
  String get membersRoleGuest => 'እንግዳ';

  @override
  String get membersRoleAdminBlurb => 'ሙሉ መዳረሻ፣ አባላትን ማስተዳደር ይችላል';

  @override
  String membersRoleMemberBlurb(String boards, String boardsCap) {
    return '$boards መፍጠር እና ማርትዕ ይችላል';
  }

  @override
  String get membersRoleViewerBlurb => 'የንባብ ብቻ መዳረሻ';

  @override
  String membersRoleGuestBlurb(String boards, String boardsCap) {
    return 'የተጨመረባቸውን ሊጋሩ የሚችሉ $boards ብቻ ያያል';
  }

  @override
  String get archiveTitle => 'ማህደር እና መጣያ';

  @override
  String get archiveTabArchive => 'ማህደር';

  @override
  String get archiveTabTrash => 'መጣያ';

  @override
  String archiveDeleteTitle(String name) {
    return '\"$name\" እስከመጨረሻው ይሰረዝ?';
  }

  @override
  String get archiveDeleteBody => 'ይህ ሊቀለበስ አይችልም።';

  @override
  String get archiveDeletePermanently => 'እስከመጨረሻው ሰርዝ';

  @override
  String archiveRestored(String name) {
    return '\"$name\" ተመልሷል';
  }

  @override
  String archiveDeleted(String name) {
    return '\"$name\" እስከመጨረሻው ተሰርዟል';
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
  String get archiveStampArchived => 'በማህደር የተቀመጠ';

  @override
  String get archiveStampDeleted => 'የተሰረዘ';

  @override
  String get archiveStampArchivedJustNow => 'አሁን በማህደር ተቀምጧል';

  @override
  String get archiveStampDeletedJustNow => 'አሁን ተሰርዟል';

  @override
  String archiveStampArchivedAgo(String time) {
    return 'ከ$time በፊት በማህደር ተቀምጧል';
  }

  @override
  String archiveStampDeletedAgo(String time) {
    return 'ከ$time በፊት ተሰርዟል';
  }

  @override
  String get archiveStampArchivedYesterday => 'ትናንት በማህደር ተቀምጧል';

  @override
  String get archiveStampDeletedYesterday => 'ትናንት ተሰርዟል';

  @override
  String archiveStampArchivedOn(String date) {
    return 'በ$date በማህደር ተቀምጧል';
  }

  @override
  String archiveStampDeletedOn(String date) {
    return 'በ$date ተሰርዟል';
  }

  @override
  String get archivePurgedSoon => 'በቅርቡ እስከመጨረሻው ይሰረዛል';

  @override
  String archivePurgedIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'በ$count ቀናት ውስጥ እስከመጨረሻው ይሰረዛል',
      one: 'በ1 ቀን ውስጥ እስከመጨረሻው ይሰረዛል',
    );
    return '$_temp0';
  }

  @override
  String archivePrivateBoard(String board, String boardCap) {
    return 'የግል $board';
  }

  @override
  String archiveShareableBoard(String board, String boardCap) {
    return 'ሊጋራ የሚችል $board';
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
    return 'በ$name ውስጥ';
  }

  @override
  String get archiveTrashEmptyTitle => 'መጣያው ባዶ ነው';

  @override
  String get archiveEmptyTitle => 'በማህደሩ ውስጥ ምንም የለም';

  @override
  String archiveTrashEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'የተሰረዙ $boards እና $items እስከመጨረሻው ከመሰረዛቸው በፊት\nለ30 ቀናት እዚህ ይቆያሉ።';
  }

  @override
  String archiveEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'በማህደር የተቀመጡ $boards እና $items እዚህ ይታያሉ፤\nበሚፈልጓቸው ጊዜ ሁሉ ሊመልሷቸው ይችላሉ።';
  }

  @override
  String get activityTitle => 'እንቅስቃሴ';

  @override
  String get activityGroupAll => 'ሁሉም';

  @override
  String activityGroupItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get activityGroupValues => 'እሴቶች';

  @override
  String get activityGroupStructure => 'መዋቅር';

  @override
  String activityGroupBoard(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get activityPerson => 'ሰው';

  @override
  String get activityFilterByPerson => 'በሰው አጣራ';

  @override
  String get activityAnyone => 'ማንኛውም ሰው';

  @override
  String get activityUndoTitle => 'ይህ ለውጥ ይቀልበስ?';

  @override
  String activityUndoBody(String change) {
    return 'ይህ \"$change\" የሚለውን ለውጥ ይቀለብሳል። መቀልበሱም ይመዘገባል።';
  }

  @override
  String get activityUndo => 'ቀልብስ';

  @override
  String get activityChangeUndone => 'ለውጡ ተቀልብሷል';

  @override
  String get activityUndoneTag => 'ተቀልብሷል';

  @override
  String get activityLoading => 'በመጫን ላይ…';

  @override
  String get activityLoadMore => 'ተጨማሪ ጫን';

  @override
  String get activityBeginningOfLog => 'የመዝገቡ መጀመሪያ';

  @override
  String get activityEmptyFilteredTitle => 'ከዚህ ማጣሪያ ጋር የሚዛመድ ምንም የለም';

  @override
  String get activityEmptyTitle => 'እስካሁን ምንም እንቅስቃሴ የለም';

  @override
  String get activityEmptyFilteredBody => 'ሌላ ዓይነት ወይም ሰው ይሞክሩ።';

  @override
  String activityEmptyBody(String board, String boardCap) {
    return 'በዚህ $board ላይ የሚደረግ እያንዳንዱ ለውጥ እዚህ ይመዘገባል፤\nየቅርብ ጊዜዎቹም ሊቀለበሱ ይችላሉ።';
  }

  @override
  String get activityLoadOlder => 'የቆየ እንቅስቃሴ ጫን';

  @override
  String get activityValueYes => 'አዎ';

  @override
  String get activityValueNo => 'አይ';

  @override
  String get activityValueChecked => 'ምልክት የተደረገበት';

  @override
  String get activityValueUnchecked => 'ምልክት ያልተደረገበት';

  @override
  String activityValueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count እሴቶች',
      one: '1 እሴት',
    );
    return '$_temp0';
  }

  @override
  String activityValuePeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሰዎች',
      one: '1 ሰው',
    );
    return '$_temp0';
  }

  @override
  String activityValueTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count መለያ ቃላት',
      one: '1 መለያ ቃል',
    );
    return '$_temp0';
  }

  @override
  String activityValueFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ፋይሎች',
      one: '1 ፋይል',
    );
    return '$_temp0';
  }

  @override
  String activityItemCreated(String actor, String item, String itemCap) {
    return '$actor ይህን $item ፈጥረዋል';
  }

  @override
  String activitySubitemAdded(String actor, String subitem, String subitemCap) {
    return '$actor $subitem አክለዋል';
  }

  @override
  String activityItemRenamedTo(String actor, String name) {
    return '$actor ስሙን ወደ \"$name\" ቀይረዋል';
  }

  @override
  String activityItemMoved(String actor, String group, String groupCap) {
    return '$actor ወደ ሌላ $group አዛውረውታል';
  }

  @override
  String activityItemMovedToBoard(String actor, String board, String boardCap) {
    return '$actor ወደ ሌላ $board አዛውረውታል';
  }

  @override
  String activityItemDuplicated(String actor, String item, String itemCap) {
    return '$actor $item አባዝተዋል';
  }

  @override
  String activityItemArchived(String actor) {
    return '$actor በማህደር አስቀምጠውታል';
  }

  @override
  String activityItemTrashed(String actor) {
    return '$actor ሰርዘውታል';
  }

  @override
  String activityItemRestored(String actor) {
    return '$actor መልሰውታል';
  }

  @override
  String activityColumnValueChanged(String actor, String column) {
    return '$actor የ$column እሴት ቀይረዋል';
  }

  @override
  String activityValueChanged(String actor) {
    return '$actor የዓምድ እሴት ቀይረዋል';
  }

  @override
  String activityBoardCreated(String actor, String board, String boardCap) {
    return '$actor ይህን $board ፈጥረዋል';
  }

  @override
  String activityBoardRenamed(
    String actor,
    String name,
    String board,
    String boardCap,
  ) {
    return '$actor የ$board ስም ወደ \"$name\" ቀይረዋል';
  }

  @override
  String activityBoardArchived(String actor, String board, String boardCap) {
    return '$actor ይህን $board በማህደር አስቀምጠዋል';
  }

  @override
  String activityBoardTrashed(String actor, String board, String boardCap) {
    return '$actor ይህን $board ሰርዘዋል';
  }

  @override
  String activityBoardRestored(String actor, String board, String boardCap) {
    return '$actor ይህን $board መልሰዋል';
  }

  @override
  String activityGroupCreated(String actor, String group, String groupCap) {
    return '$actor $group አክለዋል';
  }

  @override
  String activityGroupRenamed(
    String actor,
    String name,
    String group,
    String groupCap,
  ) {
    return '$actor የአንድ $group ስም ወደ \"$name\" ቀይረዋል';
  }

  @override
  String activityGroupDeleted(String actor, String group, String groupCap) {
    return '$actor አንድ $group ሰርዘዋል';
  }

  @override
  String activityColumnCreated(String actor, String name) {
    return '$actor \"$name\" የተባለ ዓምድ አክለዋል';
  }

  @override
  String activityColumnRenamed(String actor, String name) {
    return '$actor የአንድ ዓምድ ስም ወደ \"$name\" ቀይረዋል';
  }

  @override
  String activityColumnMoved(String actor) {
    return '$actor የዓምዶችን ቅደም ተከተል ቀይረዋል';
  }

  @override
  String activityColumnDeleted(String actor, String name) {
    return '$actor \"$name\" የተባለውን ዓምድ ሰርዘዋል';
  }

  @override
  String activityMemberAdded(String actor) {
    return '$actor አባል አክለዋል';
  }

  @override
  String activityMemberRemoved(String actor) {
    return '$actor አባል አስወግደዋል';
  }

  @override
  String activityUndone(String actor) {
    return '$actor ለውጥ ቀልብሰዋል';
  }

  @override
  String activityOther(String actor, String event) {
    return '$actor $event';
  }

  @override
  String activityFeedItemCreated(String actor, String item) {
    return '$actor \"$item\" ፈጥረዋል';
  }

  @override
  String activityFeedSubitemAdded(
    String actor,
    String item,
    String subitem,
    String subitemCap,
  ) {
    return '$actor \"$item\" የተባለ $subitem አክለዋል';
  }

  @override
  String activityFeedItemRenamed(String actor, String from, String to) {
    return '$actor የ\"$from\" ስም ወደ \"$to\" ቀይረዋል';
  }

  @override
  String activityFeedItemMoved(
    String actor,
    String item,
    String group,
    String groupCap,
  ) {
    return '$actor \"$item\" ወደ ሌላ $group አዛውረዋል';
  }

  @override
  String activityFeedItemArchived(String actor, String item) {
    return '$actor \"$item\" በማህደር አስቀምጠዋል';
  }

  @override
  String activityFeedItemTrashed(String actor, String item) {
    return '$actor \"$item\" ሰርዘዋል';
  }

  @override
  String activityFeedItemRestored(String actor, String item) {
    return '$actor \"$item\" መልሰዋል';
  }

  @override
  String activityFeedItemDuplicated(String actor, String name) {
    return '$actor \"$name\" አባዝተዋል';
  }

  @override
  String activityFeedColumnValueChanged(
    String actor,
    String column,
    String item,
  ) {
    return '$actor በ\"$item\" ላይ የ$column እሴት ቀይረዋል';
  }

  @override
  String activityFeedValueChanged(String actor, String item) {
    return '$actor በ\"$item\" ላይ እሴት ቀይረዋል';
  }

  @override
  String itemRenameTitle(String item, String itemCap) {
    return '$itemCap እንደገና ሰይም';
  }

  @override
  String itemArchivedToast(String name) {
    return '\"$name\" በማህደር ተቀምጧል';
  }

  @override
  String itemTrashedToast(String name) {
    return '\"$name\" ወደ መጣያ ተዛውሯል';
  }

  @override
  String itemDeleteTitle(String name) {
    return '\"$name\" ይሰረዝ?';
  }

  @override
  String itemDeleteBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'ይህ እና በሥሩ ያሉት $count $subitems ወደ መጣያ ይዛወራሉ፤ ካልመለሷቸው በስተቀር ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛሉ።',
      one:
          'ይህ እና በሥሩ ያለው 1 $subitem ወደ መጣያ ይዛወራሉ፤ ካልመለሷቸው በስተቀር ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛሉ።',
      zero: 'ወደ መጣያ ይዛወራል፤ ካልመለሱት በስተቀር ከ30 ቀናት በኋላ እስከመጨረሻው ይሰረዛል።',
    );
    return '$_temp0';
  }

  @override
  String itemCreatedAgo(String time) {
    return '$time የተፈጠረ';
  }

  @override
  String itemTitleFallback(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String itemOpenBoard(String board, String boardCap) {
    return '$boardCap ክፈት';
  }

  @override
  String get itemTabColumns => 'ዓምዶች';

  @override
  String itemTabUpdates(String updatesCap) {
    return '$updatesCap';
  }

  @override
  String itemTabUpdatesCount(int count, String updatesCap) {
    return '$updatesCap ($count)';
  }

  @override
  String get itemTabFiles => 'ፋይሎች';

  @override
  String itemTabSubitemsCount(int count, String subitemsCap) {
    return '$subitemsCap ($count)';
  }

  @override
  String itemInParent(String name) {
    return 'በ$name ውስጥ';
  }

  @override
  String itemParentFallback(String item, String itemCap) {
    return 'ወላጅ $item';
  }

  @override
  String itemSetColumn(String column) {
    return '$column አዘጋጅ';
  }

  @override
  String get itemActivityUndone => 'ተቀልብሷል';

  @override
  String itemUpdatesEmptyTitle(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'በዚህ $item ውስጥ የመጀመሪያውን $update ይጻፉ';
  }

  @override
  String get itemUpdatesEmptyBody =>
      'ከቡድንዎ ጋር ለማጋራት አንድን ሰው ይጥቀሱ\nወይም ፋይሎችን ይስቀሉ';

  @override
  String itemWriteUpdateHint(String update, String updateCap) {
    return '$update ይጻፉ… (ለመጥቀስ @name)';
  }

  @override
  String get itemWriteReplyHint => 'ምላሽ ይጻፉ…';

  @override
  String itemFilesEmptyTitle(String item, String itemCap) {
    return 'በዚህ $item ውስጥ ምንም ፋይል የለም';
  }

  @override
  String itemFilesEmptyBody(String item, String itemCap) {
    return 'የዚህን $item ሁሉንም ነገር በአንድ ቦታ ለማቆየት\nፋይሎችን ይስቀሉ።';
  }

  @override
  String get itemUploadFile => 'ፋይል ስቀል';

  @override
  String get itemDeleteFile => 'ፋይል ሰርዝ';

  @override
  String itemSubitemsEmptyTitle(String subitems, String subitemsCap) {
    return 'እስካሁን ምንም $subitems የሉም';
  }

  @override
  String itemSubitemsEmptyBody(String item, String itemCap) {
    return 'ይህን $item አንድ በአንድ ሊከታተሏቸው ወደሚችሉ\nትናንሽ ደረጃዎች ይከፋፍሉ።';
  }

  @override
  String itemSubitemsEmptyReadOnly(String item, String itemCap) {
    return 'ይህ $item ወደ ደረጃዎች አልተከፋፈለም።';
  }

  @override
  String itemSubitemActions(String subitem, String subitemCap) {
    return 'የ$subitem ተግባራት';
  }

  @override
  String itemAddSubitem(String subitem, String subitemCap) {
    return '$subitem አክል';
  }

  @override
  String get itemSetShort => 'አዘጋጅ';

  @override
  String get termWorkspace => 'የሥራ ቦታ';

  @override
  String get termWorkspaces => 'የሥራ ቦታዎች';

  @override
  String get termBoard => 'ሰሌዳ';

  @override
  String get termBoards => 'ሰሌዳዎች';

  @override
  String get termGroup => 'ምድብ';

  @override
  String get termGroups => 'ምድቦች';

  @override
  String get termItem => 'ንጥል';

  @override
  String get termItems => 'ንጥሎች';

  @override
  String get termSubitem => 'ንዑስ ንጥል';

  @override
  String get termSubitems => 'ንዑስ ንጥሎች';

  @override
  String get termUpdate => 'ዝማኔ';

  @override
  String get termUpdates => 'ዝማኔዎች';

  @override
  String get orgSettingsTitle => 'የተቋም ቅንብሮች';

  @override
  String get orgSettingsEntrySubtitle => 'ገጽታ፣ የቃላት አጠቃቀም፣ ክልል እና ባህሪያት';

  @override
  String get orgReadOnly => 'እነዚህን ቅንብሮች መቀየር የሚችሉት አስተዳዳሪዎች ብቻ ናቸው።';

  @override
  String get orgBranding => 'ገጽታ';

  @override
  String get orgDisplayName => 'የሚታይ ስም';

  @override
  String get orgLogo => 'አርማ';

  @override
  String get orgLogoUpload => 'አርማ ስቀል';

  @override
  String get orgLogoRemove => 'አርማ አስወግድ';

  @override
  String get orgPrimaryColor => 'ዋና ቀለም';

  @override
  String get orgAccentColor => 'የማድመቂያ ቀለም';

  @override
  String get orgColorHint => '#RRGGBB፤ ነባሪውን ለመጠቀም ባዶ ይተዉት';

  @override
  String get orgColorInvalid => 'በ#RRGGBB ቅርጸት ቀለም ያስገቡ';

  @override
  String orgContrastLow(String ratio, String min) {
    return 'ከነጭ ጽሑፍ ጋር ያለው ንፅፅር $ratio:1 ነው፤ $min:1 ያስፈልጋል';
  }

  @override
  String orgContrastOk(String ratio) {
    return 'ከነጭ ጽሑፍ ጋር ያለው ንፅፅር $ratio:1';
  }

  @override
  String get orgLoginMessage => 'የመግቢያ ገጽ መልዕክት';

  @override
  String get orgTerminology => 'የቃላት አጠቃቀም';

  @override
  String get orgTerminologyHint =>
      'ለዚህ ተቋም ተጠቃሚዎች በሙሉ ዋና ዋና ቃላትን እንደገና ይሰይሙ። ነባሪውን ለማቆየት መስኩን ባዶ ይተዉት።';

  @override
  String get orgTerminologyLanguage => 'የቃላቱ ቋንቋ';

  @override
  String get orgSingular => 'ነጠላ';

  @override
  String get orgPlural => 'ብዙ ቁጥር';

  @override
  String get orgLocale => 'ቋንቋ እና ክልል';

  @override
  String get orgDefaultLanguage => 'ነባሪ ቋንቋ';

  @override
  String get orgTimezone => 'የሰዓት ሰቅ';

  @override
  String get orgTimezoneHint => 'የIANA ስም፣ ለምሳሌ Africa/Addis_Ababa';

  @override
  String get orgCalendar => 'የቀን መቁጠሪያ';

  @override
  String get orgCalendarGregorian => 'ግሪጎሪያን';

  @override
  String get orgCalendarEthiopian => 'የኢትዮጵያ';

  @override
  String get orgCalendarBoth => 'ሁለቱም';

  @override
  String get orgWeekStart => 'ሳምንቱ የሚጀምረው';

  @override
  String get orgWeekMonday => 'ሰኞ';

  @override
  String get orgWeekSunday => 'እሑድ';

  @override
  String get orgWeekSaturday => 'ቅዳሜ';

  @override
  String get orgDateFormat => 'የቀን ቅርጸት';

  @override
  String get orgNumberFormat => 'የቁጥር ቅርጸት';

  @override
  String get orgFormatLocale => 'ቋንቋውን ተከተል';

  @override
  String get orgCurrency => 'ነባሪ ገንዘብ';

  @override
  String get orgCurrencyHint => 'የISO 4217 ኮድ፣ ለምሳሌ ETB';

  @override
  String get orgFeatures => 'ባህሪያት';

  @override
  String get orgFeaturesHint => 'የጠፉ ሞጁሎች በመተግበሪያው ውስጥ ይደበቃሉ፤ አገልጋዩም አይቀበላቸውም።';

  @override
  String get orgFeatureAutomations => 'አውቶሜሽኖች';

  @override
  String get orgFeatureAgile => 'አጃይል፦ ስፕሪንቶች እና ሪፖርቶች';

  @override
  String get orgFeatureTimeTracking => 'የጊዜ ክትትል';

  @override
  String get orgFeatureFormulas => 'ቀመሮች';

  @override
  String get orgFeaturePublicApi => 'ይፋዊ API እና ቶክኖች';

  @override
  String get orgFeatureWebhooks => 'ዌብሁኮች';

  @override
  String get orgFeatureImportExport => 'ማስገባት እና ወደ ውጭ መላክ';

  @override
  String get orgFeatureSso => 'ነጠላ መግቢያ (SSO)';

  @override
  String get orgSave => 'ለውጦችን አስቀምጥ';

  @override
  String get orgSaved => 'የተቋም ቅንብሮች ተቀምጠዋል';

  @override
  String get languageAmharic => 'አማርኛ';

  @override
  String get settingsTimezone => 'የሰዓት ሰቅ';

  @override
  String get settingsCalendarDisplay => 'የቀን መቁጠሪያ';

  @override
  String settingsFollowOrg(String value) {
    return 'የተቋሙ ነባሪ ($value)';
  }

  @override
  String fileVersionBadge(int number) {
    return 'v$number';
  }

  @override
  String get fileVersionsTitle => 'የስሪት ታሪክ';

  @override
  String get fileVersionsOpen => 'ስሪቶች';

  @override
  String get fileVersionUpload => 'አዲስ ስሪት ስቀል';

  @override
  String get fileVersionChangeNote => 'የለውጥ ማስታወሻ';

  @override
  String get fileVersionChangeNoteHint => 'በዚህ ስሪት ምን ተቀየረ?';

  @override
  String get fileVersionCurrent => 'የአሁኑ';

  @override
  String get fileVersionRestore => 'መልስ';

  @override
  String fileVersionRestored(int number) {
    return 'v$number እንደ አሁኑ ስሪት ተመልሷል';
  }

  @override
  String fileVersionRestoredFrom(int number) {
    return 'ከv$number የተመለሰ';
  }

  @override
  String get fileVersionDelete => 'ስሪት ሰርዝ';

  @override
  String fileVersionDeleteConfirm(int number) {
    return 'v$number ይሰረዝ? ይህ ሊቀለበስ አይችልም።';
  }

  @override
  String get fileVersionDownload => 'የማውረጃ አገናኝ ቅዳ';

  @override
  String get fileVersionEditNote => 'ማስታወሻ አርትዕ';

  @override
  String fileVersionUploaded(int number) {
    return 'v$number ተሰቅሏል';
  }

  @override
  String fileVersionMeta(String name, String date, String size) {
    return '$name · $date · $size';
  }

  @override
  String get fileLockCheckOut => 'ለአርትዖት ያዝ';

  @override
  String get fileLockRelease => 'ልቀቅ';

  @override
  String get fileLockBreak => 'መቆለፊያውን አንሳ';

  @override
  String fileLockedBy(String name, String time) {
    return 'እስከ $time ድረስ በ$name ተይዟል';
  }

  @override
  String fileLockedByYou(String time) {
    return 'ይህን ፋይል እስከ $time ድረስ ለአርትዖት ይዘውታል';
  }

  @override
  String fileLockHint(String board) {
    return 'ፋይሉን ለአርትዖት ሲይዙ እስኪለቁት ድረስ በዚህ $board ላይ ያሉ ሌሎች ሰዎች አዲስ ስሪት መስቀል አይችሉም።';
  }

  @override
  String activityFileVersionAdded(String actor, int number, String file) {
    return '$actor የ$file v$number ስሪትን ሰቅለዋል';
  }

  @override
  String activityFileVersionRestored(
    String actor,
    int from,
    int number,
    String file,
  ) {
    return '$actor የ$file v$from ስሪትን እንደ v$number መልሰዋል';
  }

  @override
  String get datePresetThisQuarter => 'ይህ ሩብ ዓመት';

  @override
  String get datePresetLastQuarter => 'ያለፈው ሩብ ዓመት';

  @override
  String get datePresetNextQuarter => 'የሚቀጥለው ሩብ ዓመት';

  @override
  String get datePresetThisYear => 'ይህ ዓመት';

  @override
  String get datePresetLastYear => 'ያለፈው ዓመት';

  @override
  String get datePresetNextYear => 'የሚቀጥለው ዓመት';

  @override
  String get datePresetThisEfy => 'ይህ በጀት ዓመት';

  @override
  String get datePresetLastEfy => 'ያለፈው በጀት ዓመት';

  @override
  String get datePresetNextEfy => 'የሚቀጥለው በጀት ዓመት';

  @override
  String get datePresetThisEfyQuarter => 'ይህ የበጀት ዓመት ሩብ';

  @override
  String get datePresetLastEfyQuarter => 'ያለፈው የበጀት ዓመት ሩብ';

  @override
  String get datePresetNextEfyQuarter => 'የሚቀጥለው የበጀት ዓመት ሩብ';

  @override
  String get ecClockDay => 'ቀን';

  @override
  String get ecClockNight => 'ሌሊት';

  @override
  String get ecPickerChooseMonth => 'ወር ምረጥ';

  @override
  String get ecPickerPreviousMonth => 'ያለፈው ወር';

  @override
  String get ecPickerNextMonth => 'የሚቀጥለው ወር';

  @override
  String get ecPickerPreviousYear => 'ያለፈው ዓመት';

  @override
  String get ecPickerNextYear => 'የሚቀጥለው ዓመት';

  @override
  String ecPickerGregorianHint(String date) {
    return 'ግሪጎሪያን፦ $date';
  }

  @override
  String get packsTitle => 'የመፍትሄ ጥቅሎች';

  @override
  String get packsEntrySubtitle => 'ዝግጁ አደረጃጀቶችን ይጫኑ፣ ያሻሽሉ እና ወደ ውጭ ይላኩ';

  @override
  String get packsAdminOnly => 'የመፍትሄ ጥቅሎችን ማስተዳደር የሚችሉት አስተዳዳሪዎች ብቻ ናቸው።';

  @override
  String get packsTabGallery => 'ስብስብ';

  @override
  String get packsTabInstalled => 'የተጫኑ';

  @override
  String get packsTabExport => 'ወደ ውጭ ላክ';

  @override
  String get packsTemplateBadge => 'አብነት';

  @override
  String packsVersion(String version) {
    return 'ስሪት $version';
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
      other: '$count ዓምዶች',
      one: '1 ዓምድ',
    );
    return '$_temp0';
  }

  @override
  String packsViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count እይታዎች',
      one: '1 እይታ',
    );
    return '$_temp0';
  }

  @override
  String packsAutomationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አውቶሜሽኖች',
      one: '1 አውቶሜሽን',
    );
    return '$_temp0';
  }

  @override
  String packsWorkflowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count የሥራ ፍሰቶች',
      one: '1 የሥራ ፍሰት',
    );
    return '$_temp0';
  }

  @override
  String packsTeamCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቡድኖች',
      one: '1 ቡድን',
    );
    return '$_temp0';
  }

  @override
  String packsFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አቃፊዎች',
      one: '1 አቃፊ',
    );
    return '$_temp0';
  }

  @override
  String get packsPreview => 'ቅድመ እይታ';

  @override
  String get packsInstall => 'ጫን';

  @override
  String packsUpgradeTo(String version) {
    return 'ወደ $version አሻሽል';
  }

  @override
  String get packsImportFile => 'ከፋይል ጫን…';

  @override
  String get packsInvalidFile => 'ይህ ፋይል የመፍትሄ ጥቅል አይደለም።';

  @override
  String packsPreviewTitle(String name) {
    return '$name ይጫን?';
  }

  @override
  String packsUpgradeTitle(String name, String from, String to) {
    return '$name ከ$from ወደ $to ይሻሻል?';
  }

  @override
  String get packsWillCreate => 'የሚፈጠሩት';

  @override
  String get packsNothingNew => 'የሚታከል አዲስ ነገር የለም።';

  @override
  String packsMissingFeatures(String features) {
    return 'በዚህ ተቋም ውስጥ የጠፉ፦ $features። መጀመሪያ በተቋም ቅንብሮች ውስጥ ያብሯቸው።';
  }

  @override
  String packsConflict(String noun, String name) {
    return '“$name” የተባለ $noun አስቀድሞ አለ።';
  }

  @override
  String get packsRenameOnConflict => 'በምትኩ በአዲስ ስም ፍጠር';

  @override
  String packsRenamedTo(String name) {
    return '“$name” በሚል ስም ይፈጠራል።';
  }

  @override
  String packsIncludeSampleItems(String items) {
    return 'የናሙና $items አክል';
  }

  @override
  String packsSettingsChange(String sections) {
    return 'የተቋም ቅንብሮችን ይቀይራል፦ $sections';
  }

  @override
  String get packsUpgradeNote =>
      'ማሻሻያ አዲስ የሆነውን ብቻ ያክላል። እርስዎ የቀየሩት ሁሉ እና ሁሉም ውሂብዎ እንዳሉ ይቆያሉ።';

  @override
  String packsSkipped(String list) {
    return 'ካለፈው ጭነት ወዲህ የተሰረዙ እና እንደገና ያልተፈጠሩ፦ $list';
  }

  @override
  String get packsInstalling => 'በመጫን ላይ…';

  @override
  String packsInstalledToast(String name) {
    return '$name ተጭኗል';
  }

  @override
  String get packsNoneInstalled => 'እስካሁን ምንም ጥቅል አልተጫነም።';

  @override
  String packsInstalledOn(String date) {
    return 'በ$date ተጭኗል';
  }

  @override
  String get packsUpToDate => 'የተዘመነ';

  @override
  String packsExportHint(String workspaces, String boards, String items) {
    return 'ሌላ ተቋም ሊጭነው የሚችል ጥቅል ለማዘጋጀት $workspaces እና $boards ይምረጡ። ሰዎች፣ ፋይሎች እና በ$items መካከል ያሉ አገናኞች አይካተቱም።';
  }

  @override
  String get packsExportName => 'የጥቅል ስም';

  @override
  String get packsExportVersion => 'ስሪት';

  @override
  String packsExportIncludeItems(String items) {
    return '$items አካትት';
  }

  @override
  String get packsExportIncludeSettings =>
      'የቃላት አጠቃቀም፣ የክልል እና የባህሪያት ቅንብሮችን አካትት';

  @override
  String get packsExportButton => 'ጥቅል ወደ ውጭ ላክ';

  @override
  String get packsExportSaved => 'ጥቅሉ ተቀምጧል';

  @override
  String get packsExportCopied => 'ጥቅሉ ተቀድቷል';

  @override
  String packsExportNothing(String workspace, String board) {
    return 'ቢያንስ አንድ $workspace ወይም $board ይምረጡ።';
  }

  @override
  String packsExportDone(String boards) {
    return '$boards ወደ ውጭ ተልከዋል';
  }

  @override
  String get packsRetry => 'እንደገና ሞክር';

  @override
  String get colTypeApproval => 'ይሁንታ';

  @override
  String get boardColumnTypeApproval => 'ይሁንታ';

  @override
  String get colTypeCurrency => 'ገንዘብ';

  @override
  String get boardColumnTypeCurrency => 'ገንዘብ';

  @override
  String colSettingsFooterHintCurrency(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር የየገንዘቡ ድምር';
  }

  @override
  String get approvalStateNotStarted => 'ያልተጀመረ';

  @override
  String get approvalStatePending => 'በመጠባበቅ ላይ';

  @override
  String get approvalStateApproved => 'ጸድቋል';

  @override
  String get approvalStateRejected => 'ውድቅ ተደርጓል';

  @override
  String get approvalStateWithdrawn => 'ተነስቷል';

  @override
  String approvalStepOf(int step, int count) {
    return 'ደረጃ $step ከ$count';
  }

  @override
  String approvalChipPending(int step, int count, String name) {
    return '$step/$count · $name';
  }

  @override
  String get approvalSubmit => 'ለይሁንታ አቅርብ';

  @override
  String approvalSubmitHint(String item) {
    return 'ይህን $item ለይሁንታ ያቅርቡ';
  }

  @override
  String get approvalResubmit => 'እንደገና አቅርብ';

  @override
  String get approvalApprove => 'አጽድቅ';

  @override
  String get approvalReject => 'ውድቅ አድርግ';

  @override
  String get approvalWithdraw => 'አንሳ';

  @override
  String get approvalReassign => 'እንደገና መድብ';

  @override
  String get approvalReassignTitle => 'የዚህን ደረጃ አጽዳቂዎች እንደገና መድብ';

  @override
  String get approvalCommentHint => 'አስተያየት (አማራጭ)';

  @override
  String get approvalCommentRequired => 'ውድቅ ለማድረግ አስተያየት ያክሉ';

  @override
  String get approvalRuleAny => 'ማንኛውም አንድ አጽዳቂ';

  @override
  String get approvalRuleAll => 'ሁሉም አጽዳቂዎች';

  @override
  String approvalRound(int round) {
    return 'ዙር $round';
  }

  @override
  String approvalDecisionApproved(String name) {
    return '$name አጽድቀዋል';
  }

  @override
  String approvalDecisionRejected(String name) {
    return '$name ውድቅ አድርገዋል';
  }

  @override
  String approvalWaitingFor(String names) {
    return 'በመጠባበቅ ላይ፦ $names';
  }

  @override
  String approvalSubmittedBy(String name) {
    return 'በ$name የቀረበ';
  }

  @override
  String approvalDue(String date) {
    return 'የማብቂያ ቀን፦ $date';
  }

  @override
  String get approvalOverdue => 'ጊዜው ያለፈበት';

  @override
  String get approvalHistory => 'ያለፉ ዙሮች';

  @override
  String get approvalNoSteps => 'መጀመሪያ በዓምድ ቅንብሮች ውስጥ የይሁንታ ደረጃዎችን ያክሉ።';

  @override
  String get approvalLocked => 'ይሁንታው በመጠባበቅ ላይ እያለ ተቆልፏል';

  @override
  String get approvalSettingsSteps => 'ደረጃዎች';

  @override
  String get approvalSettingsAddStep => 'ደረጃ አክል';

  @override
  String get approvalSettingsStepName => 'የደረጃ ስም';

  @override
  String get approvalSettingsApprovers => 'አጽዳቂዎች';

  @override
  String get approvalSettingsTeams => 'ቡድኖች';

  @override
  String approvalSettingsPeopleColumns(String item) {
    return 'የ$item የሰዎች ዓምዶች';
  }

  @override
  String approvalSettingsRoles(String board, String boardCap) {
    return 'የ$boardCap ሚናዎች';
  }

  @override
  String approvalSettingsRoleOwners(String board, String boardCap) {
    return 'የ$boardCap ባለቤቶች';
  }

  @override
  String approvalSettingsRoleMembers(String board, String boardCap) {
    return 'የ$boardCap አባላት';
  }

  @override
  String get approvalSettingsRule => 'ደንብ';

  @override
  String get approvalSettingsDueDays => 'የማብቂያ ጊዜ በቀናት (አማራጭ)';

  @override
  String get approvalSettingsOnReject => 'ውድቅ ሲደረግ';

  @override
  String get approvalSettingsOnRejectStop => 'እንደገና እስኪቀርብ ድረስ አቁም';

  @override
  String get approvalSettingsOnRejectRestart => 'ወደ ደረጃ 1 ተመለስ';

  @override
  String get approvalSettingsLockColumns => 'በመጠባበቅ ላይ እያለ ዓምዶችን ቆልፍ';

  @override
  String get approvalSettingsRequireComment => 'ውድቅ ለማድረግ አስተያየት ግዴታ ይሁን';

  @override
  String get approvalSettingsAllowSelf => 'አቅራቢው የራሱን ጥያቄ ማጽደቅ ይችላል';

  @override
  String get approvalSettingsNeedApprover =>
      'እያንዳንዱ ደረጃ ስም እና ቢያንስ አንድ አጽዳቂ ያስፈልገዋል';

  @override
  String get myWorkAwaitingApproval => 'የእኔን ይሁንታ የሚጠብቁ';

  @override
  String notificationsApprovalRequested(String actor, String item) {
    return '$actor ለ\"$item\" ይሁንታዎን ጠይቀዋል';
  }

  @override
  String notificationsApprovalReminder(String item) {
    return 'ለ\"$item\" የሚሰጡት ይሁንታ ጊዜው አልፏል';
  }

  @override
  String notificationsApprovalApproved(String item) {
    return '\"$item\" ጸድቋል';
  }

  @override
  String notificationsApprovalRejected(String actor, String item) {
    return '$actor \"$item\" ውድቅ አድርገዋል';
  }

  @override
  String activityApprovalSubmit(String actor, String column) {
    return '$actor $column ለይሁንታ አቅርበዋል';
  }

  @override
  String activityApprovalResubmit(String actor, String column) {
    return '$actor $column እንደገና አቅርበዋል';
  }

  @override
  String activityApprovalApprove(String actor, String column) {
    return '$actor $column አጽድቀዋል';
  }

  @override
  String activityApprovalReject(String actor, String column) {
    return '$actor $column ውድቅ አድርገዋል';
  }

  @override
  String activityApprovalWithdraw(String actor, String column) {
    return '$actor $column አንስተዋል';
  }

  @override
  String activityApprovalReassign(String actor, String column) {
    return '$actor የ$column አጽዳቂዎችን እንደገና መድበዋል';
  }

  @override
  String get currencyEnterAmount => 'መጠን ያስገቡ፣ ለምሳሌ 1250.50';

  @override
  String get currencySettingsCode => 'ገንዘብ (ISO 4217)';

  @override
  String get currencySettingsCodeInvalid => 'እንደ ETB ያለ ባለ 3 ፊደል ኮድ ይጠቀሙ';

  @override
  String get currencySettingsDisplay => 'አሳይ';

  @override
  String get currencyDisplaySymbol => 'ምልክት';

  @override
  String get currencyDisplayCode => 'ኮድ';

  @override
  String get currencySettingsBudgetRole => 'የበጀት ሪፖርት';

  @override
  String get budgetRoleNone => 'ሪፖርት አይደረግም';

  @override
  String get budgetRoleBudget => 'በጀት';

  @override
  String get budgetRoleCommitted => 'የተያዘ';

  @override
  String get budgetRoleActual => 'ትክክለኛ ወጪ';

  @override
  String get budgetAvailable => 'ቀሪ';

  @override
  String budgetPerGroup(String group) {
    return 'በየ$group';
  }

  @override
  String get budgetEmpty =>
      'ማጠቃለያውን ለማየት የገንዘብ ዓምዶችን እንደ በጀት፣ የተያዘ ወይም ትክክለኛ ወጪ ምልክት ያድርጉ።';

  @override
  String get boardMenuAgile => 'የሥራ ክምችት እና ስፕሪንቶች';

  @override
  String get colTypeSprint => 'ስፕሪንት';

  @override
  String get boardColumnTypeSprint => 'ስፕሪንት';

  @override
  String colTypeItemType(String item, String itemCap) {
    return 'የ$itemCap ዓይነት';
  }

  @override
  String boardColumnTypeItemType(String item, String itemCap) {
    return 'የ$item ዓይነት';
  }

  @override
  String get agileTitle => 'አጃይል';

  @override
  String get agileBacklog => 'የሥራ ክምችት';

  @override
  String get agileReleases => 'ልቀቶች';

  @override
  String get agileReports => 'ሪፖርቶች';

  @override
  String get agileFeatureOff => 'የአጃይል ባህሪያት ለተቋምዎ ጠፍተዋል።';

  @override
  String agileOwnersOnly(String board) {
    return 'የአጃይል ዝግጅቱን መቀየር የሚችሉት የ$board ባለቤቶች ብቻ ናቸው።';
  }

  @override
  String get agileSetupTitle => 'የአጃይል ዝግጅት';

  @override
  String get agileSettingsSaved => 'የአጃይል ቅንብሮች ተቀምጠዋል';

  @override
  String get agileSprintsSection => 'ስፕሪንቶች';

  @override
  String get agileEnableSprints => 'ስፕሪንቶችን አንቃ';

  @override
  String get agileEnableSprintsHint =>
      'የስፕሪንት ዓምድ እና የስፕሪንት ዕቅድ የሥራ ክምችት ያክላል።';

  @override
  String get agileEstimateColumn => 'የግምት (የታሪክ ነጥቦች) ዓምድ';

  @override
  String get agileEstimateColumnHint => 'የቁጥር ዓምድ፤ አቅምን እና ሪፖርቶችን በነጥብ ይወስናል።';

  @override
  String get agileStatusColumn => 'ለሪፖርቶች የሁኔታ ዓምድ';

  @override
  String get agileStatusColumnHint => 'የ“ተጠናቋል” ስያሜዎቹ እንደተጠናቀቀ የሚቆጠረውን ይወስናሉ።';

  @override
  String get agileFirstStatusColumn => 'የመጀመሪያው የሁኔታ ዓምድ';

  @override
  String agileItemTypes(String item, String itemCap) {
    return 'የ$itemCap ዓይነቶች';
  }

  @override
  String agileItemTypesHint(String items) {
    return 'እንደ ታሪክ ወይም ስህተት ያሉ ዓይነቶች። $items ዓይነቱን ከመያዛቸው በፊት አስገዳጅ ዓምዶች መሞላት አለባቸው።';
  }

  @override
  String agileNoItemTypes(String item, String itemCap) {
    return 'እስካሁን የ$item ዓይነቶች የሉም።';
  }

  @override
  String get agileAddItemType => 'ዓይነት አክል';

  @override
  String get agileEditItemType => 'ዓይነት አርትዕ';

  @override
  String get agileItemTypeName => 'ስም';

  @override
  String get agileItemTypeNameRequired => 'ስም ያስገቡ';

  @override
  String get agileItemTypeIcon => 'አዶ';

  @override
  String get agileItemTypeColor => 'ቀለም';

  @override
  String get agileRequiredColumns => 'አስገዳጅ ዓምዶች';

  @override
  String get agileRequiredColumnsHint => 'ይህን ዓይነት ለመመደብ መሞላት አለባቸው።';

  @override
  String agileRequires(String columns) {
    return 'የሚያስፈልጉ፦ $columns';
  }

  @override
  String agileDefaultType(String items, String itemsCap) {
    return 'ለአዲስ $items ነባሪ ዓይነት';
  }

  @override
  String agileFlaggedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ደንቡ ከመጨመሩ በፊት የተፈጠሩ $count $items',
      one: 'ደንቡ ከመጨመሩ በፊት የተፈጠረ 1 $item',
    );
    return '$_temp0';
  }

  @override
  String get agileFlaggedHint =>
      'እነዚህ ደንብ ከመጨመሩ በፊት የተፈጠሩ ሲሆን አሁንም አስገዳጅ ዓምድ ይጎድላቸዋል። አልታገዱም።';

  @override
  String agileMissing(String columns) {
    return 'የጎደሉ፦ $columns';
  }

  @override
  String agileMissingRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አስገዳጅ ዓምዶች ይጎድላሉ',
      one: '1 አስገዳጅ ዓምድ ይጎድላል',
    );
    return '$_temp0';
  }

  @override
  String get agileClearType => 'ዓይነት አጽዳ';

  @override
  String get agileNoType => 'ዓይነት የለም';

  @override
  String get agileOtherType => 'ሌላ';

  @override
  String agileBacklogEmpty(String items) {
    return 'እዚህ ምንም $items የሉም። ለማቀድ $items ወደዚህ ይጎትቱ።';
  }

  @override
  String agileSprintEmpty(String items, String itemsCap) {
    return 'ይህን ስፕሪንት ለማቀድ $items ወደዚህ ይጎትቱ።';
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
    return '$_temp0 · $points ነጥብ';
  }

  @override
  String get agileCreateSprint => 'ስፕሪንት ፍጠር';

  @override
  String get agileFilterAssignee => 'የተመደበለት';

  @override
  String get agileFilterLabel => 'ስያሜ';

  @override
  String get agileClearFilters => 'ማጣሪያዎችን አጽዳ';

  @override
  String get agileDragToRank => 'ቅደም ተከተል ለማስያዝ ይጎትቱ';

  @override
  String agileItemOptions(String item, String itemCap) {
    return 'የ$itemCap አማራጮች';
  }

  @override
  String get agileNotEstimated => 'ያልተገመተ';

  @override
  String agileEstimateLabel(String points) {
    return 'ግምት $points';
  }

  @override
  String get agileMoveToTop => 'ወደ ላይ አንቀሳቅስ';

  @override
  String get agileMoveToBottom => 'ወደ ታች አንቀሳቅስ';

  @override
  String get agileMoveToBacklog => 'ወደ የሥራ ክምችት አንቀሳቅስ';

  @override
  String agileMoveToSprint(String name) {
    return 'ወደ $name አንቀሳቅስ';
  }

  @override
  String get agileFixVersions => 'የልቀት ስሪቶች';

  @override
  String get agileSprintActive => 'ንቁ';

  @override
  String get agileSprintPlanned => 'የታቀደ';

  @override
  String get agileSprintOptions => 'የስፕሪንት አማራጮች';

  @override
  String get agileNewSprint => 'አዲስ ስፕሪንት';

  @override
  String get agileEditSprint => 'ስፕሪንት አርትዕ';

  @override
  String get agileSprintName => 'ስም';

  @override
  String get agileSprintNameHint => 'ስፕሪንት 1';

  @override
  String get agileSprintGoal => 'የስፕሪንት ግብ';

  @override
  String get agileSprintStartDate => 'የመጀመሪያ ቀን';

  @override
  String get agileSprintEndDate => 'የመጨረሻ ቀን';

  @override
  String get agileSprintCapacity => 'አቅም (ነጥቦች)';

  @override
  String get agileSprintCapacityHint => 'አማራጭ። የተያዙት ነጥቦች ከዚህ ሲበልጡ ያስጠነቅቃል።';

  @override
  String get agileCapacityInvalid => 'የነጥብ ብዛት ያስገቡ';

  @override
  String get agileSprintDatesOrder => 'የመጀመሪያው ቀን ከመጨረሻው ቀን በኋላ መሆን የለበትም።';

  @override
  String get agileSprintDatesRequired =>
      'ስፕሪንቱን ለመጀመር የመጀመሪያ እና የመጨረሻ ቀን ያስገቡ።';

  @override
  String get agileNoDate => 'ቀን የለም';

  @override
  String get agileStartSprint => 'ስፕሪንት ጀምር';

  @override
  String get agileCompleteSprint => 'ስፕሪንት አጠናቅቅ';

  @override
  String get agileCannotStartSprint => 'ይህን ስፕሪንት መጀመር አይቻልም';

  @override
  String agileSprintAlreadyActive(String board, String boardCap) {
    return 'በዚህ $board ላይ ሌላ ስፕሪንት አስቀድሞ ንቁ ነው። አዲስ ከመጀመርዎ በፊት እሱን ያጠናቅቁ።';
  }

  @override
  String agileSprintAlreadyActiveNamed(String name) {
    return '“$name” አስቀድሞ ንቁ ነው። በአንድ ጊዜ የሚካሄደው አንድ ስፕሪንት ብቻ ነው — መጀመሪያ እሱን ያጠናቅቁ።';
  }

  @override
  String agileSprintStarted(String name) {
    return '$name ተጀምሯል';
  }

  @override
  String agileSprintCompleted(String name) {
    return '$name ተጠናቋል';
  }

  @override
  String agileDeleteSprintTitle(String name) {
    return '$name ይሰረዝ?';
  }

  @override
  String agileDeleteSprintBody(String items, String itemsCap) {
    return 'በውስጡ ያሉት $items ወደ የሥራ ክምችት ይመለሳሉ።';
  }

  @override
  String agileCompleteSprintTitle(String name) {
    return '$name አጠናቅቅ';
  }

  @override
  String agileCompleteSummary(
    int done,
    int total,
    String donePoints,
    String points,
  ) {
    return 'ከ$total ውስጥ $done ተጠናቋል · ከ$points ነጥቦች ውስጥ $donePoints';
  }

  @override
  String get agileCompleteAllDone => 'በዚህ ስፕሪንት ውስጥ ያለው ሁሉም ተጠናቋል።';

  @override
  String agileCompleteMoveOpen(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ያልተጠናቀቁትን $count $items ወደዚህ አንቀሳቅስ፦',
      one: 'ያልተጠናቀቀውን $item ወደዚህ አንቀሳቅስ፦',
    );
    return '$_temp0';
  }

  @override
  String get agileMoveToNewSprint => 'አዲስ ስፕሪንት';

  @override
  String agileDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት ቀርተዋል',
      one: '1 ቀን ቀርቷል',
    );
    return '$_temp0';
  }

  @override
  String get agileEndsToday => 'ዛሬ ያበቃል';

  @override
  String agileOverdueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ጊዜው በ$count ቀናት አልፏል',
      one: 'ጊዜው በ1 ቀን አልፏል',
    );
    return '$_temp0';
  }

  @override
  String agileProgressLabel(int percent) {
    return '$percent% ተጠናቋል';
  }

  @override
  String agilePointsDone(String done, String total) {
    return 'ከ$total ነጥቦች ውስጥ $done ተጠናቋል';
  }

  @override
  String agileItemsDone(int done, int total) {
    return 'ከ$total ውስጥ $done ተጠናቋል';
  }

  @override
  String agileCommittedPoints(String points) {
    return 'የተያዘ $points ነጥብ';
  }

  @override
  String agileCommittedOfCapacity(String points, String capacity) {
    return 'የተያዘ $points / አቅም $capacity ነጥብ';
  }

  @override
  String agileOverCapacity(String points) {
    return 'ከአቅም በ$points ነጥብ በልጧል';
  }

  @override
  String agileUnestimated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ያልተገመቱ',
      one: '1 ያልተገመተ',
    );
    return '$_temp0';
  }

  @override
  String get agileNewRelease => 'አዲስ ልቀት';

  @override
  String get agileEditRelease => 'ልቀት አርትዕ';

  @override
  String get agileReleaseName => 'የስሪት ስም';

  @override
  String get agileReleaseNameRequired => 'የስሪት ስም ያስገቡ';

  @override
  String get agileReleaseDescription => 'መግለጫ';

  @override
  String get agileReleaseStartDate => 'የመጀመሪያ ቀን';

  @override
  String get agileReleaseDate => 'የልቀት ቀን';

  @override
  String agileNoReleases(String items) {
    return 'እስካሁን ልቀቶች የሉም። አንድ ይፍጠሩ፣ ከዚያ ለ$items እንደ ልቀት ስሪት ያክሉት።';
  }

  @override
  String get agileReleased => 'የተለቀቀ';

  @override
  String get agileUnreleased => 'ያልተለቀቀ';

  @override
  String get agileRelease => 'ልቀቅ';

  @override
  String get agileUnrelease => 'ያልተለቀቀ አድርግ';

  @override
  String get agileReleaseOptions => 'የልቀት አማራጮች';

  @override
  String get agileReleaseNotes => 'የልቀት ማስታወሻዎች';

  @override
  String agileReleaseDone(String name) {
    return '$name ተለቋል';
  }

  @override
  String agileDeleteReleaseTitle(String name) {
    return '$name ይሰረዝ?';
  }

  @override
  String agileDeleteReleaseBody(String items, String itemsCap) {
    return '$itemsCap ሌሎች የልቀት ስሪቶቻቸውን እንደያዙ ይቆያሉ።';
  }

  @override
  String agileUnresolvedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ያልተፈቱ $items',
      one: '1 ያልተፈታ $item',
    );
    return '$_temp0';
  }

  @override
  String agileUnresolvedBody(String name, String items, String itemsCap) {
    return 'በ$name ውስጥ ያሉት እነዚህ $items አልተጠናቀቁም። ምን ይደረጉ?';
  }

  @override
  String get agileUnresolvedMove => 'ወደ ሌላ ስሪት አንቀሳቅሳቸው';

  @override
  String get agileUnresolvedRemove => 'ከዚህ ስሪት አስወግዳቸው';

  @override
  String get agileUnresolvedKeep => 'በዚህ ስሪት ውስጥ አቆያቸው';

  @override
  String agileAndMore(int count) {
    return 'እና ሌሎች $count';
  }

  @override
  String get agileCopyText => 'እንደ ጽሑፍ ቅዳ';

  @override
  String get agileCopyMarkdown => 'እንደ Markdown ቅዳ';

  @override
  String get agileCopied => 'ተቀድቷል';

  @override
  String agileReleaseNoItems(String items) {
    return 'በዚህ ልቀት ውስጥ እስካሁን $items የሉም።';
  }

  @override
  String get agileDone => 'ተጠናቋል';

  @override
  String get agileNotDone => 'አልተጠናቀቀም';

  @override
  String get agileReportPeriod => 'ወቅት';

  @override
  String agileLastDays(int days) {
    return '$days ቀን';
  }

  @override
  String get agileUnitPoints => 'ነጥቦች';

  @override
  String get agileUnitPointsCap => 'ነጥቦች';

  @override
  String get agileReportBurndown => 'የቀሪ ሥራ ገበታ';

  @override
  String get agileReportBurnup => 'የተጠናቀቀ ሥራ ገበታ';

  @override
  String get agileReportVelocity => 'ፍጥነት';

  @override
  String get agileReportCumulativeFlow => 'ድምር ፍሰት';

  @override
  String get agileReportCreatedResolved => 'የተፈጠሩ እና የተፈቱ';

  @override
  String get agileCycleTime => 'የዑደት ጊዜ';

  @override
  String get agileLeadTime => 'የአቅርቦት ጊዜ';

  @override
  String get agileGroupDay => 'በየቀኑ';

  @override
  String get agileGroupMonth => 'በወር';

  @override
  String get agileGroupQuarter => 'በሩብ ዓመት';

  @override
  String get agileGroupEcMonth => 'በኢትዮጵያ ወር';

  @override
  String get agileGroupEfyQuarter => 'በበጀት ዓመት ሩብ';

  @override
  String get agileReportNoStartedSprint => 'የቀሪ ሥራ ገበታውን ለማየት ስፕሪንት ይጀምሩ።';

  @override
  String get agileReportNoSprintData => 'ለዚህ ስፕሪንት እስካሁን መረጃ የለም።';

  @override
  String get agileReportNoClosedSprints => 'ፍጥነትን ለማየት ስፕሪንት ያጠናቅቁ።';

  @override
  String get agileReportNoData => 'በዚህ ወቅት ውስጥ ምንም የለም።';

  @override
  String get agileReportNoDoneItems => 'በዚህ ወቅት ውስጥ ምንም አልተጠናቀቀም።';

  @override
  String get agileSeriesRemaining => 'ቀሪ';

  @override
  String get agileSeriesIdeal => 'ተስማሚ';

  @override
  String get agileSeriesScope => 'ወሰን';

  @override
  String get agileSeriesCompleted => 'የተጠናቀቀ';

  @override
  String get agileSeriesCommitted => 'የተያዘ';

  @override
  String get agileSeriesScopeChange => 'የወሰን ለውጥ';

  @override
  String agileSeriesAverage(String value) {
    return 'አማካይ $value';
  }

  @override
  String get agileSeriesCreated => 'የተፈጠሩ';

  @override
  String get agileSeriesResolved => 'የተፈቱ';

  @override
  String agileSeriesItemsByDays(String items, String itemsCap) {
    return '$itemsCap እስኪጠናቀቁ በወሰዱት ቀናት';
  }

  @override
  String get agileSeriesAboveP85 => 'ከ p85 የዘገዩ';

  @override
  String agileStatItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get agileNoStatus => 'ሁኔታ የለም';

  @override
  String agileDays(String days) {
    return '$days ቀን';
  }

  @override
  String agileScopeChanges(String added, String removed, String unit) {
    return 'የወሰን ለውጦች፦ +$added / −$removed $unit';
  }

  @override
  String agileBurndownSummary(String remaining, String committed, String unit) {
    return 'የቀሪ ሥራ ገበታ፦ ከ$committed $unit ውስጥ $remaining ቀርቷል።';
  }

  @override
  String agileBurnupSummary(String completed, String scope, String unit) {
    return 'የተጠናቀቀ ሥራ ገበታ፦ ከ$scope $unit ውስጥ $completed ተጠናቋል።';
  }

  @override
  String agileVelocitySummary(int count, String average, String unit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'የፍጥነት ገበታ፦ $count ስፕሪንቶች',
      one: 'የፍጥነት ገበታ፦ 1 ስፕሪንት',
    );
    return '$_temp0፣ በአማካይ $average $unit ተጠናቋል።';
  }

  @override
  String agileFlowSummary(String counts) {
    return 'የድምር ፍሰት ገበታ። አሁን፦ $counts።';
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
    return 'የ$count $items $kind፦ መካከለኛ እሴት $p50፣ 85ኛ ፐርሰንታይል $p85፣ 95ኛ ፐርሰንታይል $p95።';
  }

  @override
  String agileCreatedResolvedSummary(int created, int resolved) {
    return 'የተፈጠሩ እና የተፈቱ፦ $created ተፈጥረዋል፣ $resolved ተፈትተዋል።';
  }

  @override
  String get errStaleVersion => 'ሌላ ሰው ይህን ቀይሮታል — እንደገና ተጭኗል';

  @override
  String get errFileLocked => 'ይህ ፋይል በሌላ ሰው ተይዟል';

  @override
  String get errFeatureDisabled => 'ይህ ባህሪ ለተቋምዎ ጠፍቷል';

  @override
  String errApprovalLocked(String columns) {
    return 'ይሁንታው በመጠባበቅ ላይ ስለሆነ $columns ተቆልፏል';
  }

  @override
  String get errApprovalNotApprover => 'ለዚህ ደረጃ አጽዳቂ አይደሉም';

  @override
  String get errApprovalSelfApproval => 'የራስዎን ጥያቄ ማጽደቅ አይችሉም';

  @override
  String get errApprovalForbidden => 'ይህን ማድረግ የሚችሉት ጠያቂው ወይም ባለቤት ብቻ ናቸው';

  @override
  String get errApprovalInvalidState =>
      'ይህ ይሁንታ አስቀድሞ ወደ ሌላ ደረጃ ተሸጋግሯል — ያለበትን ለማየት ያድሱ';

  @override
  String get errApprovalNotConfigured => 'ይህ የይሁንታ ዓምድ እስካሁን ደረጃዎች የሉትም';

  @override
  String get errApprovalNoApprovers => 'ይህን ደረጃ ማጽደቅ የሚችል ሰው እስካሁን የለም';

  @override
  String get errApprovalCommentRequired => 'ለመቀጠል አስተያየት ያክሉ';

  @override
  String errWorkflowTransition(String from, String to) {
    return 'የሥራ ፍሰቱ ከ$from ወደ $to መቀየርን አይፈቅድም';
  }

  @override
  String get errWorkflowConditionFailed => 'ይህ የሁኔታ ለውጥ የሥራ ፍሰቱን መስፈርቶች አያሟላም';

  @override
  String errRequiredColumns(String columns) {
    return 'መጀመሪያ $columns ይሙሉ።';
  }

  @override
  String get errAccountReadOnly => 'የመለያዎ ሚና ማየት ብቻ ይፈቅዳል';

  @override
  String errBoardViewer(String board, String boardCap) {
    return 'ይህን $board ማየት ብቻ ይችላሉ';
  }

  @override
  String errBoardViewOnly(String board, String boardCap) {
    return 'በአሁኑ ጊዜ ይህን $board ማርትዕ የሚችሉት ባለቤቶች ብቻ ናቸው';
  }

  @override
  String errBoardStructureLocked(String groups, String groupsCap) {
    return 'እዚህ በዓምዶች፣ በ$groups እና በእይታዎች ላይ ለውጥ ማድረግ የሚችሉት ባለቤቶች ብቻ ናቸው';
  }

  @override
  String get errBoardAssignedRowsOnly =>
      'ማርትዕ የሚችሉት ለእርስዎ ወይም ለቡድንዎ የተመደቡ ረድፎችን ብቻ ነው';

  @override
  String errBoardOwnerRequired(String board, String boardCap) {
    return 'ይህን ማድረግ የሚችሉት የ$board ባለቤቶች ብቻ ናቸው';
  }

  @override
  String get errColumnEditRestricted => 'ይህን ዓምድ ለማርትዕ ፈቃድ የለዎትም';

  @override
  String get errColumnViewRestricted => 'ይህን ዓምድ ለማየት ፈቃድ የለዎትም';

  @override
  String errWorkspaceClosed(String workspace, String workspaceCap) {
    return 'ይህ $workspace አባል ላልሆኑ ዝግ ነው';
  }

  @override
  String errWorkspaceOwnerRequired(String workspace, String workspaceCap) {
    return 'ይህን ማድረግ የሚችሉት የ$workspace ባለቤቶች ብቻ ናቸው';
  }

  @override
  String get errTeamManagerRequired => 'ይህን ማድረግ የሚችሉት የቡድን ባለቤቶች ብቻ ናቸው';

  @override
  String get errAdminRequired => 'ይህን ማድረግ የሚችሉት አስተዳዳሪዎች ብቻ ናቸው';

  @override
  String errAutomationCreatorLostAccess(String board, String boardCap) {
    return 'የአውቶሜሽኑ ባለቤት ከእንግዲህ ይህን $board ማርትዕ አይችሉም';
  }

  @override
  String get errRateLimited => 'በጣም ብዙ ጥያቄዎች — እባክዎ ከጥቂት ቆይታ በኋላ እንደገና ይሞክሩ';

  @override
  String get errWorkflowOnlyAssignees =>
      'ይህን ለውጥ ማድረግ የሚችሉት የተመደቡት ሰዎች ብቻ ናቸው።';

  @override
  String errWorkflowOnlyOwners(String board, String boardCap) {
    return 'ይህን ለውጥ ማድረግ የሚችሉት የ$board ባለቤቶች ብቻ ናቸው።';
  }

  @override
  String get errWorkflowBlocked => 'ይህ ባልተጠናቀቀ ሥራ ምክንያት ታግዷል።';

  @override
  String errWorkflowApprovalRequired(String columns) {
    return 'መጀመሪያ $columns መጽደቅ አለበት።';
  }

  @override
  String get errUnknownColumn => 'አንድ ዓምድ';

  @override
  String get errNoStatus => 'ሁኔታ የለም';

  @override
  String presenceViewingNow(String names) {
    return 'አሁን እያዩ ያሉ፦ $names';
  }

  @override
  String get workflowPickerHint => 'የሚታዩት ይህ የሥራ ፍሰት የሚፈቅዳቸው ለውጦች ብቻ ናቸው';

  @override
  String get workflowPickerNoMoves => 'የሥራ ፍሰቱ ከዚህ ወደ ሌላ ሁኔታ መቀየርን አይፈቅድም';

  @override
  String get autoMissingColumn => 'የተሰረዘ ዓምድ';

  @override
  String get autoMissingLabel => 'የተሰረዘ ስያሜ';

  @override
  String autoMissingGroup(String group, String groupCap) {
    return 'የተሰረዘ $group';
  }

  @override
  String get autoValueEmpty => 'ባዶ';

  @override
  String get autoValueChecked => 'ምልክት የተደረገበት';

  @override
  String get autoValueSet => 'እሴት';

  @override
  String get autoAnd => 'እና';

  @override
  String autoTrigItemCreated(String item) {
    return 'አዲስ $item ሲፈጠር';
  }

  @override
  String autoTrigColumnChanged(String column) {
    return '$column ሲቀየር';
  }

  @override
  String autoTrigColumnCleared(String column) {
    return '$column ሲጸዳ';
  }

  @override
  String autoTrigColumnChangedTo(String column, String value) {
    return '$column ወደ $value ሲቀየር';
  }

  @override
  String autoTrigStatusFromTo(String column, String from, String to) {
    return '$column ከ$from ወደ $to ሲቀየር';
  }

  @override
  String autoTrigStatusFrom(String column, String from) {
    return '$column ከ$from ሲቀየር';
  }

  @override
  String autoTrigMovedAnyGroup(String item, String group) {
    return '$item ወደ ሌላ $group ሲዛወር';
  }

  @override
  String autoTrigMovedToGroup(String item, String group) {
    return '$item ወደ $group ሲዛወር';
  }

  @override
  String autoTrigPersonAssigned(String column) {
    return 'አንድ ሰው በ$column ሲመደብ';
  }

  @override
  String autoTrigUserAssigned(String user, String column) {
    return '$user በ$column ሲመደብ';
  }

  @override
  String autoTrigUpdatePosted(String update) {
    return 'አዲስ $update ሲለጠፍ';
  }

  @override
  String autoTrigDateArrives(String column) {
    return '$column ሲደርስ';
  }

  @override
  String autoTrigDaysBefore(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return 'ከ$column $_temp0 በፊት';
  }

  @override
  String autoTrigDaysAfter(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return 'ከ$column $_temp0 በኋላ';
  }

  @override
  String autoAtTime(String sentence, String time) {
    return '$sentence በ$time';
  }

  @override
  String autoTrigEveryDay(String time) {
    return 'በየቀኑ በ$time';
  }

  @override
  String autoTrigEveryWeek(String days, String time) {
    return 'በየሳምንቱ $days በ$time';
  }

  @override
  String autoTrigEveryMonth(String day, String time) {
    return 'በየወሩ በቀን $day በ$time';
  }

  @override
  String autoTrigItemArchived(String item) {
    return '$item በማህደር ሲቀመጥ';
  }

  @override
  String get autoTrigFileVersion => 'አዲስ የፋይል ስሪት ሲሰቀል';

  @override
  String autoTrigFileVersionIn(String column) {
    return 'በ$column አዲስ የፋይል ስሪት ሲሰቀል';
  }

  @override
  String autoTrigApproved(String column) {
    return '$column ሲጸድቅ';
  }

  @override
  String autoTrigRejected(String column) {
    return '$column ውድቅ ሲደረግ';
  }

  @override
  String autoTrigAnyStep(String column) {
    return '$column ማንኛውም ደረጃ ላይ ሲደርስ';
  }

  @override
  String autoTrigStep(String column, int step) {
    return '$column ደረጃ $step ላይ ሲደርስ';
  }

  @override
  String autoActNotify(String recipients) {
    return 'ለ$recipients አሳውቅ';
  }

  @override
  String autoActSetToday(String column) {
    return '$column ወደ ዛሬ ቀይር';
  }

  @override
  String autoActSetTodayPlus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return '$column ወደ ዛሬ + $_temp0 ቀይር';
  }

  @override
  String autoActSetTodayMinus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return '$column ወደ ዛሬ − $_temp0 ቀይር';
  }

  @override
  String autoActAssignTriggerUser(String column) {
    return 'ያስጀመረውን ሰው በ$column መድብ';
  }

  @override
  String autoActAssignCreator(String item, String column) {
    return 'የ$item ፈጣሪን በ$column መድብ';
  }

  @override
  String autoActSetColumn(String column, String value) {
    return '$column ወደ $value ቀይር';
  }

  @override
  String autoActClear(String column) {
    return '$column አጽዳ';
  }

  @override
  String autoActMoveToGroup(String item, String group) {
    return '$item ወደ $group አንቀሳቅስ';
  }

  @override
  String autoActMoveToBoard(String item, String board) {
    return '$item ወደ $board አንቀሳቅስ';
  }

  @override
  String autoAnotherBoard(String board) {
    return 'ሌላ $board';
  }

  @override
  String autoActDuplicate(String item) {
    return '$item አባዛ';
  }

  @override
  String autoActCreateItem(String item, String group) {
    return 'በ$group ውስጥ አዲስ $item ፍጠር';
  }

  @override
  String autoActCreateSubitem(String subitem) {
    return 'አዲስ $subitem ፍጠር';
  }

  @override
  String autoActArchive(String item) {
    return '$item በማህደር አስቀምጥ';
  }

  @override
  String autoActDelete(String item) {
    return '$item ሰርዝ';
  }

  @override
  String autoActPostUpdate(String update) {
    return 'አዲስ $update ለጥፍ';
  }

  @override
  String autoActSubmitApproval(String column) {
    return '$column ለይሁንታ አቅርብ';
  }

  @override
  String autoRecipientColumn(String column) {
    return 'በ$column ውስጥ ያሉ ሰዎች';
  }

  @override
  String autoRecipientCreator(String item) {
    return 'የ$item ፈጣሪ';
  }

  @override
  String get autoRecipientTriggerUser => 'ያስጀመረው ሰው';

  @override
  String get autoRecipientNobody => 'እስካሁን ማንም';

  @override
  String autoRuleSentence(String when, String then) {
    return '$when፣ $then';
  }

  @override
  String autoRuleSentenceIf(String when, int count, String then) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count መስፈርቶች ከተሟሉ',
      one: '1 መስፈርት ከተሟላ',
    );
    return '$when፣ $_temp0፣ $then';
  }

  @override
  String get autoErrPickColumn => 'ትክክለኛው ዓይነት ያለው ዓምድ ይምረጡ';

  @override
  String get autoErrColumnGone => 'ይህ ዓምድ ከእንግዲህ የለም';

  @override
  String get autoErrLabelGone => 'ይህ ስያሜ ከእንግዲህ የለም';

  @override
  String autoErrPickGroup(String group) {
    return '$group ይምረጡ';
  }

  @override
  String autoErrGroupGone(String group) {
    return 'ይህ $group ከእንግዲህ የለም';
  }

  @override
  String get autoErrText => 'እዚህ የሆነ ነገር ይጻፉ';

  @override
  String get autoErrTooLong => 'ይህ በጣም ረጅም ነው';

  @override
  String get autoErrReadOnlyColumn => 'አውቶሜሽን ይህን ዓምድ መቀየር አይችልም';

  @override
  String get autoErrOffset => 'ከ−365 እስከ 365 ያለ የቀናት ብዛት ይጠቀሙ';

  @override
  String get autoErrTime => 'እንደ 09:00 ያለ ሰዓት ይጠቀሙ';

  @override
  String get autoErrValue => 'እሴት ይምረጡ';

  @override
  String get autoErrWeekdays => 'ቢያንስ አንድ የሳምንቱን ቀን ይምረጡ';

  @override
  String get autoErrDayOfMonth => 'ከ1 እስከ 31 ያለ ቀን ይምረጡ';

  @override
  String get autoErrStep => 'ይህ ይሁንታ እንዲህ ያለ ደረጃ የለውም';

  @override
  String autoErrNoConditions(String item, String itemCap) {
    return '$item የሌላቸው በጊዜ የተያዙ ደንቦች መስፈርቶች ሊኖራቸው አይችሉም';
  }

  @override
  String autoErrTooMany(int count) {
    return 'ቢበዛ $count ማከል ይችላሉ';
  }

  @override
  String get autoErrNoActions => 'ቢያንስ አንድ ተግባር ያክሉ';

  @override
  String autoErrAfterTerminal(String item, String board, String boardCap) {
    return 'ከቀዳሚው ተግባር በኋላ ምንም ሊከተል አይችልም — $item ከ$board ወጥቷል';
  }

  @override
  String autoErrNeedsItem(String item) {
    return 'ከዚህ በፊት የ“$item ፍጠር” ተግባር ያክሉ';
  }

  @override
  String autoErrArchived(String item) {
    return 'ይህ በማህደር በተቀመጠ $item ላይ መሥራት አይችልም';
  }

  @override
  String get autoErrNoTriggerUser => 'በጊዜ የተያዙ ደንቦች “ያስጀመረ ሰው” የላቸውም';

  @override
  String autoErrNoItemYet(String item) {
    return 'ተቀባዮች የሚወሰዱበት $item እስካሁን የለም';
  }

  @override
  String get autoErrRecipients => 'ቢያንስ አንድ ተቀባይ ይምረጡ';

  @override
  String autoErrSubitemMove(String subitems) {
    return '$subitems ከወላጃቸው ጋር ይንቀሳቀሳሉ';
  }

  @override
  String autoErrPickBoard(String board) {
    return '$board ይምረጡ';
  }

  @override
  String autoErrSameBoard(String item, String board) {
    return '$item አስቀድሞ በዚህ $board ላይ ነው';
  }

  @override
  String autoErrNestedSubitems(String subitems) {
    return '$subitems አንዱ በሌላው ውስጥ ሊቀመጡ አይችሉም';
  }

  @override
  String recipeStatusChangeNotify(String status, String label, String people) {
    return '$status ወደ $label ሲቀየር ለ$people አሳውቅ';
  }

  @override
  String recipeStatusChangeMoveGroup(
    String status,
    String label,
    String item,
    String group,
  ) {
    return '$status ወደ $label ሲቀየር $item ወደ $group አንቀሳቅስ';
  }

  @override
  String recipeStatusChangeNotifyAndMove(
    String status,
    String label,
    String people,
    String item,
    String group,
  ) {
    return '$status ወደ $label ሲቀየር ለ$people አሳውቅ እና $item ወደ $group አንቀሳቅስ';
  }

  @override
  String recipeStatusChangeArchive(String status, String label, String item) {
    return '$status ወደ $label ሲቀየር $item በማህደር አስቀምጥ';
  }

  @override
  String recipeStatusChangeMoveBoard(
    String status,
    String label,
    String item,
    String target,
  ) {
    return '$status ወደ $label ሲቀየር $item ወደ $target አንቀሳቅስ';
  }

  @override
  String recipeStatusFromToNotify(
    String status,
    String from,
    String to,
    String people,
  ) {
    return '$status ከ$from ወደ $to ሲቀየር ለ$people አሳውቅ';
  }

  @override
  String recipeStatusChangeCreateItem(
    String status,
    String label,
    String item,
    String group,
  ) {
    return '$status ወደ $label ሲቀየር በ$group ውስጥ አዲስ $item ፍጠር';
  }

  @override
  String recipeStatusChangeDuplicate(String status, String label, String item) {
    return '$status ወደ $label ሲቀየር $item አባዛ';
  }

  @override
  String recipeItemCreatedAssignCreator(String item, String peopleColumn) {
    return 'አዲስ $item ሲፈጠር ፈጣሪውን በ$peopleColumn መድብ';
  }

  @override
  String recipeItemCreatedNotify(String item, String people) {
    return 'አዲስ $item ሲፈጠር ለ$people አሳውቅ';
  }

  @override
  String recipeItemCreatedSetStatus(String item, String status, String label) {
    return 'አዲስ $item ሲፈጠር $status ወደ $label ቀይር';
  }

  @override
  String recipeItemCreatedSetDate(String item, String date, String days) {
    return 'አዲስ $item ሲፈጠር $date ወደ ዛሬ + $days ቀናት ቀይር';
  }

  @override
  String recipePersonAssignedNotify(String peopleColumn) {
    return 'አንድ ሰው በ$peopleColumn ሲመደብ ለተመደበው ሰው አሳውቅ';
  }

  @override
  String recipeDateArrivesNotify(String date, String peopleColumn) {
    return '$date ሲደርስ ለ$peopleColumn አሳውቅ';
  }

  @override
  String recipeDateBeforeNotify(
    String days,
    String date,
    String time,
    String peopleColumn,
  ) {
    return 'ከ$date $days ቀናት በፊት በ$time ለ$peopleColumn አሳውቅ';
  }

  @override
  String recipeDatePassedNotDoneNotify(
    String date,
    String status,
    String label,
    String peopleColumn,
  ) {
    return '$date አልፎ $status $label ካልሆነ ለ$peopleColumn አሳውቅ';
  }

  @override
  String recipeDateArrivesSetStatus(String date, String status, String label) {
    return '$date ሲደርስ $status ወደ $label ቀይር';
  }

  @override
  String recipeRecurringCreateItem(
    String frequency,
    String time,
    String item,
    String group,
    String name,
  ) {
    return 'በየ$frequency በ$time፣ በ$group ውስጥ $name የተባለ አዲስ $item ፍጠር';
  }

  @override
  String recipeMovedToGroupSetStatus(
    String item,
    String group,
    String status,
    String label,
  ) {
    return '$item ወደ $group ሲዛወር $status ወደ $label ቀይር';
  }

  @override
  String recipeMovedToGroupNotify(String item, String group, String people) {
    return '$item ወደ $group ሲዛወር ለ$people አሳውቅ';
  }

  @override
  String recipeSubitemCreatedNotify(String subitem, String people) {
    return 'አዲስ $subitem ሲፈጠር ለ$people አሳውቅ';
  }

  @override
  String recipeUpdatePostedNotify(String update, String peopleColumn) {
    return 'አዲስ $update ሲለጠፍ ለ$peopleColumn አሳውቅ';
  }

  @override
  String recipeColumnChangeNotify(String column, String people) {
    return '$column ሲቀየር ለ$people አሳውቅ';
  }

  @override
  String recipeCheckboxCheckedSetStatus(
    String checkbox,
    String status,
    String label,
  ) {
    return '$checkbox ምልክት ሲደረግበት $status ወደ $label ቀይር';
  }

  @override
  String recipeItemArchivedNotify(String item, String people) {
    return '$item በማህደር ሲቀመጥ ለ$people አሳውቅ';
  }

  @override
  String get autoPickerEmpty => 'እስካሁን የሚመረጥ ነገር የለም';

  @override
  String get autoPickColumn => 'ዓምድ ይምረጡ';

  @override
  String autoPickColumnNone(String board, String boardCap) {
    return 'ይህ $board እስካሁን ትክክለኛው ዓይነት ያለው ዓምድ የለውም';
  }

  @override
  String get autoPickLabel => 'ስያሜ ይምረጡ';

  @override
  String get autoPickLabelFirst => 'መጀመሪያ የሁኔታ ዓምዱን ይምረጡ';

  @override
  String autoPickGroup(String group) {
    return '$group ይምረጡ';
  }

  @override
  String get autoPickPeople => 'ሰዎችን ይምረጡ';

  @override
  String get autoPickTeams => 'ቡድኖች';

  @override
  String get autoPickTeamHint => 'በቡድኑ ውስጥ ያሉትን ሁሉ ያክላል';

  @override
  String get autoTeamLoadFailed => 'ቡድኑን መጫን አልተቻለም';

  @override
  String autoErrRange(int min, int max) {
    return 'ከ$min እስከ $max ያለ ሙሉ ቁጥር ይጠቀሙ';
  }

  @override
  String get autoPickWeekdays => 'የሳምንቱን ቀናት ይምረጡ';

  @override
  String get autoPickFrequency => 'በምን ያህል ጊዜ';

  @override
  String get autoFreqDaily => 'ቀኑ';

  @override
  String get autoFreqWeekly => 'ሳምንቱ';

  @override
  String get autoFreqMonthly => 'ወሩ';

  @override
  String autoPickBoard(String board) {
    return '$board ይምረጡ';
  }

  @override
  String get autoCatStatus => 'ሁኔታ';

  @override
  String autoCatItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get autoCatDates => 'ቀኖች';

  @override
  String get autoCatRecurring => 'ተደጋጋሚ';

  @override
  String get autoCatNotifications => 'ማሳወቂያዎች';

  @override
  String get autoCatAssignments => 'ምደባዎች';

  @override
  String get autoCatAll => 'ሁሉም';

  @override
  String get recipeFieldMessage => 'መልዕክት';

  @override
  String get recipeFieldName => 'ስም';

  @override
  String get recipeFieldTime => 'ሰዓት';

  @override
  String get recipeFieldWeekdays => 'የሳምንቱ ቀናት';

  @override
  String get recipeFieldDayOfMonth => 'የወሩ ቀን';

  @override
  String get recipeFieldDays => 'ቀናት';

  @override
  String get recipeOptions => 'አማራጮች';

  @override
  String get recipeDefaultHint => 'ነባሪውን ለመጠቀም ባዶ ይተዉት';

  @override
  String get recipeUse => 'ይህን ዝግጁ ደንብ ተጠቀም';

  @override
  String get recipeCreate => 'አውቶሜሽን ፍጠር';

  @override
  String get recipeFillBlanks => 'እያንዳንዱን ባዶ ቦታ ነክተው ይሙሉ';

  @override
  String get recipeSearch => 'ዝግጁ ደንቦችን ፈልግ';

  @override
  String get autoBlankColumn => 'ዓምድ';

  @override
  String get autoBlankLabel => 'የሆነ ነገር';

  @override
  String get autoBlankSomeone => 'አንድ ሰው';

  @override
  String get autoBlankStatus => 'ሁኔታ';

  @override
  String get autoBlankPerson => 'ሰው';

  @override
  String get autoBlankDate => 'ቀን';

  @override
  String get autoBlankCheckbox => 'አመልካች ሳጥን';

  @override
  String get autoFixFields => 'ለመቀጠል የደመቁትን መስኮች ያስተካክሉ';

  @override
  String get autoWhen => 'መቼ';

  @override
  String get autoIf => 'ከሆነ';

  @override
  String get autoThen => 'ከዚያ';

  @override
  String get autoAnyColumn => 'ማንኛውም ዓምድ';

  @override
  String get autoAnyLabel => 'ማንኛውም';

  @override
  String get autoChangesTo => 'ወደዚህ ሲቀየር';

  @override
  String get autoAnyChange => 'ማንኛውም ለውጥ';

  @override
  String get autoIsCleared => 'ሲጸዳ';

  @override
  String get autoSpecificValue => 'የተወሰነ እሴት…';

  @override
  String get autoWhenExactly => 'በትክክል መቼ';

  @override
  String get autoCustomDays => 'ብጁ…';

  @override
  String get autoCustomDaysHint => 'ቀናት (አሉታዊ = በፊት)';

  @override
  String get autoTimeFromCell => 'የቀኑ የራሱ ሰዓት፣ ከሌለ 09:00';

  @override
  String get autoTimePick => 'ሰዓት ይምረጡ…';

  @override
  String get autoPickStep => 'ደረጃ';

  @override
  String get autoAnyStep => 'ማንኛውም ደረጃ';

  @override
  String autoStepN(int n) {
    return 'ደረጃ $n';
  }

  @override
  String get autoFieldColumn => 'ዓምድ';

  @override
  String get autoFieldStatusColumn => 'የሁኔታ ዓምድ';

  @override
  String get autoFieldFrom => 'ከ';

  @override
  String get autoFieldTo => 'ወደ';

  @override
  String autoAnyGroup(String group) {
    return 'ማንኛውም $group';
  }

  @override
  String get autoFieldPeopleColumn => 'የሰዎች ዓምድ';

  @override
  String get autoFieldPerson => 'ሰው';

  @override
  String get autoAnyone => 'ማንኛውም ሰው';

  @override
  String get autoFieldDateColumn => 'የቀን ዓምድ';

  @override
  String get autoFieldFilesColumn => 'የፋይሎች ዓምድ';

  @override
  String get autoFieldApprovalColumn => 'የይሁንታ ዓምድ';

  @override
  String autoDefaultMessage(String token) {
    return '“$token” የእርስዎን ትኩረት ይፈልጋል';
  }

  @override
  String autoDefaultItemName(String token) {
    return 'ክትትል፦ $token';
  }

  @override
  String get autoFieldValue => 'እሴት';

  @override
  String get autoValueToday => 'ዛሬ';

  @override
  String get autoValueTodayPlus => 'ዛሬ + የተወሰኑ ቀናት…';

  @override
  String get autoValueFixed => 'የተወሰነ ቀን…';

  @override
  String get autoValuePeople => 'የተወሰኑ ሰዎች…';

  @override
  String autoValueTodayOffset(String offset) {
    return 'ዛሬ $offset ቀናት';
  }

  @override
  String autoTemplateHint(String tokens) {
    return '$tokens መጠቀም ይችላሉ';
  }

  @override
  String get autoFieldRecipients => 'ተቀባዮች';

  @override
  String get autoAddPeopleMode => 'አሁን ባሉት ሰዎች ላይ አክል';

  @override
  String get autoFieldBody => 'ጽሑፍ';

  @override
  String get autoTimezone => 'የሰዓት ሰቅ';

  @override
  String get autoName => 'ስም';

  @override
  String get autoNameHint => 'አማራጭ — ካልተሞላ ዓረፍተ ነገሩ ይሆናል';

  @override
  String get autoNoConditions => 'መስፈርቶች የሉም — ሁልጊዜ ይሠራል';

  @override
  String get autoAddCondition => 'መስፈርት አክል';

  @override
  String get autoAddAction => 'ተግባር አክል';

  @override
  String get autoEnabled => 'በርቷል';

  @override
  String get autoTest => 'ሞክር';

  @override
  String get autoPickTrigStatus => 'ሁኔታ ሲቀየር';

  @override
  String get autoPickTrigColumn => 'ዓምድ ሲቀየር';

  @override
  String get autoPickTrigPerson => 'አንድ ሰው ሲመደብ';

  @override
  String get autoPickTrigDate => 'ቀኑ ሲደርስ';

  @override
  String get autoPickTrigSchedule => 'በመርሐ ግብር';

  @override
  String get autoPickTrigApproved => 'ይሁንታ ሲጸድቅ';

  @override
  String get autoPickTrigRejected => 'ይሁንታ ውድቅ ሲደረግ';

  @override
  String get autoPickTrigStep => 'የይሁንታ ደረጃ ሲጀመር';

  @override
  String get autoPickActNotify => 'አሳውቅ';

  @override
  String get autoPickActSet => 'ዓምድ አዘጋጅ';

  @override
  String get autoPickActClear => 'ዓምድ አጽዳ';

  @override
  String get autoPickActAssignCreator => 'ፈጣሪውን መድብ';

  @override
  String autoPickActMoveGroup(String group) {
    return 'ወደ $group አንቀሳቅስ';
  }

  @override
  String autoPickActMoveBoard(String board) {
    return 'ወደ ሌላ $board አንቀሳቅስ';
  }

  @override
  String autoPickActCreate(String item) {
    return 'አዲስ $item ፍጠር';
  }

  @override
  String get autoPickActSubmit => 'ለይሁንታ አቅርብ';

  @override
  String get autoOnTheDay => 'በዕለቱ';

  @override
  String autoDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት በፊት',
      one: '1 ቀን በፊት',
    );
    return '$_temp0';
  }

  @override
  String autoDaysAfter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ከ$count ቀናት በኋላ',
      one: 'ከ1 ቀን በኋላ',
    );
    return '$_temp0';
  }

  @override
  String get autoEveryDay => 'በየቀኑ';

  @override
  String get autoEveryWeek => 'በየሳምንቱ';

  @override
  String get autoEveryMonth => 'በየወሩ';

  @override
  String get autoMoveUp => 'ወደ ላይ አንቀሳቅስ';

  @override
  String get autoMoveDown => 'ወደ ታች አንቀሳቅስ';

  @override
  String get autoDryRunTitle => 'የሙከራ ሂደት';

  @override
  String autoDryRunPick(String item) {
    return 'ምን እንደሚፈጠር ለማየት $item ይምረጡ። ምንም ነገር አይቀየርም።';
  }

  @override
  String autoDryRunFor(String name) {
    return 'በ“$name” ላይ ሙከራ';
  }

  @override
  String get autoDryRunNothingWritten =>
      'ይህ ቅድመ እይታ ነው — ምንም ነገር አልተቀየረም ወይም አልተላከም።';

  @override
  String get autoDryRunWouldRun => 'መስፈርቶቹ ተሟልተዋል — እነዚህ ተግባራት ይፈጸማሉ';

  @override
  String get autoDryRunWouldSkip => 'መስፈርቶቹ አልተሟሉም — ደንቡ ይዘለላል';

  @override
  String autoDryRunFireAt(String date, String time) {
    return 'በ$date $time ላይ ይፈጸማል';
  }

  @override
  String autoDryRunRecipients(String names) {
    return 'ለ፦ $names';
  }

  @override
  String get autoRunSucceeded => 'ተሳክቷል';

  @override
  String get autoRunFailed => 'አልተሳካም';

  @override
  String get autoRunSkipped => 'ተዘሏል';

  @override
  String get autoRunStopped => 'ቆሟል';

  @override
  String get autoRunRunning => 'በሂደት ላይ';

  @override
  String get autoReasonCondition => 'መስፈርቶች አልተሟሉም';

  @override
  String autoReasonItemGone(String item, String itemCap) {
    return '$item አልተገኘም';
  }

  @override
  String get autoReasonLoop => 'የአውቶሜሽን ዑደት ተከልክሏል';

  @override
  String get autoReasonRateLimited => 'በዚህ ደቂቃ በጣም ብዙ ጊዜ ተፈጽሟል';

  @override
  String get autoReasonCreatorLost => 'ባለቤቱ መዳረሻ ስላጣ ጠፍቷል';

  @override
  String autoReasonInvalidConfig(String board, String boardCap) {
    return 'ደንቡ ከ$board ጋር ከእንግዲህ ስለማይጣጣም ጠፍቷል';
  }

  @override
  String autoReasonBoardInactive(String board, String boardCap) {
    return '$board በማህደር ተቀምጧል ወይም ተሰርዟል';
  }

  @override
  String get autoReasonActionFailed => 'አንድ ተግባር ውድቅ ተደርጓል';

  @override
  String get autoRunsEmpty => 'እስካሁን የተፈጸመ የለም';

  @override
  String autoRunNoItem(String item) {
    return '$item የለም';
  }

  @override
  String autoRunItemGone(String item) {
    return 'የተወገደ $item';
  }

  @override
  String get autoRunNoActions => 'ምንም ተግባር አልተፈጸመም';

  @override
  String get autoTitle => 'አውቶሜሽኖች';

  @override
  String get autoFeatureOff => 'አውቶሜሽኖች ጠፍተዋል';

  @override
  String get autoLoadFailed => 'አውቶሜሽኖችን መጫን አልተቻለም';

  @override
  String get autoNew => 'አዲስ አውቶሜሽን';

  @override
  String get autoEdit => 'አውቶሜሽን አርትዕ';

  @override
  String get autoRunLog => 'የአፈጻጸም መዝገብ';

  @override
  String get autoSaved => 'አውቶሜሽኑ ተቀምጧል';

  @override
  String get autoDeleteTitle => 'ይህ አውቶሜሽን ይሰረዝ?';

  @override
  String get autoTabRules => 'ደንቦች';

  @override
  String get autoTabRecipes => 'ዝግጁ አሰራሮች';

  @override
  String get autoEmptyTitle => 'እስካሁን ምንም አውቶሜሽን የለም';

  @override
  String autoEmptyBody(String board) {
    return 'ተደጋጋሚ ሥራውን ይህ $board ይሥራ፦ ከዝግጁ አሰራር ይጀምሩ ወይም የራስዎን ደንብ ይገንቡ።';
  }

  @override
  String get autoBrowseRecipes => 'ዝግጁ አሰራሮችን አስስ';

  @override
  String autoRunCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ጊዜ ተፈጽሟል',
      one: 'አንድ ጊዜ ተፈጽሟል',
      zero: 'ተፈጽሞ አያውቅም',
    );
    return '$_temp0';
  }

  @override
  String autoLastRun(String when) {
    return 'መጨረሻ $when';
  }

  @override
  String autoNextRun(String when) {
    return 'ቀጣይ $when';
  }

  @override
  String autoDisabledCreator(String board, String boardCap) {
    return 'ጠፍቷል፦ ባለቤቱ ይህን $board ከእንግዲህ ማርትዕ አይችልም። ካበሩት እርስዎ ባለቤት ይሆናሉ።';
  }

  @override
  String autoDisabledInvalid(String message) {
    return 'ጠፍቷል፦ $message ለማስተካከል ያርትዑት።';
  }

  @override
  String get wfMenu => 'የሥራ ፍሰት';

  @override
  String wfTitle(String column) {
    return 'የሥራ ፍሰት · $column';
  }

  @override
  String wfIntro(String items) {
    return 'የትኛው ሁኔታ ከየትኛው በኋላ ሊመጣ እንደሚችል እና $items ማን ማንቀሳቀስ እንደሚችል ይወስኑ።';
  }

  @override
  String get wfEnforce => 'ይህን የሥራ ፍሰት አስገድድ';

  @override
  String get wfStartLabels => 'የመጀመሪያ ስያሜዎች';

  @override
  String wfStartHint(String items) {
    return 'ሁኔታ ከሌለበት ሊመረጡ ይችላሉ፤ አዲስ $items በመጀመሪያው ይጀምራሉ። ምንም ካልተመረጠ = ማንኛውም ስያሜ።';
  }

  @override
  String get wfDoneLabels => 'የማጠናቀቂያ ስያሜዎች';

  @override
  String get wfDoneHint => 'በሪፖርቶች እና በ\"ተጠናቋል\" ፍተሻዎች ጥቅም ላይ ይውላል።';

  @override
  String get wfAllowClear => 'ሁኔታውን ማጽዳት ፍቀድ';

  @override
  String get wfTransitions => 'የተፈቀዱ ሽግግሮች';

  @override
  String get wfNoTransitions =>
      'እስካሁን ምንም ሽግግር አልተፈቀደም — ሊመረጡ የሚችሉት የመጀመሪያ ስያሜዎች ብቻ ናቸው።';

  @override
  String get wfAddTransition => 'ሽግግር አክል';

  @override
  String get wfRemove => 'የሥራ ፍሰት አስወግድ';

  @override
  String get wfRemoveTitle => 'ይህ የሥራ ፍሰት ይወገድ?';

  @override
  String get wfRemoveBody => 'ማርትዕ የሚችል ማንኛውም ሰው እንደገና ማንኛውንም ሁኔታ ማዘጋጀት ይችላል።';

  @override
  String get wfSaved => 'የሥራ ፍሰቱ ተቀምጧል';

  @override
  String get wfErrEmptyTargets => 'እያንዳንዱ ሽግግር ቢያንስ አንድ መድረሻ ስያሜ ያስፈልገዋል';

  @override
  String get wfAny => 'ማንኛውም';

  @override
  String get wfAnyIncludingEmpty => 'ማንኛውም (ሁኔታ የሌለውን ጨምሮ)';

  @override
  String get wfFromTo => 'ከ ↓ / ወደ →';

  @override
  String get wfTransition => 'ሽግግር';

  @override
  String get wfFrom => 'ከ';

  @override
  String get wfTo => 'ወደ';

  @override
  String get wfConditions => 'ሲሟላ ብቻ';

  @override
  String get wfOnlyAssignees => 'የተመደቡት ብቻ';

  @override
  String wfOnlyAssigneesIn(String columns) {
    return 'በ$columns ውስጥ ያሉ ሰዎች ብቻ';
  }

  @override
  String wfOnlyOwners(String board, String boardCap) {
    return 'የ$board ባለቤቶች ብቻ';
  }

  @override
  String wfRequiredFilled(String columns) {
    return '$columns ተሞልቷል';
  }

  @override
  String wfApprovedFirst(String columns) {
    return '$columns ጸድቋል';
  }

  @override
  String get wfNotBlocked => 'ያልታገደ';

  @override
  String wfNotBlockedHint(String item) {
    return 'ይህን የሚያግድ $item ሳይጠናቀቅ ሲቀር ውድቅ ይደረጋል';
  }

  @override
  String get wfNone => 'ምንም';

  @override
  String get wfAssigneeColumn => 'የተመዳቢዎች ዓምድ';

  @override
  String get wfAnyPeopleColumn => 'ማንኛውም የሰዎች ዓምድ';

  @override
  String get wfRequiredColumns => 'አስፈላጊ ዓምዶች ተሞልተዋል';

  @override
  String get wfRequiresApproval => 'የሚያስፈልገው ይሁንታ ጸድቋል';

  @override
  String get acctSecurityTitle => 'ደህንነት እና መግቢያ';

  @override
  String get acct2faTitle => 'ባለሁለት ደረጃ ማረጋገጫ';

  @override
  String get acct2faBlurb => 'በየይለፍ ቃል ሲገቡ ከማረጋገጫ መተግበሪያ ኮድ ይጠየቁ።';

  @override
  String get acct2faTurnOn => 'ባለሁለት ደረጃ ማረጋገጫን አብራ';

  @override
  String get acct2faDisable => 'ባለሁለት ደረጃ ማረጋገጫን አጥፋ';

  @override
  String get acct2faDisabled => 'ባለሁለት ደረጃ ማረጋገጫ ጠፍቷል';

  @override
  String get acct2faScan =>
      'ይህን QR ኮድ በማረጋገጫ መተግበሪያ (Google Authenticator፣ Microsoft Authenticator፣ 1Password…) ይቃኙ፣ ወይም ቁልፉን በእጅ ያስገቡ።';

  @override
  String get acct2faManualKey => 'የማዋቀሪያ ቁልፍ';

  @override
  String get acct2faCodeLabel => 'ባለ6 አሃዝ ኮድ';

  @override
  String get acct2faConfirm => 'አረጋግጥና አብራ';

  @override
  String get acct2faVerify => 'አረጋግጥ';

  @override
  String get acct2faSetupTitle => 'ባለሁለት ደረጃ ማረጋገጫ አዋቅር';

  @override
  String get acct2faRequiredByOrg =>
      'ተቋምዎ ባለሁለት ደረጃ ማረጋገጫን ይጠይቃል። መግባትዎን ለማጠናቀቅ ያዋቅሩት።';

  @override
  String get acct2faEnterCode => 'ከማረጋገጫ መተግበሪያዎ ኮዱን ያስገቡ።';

  @override
  String get acct2faEnterRecovery =>
      'ከመልሶ ማግኛ ኮዶችዎ አንዱን ያስገቡ። እያንዳንዱ ኮድ የሚሠራው አንድ ጊዜ ብቻ ነው።';

  @override
  String get acct2faUseRecovery => 'የመልሶ ማግኛ ኮድ ተጠቀም';

  @override
  String get acct2faUseApp => 'የማረጋገጫ መተግበሪያውን ተጠቀም';

  @override
  String get acct2faExpired => 'ይህ የመግቢያ ደረጃ ጊዜው አልፏል። እንደገና ይጀምሩ።';

  @override
  String get acctRecoveryCodeLabel => 'የመልሶ ማግኛ ኮድ';

  @override
  String get acctRecoveryTitle => 'የመልሶ ማግኛ ኮዶች';

  @override
  String get acctRecoveryIntro =>
      'እነዚህን ኮዶች ደህንነቱ በተጠበቀ ቦታ ያስቀምጡ። ስልክዎ ቢጠፋ እያንዳንዳቸው አንድ ጊዜ ያስገቡዎታል። ዳግመኛ አይታዩም።';

  @override
  String get acctRecoverySaved => 'ኮዶቼን አስቀምጫለሁ';

  @override
  String get acctRecoveryRegenerate => 'አዲስ የመልሶ ማግኛ ኮዶች';

  @override
  String acctRecoveryRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count የመልሶ ማግኛ ኮዶች ቀርተዋል',
      one: '1 የመልሶ ማግኛ ኮድ ቀርቷል',
    );
    return '$_temp0';
  }

  @override
  String get acctCodeOrRecovery => 'የማረጋገጫ መተግበሪያ ወይም የመልሶ ማግኛ ኮድ';

  @override
  String get acctUsePasswordInstead => 'በምትኩ የይለፍ ቃሌን ልጠቀም';

  @override
  String get acctUseCodeInstead => 'በምትኩ ኮድ ልጠቀም';

  @override
  String get acctSessionsTitle => 'የገቡባቸው ቦታዎች';

  @override
  String get acctSessionsBlurb => 'የማያውቋቸውን መሣሪያዎች ያስወጡ።';

  @override
  String get acctSignOut => 'ውጣ';

  @override
  String get acctSignOutSession => 'ከዚህ ክፍለ ጊዜ ይውጡ?';

  @override
  String get acctSignOutOthers => 'ከሌሎች ቦታዎች ሁሉ ውጣ';

  @override
  String get acctSignOutOthersBody =>
      'ሌሎች መሣሪያዎች ሁሉ በሚቀጥለው ጥያቄያቸው ይወጣሉ። ይህኛው እንደገባ ይቆያል።';

  @override
  String get acctThisSession => 'ይህ መሣሪያ';

  @override
  String get acctUnknownDevice => 'ያልታወቀ መሣሪያ';

  @override
  String get acctMethodPassword => 'የይለፍ ቃል';

  @override
  String get acctMethodOtp => 'የኢሜይል ኮድ';

  @override
  String get acctMethodGoogle => 'Google';

  @override
  String get acctMethodTelegram => 'Telegram';

  @override
  String get acctMethodSsoOidc => 'SSO (OIDC)';

  @override
  String get acctMethodSsoSaml => 'SSO (SAML)';

  @override
  String get acctMethodSignup => 'ምዝገባ';

  @override
  String get acctMethodOther => 'ሌላ';

  @override
  String get acctErrInvalidCode => 'ኮዱ ትክክል አይደለም። እባክዎ እንደገና ይሞክሩ።';

  @override
  String get acctErr2faLocked =>
      'በጣም ብዙ የተሳሳቱ ኮዶች ገብተዋል። 15 ደቂቃ ቆይተው እንደገና ይሞክሩ።';

  @override
  String get acctErrInvalidPassword => 'የአሁኑ የይለፍ ቃልዎ ትክክል አይደለም።';

  @override
  String get loginSsoTitle => 'በተቋምዎ መለያ ይግቡ';

  @override
  String get loginSsoBlurb => 'የሥራ ኢሜይልዎን ያስገቡ። ወደ ተቋምዎ የመግቢያ ገጽ እንወስድዎታለን።';

  @override
  String get loginSsoRequired => 'ተቋምዎ ነጠላ መግቢያ (SSO) ይጠይቃል። በተቋምዎ መለያ ይቀጥሉ።';

  @override
  String get loginSsoContinue => 'በተቋም መለያ ቀጥል';

  @override
  String loginSsoOpened(String name) {
    return 'በአሳሽዎ ውስጥ ወደ $name መግባትዎን ያጠናቅቁ። በራስ-ሰር ወደዚህ ይመለሳሉ።';
  }

  @override
  String get loginSsoNotUsed => 'የዚህ ኢሜይል ተቋም ነጠላ መግቢያን አይጠቀምም።';

  @override
  String get loginSsoUsePassword => 'በምትኩ በየይለፍ ቃል ግባ';

  @override
  String get loginSsoBrowserFailed => 'አሳሹን መክፈት አልተቻለም።';

  @override
  String get loginSsoSigningIn => 'እያስገባንዎ ነው…';

  @override
  String get loginSsoFailed => 'መግባቱ አልተጠናቀቀም';

  @override
  String get loginSsoTryAgain => 'እንደገና ሞክር';

  @override
  String get loginSsoErrDomain => 'የኢሜይልዎ ዶሜይን ለዚህ ተቋም አልተረጋገጠም።';

  @override
  String get loginSsoErrNotProvisioned =>
      'በዚህ ተቋም ውስጥ እስካሁን መለያ የለዎትም። እንዲያክልዎ አስተዳዳሪን ይጠይቁ።';

  @override
  String get loginSsoErrInactive => 'ወደዚህ ተቋም ያለዎት መዳረሻ ተሰናክሏል።';

  @override
  String get loginSsoErrDisabled => 'ለዚህ ተቋም ነጠላ መግቢያ ጠፍቷል።';

  @override
  String get loginSsoErrExpired => 'መግባቱ በጣም ረጅም ጊዜ ወስዷል። እንደገና ይጀምሩ።';

  @override
  String get loginSsoErrGeneric => 'የማንነት አቅራቢዎ መግባቱን ውድቅ አድርጓል።';

  @override
  String get admTitle => 'አስተዳደር';

  @override
  String get admAdminOnly => 'የአስተዳደር መቆጣጠሪያውን መክፈት የሚችሉት አስተዳዳሪዎች ብቻ ናቸው።';

  @override
  String get admSectionMembers => 'አባላት';

  @override
  String get admSectionMembersBlurb => 'ሚናዎች፣ ሁኔታ፣ የመጨረሻ እንቅስቃሴ፣ ግብዣዎች';

  @override
  String get admSectionTeams => 'ቡድኖች';

  @override
  String get admSectionTeamsBlurb => 'ቡድኖችን ይፍጠሩ፣ አባላትንና ባለቤቶችን ያስተዳድሩ';

  @override
  String get admSectionSecurity => 'ደህንነት';

  @override
  String get admSectionSecurityBlurb =>
      'የባለሁለት ደረጃ ማረጋገጫ መመሪያ፣ የተፈቀዱ IP ዝርዝር፣ ክፍለ ጊዜዎች';

  @override
  String get admSectionSso => 'ነጠላ መግቢያ';

  @override
  String get admSectionSsoBlurb => 'OIDC / SAML፣ ዶሜይኖች፣ የመለያ አቅርቦት፣ SCIM';

  @override
  String get admSectionAudit => 'የኦዲት መዝገብ';

  @override
  String get admSectionAuditBlurb => 'ማን፣ ምን፣ መቼ እና ከየት እንዳደረገ';

  @override
  String get admSectionApi => 'API ቶክኖች';

  @override
  String get admSectionApiBlurb => 'ለውህደቶች የግል እና የመለያ ቶክኖች';

  @override
  String get admSectionWebhooks => 'ዌብሁኮች';

  @override
  String get admSectionWebhooksBlurb => 'ክስተቶችን ወደ ሌሎች ሥርዓቶች መላክ';

  @override
  String get admSectionData => 'ማስገባት እና ወደ ውጭ መላክ';

  @override
  String admSectionDataBlurb(String board) {
    return 'ውሂብ ማስገባት፣ $board ወደ Excel መላክ፣ ማከማቻ';
  }

  @override
  String get admAdd => 'አክል';

  @override
  String get admCreate => 'ፍጠር';

  @override
  String get admNext => 'ቀጣይ';

  @override
  String get admBack => 'ተመለስ';

  @override
  String get admRename => 'እንደገና ሰይም';

  @override
  String get admRevoke => 'ሻር';

  @override
  String get admRefresh => 'አድስ';

  @override
  String get admDownload => 'አውርድ';

  @override
  String get admTurnOn => 'አብራ';

  @override
  String get admLoadMore => 'ተጨማሪ ጫን';

  @override
  String get admCopied => 'ተቀድቷል';

  @override
  String get admSecret => 'ሚስጥር';

  @override
  String get admSecretShownOnce =>
      'አሁኑኑ ይቅዱት፦ የሚታየው አንድ ጊዜ ብቻ ነው፤ መልሶ ማግኘትም አይቻልም።';

  @override
  String get admSecretSaved => 'ቀድቼዋለሁ';

  @override
  String admFileSaved(String name) {
    return '$name ተቀምጧል';
  }

  @override
  String get admFileCopied => 'ወደ ቅንጥብ ሰሌዳ ተቀድቷል';

  @override
  String get admStatusActive => 'ንቁ';

  @override
  String get adm2faOn => '2FA';

  @override
  String get admNeverActive => 'ፈጽሞ';

  @override
  String get admNeverUsed => 'ጥቅም ላይ ውሎ አያውቅም';

  @override
  String admLastActive(String when) {
    return 'መጨረሻ ንቁ የነበረው $when';
  }

  @override
  String admDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return '$_temp0';
  }

  @override
  String admErrInvalidCidr(String list) {
    return 'ትክክለኛ IP አድራሻ ወይም CIDR ብሎክ አይደለም፦ $list';
  }

  @override
  String admErrExcludesYou(String ip) {
    return 'ይህ ዝርዝር እርስዎን ያግድዎታል፦ የአሁኑ አድራሻዎ $ip በውስጡ የለም።';
  }

  @override
  String get admErrOidcDiscovery =>
      'የአውጪውን OpenID ውቅር ማንበብ አልተቻለም። የአውጪውን (Issuer) URL ያረጋግጡ።';

  @override
  String get admErrSamlMetadata => 'የSAML ሜታዳታውን ማንበብ አልተቻለም።';

  @override
  String get admErrNoVerifiedDomain =>
      'SSO ከማስገደድዎ በፊት ቢያንስ አንድ የኢሜይል ዶሜይን ያረጋግጡ።';

  @override
  String get admErrTxtNotFound =>
      'የDNS TXT መዝገቡ ገና አልተገኘም። የDNS ለውጦች ጊዜ ሊወስዱ ይችላሉ፤ ቆይተው እንደገና ይሞክሩ።';

  @override
  String get admErrDomainClaimed => 'ሌላ ተቋም ይህን ዶሜይን አስቀድሞ አረጋግጧል።';

  @override
  String get admErrLastVerifiedDomain =>
      'SSO በግዴታ ላይ እያለ ይህ የመጨረሻው የተረጋገጠ ዶሜይን ነው። መጀመሪያ ግዴታውን ያጥፉ።';

  @override
  String get admErrWebhookChallenge =>
      'URL ለማረጋገጫ ፈተናው ምላሽ አልሰጠም። ፈተናውን በ10 ሰከንድ ውስጥ መልሶ መላክ አለበት።';

  @override
  String get admErrInvalidUrl => 'ትክክለኛ https URL ያስገቡ።';

  @override
  String get admErrFeatureDisabled => 'ይህ ባህሪ ለተቋምዎ ጠፍቷል።';

  @override
  String get admSearchMembers => 'አባላትን ፈልግ';

  @override
  String get admFilterAll => 'ሁሉም';

  @override
  String get admFilterActive => 'ንቁ';

  @override
  String admFilterDeactivated(int count) {
    return 'የተሰናከሉ ($count)';
  }

  @override
  String get admRevokeSessions => 'ከሁሉም ቦታ አስወጣ';

  @override
  String admRevokeSessionsTitle(String name) {
    return '$name ከሁሉም ቦታ ይውጡ?';
  }

  @override
  String get admRevokeSessionsBody =>
      'ሁሉም መሣሪያዎች ከዚህ ተቋም ወዲያውኑ ይወጣሉ። እንደገና መግባት ይችላሉ።';

  @override
  String admSessionsRevoked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ክፍለ ጊዜዎች ተዘግተዋል',
      one: '1 ክፍለ ጊዜ ተዘግቷል',
      zero: 'የሚዘጋ ክፍለ ጊዜ የለም',
    );
    return '$_temp0';
  }

  @override
  String get admTeamCreate => 'አዲስ ቡድን';

  @override
  String get admTeamName => 'የቡድን ስም';

  @override
  String get admTeamDescription => 'መግለጫ';

  @override
  String admTeamCreated(String name) {
    return 'ቡድን $name ተፈጥሯል';
  }

  @override
  String get admTeamsEmpty => 'እስካሁን ምንም ቡድን የለም።';

  @override
  String admTeamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አባላት',
      one: '1 አባል',
    );
    return '$_temp0';
  }

  @override
  String get admTeamOwner => 'ባለቤት';

  @override
  String get admTeamMember => 'አባል';

  @override
  String get admTeamMakeOwner => 'ባለቤት አድርግ';

  @override
  String get admTeamMakeMember => 'አባል አድርግ';

  @override
  String get admTeamAddMembers => 'አባላት አክል';

  @override
  String admTeamDeleteTitle(String name) {
    return '$name ይሰረዝ?';
  }

  @override
  String admTeamDeleteBody(String board, String boardCap) {
    return 'ቡድኑ እና የ$board መዳረሻው ይወገዳሉ። አባላቱ በተቋሙ ውስጥ ይቆያሉ።';
  }

  @override
  String get admNobodyToAdd => 'ሁሉም ሰው አስቀድሞ በዚህ ቡድን ውስጥ ነው።';

  @override
  String get admRequire2fa => 'ባለሁለት ደረጃ ማረጋገጫን አስገድድ';

  @override
  String get admRequire2faBlurb =>
      'በየይለፍ ቃል የሚደረጉ መግቢያዎች ከማረጋገጫ መተግበሪያ ኮድ ይፈልጋሉ።';

  @override
  String get admRequire2faNote =>
      '2FA የሌላቸው አባላት በሚቀጥለው ጊዜ በየይለፍ ቃል ሲገቡ ያዋቅሩታል። የSSO መግቢያዎች የማንነት አቅራቢዎን ይከተላሉ።';

  @override
  String get admRequire2faConfirm =>
      'ባለሁለት ደረጃ ማረጋገጫ የሌላቸው አባላት በሚቀጥለው የይለፍ ቃል መግቢያቸው ማዋቀር ይኖርባቸዋል።';

  @override
  String get admPasswordPolicy => 'የይለፍ ቃል መመሪያ';

  @override
  String get admPasswordPolicyBlurb =>
      'በአገልጋዩ ኦፕሬተር የተወሰነ፤ ለእያንዳንዱ አዲስ የይለፍ ቃል ተፈጻሚ ይሆናል።';

  @override
  String admPasswordMinLength(int count) {
    return 'ቢያንስ $count ቁምፊዎች';
  }

  @override
  String admPasswordHistory(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'የመጨረሻዎቹን $count የይለፍ ቃሎች እንደገና መጠቀም አይቻልም',
      one: 'የመጨረሻውን የይለፍ ቃል እንደገና መጠቀም አይቻልም',
      zero: 'ቀደም ያሉ የይለፍ ቃሎችን እንደገና መጠቀም ይቻላል',
    );
    return '$_temp0';
  }

  @override
  String get admPasswordBreachOn =>
      'በሚታወቁ የውሂብ ጥሰቶች ውስጥ የተገኙ የይለፍ ቃሎች ውድቅ ይደረጋሉ';

  @override
  String get admPasswordBreachOff => 'የተጋለጡ የይለፍ ቃሎች ፍተሻ ጠፍቷል';

  @override
  String get admIpAllowlist => 'የተፈቀዱ IP ዝርዝር';

  @override
  String get admIpAllowlistBlurb =>
      'ተቋሙን መጠቀም የሚችሉት እነዚህ አድራሻዎች ወይም CIDR ብሎኮች ብቻ ናቸው፦ መግቢያ፣ መተግበሪያዎች፣ API ቶክኖች እና SCIM።';

  @override
  String get admIpAllowlistEmpty => 'ምንም ገደብ የለም፦ ሁሉም አድራሻዎች ተፈቅደዋል።';

  @override
  String get admIpHint => '203.0.113.0/24 ወይም 2001:db8::/32';

  @override
  String admYourIp(String ip) {
    return 'የአሁኑ አድራሻዎ፦ $ip';
  }

  @override
  String get admAddMyIp => 'አድራሻዬን አክል';

  @override
  String get admOrgSessions => 'ንቁ ክፍለ ጊዜዎች';

  @override
  String get admOrgSessionsBlurb => 'በዚህ ተቋም ውስጥ የገቡ ሁሉም መሣሪያዎች።';

  @override
  String get admNoSessions => 'ምንም ንቁ ክፍለ ጊዜ የለም።';

  @override
  String admRevokeOneBody(String name) {
    return '$name ከዚህ መሣሪያ ወዲያውኑ ይወጣሉ።';
  }

  @override
  String get admSsoConnection => 'የማንነት አቅራቢ';

  @override
  String get admSsoConnectionBlurb =>
      'ሰዎች በተቋምዎ መለያዎች (Microsoft Entra ID፣ Okta፣ Keycloak፣ Google Workspace…) እንዲገቡ ይፍቀዱ።';

  @override
  String get admSsoNotConfigured => 'ገና አልተዋቀረም።';

  @override
  String get admSsoEnabled => 'በርቷል';

  @override
  String get admSsoDisabled => 'ጠፍቷል';

  @override
  String get admSsoEnforced => 'ግዴታ';

  @override
  String get admSsoSetUp => 'SSO አዋቅር';

  @override
  String get admSsoEdit => 'ግንኙነት አርትዕ';

  @override
  String get admSsoRemove => 'ግንኙነት አስወግድ';

  @override
  String get admSsoRemoveBody => 'ሰዎች እንደገና በየይለፍ ቃል ወይም በኢሜይል ኮድ ይገባሉ።';

  @override
  String get admSsoSaved => 'የSSO ግንኙነት ተቀምጧል';

  @override
  String get admSsoStepProtocol => 'ፕሮቶኮል';

  @override
  String get admSsoStepIdp => 'የማንነት አቅራቢዎን ያዋቅሩ';

  @override
  String get admSsoStepDetails => 'የማንነት አቅራቢ ዝርዝሮች';

  @override
  String get admSsoStepReview => 'ግምገማ እና ማስቀመጥ';

  @override
  String get admSsoOidcBlurb => 'ለEntra ID፣ Okta፣ Keycloak እና Google ይመከራል።';

  @override
  String get admSsoSamlBlurb =>
      'SAML ብቻ ለሚደግፉ የማንነት አቅራቢዎች (ADFS፣ Shibboleth…)።';

  @override
  String get admSsoIdpOidcIntro =>
      'በማንነት አቅራቢዎ ውስጥ Dayflow የተባለ ድር መተግበሪያ በሚከተለው የመመለሻ URI ይመዝግቡ፦';

  @override
  String get admSsoIdpSamlIntro =>
      'በማንነት አቅራቢዎ ውስጥ በእነዚህ እሴቶች የSAML መተግበሪያ ይፍጠሩ፣ ወይም የሜታዳታ URL ይስጡት፦';

  @override
  String get admSsoRedirectUri => 'የመመለሻ URI (Redirect URI)';

  @override
  String get admSsoScopes => 'ወሰኖች (scopes)';

  @override
  String get admSsoSpEntityId => 'Entity ID (Audience)';

  @override
  String get admSsoAcsUrl => 'Assertion Consumer Service URL';

  @override
  String get admSsoSpMetadataUrl => 'የአገልግሎት አቅራቢ ሜታዳታ';

  @override
  String get admSsoSamlAttributes =>
      'ኢሜይሉን በ email ወይም mail አይነታ (ወይም የኢሜይል ቅርጽ ባለው NameID) ይላኩ፤ የማረጋገጫ መግለጫዎችንም (assertions) ይፈርሙ።';

  @override
  String get admSsoIssuer => 'የአውጪ (Issuer) URL';

  @override
  String get admSsoClientId => 'የደንበኛ መለያ (Client ID)';

  @override
  String get admSsoClientSecret => 'የደንበኛ ሚስጥር (Client secret)';

  @override
  String get admSsoSecretKeep => 'የተቀመጠውን ሚስጥር ለማቆየት ባዶ ይተዉት';

  @override
  String get admSsoOidcDiscoveryNote =>
      'አውጪው ሲያስቀምጡ ይረጋገጣል፤ የደንበኛ ሚስጥሩ ተመስጥሮ ይቀመጣል፣ ዳግመኛም አይታይም።';

  @override
  String get admSsoMetadataUrl => 'የሜታዳታ URL';

  @override
  String get admSsoMetadataXml => 'የሜታዳታ XML';

  @override
  String get admSsoManual => 'በእጅ';

  @override
  String get admSsoIdpEntityId => 'የማንነት አቅራቢ Entity ID';

  @override
  String get admSsoIdpSsoUrl => 'የነጠላ መግቢያ URL';

  @override
  String get admSsoCertificate => 'የፊርማ ሰርቲፊኬት (PEM)';

  @override
  String admSsoCertInfo(String subject, String date) {
    return 'ሰርቲፊኬት $subject፣ እስከ $date የሚሠራ';
  }

  @override
  String get admSsoReviewNote =>
      'ማስቀመጥ የማንነት አቅራቢውን ያረጋግጣል። SSO እስኪበራ እና ዶሜይናቸው እስኪረጋገጥ ድረስ ለአባላት ምንም ነገር አይቀየርም።';

  @override
  String get admSsoEnableNow => 'ነጠላ መግቢያ በርቷል';

  @override
  String get admSsoEnableNowBlurb =>
      'በተረጋገጡ ዶሜይኖች ላይ ያሉ ሰዎች \"በተቋም መለያ ቀጥል\" የሚለውን መጠቀም ይችላሉ።';

  @override
  String get admSsoDomains => 'የኢሜይል ዶሜይኖች';

  @override
  String get admSsoDomainsBlurb =>
      'የዶሜይን ባለቤትነትዎን በDNS TXT መዝገብ ያረጋግጡ። በማንነት አቅራቢዎ በኩል መግባት የሚችሉት በተረጋገጡ ዶሜይኖች ላይ ያሉ ኢሜይሎች ብቻ ናቸው።';

  @override
  String get admSsoVerified => 'ተረጋግጧል';

  @override
  String get admSsoPending => 'አልተረጋገጠም';

  @override
  String get admSsoTxtInstructions =>
      'ይህን TXT መዝገብ በDNS አቅራቢዎ ላይ ያክሉ፣ ከዚያ አረጋግጥ የሚለውን ይጫኑ፦';

  @override
  String get admSsoTxtName => 'ስም (host)';

  @override
  String get admSsoTxtValue => 'እሴት';

  @override
  String get admSsoVerify => 'አረጋግጥ';

  @override
  String admSsoDomainVerified(String domain) {
    return '$domain ተረጋግጧል';
  }

  @override
  String admSsoLastChecked(String when) {
    return 'መጨረሻ የተፈተሸው $when';
  }

  @override
  String get admSsoAddDomain => 'ዶሜይን አክል';

  @override
  String admSsoRemoveDomain(String domain) {
    return '$domain ይወገድ?';
  }

  @override
  String get admSsoRemoveDomainBody =>
      'ይህ የኢሜይል ዶሜይን ያላቸው ሰዎች ከእንግዲህ በማንነት አቅራቢዎ በኩል መግባት አይችሉም።';

  @override
  String get admSsoOptions => 'የመግቢያ አማራጮች';

  @override
  String get admSsoJit => 'በወቅቱ የሚደረግ የመለያ አቅርቦት';

  @override
  String get admSsoJitBlurb => 'ከተረጋገጠ ዶሜይን የመጣ ሰው ለመጀመሪያ ጊዜ ሲገባ አባልነት ይፈጠር።';

  @override
  String get admSsoDefaultRole => 'ለአዲስ ሰዎች የሚሰጥ ሚና';

  @override
  String get admSsoEnforce => 'SSO አስገድድ';

  @override
  String get admSsoEnforceBlurb =>
      'ለዚህ ተቋም የይለፍ ቃሎች፣ የኢሜይል ኮዶች እና በTelegram መግባት ውድቅ ይደረጋሉ።';

  @override
  String get admSsoEnforceNeeds => 'መጀመሪያ SSO ያብሩ እና ዶሜይን ያረጋግጡ።';

  @override
  String get admSsoEnforceConfirmTitle => 'ነጠላ መግቢያ ይገደድ?';

  @override
  String get admSsoEnforceConfirmBody =>
      'ሁሉም ሰው በማንነት አቅራቢዎ በኩል መግባት ይኖርበታል። በትክክል ካልተዋቀረ ወይም ካልሠራ አባላት መግባት አይችሉም። መጀመሪያ መግባትን ይሞክሩ።';

  @override
  String get admSsoBreakGlass =>
      'የአደጋ ጊዜ መግቢያ፦ የማንነት አቅራቢው ካልሠራ አስተዳዳሪ በኢሜይል በሚላክ የአንድ ጊዜ ኮድ አሁንም መግባት ይችላል። እያንዳንዱ እንዲህ ያለ መግቢያ በኦዲት መዝገቡ ውስጥ ይመዘገባል (auth.login.break_glass)።';

  @override
  String get admScim => 'የSCIM አቅርቦት';

  @override
  String get admScimBlurb =>
      'የማንነት አቅራቢዎ አባላትንና ቡድኖችን በራስ-ሰር እንዲፈጥር፣ እንዲያዘምን እና እንዲያሰናክል ይፍቀዱ።';

  @override
  String get admScimBaseUrl => 'የSCIM መሠረት URL';

  @override
  String admScimActive(String hint, String when) {
    return 'ቶክን $hint ንቁ ነው · መጨረሻ ጥቅም ላይ የዋለው $when';
  }

  @override
  String get admScimNone => 'እስካሁን የSCIM ቶክን የለም።';

  @override
  String get admScimCreate => 'ቶክን አመንጭ';

  @override
  String get admScimRotate => 'ቶክን ቀይር';

  @override
  String get admScimRotateBody =>
      'የአሁኑ ቶክን ወዲያውኑ መሥራት ያቆማል። የማንነት አቅራቢዎን በአዲሱ ቶክን ያዘምኑ።';

  @override
  String get admScimTokenTitle => 'የSCIM ቶክን';

  @override
  String get admScimRevokeTitle => 'የSCIM ቶክኑ ይሻር?';

  @override
  String get admScimRevokeBody =>
      'አዲስ ቶክን እስኪያመነጩ ድረስ ከማንነት አቅራቢዎ የሚደረገው አቅርቦት ይቆማል።';

  @override
  String get admAuditActor => 'ማን';

  @override
  String get admAuditAnyone => 'ማንኛውም ሰው';

  @override
  String get admAuditAction => 'ተግባር';

  @override
  String get admAuditPresets => 'የተለመዱ ተግባራት';

  @override
  String get admAuditFrom => 'ከ';

  @override
  String get admAuditTo => 'እስከ';

  @override
  String get admClearFilters => 'ማጣሪያዎችን አጽዳ';

  @override
  String get admExportCsv => 'CSV ወደ ውጭ ላክ';

  @override
  String get admAuditEmpty => 'ከእነዚህ ማጣሪያዎች ጋር የሚዛመድ መዝገብ የለም።';

  @override
  String get admAuditTarget => 'ዒላማ';

  @override
  String get admAuditIp => 'IP አድራሻ';

  @override
  String get admAuditDevice => 'መሣሪያ';

  @override
  String get admAuditRequest => 'የጥያቄ ID';

  @override
  String admActorToken(String name) {
    return 'የ$name API ቶክን';
  }

  @override
  String get admActorScim => 'የSCIM አቅርቦት';

  @override
  String get admActorSystem => 'ሥርዓት';

  @override
  String get admActorUnknown => 'ያልታወቀ';

  @override
  String get admTokenCreate => 'አዲስ ቶክን';

  @override
  String get admTokenShowAll => 'የሁሉም አባላት ቶክኖች';

  @override
  String get admTokenIntro =>
      'ቶክኖች እንደ ፈጣሪያቸው ሆነው ይሠራሉ፤ ከዚያ ሰው ፈቃዶች በፍጹም አይበልጡም። ወሰኖች ይበልጥ ያጠቧቸዋል።';

  @override
  String get admTokensEmpty => 'እስካሁን ምንም API ቶክን የለም።';

  @override
  String get admTokenPersonal => 'የግል';

  @override
  String get admTokenAccount => 'መለያ';

  @override
  String get admTokenPersonalBlurb => 'በአሁኑ ሚናዎ እርስዎን ወክሎ ይሠራል።';

  @override
  String get admTokenAccountBlurb =>
      'ለተቋም አቀፍ ውህደቶች፤ አስተዳዳሪ መሆንዎ ካበቃ መሥራት ያቆማል።';

  @override
  String get admTokenName => 'ስም';

  @override
  String get admTokenNameHint => 'ለምሳሌ፦ የሪፖርት ዳሽቦርድ';

  @override
  String get admTokenScopes => 'ወሰኖች';

  @override
  String get admTokenExpiry => 'የሚያበቃበት ጊዜ';

  @override
  String get admTokenNoExpiry => 'ጊዜው አያበቃም';

  @override
  String admTokenCreated(String name) {
    return 'ቶክን $name ተፈጥሯል';
  }

  @override
  String admTokenExpires(String date) {
    return '$date ላይ ያበቃል';
  }

  @override
  String admTokenLastUsed(String when, String ip) {
    return 'መጨረሻ ጥቅም ላይ የዋለው $when ከ$ip';
  }

  @override
  String get admTokenExpired => 'ጊዜው አልፏል';

  @override
  String get admTokenRevoked => 'ተሽሯል';

  @override
  String admTokenRevokeTitle(String name) {
    return '$name ይሻር?';
  }

  @override
  String get admTokenRevokeBody => 'ይህን ቶክን የሚጠቀሙ ውህደቶች ወዲያውኑ መሥራት ያቆማሉ።';

  @override
  String get admWebhookCreate => 'አዲስ ዌብሁክ';

  @override
  String get admWebhooksEmpty => 'እስካሁን ምንም ዌብሁክ የለም።';

  @override
  String get admWebhookUrl => 'የመድረሻ ነጥብ URL';

  @override
  String get admWebhookChallengeNote =>
      'በመጀመሪያ የማረጋገጫ ፈተና እንልካለን፤ የመድረሻ ነጥብዎ በተመሳሳይ እሴት መመለስ አለበት።';

  @override
  String get admWebhookDescription => 'መግለጫ';

  @override
  String get admWebhookAccountWide => 'መላው ተቋም';

  @override
  String admWebhookBoard(String name) {
    return '$name ብቻ';
  }

  @override
  String get admWebhookAllEvents => 'ሁሉም ክስተቶች';

  @override
  String admWebhookEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ክስተቶች',
      one: '1 ክስተት',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookDisabled => 'ተሰናክሏል';

  @override
  String get admWebhookDisabledFailures =>
      'ተደጋጋሚ የማድረስ ሙከራዎች ስላልተሳኩ በራስ-ሰር ጠፍቷል።';

  @override
  String get admWebhookDisabledCreator => 'ፈጣሪው ተቋሙን ስለለቀቀ ጠፍቷል።';

  @override
  String get admWebhookDisabledManual => 'በአስተዳዳሪ ጠፍቷል።';

  @override
  String get admWebhookReenable => 'እንደገና አብራ';

  @override
  String get admWebhookReenabled => 'ዌብሁኩ እንደገና በርቷል';

  @override
  String admWebhookFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'በተከታታይ $count ያልተሳኩ ሙከራዎች',
      one: 'በተከታታይ 1 ያልተሳካ ሙከራ',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookSecretTitle => 'የፊርማ ሚስጥር';

  @override
  String get admWebhookSecretNote =>
      'የDayflow-Signature ራስጌን ለማረጋገጥ ይጠቀሙበት። የሚታየው አንድ ጊዜ ብቻ ነው።';

  @override
  String get admWebhookSendTest => 'የሙከራ ክስተት ላክ';

  @override
  String admWebhookTestResult(String status, int ms) {
    return 'ሙከራ ተልኳል፦ $status በ$ms ms';
  }

  @override
  String get admWebhookRotate => 'ሚስጥር ቀይር';

  @override
  String get admWebhookRotateBody =>
      'የድሮው ሚስጥር ለአዲስ ማድረሶች ከእንግዲህ ጥቅም ላይ አይውልም። የመድረሻ ነጥብዎን ያዘምኑ።';

  @override
  String get admWebhookDeleteTitle => 'ይህ ዌብሁክ ይሰረዝ?';

  @override
  String get admWebhookDeleteBody => 'ወደዚህ URL ከእንግዲህ ምንም ክስተት አይላክም።';

  @override
  String get admWebhookDeliveries => 'የቅርብ ጊዜ መላኪያዎች';

  @override
  String get admWebhookNoDeliveries => 'እስካሁን ምንም አልተላከም።';

  @override
  String get admWebhookTest => 'ሙከራ';

  @override
  String get admWebhookRedeliver => 'እንደገና ላክ';

  @override
  String get admWebhookRedelivered => 'እንደገና ለመላክ ወረፋ ተይዟል';

  @override
  String admLatency(int ms) {
    return '$ms ms';
  }

  @override
  String admAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሙከራዎች',
      one: '1 ሙከራ',
    );
    return '$_temp0';
  }

  @override
  String get admImportTitle => 'ውሂብ አስገባ';

  @override
  String get admImportBlurb =>
      'CSV፣ Excel፣ Jira CSV ወይም ከmonday.com ወደ ውጭ የተላከ Excel ፋይል (እስከ 20 MB፣ 50,000 ረድፎች)።';

  @override
  String get admImportStepUpload => 'ስቀል';

  @override
  String get admImportStepMap => 'ዓምዶችን አዛምድ';

  @override
  String get admImportStepConfirm => 'አረጋግጥ';

  @override
  String get admImportStepRun => 'አስገባ';

  @override
  String get admImportFormats =>
      'የፋይሉ ዓይነት በራስ-ሰር ይለያል፤ በትክክል ካልተለየ አንዱን ይምረጡ።';

  @override
  String get admImportSource => 'የፋይል ዓይነት';

  @override
  String get admImportSourceAuto => 'በራስ-ሰር ለይ';

  @override
  String get admImportChooseFile => 'ፋይል ምረጥ';

  @override
  String admImportDetected(String file, String source) {
    return '$file · $source';
  }

  @override
  String admImportNewBoard(String board) {
    return 'አዲስ $board';
  }

  @override
  String admImportExistingBoard(String board) {
    return 'ነባር $board';
  }

  @override
  String admImportBoardName(String board) {
    return 'የ$board ስም';
  }

  @override
  String admImportDefaultWorkspace(String workspace, String workspaceCap) {
    return 'ነባሪ $workspace';
  }

  @override
  String admImportNameColumn(String item) {
    return 'የ$item ስም ዓምድ';
  }

  @override
  String admImportGroupColumn(String groups) {
    return 'ወደ $groups የመከፋፈያ ዓምድ';
  }

  @override
  String get admImportNoGrouping => 'አትከፋፍል';

  @override
  String get admImportColumns => 'ዓምዶች';

  @override
  String admImportDetectedType(String type) {
    return 'የተለየው፦ $type';
  }

  @override
  String admImportDateRate(int percent) {
    return '$percent% ሊነበቡ የሚችሉ ቀኖች';
  }

  @override
  String admImportPeopleRate(int percent) {
    return '$percent% ከአባላት ጋር ይዛመዳሉ';
  }

  @override
  String admImportEmpty(int count) {
    return '$count ባዶ';
  }

  @override
  String get admImportMappedExisting => 'ይህ ስም ወዳለው ነባር ዓምድ ይገባል።';

  @override
  String get admImportType => 'ዓይነት';

  @override
  String get admImportColumnTitle => 'የዓምድ ርዕስ';

  @override
  String admImportLabelValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ስያሜዎች',
      one: '1 ስያሜ',
    );
    return '$_temp0';
  }

  @override
  String get admImportLabelHint =>
      'ከማስገባትዎ በፊት ስያሜዎችን እንደገና ይሰይሙ ወይም ያዋህዱ (Done፣ Closed እና Resolved እንደተጠናቀቁ ምልክት ይደረግባቸዋል)።';

  @override
  String admImportPeopleValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሰዎች',
      one: '1 ሰው',
    );
    return '$_temp0';
  }

  @override
  String get admImportPeopleHint =>
      'ስሞችን ከአባላት ኢሜይሎች ጋር ያዛምዱ፤ ያልተዛመዱ ስሞች የረድፍ ስህተት ይሆናሉ።';

  @override
  String admImportIntoNew(String name, String board, String boardCap) {
    return 'ወደ አዲስ $board፦ $name';
  }

  @override
  String admImportIntoExisting(String name) {
    return 'ወደ $name';
  }

  @override
  String admImportSummary(int created, int skipped) {
    return '$created ዓምዶች ገብተዋል፣ $skipped ተዘለዋል።';
  }

  @override
  String admImportValuesRemapped(int count) {
    return '$count እሴቶች እንደገና ተሰይመዋል ወይም ተዛምደዋል።';
  }

  @override
  String get admImportWorkflowNote =>
      'የሥራ ፍሰት ደንቦች ተፈጻሚ ይሆናሉ፤ የሥራ ፍሰቱ የማይቀበለው ሁኔታ የረድፍ ስህተት ይሆናል።';

  @override
  String get admImportStart => 'ማስገባት ጀምር';

  @override
  String admImportProgress(int done, int total) {
    return '$done ከ$total ረድፎች';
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
    return '$itemCount $items እና $subitemCount $subitems ገብተዋል';
  }

  @override
  String admImportFailed(String reason) {
    return 'አልተሳካም፦ $reason';
  }

  @override
  String admImportRowErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count የረድፍ ስህተቶች',
      one: '1 የረድፍ ስህተት',
    );
    return '$_temp0';
  }

  @override
  String admImportRowError(int row, String message) {
    return 'ረድፍ $row፦ $message';
  }

  @override
  String admImportCellError(int row, String column, String message) {
    return 'ረድፍ $row፣ $column፦ $message';
  }

  @override
  String admImportOpenBoard(String board) {
    return '$board ክፈት';
  }

  @override
  String get admImportAnother => 'ሌላ ፋይል አስገባ';

  @override
  String admExportTitle(String board) {
    return '$board ወደ Excel ላክ';
  }

  @override
  String get admExportBlurb =>
      'አቀማመጡ ከmonday.com ወደ ውጭ ከሚላኩ ፋይሎች ጋር ተመሳሳይ ስለሆነ እንደገና ሊገባ ይችላል። ፋይሎች ለ7 ቀናት ይቀመጣሉ።';

  @override
  String admExportIncludeUpdates(String updates) {
    return '$updates አካትት';
  }

  @override
  String get admExportStart => 'ወደ Excel ላክ';

  @override
  String get admExportRunning => 'ፋይሉ እየተዘጋጀ ነው…';

  @override
  String admExportReady(String file, String size) {
    return '$file ($size) ዝግጁ ነው';
  }

  @override
  String get admStorageTitle => 'ማከማቻ';

  @override
  String get admStorageStored => 'የተከማቸ';

  @override
  String get admStorageFiles => 'ፋይሎች';

  @override
  String get admStorageVersions => 'ስሪቶች';

  @override
  String get admStorageAllVersions => 'ሁሉም ስሪቶች';

  @override
  String get admTypeText => 'ጽሑፍ';

  @override
  String get admTypeLongText => 'ረጅም ጽሑፍ';

  @override
  String get admTypeNumber => 'ቁጥር';

  @override
  String get admTypeStatus => 'ሁኔታ';

  @override
  String get admTypeDropdown => 'ተቆልቋይ ዝርዝር';

  @override
  String get admTypeTags => 'መለያ ቃላት';

  @override
  String get admTypePeople => 'ሰዎች';

  @override
  String get admTypeDate => 'ቀን';

  @override
  String get admTypeTimeline => 'የጊዜ መስመር';

  @override
  String get admTypeCheckbox => 'አመልካች ሳጥን';

  @override
  String get admTypeEmail => 'ኢሜይል';

  @override
  String get admTypePhone => 'ስልክ';

  @override
  String get admTypeLink => 'አገናኝ';

  @override
  String get admTypeLocation => 'አካባቢ';

  @override
  String get admTypeRating => 'ደረጃ አሰጣጥ';

  @override
  String offlineBannerSince(String time) {
    return 'ከመስመር ውጭ — የተቀመጠ ውሂብ እየታየ ነው፣ መጨረሻ የተመሳሰለው $time';
  }

  @override
  String get offlineBanner => 'ከመስመር ውጭ — የተቀመጠ ውሂብ እየታየ ነው';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ለውጦች ለማመሳሰል እየጠበቁ ነው',
      one: '1 ለውጥ ለማመሳሰል እየጠበቀ ነው',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ለውጦች ሊቀመጡ አልቻሉም',
      one: '1 ለውጥ ሊቀመጥ አልቻለም',
    );
    return '$_temp0';
  }

  @override
  String get syncStatusSynced => 'ሁሉም ለውጦች ተቀምጠዋል';

  @override
  String get syncStatusSyncing => 'በማመሳሰል ላይ…';

  @override
  String get syncStatusOffline => 'ከመስመር ውጭ';

  @override
  String get syncStatusReview => 'ገምግም';

  @override
  String get pendingChangesTitle => 'በመጠባበቅ ላይ ያሉ ለውጦች';

  @override
  String get pendingChangesEmpty => 'ሁሉም ተመሳስሏል።';

  @override
  String get pendingChangesHint =>
      'ያለ ግንኙነት የተደረጉ ለውጦች በዚህ መሣሪያ ላይ ይቀመጣሉ፤ ወደ መስመር ሲመለሱ በቅደም ተከተል ይላካሉ።';

  @override
  String get pendingChangesSyncNow => 'አሁን አመሳስል';

  @override
  String get pendingChangesRetry => 'እንደገና ሞክር';

  @override
  String get pendingChangesKeepMine => 'የእኔን አቆይ';

  @override
  String get pendingChangesDiscard => 'ተው';

  @override
  String get pendingChangesWaiting => 'ማመሳሰልን በመጠባበቅ ላይ';

  @override
  String get pendingChangesSending => 'በመላክ ላይ…';

  @override
  String pendingChangesFailed(String reason) {
    return 'አልተቀመጠም፦ $reason';
  }

  @override
  String get pendingChangesConflictHint =>
      'ሌላ ሰው ይህን አስቀድሞ ቀይሮታል። «የእኔን አቆይ» የእነሱን ለውጥ ይተካል፤ «ተው» የእነሱን ያሳያል።';

  @override
  String get outboxKindCell => 'የሕዋስ አርትዖት';

  @override
  String outboxKindItemCreate(String item) {
    return 'አዲስ $item';
  }

  @override
  String get outboxKindItemRename => 'እንደገና መሰየም';

  @override
  String get outboxKindItemMove => 'ማንቀሳቀስ';

  @override
  String outboxKindUpdate(String update, String updateCap) {
    return '$updateCap';
  }

  @override
  String get outboxKindApproval => 'ይሁንታ';

  @override
  String get outboxKindUpload => 'ፋይል መስቀል';

  @override
  String get outboxKindOther => 'ለውጥ';

  @override
  String get offlineSavedToast => 'በዚህ መሣሪያ ላይ ተቀምጧል — ወደ መስመር ሲመለሱ ይመሳሰላል';

  @override
  String get pendingSyncMarkPending => 'ማመሳሰልን በመጠባበቅ ላይ';

  @override
  String get pendingSyncMarkFailed => 'አልተቀመጠም — በመጠባበቅ ላይ ያሉ ለውጦችን ይክፈቱ';

  @override
  String wsNew(Object noun) {
    return 'አዲስ $noun';
  }

  @override
  String wsCreateTitle(Object noun) {
    return '$noun ፍጠር';
  }

  @override
  String get wsNameLabel => 'ስም';

  @override
  String get wsDescriptionLabel => 'መግለጫ (አማራጭ)';

  @override
  String get wsKindOpen => 'ክፍት';

  @override
  String wsKindOpenBlurb(Object boards) {
    return 'በመለያው ውስጥ ያለ ሁሉም ሰው እሱንና በውስጡ ያሉትን $boards ማግኘት ይችላል።';
  }

  @override
  String get wsKindClosed => 'ዝግ';

  @override
  String wsKindClosedBlurb(Object boards) {
    return 'እሱንና በውስጡ ያሉትን ዋና $boards የሚያዩት አባላቱ ብቻ ናቸው። የግል እና ሊጋሩ የሚችሉ $boards የራሳቸው አባላት አሏቸው።';
  }

  @override
  String wsClosedBadge(Object noun) {
    return 'ዝግ $noun';
  }

  @override
  String wsNotMemberHint(Object boards, Object noun) {
    return 'ይህን $noun የሚያዩት በተጨመሩባቸው $boards በኩል ነው።';
  }

  @override
  String wsMenuOptions(Object noun) {
    return 'የ$noun አማራጮች';
  }

  @override
  String get wsMenuNewFolder => 'አዲስ አቃፊ';

  @override
  String get wsMenuSettings => 'እንደገና ሰይም እና ቅንብሮች';

  @override
  String get wsMenuMembers => 'አባላት';

  @override
  String wsMenuDelete(Object noun) {
    return '$noun ሰርዝ';
  }

  @override
  String wsSettingsTitle(Object noun) {
    return 'የ$noun ቅንብሮች';
  }

  @override
  String wsDeleteTitle(Object name) {
    return '$name ይሰረዝ?';
  }

  @override
  String wsDeleteBody(Object noun) {
    return '$noun እና አቃፊዎቹ ይሰረዛሉ። ይህ ሊቀለበስ አይችልም።';
  }

  @override
  String wsDeleteHasBoards(int count, Object many, Object one) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'አሁንም $count $many ይዟል። ወደየት እንደሚዛወሩ ይምረጡ፦',
      one: 'አሁንም 1 $one ይዟል። ወደየት እንደሚዛወር ይምረጡ፦',
    );
    return '$_temp0';
  }

  @override
  String wsDeleteMoveTo(Object boards) {
    return '$boards የሚዛወሩበት ቦታ';
  }

  @override
  String wsDeleteNoTarget(Object boards, Object noun) {
    return '$boards የሚዛወሩበት ቦታ እንዲኖር መጀመሪያ ሌላ $noun ይፍጠሩ።';
  }

  @override
  String wsDeleted(Object name) {
    return '$name ተሰርዟል';
  }

  @override
  String wsMembersTitle(Object name) {
    return 'የ$name አባላት';
  }

  @override
  String get wsMembersAdd => 'አባላት አክል';

  @override
  String get wsMembersEmpty => 'እስካሁን አባላት የሉም';

  @override
  String get wsEveryoneAdded => 'ሁሉም ሰው አስቀድሞ አባል ነው';

  @override
  String get wsAddAs => 'የሚታከሉበት ሚና';

  @override
  String get wsRoleOwner => 'ባለቤት';

  @override
  String get wsRoleMember => 'አባል';

  @override
  String get wsMakeOwner => 'ባለቤት አድርግ';

  @override
  String get wsMakeMember => 'አባል አድርግ';

  @override
  String wsRemoveMember(Object noun) {
    return 'ከ$noun አስወግድ';
  }

  @override
  String wsLeave(Object noun) {
    return 'ከ$noun ውጣ';
  }

  @override
  String wsYouSuffix(Object name) {
    return '$name (እርስዎ)';
  }

  @override
  String get wsFolderNew => 'አዲስ አቃፊ';

  @override
  String get wsFolderNewSub => 'አዲስ ንዑስ አቃፊ';

  @override
  String get wsFolderRename => 'አቃፊን እንደገና ሰይም';

  @override
  String get wsFolderDelete => 'አቃፊ ሰርዝ';

  @override
  String wsFolderDeleteTitle(Object name) {
    return '$name ይሰረዝ?';
  }

  @override
  String wsFolderDeleteBody(Object boards) {
    return 'በውስጡ ያሉት $boards እና ንዑስ አቃፊዎች አንድ ደረጃ ወደ ላይ ይዛወራሉ።';
  }

  @override
  String get wsFolderName => 'የአቃፊ ስም';

  @override
  String get wsFolderOptions => 'የአቃፊ አማራጮች';

  @override
  String get wsFolderEmpty => 'ባዶ አቃፊ';

  @override
  String get wsTopLevel => 'ከፍተኛ ደረጃ';

  @override
  String wsBoardOptions(Object noun) {
    return 'የ$noun አማራጮች';
  }

  @override
  String get wsMoveBoardMenu => 'ወደ… አንቀሳቅስ';

  @override
  String wsMoveBoardTitle(Object name) {
    return '$name አንቀሳቅስ';
  }

  @override
  String wsMoveBoardHint(Object noun) {
    return '$noun እና ካስፈለገ አቃፊ ይምረጡ።';
  }

  @override
  String get wsMoveBoardSubmit => 'አንቀሳቅስ';

  @override
  String get wsMoveBoardCurrent => 'የአሁኑ ቦታ';

  @override
  String wsMovedToast(Object name) {
    return '$name ተዛውሯል';
  }

  @override
  String get colTypeDependency => 'ጥገኝነት';

  @override
  String get boardColumnTypeDependency => 'ጥገኝነት';

  @override
  String colTypeConnectBoards(String boards, String boardsCap) {
    return '$boards ማገናኛ';
  }

  @override
  String boardColumnTypeConnectBoards(String boards, String boardsCap) {
    return '$boards ማገናኛ';
  }

  @override
  String get colTypeMirror => 'ነጸብራቅ';

  @override
  String get boardColumnTypeMirror => 'ነጸብራቅ';

  @override
  String get colTypeFormula => 'ቀመር';

  @override
  String get boardColumnTypeFormula => 'ቀመር';

  @override
  String get colTypeTimeTracking => 'የጊዜ ክትትል';

  @override
  String get boardColumnTypeTimeTracking => 'የጊዜ ክትትል';

  @override
  String get colTypeProgress => 'ሂደት';

  @override
  String get boardColumnTypeProgress => 'ሂደት';

  @override
  String colSettingsFooterHintTimeTracking(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር ያለው ጠቅላላ ጊዜ';
  }

  @override
  String colSettingsFooterHintProgress(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር ያለው አማካይ ሂደት';
  }

  @override
  String colSettingsFooterHintFormula(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር ያሉ የቁጥር ውጤቶች ድምር';
  }

  @override
  String colSettingsFooterHintMirror(String group, String groupCap) {
    return 'በእያንዳንዱ $group ስር ያሉ የተንጸባረቁ ቁጥሮች ድምር';
  }

  @override
  String get dependencyColBlockedBy => 'የሚያግደው';

  @override
  String dependencyColConflicts(int count, String item) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count አጋጆች ይህ $item ከጀመረ በኋላ ያበቃሉ',
      one: '1 አጋጅ ይህ $item ከጀመረ በኋላ ያበቃል',
    );
    return '$_temp0';
  }

  @override
  String get dependencyColMode => 'ሁነታ';

  @override
  String get dependencyColModeNone => 'ገደብ የለም';

  @override
  String get dependencyColModeNoneHint => 'አገናኞች ብቻ፤ ቀኖች በጭራሽ አይፈተሹም።';

  @override
  String get dependencyColModeFlexible => 'ተለዋዋጭ';

  @override
  String get dependencyColModeFlexibleHint =>
      'ግጭቶች ምልክት ይደረግባቸዋል፤ ምንም ውድቅ አይደረግም።';

  @override
  String get dependencyColModeStrict => 'ጥብቅ';

  @override
  String dependencyColModeStrictHint(String items, String itemsCap) {
    return '$itemsCap አጋጆቻቸው ከማብቃታቸው በፊት መጀመር አይችሉም፤ አጋጅ ሲንቀሳቀስም አብረው ይዛወራሉ።';
  }

  @override
  String get dependencyColDateColumn => 'የቀን ዓምድ';

  @override
  String get dependencyColDateAuto => 'የመጀመሪያው የጊዜ መስመር ወይም የቀን ዓምድ';

  @override
  String dependencyColPickTitle(String item) {
    return 'የ$item አጋጆች';
  }

  @override
  String connectColBoards(String boards, String boardsCap) {
    return 'የተገናኙ $boards';
  }

  @override
  String connectColBoardsHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '$items ሊገናኙ የሚችሉባቸውን እስከ 10 $boards ይምረጡ።';
  }

  @override
  String get connectColTwoWay => 'ባለሁለት አቅጣጫ ግንኙነት';

  @override
  String connectColTwoWayHint(String board, String boardCap) {
    return 'አገናኞች በሁለቱም በኩል እንዲታዩ በተገናኘው $board ላይ ተዛማጅ ዓምድ ያክላል።';
  }

  @override
  String connectColPaired(String board, String boardCap) {
    return 'በተገናኘው $board ላይ ካለ ዓምድ ጋር ተጣምሯል';
  }

  @override
  String connectColAllowMultiple(String items, String itemsCap) {
    return 'በርካታ $items ማገናኘት ፍቀድ';
  }

  @override
  String connectColRestricted(int count) {
    return '$count የተገደቡ';
  }

  @override
  String connectColNoBoards(String boards, String boardsCap) {
    return 'መጀመሪያ በዓምድ ቅንብሮች ውስጥ የተገናኙ $boards ይምረጡ።';
  }

  @override
  String connectColSearchHint(String items, String itemsCap) {
    return '$items ፈልግ';
  }

  @override
  String connectColNoResults(String items, String itemsCap) {
    return 'ተዛማጅ $items የሉም';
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
  String get mirrorColConnectColumn => 'የማገናኛ ዓምድ';

  @override
  String mirrorColNoConnect(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'መጀመሪያ ለዚህ $board የ$boards ማገናኛ ዓምድ ያክሉ።';
  }

  @override
  String mirrorColTarget(String board) {
    return 'በ$board ላይ ያለ ዓምድ';
  }

  @override
  String get mirrorColAggregation => 'የማሳያ ዘዴ';

  @override
  String get mirrorColAggSum => 'ድምር';

  @override
  String get mirrorColAggAvg => 'አማካይ';

  @override
  String get mirrorColAggMin => 'ዝቅተኛ';

  @override
  String get mirrorColAggMax => 'ከፍተኛ';

  @override
  String get mirrorColAggCount => 'ብዛት';

  @override
  String get mirrorColAggList => 'ስያሜዎች';

  @override
  String get mirrorColAggBattery => 'ባትሪ';

  @override
  String get mirrorColAggEarliest => 'በጣም ቀደምት';

  @override
  String get mirrorColAggLatest => 'በጣም የቅርብ';

  @override
  String get mirrorColAggRange => 'ክልል';

  @override
  String get mirrorColAggUnion => 'ሁሉም ሰው';

  @override
  String get mirrorColAggJoin => 'የተጣመረ ጽሑፍ';

  @override
  String mirrorColDone(int done, int total) {
    return '$done/$total ተጠናቋል';
  }

  @override
  String get formulaColEditorTitle => 'ቀመር';

  @override
  String formulaColHint(String example) {
    return 'ለምሳሌ $example';
  }

  @override
  String formulaColValid(String type) {
    return 'ትክክለኛ · ውጤት፦ $type';
  }

  @override
  String get formulaColChecking => 'በማረጋገጥ ላይ…';

  @override
  String get formulaColFunctions => 'ፋንክሽኖች';

  @override
  String get formulaColColumns => 'ዓምዶች';

  @override
  String formulaColColumnsHint(String brace) {
    return 'ዓምድን ለመጥቀስ $brace ይተይቡ።';
  }

  @override
  String get formulaColEmpty => 'ባዶ ቀመር፦ ዓምዱ ባዶ ሆኖ ይቀራል።';

  @override
  String get formulaColResultNumber => 'ቁጥር';

  @override
  String get formulaColResultText => 'ጽሑፍ';

  @override
  String get formulaColResultBoolean => 'እውነት/ሐሰት';

  @override
  String get formulaColResultDate => 'ቀን';

  @override
  String get formulaColResultAny => 'ድብልቅ';

  @override
  String get timeTrackStart => 'ሰዓት ቆጣሪ ጀምር';

  @override
  String get timeTrackStop => 'ሰዓት ቆጣሪ አቁም';

  @override
  String get timeTrackAddManual => 'ጊዜ አክል';

  @override
  String get timeTrackManualTitle => 'ጊዜ በእጅ አክል';

  @override
  String get timeTrackEditTitle => 'የጊዜ መዝገብ አርትዕ';

  @override
  String get timeTrackHours => 'ሰዓታት';

  @override
  String get timeTrackMinutes => 'ደቂቃዎች';

  @override
  String get timeTrackNote => 'ማስታወሻ';

  @override
  String get timeTrackDate => 'ቀን';

  @override
  String get timeTrackEntries => 'መዝገቦች';

  @override
  String get timeTrackNoEntries => 'እስካሁን የተመዘገበ ጊዜ የለም';

  @override
  String get timeTrackRunning => 'በሂደት ላይ';

  @override
  String get timeTrackTotal => 'ጠቅላላ';

  @override
  String get timeTrackManual => 'በእጅ';

  @override
  String get timeTrackDeleteConfirm => 'ይህ የጊዜ መዝገብ ይሰረዝ?';

  @override
  String get timeTrackInvalidDuration => 'ከዜሮ በላይ የሆነ የጊዜ ቆይታ ያስገቡ';

  @override
  String timeTrackOthersRunning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሰዓት ቆጣሪዎች እየሠሩ ነው',
      one: '1 ሰዓት ቆጣሪ እየሠራ ነው',
    );
    return '$_temp0';
  }

  @override
  String get progressColColumns => 'የሁኔታ ዓምዶች';

  @override
  String get progressColColumnsHint =>
      'ስያሜው እንደተጠናቀቀ ምልክት ሲደረግበት ዓምዱ እንደተጠናቀቀ ይቆጠራል። ክብደቶች እያንዳንዱ ምን ያህል እንደሚቆጠር ይወስናሉ።';

  @override
  String get progressColWeight => 'ክብደት';

  @override
  String get progressColNoStatus => 'መጀመሪያ የሁኔታ ዓምድ ያክሉ።';

  @override
  String get linksTitle => 'አገናኞች';

  @override
  String get linksAdd => 'አገናኝ አክል';

  @override
  String get linksEmpty =>
      'እስካሁን አገናኞች የሉም። አጋጆችን፣ ተዛማጅ ሥራዎችን፣ ተደጋጋሚዎችን ወይም ወላጅን ያገናኙ።';

  @override
  String get linksTypeBlocks => 'ያግዳል';

  @override
  String get linksTypeBlockedBy => 'የሚያግደው';

  @override
  String get linksTypeRelates => 'ይዛመዳል';

  @override
  String get linksTypeDuplicates => 'ይደግማል';

  @override
  String get linksTypeDuplicatedBy => 'የሚደግመው';

  @override
  String get linksTypeClones => 'ይቀዳል';

  @override
  String get linksTypeClonedBy => 'የሚቀዳው';

  @override
  String get linksTypeParent => 'ወላጅ';

  @override
  String get linksTypeChild => 'ልጅ';

  @override
  String get linksTypeChildren => 'ልጆች';

  @override
  String linksRestricted(String item, String itemCap) {
    return 'የተገደበ $item';
  }

  @override
  String linksRestrictedHint(String board, String boardCap) {
    return 'እርስዎ ማየት በማይችሉት $board ላይ';
  }

  @override
  String linksChildProgress(int done, int total) {
    return '$done ከ$total ልጆች ተጠናቀዋል';
  }

  @override
  String get linksRemove => 'አገናኝ አስወግድ';

  @override
  String get linksRemoved => 'አገናኙ ተወግዷል';

  @override
  String get linksAdded => 'አገናኙ ታክሏል';

  @override
  String get linksType => 'የአገናኝ ዓይነት';

  @override
  String linksSearchHint(String boards, String boardsCap) {
    return 'ማየት በሚችሏቸው $boards ውስጥ ፈልግ';
  }

  @override
  String linksNoResults(String items, String itemsCap) {
    return 'ተዛማጅ $items የሉም';
  }

  @override
  String get linksLoadFailed => 'አገናኞችን መጫን አልተቻለም';

  @override
  String get errLinkCycle => 'ይህ አገናኝ ዑደት ይፈጥራል';

  @override
  String errLinkMaxDepth(int max) {
    return 'ተዋረድ ቢበዛ $max ደረጃዎች ጥልቀት ሊኖረው ይችላል';
  }

  @override
  String errLinkHasParent(String item, String itemCap) {
    return 'ያ $item አስቀድሞ ወላጅ አለው። መጀመሪያ ያስወግዱት።';
  }

  @override
  String errLinkDuplicate(String items, String itemsCap) {
    return 'እነዚህ $items አስቀድመው በዚህ መንገድ ተገናኝተዋል';
  }

  @override
  String get permMenu => 'ፈቃዶች';

  @override
  String permTitle(String board, String boardCap) {
    return 'የ$boardCap ፈቃዶች';
  }

  @override
  String get permIntro =>
      'አባላት ምን መቀየር እንደሚችሉ ይምረጡ። ባለቤቶች እና አስተዳዳሪዎች ሁልጊዜ ሁሉንም ነገር ማርትዕ ይችላሉ።';

  @override
  String get permModeEditEverything => 'ሁሉንም አርትዕ';

  @override
  String permModeEditEverythingBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'አባላት $items፣ ዓምዶች፣ $groups፣ እይታዎች እና የ$board ቅንብሮች ማርትዕ ይችላሉ።';
  }

  @override
  String get permModeEditContent => 'ይዘት አርትዕ';

  @override
  String permModeEditContentBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'አባላት $items ማከል እና ማርትዕ ይችላሉ። ዓምዶች፣ $groups፣ እይታዎች እና የ$board ቅንብሮች መቀየር የሚችሉት ባለቤቶች ብቻ ናቸው።';
  }

  @override
  String get permModeAssigned => 'የተመደቡ ረድፎችን አርትዕ';

  @override
  String get permModeAssignedBody =>
      'አባላት ማርትዕ የሚችሉት ለእነሱ ወይም ለቡድናቸው የተመደቡ ረድፎችን ብቻ ነው። ረድፎችን ማከል ወይም መዋቅሩን መቀየር የሚችሉት ባለቤቶች ብቻ ናቸው።';

  @override
  String get permModeViewOnly => 'ለማየት ብቻ';

  @override
  String permModeViewOnlyBody(String updates, String updatesCap) {
    return 'ማርትዕ የሚችሉት ባለቤቶች ብቻ ናቸው። አባላት አሁንም ማንበብ እና $updates መለጠፍ ይችላሉ።';
  }

  @override
  String get permAssignedColumn => 'የተመደበበት ዓምድ';

  @override
  String get permAssignedAnyPeople => 'ማንኛውም የሰዎች ዓምድ';

  @override
  String get permAssignedNoPeople => 'ረድፎች እንዲመደቡ የሰዎች ዓምድ ያክሉ።';

  @override
  String get permSaved => 'ፈቃዶች ተዘምነዋል';

  @override
  String permBannerViewOnly(String board, String boardCap) {
    return 'ይህ $board ለማየት ብቻ ነው። ለውጦችን ማድረግ የሚችሉት ባለቤቶች ብቻ ናቸው።';
  }

  @override
  String permBannerContent(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
  ) {
    return '$items ማርትዕ ይችላሉ። ዓምዶች፣ $groups እና እይታዎች መቀየር የሚችሉት ባለቤቶች ብቻ ናቸው።';
  }

  @override
  String get permBannerAssigned => 'ለእርስዎ ወይም ለቡድንዎ የተመደቡ ረድፎችን ማርትዕ ይችላሉ።';

  @override
  String get permColumnMenu => 'የዓምድ ፈቃዶች';

  @override
  String permColumnTitle(String column) {
    return 'የ$column ፈቃዶች';
  }

  @override
  String get permColumnEdit => 'ማን ማርትዕ ይችላል';

  @override
  String get permColumnView => 'ማን ማየት ይችላል';

  @override
  String permEveryone(String board, String boardCap) {
    return 'በ$board ላይ ያሉ ሁሉም';
  }

  @override
  String get permOnlySelected => 'የተመረጡ ሰዎች እና ቡድኖች ብቻ';

  @override
  String permColumnHint(String board, String boardCap) {
    return 'የ$boardCap ባለቤቶች እና አስተዳዳሪዎች በጭራሽ አይገደቡም።';
  }

  @override
  String permColumnViewHint(String board, String boardCap) {
    return 'ይህን ዓምድ ማየት የማይችሉ ሰዎች እሴቶቹን በየትኛውም ቦታ አያገኙም፦ $board፣ ፍለጋ፣ ወደ ውጭ የተላኩ ፋይሎች ወይም ማሳወቂያዎች።';
  }

  @override
  String get permTeams => 'ቡድኖች';

  @override
  String get permPeople => 'ሰዎች';

  @override
  String get permNoTeams => 'እስካሁን ቡድኖች የሉም';

  @override
  String get permRestricted => 'የተገደበ';

  @override
  String get permColumnSaved => 'የዓምድ ፈቃዶች ተዘምነዋል';

  @override
  String get permPickSomeone => 'ቢያንስ አንድ ሰው ወይም ቡድን ይምረጡ';

  @override
  String get boardTeamsTitle => 'ቡድኖች';

  @override
  String get boardTeamsAdd => 'ቡድን አክል';

  @override
  String boardTeamsAddTitle(String board, String boardCap) {
    return 'ወደዚህ $board ቡድን አክል';
  }

  @override
  String get boardTeamsRoleHint =>
      'በቡድኑ ውስጥ ያለ ሁሉም ሰው ይህን ሚና ያገኛል፤ የራሱ ሚና ከፍ ያለ ከሆነ ግን ያንኑ ይይዛል።';

  @override
  String get boardTeamsYours => 'የእርስዎ ቡድን';

  @override
  String get boardTeamsRemove => 'ቡድን አስወግድ';

  @override
  String boardTeamsAllAdded(String board, String boardCap) {
    return 'ሁሉም ቡድኖች አስቀድመው በዚህ $board ላይ አሉ';
  }

  @override
  String get colTypeGeo => 'ጂኦግራፊ';

  @override
  String get boardColumnTypeGeo => 'ጂኦግራፊ';

  @override
  String geoSummaryPoint(String lat, String lng) {
    return 'ነጥብ $lat, $lng';
  }

  @override
  String geoSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'መስመር · $count ነጥቦች',
      one: 'መስመር · 1 ነጥብ',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ፖሊጎን · $count ነጥቦች',
      one: 'ፖሊጎን · 1 ነጥብ',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryShapes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቅርጾች',
      one: '1 ቅርጽ',
    );
    return '$_temp0';
  }

  @override
  String get geoModePoint => 'ነጥብ';

  @override
  String get geoModeLine => 'መስመር';

  @override
  String get geoModePolygon => 'ፖሊጎን';

  @override
  String get geoHintPoint => 'ነጥቡን ለማስቀመጥ ካርታውን ይንኩ';

  @override
  String get geoHintPointMove => 'ነጥቡን ለማንቀሳቀስ ሌላ ቦታ ይንኩ';

  @override
  String geoHintLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ነጥቦች',
      one: '1 ነጥብ · ቢያንስ አንድ ተጨማሪ ያክሉ',
      zero: 'ነጥቦችን ለማከል ካርታውን ይንኩ (ቢያንስ 2)',
    );
    return '$_temp0';
  }

  @override
  String geoHintPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ማዕዘኖች · ሲያስቀምጡ ቅርጹ ይዘጋል',
      two: '2 ማዕዘኖች · ቢያንስ አንድ ተጨማሪ ያክሉ',
      one: '1 ማዕዘን · ቢያንስ 2 ተጨማሪ ያክሉ',
      zero: 'ማዕዘኖችን ለማከል ካርታውን ይንኩ (ቢያንስ 3)',
    );
    return '$_temp0';
  }

  @override
  String get geoUndo => 'የመጨረሻውን ነጥብ ቀልብስ';

  @override
  String get geoLabel => 'ስያሜ';

  @override
  String get geoLabelHint => 'አማራጭ፣ ለምሳሌ ጣቢያ A';

  @override
  String get boardViewTypeMap => 'ካርታ';

  @override
  String get boardViewTypeForm => 'ቅጽ';

  @override
  String mapNoGeoColumns(String board, String boardCap) {
    return 'ይህን $board በካርታ ላይ ለማሳየት የጂኦግራፊ ዓምድ (ወይም መጋጠሚያ ያለው የአካባቢ ዓምድ) ያክሉ።';
  }

  @override
  String get mapAddGeoColumn => 'የጂኦግራፊ ዓምድ አክል';

  @override
  String get mapColorBy => 'የቀለም መሠረት';

  @override
  String mapColorByColumn(String column) {
    return 'ቀለም፦ $column';
  }

  @override
  String mapFitToItems(String items) {
    return 'ከ$items ጋር አስማማ';
  }

  @override
  String get mapWmsOverlay => 'WMS ተደራቢ';

  @override
  String get mapDrawOnItem => 'አካባቢ ሳል';

  @override
  String get mapDrawPickColumn => 'የትኛው ዓምድ?';

  @override
  String mapDrawPickItem(String item) {
    return 'የትኛው $item?';
  }

  @override
  String get mapDrawWithoutGeometry => 'እስካሁን በካርታው ላይ የለም';

  @override
  String get mapDrawWithGeometry => 'አስቀድሞ በካርታው ላይ አለ';

  @override
  String mapNothingPlaced(String items) {
    return 'በዚህ እይታ ውስጥ እስካሁን አካባቢ ያላቸው $items የሉም';
  }

  @override
  String get formSaved => 'ቅጹ ተቀምጧል';

  @override
  String get formAccepting => 'ምላሾችን በመቀበል ላይ';

  @override
  String get formClosed => 'ዝግ';

  @override
  String formResponses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ምላሾች',
      one: '1 ምላሽ',
      zero: 'እስካሁን ምላሾች የሉም',
    );
    return '$_temp0';
  }

  @override
  String formLastResponse(String date) {
    return 'የመጨረሻ ምላሽ $date';
  }

  @override
  String get formShare => 'አጋራ';

  @override
  String get formPreview => 'ቅድመ እይታ';

  @override
  String get formSectionForm => 'ቅጽ';

  @override
  String get formTitle => 'ርዕስ';

  @override
  String get formDescription => 'መግለጫ';

  @override
  String get formThankYou => 'የምስጋና መልእክት';

  @override
  String get formThankYouHint => 'አንድ ሰው ካስገባ በኋላ ይታያል';

  @override
  String get formTargetGroup => 'ምላሾች የሚታከሉበት';

  @override
  String formFirstGroup(String group) {
    return 'ነባሪ፦ የመጀመሪያው $group';
  }

  @override
  String get formQuestions => 'ጥያቄዎች';

  @override
  String get formNoQuestions => 'እስካሁን ጥያቄዎች የሉም። ሰዎች መሙላት ያለባቸውን መስኮች ያክሉ።';

  @override
  String get formAddQuestion => 'ጥያቄ አክል';

  @override
  String get formNoMoreFields => 'ሁሉም ያሉ መስኮች አስቀድመው ጥያቄ ሆነዋል';

  @override
  String get formQuestionLabel => 'ጥያቄ';

  @override
  String get formQuestionHelp => 'የእገዛ ጽሑፍ';

  @override
  String get formRequired => 'ግዴታ';

  @override
  String get formSectionSettings => 'ቅንብሮች';

  @override
  String get formAcceptResponses => 'ምላሾችን ተቀበል';

  @override
  String get formCloseDate => 'የሚዘጋበት ቀን';

  @override
  String get formNoCloseDate => 'የመዝጊያ ቀን የለም';

  @override
  String get formRequireSignIn => 'መግባትን አስገድድ';

  @override
  String get formRequireSignInHint => 'ምላሽ መስጠት የሚችሉት የተቋሙ አባላት ብቻ ናቸው';

  @override
  String get formAllowFiles => 'ፋይል መስቀል ፍቀድ';

  @override
  String formAllowFilesHint(int mb) {
    return 'በአንድ ፋይል እስከ $mb MB';
  }

  @override
  String get formShareTitle => 'ቅጹን አጋራ';

  @override
  String get formShareHint => 'አገናኙ ያለው ማንኛውም ሰው ያለ መተግበሪያ በአሳሽ ምላሽ መስጠት ይችላል።';

  @override
  String get formLinkCopied => 'የቅጹ አገናኝ ተቀድቷል';

  @override
  String get formOpenInBrowser => 'በአሳሽ ክፈት';

  @override
  String get formRotate => 'አገናኝ ዳግም አስጀምር';

  @override
  String get formRotateTitle => 'የቅጹ አገናኝ ዳግም ይጀመር?';

  @override
  String get formRotateBody =>
      'የአሁኑ አገናኝ እና QR ኮድ መሥራት ያቆማሉ። አዲሱን አገናኝ ለምላሽ ሰጪዎችዎ ያጋሩ።';

  @override
  String get formPreviewChoose => 'ምረጥ…';

  @override
  String get formPreviewMap => 'በካርታ ላይ ምረጥ';

  @override
  String get formPreviewFiles => 'ፋይሎችን አያይዝ';

  @override
  String get formSubmit => 'ላክ';

  @override
  String get orgFeatureMaps => 'ካርታዎች';

  @override
  String get orgFeatureForms => 'ቅጾች';

  @override
  String get orgMaps => 'ካርታዎች';

  @override
  String get orgMapsHint =>
      'የካርታ ንጣፎች ከዚህ አገልጋይ ይጫናሉ። ለምርት አገልግሎት፣ ምንም ጥያቄ ከተቋምዎ እንዳይወጣ ንጣፎቹን በራስዎ አገልጋይ ያስተናግዱ።';

  @override
  String get orgMapsTileUrl => 'የንጣፍ URL አብነት';

  @override
  String get orgMapsAttribution => 'የምንጭ እውቅና';

  @override
  String get orgMapsWmsUrl => 'የWMS ተደራቢ URL';

  @override
  String get orgMapsWmsLayers => 'የWMS ንብርብሮች';

  @override
  String get orgMapsWmsLayersHint => 'በኮማ የተለዩ የንብርብር ስሞች';

  @override
  String boardDuplicateInBackground(String board) {
    return 'ይህ ትልቅ $board ስለሆነ በጀርባ እየተቀዳ ነው። ቅጂው ሲዘጋጅ ማሳወቂያ ይደርስዎታል።';
  }

  @override
  String boardDuplicateProgress(String items, int done, int total) {
    return '$items በመቅዳት ላይ… $done ከ$total';
  }

  @override
  String boardDuplicateFailed(String board, String reason) {
    return '$boardን መቅዳት አልተቻለም፦ $reason';
  }

  @override
  String get boardDuplicateKeepWorking => 'ሥራዎን ይቀጥሉ';

  @override
  String notificationsBoardCopied(String board) {
    return 'ቅጂዎ \"$board\" ዝግጁ ነው';
  }

  @override
  String notificationsBoardCopyFailed(String board) {
    return '\"$board\"ን መቅዳት አልተሳካም';
  }

  @override
  String autoTrigEveryEcMonth(String day, String time) {
    return 'በየኢትዮጵያ ወሩ በ$dayኛው ቀን በ$time';
  }

  @override
  String autoTrigLastDayOfMonth(String time) {
    return 'በየወሩ የመጨረሻ ቀን በ$time';
  }

  @override
  String autoTrigLastDayOfEcMonth(String time) {
    return 'በየኢትዮጵያ ወሩ የመጨረሻ ቀን በ$time';
  }

  @override
  String autoTrigQuarterDay(String day, String period, String time) {
    return 'በየ$period በ$dayኛው ቀን በ$time';
  }

  @override
  String autoTrigQuarterLastDay(String period, String time) {
    return 'በየ$period የመጨረሻ ቀን በ$time';
  }

  @override
  String get autoPeriodQuarter => 'ሩብ ዓመት';

  @override
  String get autoPeriodEcQuarter => 'የኢትዮጵያ ሩብ ዓመት';

  @override
  String get autoPeriodEfyQuarter => 'የበጀት ዓመት ሩብ';

  @override
  String get boardViewTypeTimeline => 'የጊዜ መስመር';

  @override
  String get boardViewTypeWorkload => 'የሥራ ጫና';

  @override
  String scheduleNoDateBody(String items) {
    return 'ይህ እይታ $items በቀናቸው ያስቀምጣል።\nለመጠቀም በሰንጠረዥ እይታ ላይ የቀን ወይም የጊዜ መስመር ዓምድ ያክሉ።';
  }

  @override
  String schedulePartial(String loaded, String total, String items) {
    return 'ከ$total $items ውስጥ $loaded ይታያሉ';
  }

  @override
  String get scheduleLoadAll => 'ሁሉንም ጫን';

  @override
  String get timelineZoomDay => 'ቀናት';

  @override
  String get timelineZoomWeek => 'ሳምንታት';

  @override
  String get timelineZoomMonth => 'ወራት';

  @override
  String get timelineNoDates => 'ቀን የለውም';

  @override
  String get workloadNoPeopleTitle => 'የሰዎች ዓምድ የለም';

  @override
  String workloadNoPeopleBody(String items) {
    return 'የሥራ ጫና $items በሰው ይቆጥራል።\nለመጠቀም በሰንጠረዥ እይታ ላይ የሰዎች ዓምድ ያክሉ።';
  }

  @override
  String get workloadPeopleFrom => 'ሰዎች ከ';

  @override
  String get workloadEffortFrom => 'ጥረት ከ';

  @override
  String workloadCountItems(String items) {
    return '$items ቁጠር';
  }

  @override
  String workloadCapacity(String value) {
    return 'አቅም፦ በሳምንት $value';
  }

  @override
  String get workloadCapacityTitle => 'የአንድ ሰው ሳምንታዊ አቅም';

  @override
  String workloadLeftOut(int unscheduled, int unassigned) {
    return 'ያልተቆጠሩ፦ $unscheduled ቀን የሌላቸው፣ $unassigned ያልተመደቡ';
  }

  @override
  String get workloadNobody => 'እስካሁን የሚታይ ሰው የለም';

  @override
  String get workloadFormerMember => 'የቀድሞ አባል';

  @override
  String get workloadOver => 'ከአቅም በላይ';

  @override
  String get workloadEarlier => 'ያለፉ ሳምንታት';

  @override
  String get workloadLater => 'ቀጣይ ሳምንታት';

  @override
  String workloadWeekOf(String date) {
    return 'የ$date ሳምንት';
  }

  @override
  String get navDashboards => 'ዳሽቦርዶች';

  @override
  String get dashNew => 'አዲስ ዳሽቦርድ';

  @override
  String get dashEmptyTitle => 'እስካሁን ዳሽቦርድ የለም';

  @override
  String dashEmptyBody(String boards) {
    return 'ዳሽቦርድ ከተለያዩ $boards ቁጥሮችን በአንድ ላይ ያመጣል።';
  }

  @override
  String get dashShared => 'ለሁሉም የተጋራ';

  @override
  String get dashShare => 'ለሁሉም አጋራ';

  @override
  String get dashRefresh => 'አድስ';

  @override
  String get dashAddWidget => 'መግብር ያክሉ';

  @override
  String get dashEditWidget => 'መግብር ያርትዑ';

  @override
  String dashDeleteTitle(String name) {
    return '“$name” ይሰረዝ?';
  }

  @override
  String dashDeleteBody(String boards) {
    return 'የሚያነባቸው $boards አይነኩም።';
  }

  @override
  String get dashNoWidgetsTitle => 'እስካሁን ምንም የለም';

  @override
  String dashNoWidgetsBody(String boards) {
    return 'መግብር ያክሉና የሚያነባቸውን $boards ይምረጡ።';
  }

  @override
  String dashUnavailableBoards(int count, String boards) {
    return 'ከተመረጡት $boards ውስጥ $count ለእርስዎ አይገኙም';
  }

  @override
  String get dashUnassigned => 'ያልተመደበ';

  @override
  String get dashOther => 'ሌሎች';

  @override
  String get dashNothing => 'የሚታይ ነገር የለም';

  @override
  String dashMetricCount(String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get dashMetricSum => 'ድምር';

  @override
  String get dashMetricAverage => 'አማካይ';

  @override
  String get dashByPerson => 'ሰው';

  @override
  String get dashTypeNumber => 'ቁጥር';

  @override
  String get dashTypeChart => 'ገበታ';

  @override
  String get dashTypeBattery => 'የሁኔታ ባትሪ';

  @override
  String get dashShow => 'አሳይ';

  @override
  String get dashGroupBy => 'ክፈል በ';

  @override
  String get dashChartBar => 'አሞሌዎች';

  @override
  String get dashChartPie => 'ቀለበት';

  @override
  String get dashWidgetTitle => 'ርዕስ';

  @override
  String get dashWidgetTitleHint => 'ባዶ ከሆነ በራሱ ይሰየማል';

  @override
  String get dashFullWidth => 'ሙሉ ስፋት';

  @override
  String get dashNumberColumns => 'የሚጠቀሙባቸው የቁጥር ዓምዶች';

  @override
  String get dashMoveEarlier => 'ወደ ፊት አምጣ';

  @override
  String get dashMoveLater => 'ወደ ኋላ ውሰድ';

  @override
  String get authHelpTitle => 'መግባት አልቻሉም?';

  @override
  String get authHelpBody =>
      'ኢሜይልዎን ያስገቡ፤ ባለ 6 አሃዝ ኮድ እንልካለን። ለ10 ደቂቃ ይሠራል።\n\nኮዱ አልደረሰም? የአይፈለጌ መልዕክት አቃፊን እና የኢሜይሉን አጻጻፍ ያረጋግጡ፣ ከዚያ አዲስ ይጠይቁ።\n\nበቡድንዎ ተጋብዘዋል? ግብዣው የተላከበትን ኢሜይል ይጠቀሙ።';

  @override
  String get legalTerms => 'የአጠቃቀም ውል';

  @override
  String get legalPrivacy => 'የግላዊነት ፖሊሲ';

  @override
  String get legalDraftNotice => 'ረቂቅ፦ ይህ ጽሑፍ ገና የሕግ ግምገማ አልተደረገበትም።';

  @override
  String get statusHistoryTitle => 'የሁኔታ ታሪክ';

  @override
  String get statusHistoryEmpty => 'እስካሁን የተመዘገበ የሁኔታ ለውጥ የለም';

  @override
  String get statusHistoryRemovedLabel => 'የተሰረዘ መለያ';

  @override
  String get statusHistoryAutomatic => 'በራስ-ሰር';

  @override
  String statusHistoryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ቀናት',
      one: '1 ቀን',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ሰዓታት',
      one: '1 ሰዓት',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryMinutes(int count) {
    return '$count ደቂቃ';
  }

  @override
  String get agileBackfill => 'የቆየ የሁኔታ ታሪክ አስገባ';

  @override
  String get agileBackfillHint =>
      'ታሪክ መመዝገብ ከመጀመሩ በፊት የተደረጉ ለውጦችን ወደ ሪፖርቶች ያክላል። መድገም ችግር የለውም።';

  @override
  String agileBackfillDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ለውጦች ተጨምረዋል',
      one: '1 ለውጥ ተጨምሯል',
      zero: 'የሚጨመር ነገር የለም',
    );
    return '$_temp0';
  }

  @override
  String get mapGeoJsonExport => 'GeoJSON ላክ';

  @override
  String get mapGeoJsonImport => 'GeoJSON አስገባ';

  @override
  String get mapGeoJsonInvalid => 'ይህ ፋይል የGeoJSON FeatureCollection አይደለም';

  @override
  String get mapGeoJsonProblems => 'አንዳንድ ክፍሎች ችግር ነበረባቸው፦';

  @override
  String mapGeoJsonImported(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items ተፈጥረዋል',
      one: '1 $item ተፈጥሯል',
    );
    return '$_temp0';
  }

  @override
  String get navDocuments => 'ሰነዶች';

  @override
  String get docNew => 'አዲስ ሰነድ';

  @override
  String get docEmptyTitle => 'እስካሁን ሰነድ የለም';

  @override
  String get docEmptyBody => 'ማስታወሻዎችን፣ ዕቅዶችን እና ቃለ ጉባኤዎችን ይጻፉ፣ ለቡድንዎ ያጋሩ።';

  @override
  String get docHint => 'መጻፍ ይጀምሩ። ለርዕስ #፣ ለዝርዝር - ይጻፉ።';

  @override
  String get docParagraph => 'ጽሑፍ';

  @override
  String docHeading(int level) {
    return 'ርዕስ $level';
  }

  @override
  String get docBullet => 'ባለ ነጥብ ዝርዝር';

  @override
  String get docNumbered => 'ባለ ቁጥር ዝርዝር';

  @override
  String get docCheck => 'የማረጋገጫ ዝርዝር';

  @override
  String get docQuote => 'ጥቅስ';

  @override
  String get docCode => 'ኮድ';

  @override
  String get docDivider => 'መለያ መስመር';

  @override
  String get docBlockType => 'የክፍል ዓይነት';

  @override
  String get docBold => 'ደማቅ';

  @override
  String get docItalic => 'ሰያፍ';

  @override
  String get docStrike => 'የተሰረዘ';

  @override
  String docAddBoard(String board) {
    return '$board ያገናኙ';
  }

  @override
  String get docMoveUp => 'ወደ ላይ ውሰድ';

  @override
  String get docMoveDown => 'ወደ ታች ውሰድ';

  @override
  String get docDeleteBlock => 'ክፍሉን ሰርዝ';

  @override
  String docBoardUnavailable(String board) {
    return 'ሊከፍቱት የማይችሉት $board';
  }

  @override
  String get docShare => 'ማን መክፈት ይችላል';

  @override
  String get docAccessPrivate => 'እኔ ብቻ';

  @override
  String get docAccessView => 'ሁሉም ማንበብ ይችላል';

  @override
  String get docAccessEdit => 'ሁሉም ማርትዕ ይችላል';

  @override
  String get docReadOnly => 'ለማንበብ ብቻ';

  @override
  String get docSaving => 'በማስቀመጥ ላይ…';

  @override
  String get docNotSaved => 'አልተቀመጠም';

  @override
  String docConflict(String name) {
    return 'እርስዎ ሲጽፉ $name ይህን ሰነድ ቀይሯል።';
  }

  @override
  String get docUseTheirs => 'የእነሱን ተጠቀም';

  @override
  String get docKeepMine => 'የእኔን አቆይ';

  @override
  String get docErrChanged => 'ሌላ ሰው ይህን ሰነድ ቀይሯል። እንደገና ጭነው ይሞክሩ።';

  @override
  String get docHistory => 'ታሪክ';

  @override
  String get docHistoryEmpty => 'እስካሁን ቀዳሚ ስሪት የለም።';

  @override
  String get docExport => 'እንደ Markdown ላክ';

  @override
  String docDeleteTitle(String title) {
    return '“$title” ይሰረዝ?';
  }

  @override
  String get docDeleteBody => 'ሰነዱ እና ታሪኩ ለሁሉም ይሰረዛሉ።';

  @override
  String get docLeaveTitle => 'ሳይቀመጥ ይውጡ?';

  @override
  String get docLeaveBody => 'የቅርብ ጊዜ ለውጦችዎ አልተቀመጡም።';

  @override
  String get docLeave => 'ውጣ';

  @override
  String get billTitle => 'ዕቅድ እና ክፍያ';

  @override
  String get billBlurb => 'ዕቅድዎ፣ መቀመጫዎች እና ደረሰኞች።';

  @override
  String get billDemoNotice => 'የማሳያ ክፍያ፦ ገንዘብ አይወሰድም፣ ካርድም አይጠየቅም።';

  @override
  String get billPlanFree => 'ነጻ';

  @override
  String get billPlanPro => 'Pro';

  @override
  String get billPlanTrial => 'የPro ሙከራ';

  @override
  String get billCurrentPlan => 'የአሁኑ ዕቅድ';

  @override
  String billEnds(String date) {
    return 'በ$date ያበቃል። በራሱ አይታደስም።';
  }

  @override
  String get billSeats => 'መቀመጫዎች';

  @override
  String get billSeatsNote => 'ተመልካቾች እና እንግዶች መቀመጫ አይጠቀሙም።';

  @override
  String billOfLimit(String used, String limit) {
    return '$used ከ$limit';
  }

  @override
  String billUnlimited(String used) {
    return '$used፣ ያልተገደበ';
  }

  @override
  String billStartTrial(int days) {
    return 'Proን ለ$days ቀናት በነጻ ይሞክሩ';
  }

  @override
  String get billUpgrade => 'ወደ Pro ያሳድጉ';

  @override
  String get billRenew => 'አድስ';

  @override
  String get billAddSeats => 'መቀመጫ ጨምር';

  @override
  String get billMonthly => 'በወር';

  @override
  String get billYearly => 'በዓመት';

  @override
  String billPerSeat(String price) {
    return '$price በመቀመጫ';
  }

  @override
  String get billNewTotal => 'አዲስ የመቀመጫ ብዛት';

  @override
  String billSeatsRange(int min, int max) {
    return 'ከ$min እስከ $max ያለ ቁጥር ያስገቡ';
  }

  @override
  String billTotal(String amount) {
    return 'ድምር፦ $amount';
  }

  @override
  String get billProrated => 'የሚከፍሉት ለቀረው ጊዜ ብቻ ነው። መጠኑ ከመክፈልዎ በፊት ይታያል።';

  @override
  String get billContinue => 'ቀጥል';

  @override
  String billPayTitle(String amount) {
    return '$amount ይከፈል?';
  }

  @override
  String get billPayDemo => 'ክፈል (ማሳያ)';

  @override
  String get billPaidToast => 'ዕቅድዎ ተዘምኗል።';

  @override
  String get billInvoices => 'ደረሰኞች';

  @override
  String get billNoInvoices => 'እስካሁን ደረሰኝ የለም።';

  @override
  String get billPaid => 'ተከፍሏል';

  @override
  String get billPending => 'አልተከፈለም';

  @override
  String billInvoiceSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count መቀመጫዎች',
      one: '1 መቀመጫ',
    );
    return '$_temp0';
  }

  @override
  String billErrSeats(int limit) {
    return 'ዕቅድዎ $limit መቀመጫዎች አሉት፣ ሁሉም ተይዘዋል። አስተዳዳሪ በ“ዕቅድ እና ክፍያ” መቀመጫ መጨመር ይችላል።';
  }

  @override
  String billErrBoards(int limit, String boards) {
    return 'ነጻ ዕቅዱ $limit $boards ይዟል። አስተዳዳሪ በ“ዕቅድ እና ክፍያ” ማሳደግ ይችላል።';
  }

  @override
  String get billErrTrialUsed => 'ነጻ ሙከራው አስቀድሞ ጥቅም ላይ ውሏል።';

  @override
  String get billErrSeatsFixed => 'ማደስ ያለዎትን መቀመጫ ያቆያል። መቀመጫ ለብቻው ይጨምሩ።';

  @override
  String get billErrSeatsTooFew => 'ይህ መቀመጫ ከሚጠቀሙት ሰዎች ቁጥር ያነሰ ነው።';

  @override
  String get billErrInvoiceExpired => 'ይህ ደረሰኝ ከእንግዲህ አይሰራም። እንደገና ይጀምሩ።';
}
