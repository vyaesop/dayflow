// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Dayflow';

  @override
  String get commonCancel => '取消';

  @override
  String get commonSave => '保存';

  @override
  String get commonSaved => '已保存';

  @override
  String get commonDelete => '删除';

  @override
  String get commonConfirm => '确认';

  @override
  String get commonDone => '完成';

  @override
  String get commonAdd => '添加';

  @override
  String get commonCreate => '创建';

  @override
  String get commonRename => '重命名';

  @override
  String get commonDuplicate => '复制';

  @override
  String get commonArchive => '归档';

  @override
  String get commonRestore => '恢复';

  @override
  String get commonClose => '关闭';

  @override
  String get commonTryAgain => '重试';

  @override
  String get commonNext => '下一步';

  @override
  String get commonBack => '返回';

  @override
  String get commonEdit => '编辑';

  @override
  String get commonSearch => '搜索';

  @override
  String get commonOk => '确定';

  @override
  String get commonRemove => '移除';

  @override
  String get commonCopy => '复制';

  @override
  String get commonApply => '应用';

  @override
  String get commonClear => '清除';

  @override
  String get commonSelectAll => '全选';

  @override
  String get commonMore => '更多';

  @override
  String get commonOpen => '打开';

  @override
  String get commonSend => '发送';

  @override
  String get commonSkip => '跳过';

  @override
  String get commonContinue => '继续';

  @override
  String get commonShowMore => '显示更多';

  @override
  String get commonNone => '无';

  @override
  String get commonUntitled => '无标题';

  @override
  String get commonSomeone => '某人';

  @override
  String get commonSomethingWentWrong => '出了点问题，请重试。';

  @override
  String get navHome => '主页';

  @override
  String get navMyWork => '我的工作';

  @override
  String get navNotifications => '通知';

  @override
  String get navMore => '更多';

  @override
  String get navSearch => '搜索';

  @override
  String navUpdateFeed(String update, String updates, String updateCap) {
    return '$update反馈';
  }

  @override
  String get navFavorites => '收藏';

  @override
  String navWorkspaces(String workspacesCap) {
    return '$workspacesCap';
  }

  @override
  String get navSettings => '设置';

  @override
  String get languageTitle => '语言';

  @override
  String get languageSystem => '设备语言';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageChinese => '中文';

  @override
  String get languageSaved => '语言已更新';

  @override
  String get timeJustNow => '刚刚';

  @override
  String timeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟前',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时前',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天前',
    );
    return '$_temp0';
  }

  @override
  String timeMinutesShort(int count) {
    return '$count分钟';
  }

  @override
  String timeHoursShort(int count) {
    return '$count小时';
  }

  @override
  String timeDaysShort(int count) {
    return '$count天';
  }

  @override
  String get timeYesterday => '昨天';

  @override
  String get timeToday => '今天';

  @override
  String get timeTomorrow => '明天';

  @override
  String get authAccountPickerTitle => '选择要登录的账户';

  @override
  String authAccountPickerSubtitle(String email) {
    return '我们找到了多个关联到以下邮箱的账户：\n$email';
  }

  @override
  String authAccountLastUsed(String time) {
    return '上次使用：$time';
  }

  @override
  String get authCreateAccountTitle => '开始创建您的账户';

  @override
  String authCreateAccountSubtitle(String email) {
    return '输入您的姓名和密码，为以下邮箱创建账户：\n$email';
  }

  @override
  String get authFullNameLabel => '您的全名';

  @override
  String get authCreatePasswordLabel => '创建密码（至少 8 个字符）';

  @override
  String get authEmailSignupTitle => '创建新账户';

  @override
  String get authEmailLoginTitle => '登录您的账户';

  @override
  String get authHelp => '帮助';

  @override
  String get authContinueWithTelegram => '使用 Telegram 继续';

  @override
  String get authTelegramEmailTitle => '即将完成';

  @override
  String get authTelegramEmailBlurb =>
      'Telegram 不会提供您的邮箱地址。只需输入一次，我们会发送验证码进行确认；之后仅用 Telegram 即可登录。';

  @override
  String get authTelegramOpened => '请在浏览器中完成 Telegram 登录，之后会自动返回此处。';

  @override
  String get authOr => '或';

  @override
  String get authEmailLabel => '电子邮件地址';

  @override
  String get authEmailHint => '输入您的工作邮箱地址';

  @override
  String get authCreateAccountButton => '创建账户';

  @override
  String get authContinueWithEmail => '使用邮箱继续';

  @override
  String get authOtpTitle => '我们已向您发送了一封邮件';

  @override
  String authOtpSubtitle(String email) {
    return '请输入我们发送到以下邮箱的验证码：\n$email';
  }

  @override
  String authOtpDevCode(String code) {
    return '开发验证码：$code';
  }

  @override
  String authOtpResendIn(int seconds) {
    return '没有收到邮件？重新发送（$seconds 秒）';
  }

  @override
  String get authOtpResend => '重新发送验证码';

  @override
  String get authPasswordTitle => '输入您的密码';

  @override
  String authLoggingInAs(String email) {
    return '正在登录：\n$email';
  }

  @override
  String get authPasswordLabel => '密码';

  @override
  String get authLogIn => '登录';

  @override
  String get authEmailCodeInstead => '改为通过邮件发送一次性验证码';

  @override
  String get onboardingDoneTitle => '完成！';

  @override
  String onboardingDoneSubtitle(String workspace, String workspaceCap) {
    return '您的$workspace已准备就绪。\n让工作顺畅运转起来吧。';
  }

  @override
  String get onboardingStartExploring => '开始探索';

  @override
  String get onboardingNotificationsTitle => '允许通知，以便在有人提及您时及时知晓';

  @override
  String get onboardingNotificationsSubtitle => '您可以随时暂停或关闭通知';

  @override
  String onboardingHereFor(String slot) {
    return '我来这里是为了$slot';
  }

  @override
  String onboardingWantToManage(String slot) {
    return '我想管理$slot';
  }

  @override
  String onboardingMainlyWorkOn(String slot) {
    return '并且我主要从事$slot';
  }

  @override
  String get onboardingUseForWork => '工作';

  @override
  String get onboardingUseForPersonal => '个人';

  @override
  String get onboardingUseForSchool => '学校';

  @override
  String get onboardingManageMoreWorkflows => '更多工作流程';

  @override
  String get onboardingManageConstruction => '建筑施工';

  @override
  String get onboardingManageOperations => '运营';

  @override
  String get onboardingManageProductManagement => '产品管理';

  @override
  String get onboardingManageHrRecruiting => '人力资源与招聘';

  @override
  String get onboardingWorkTaskManagement => '任务管理';

  @override
  String get onboardingWorkBusinessOperations => '业务运营';

  @override
  String get onboardingWorkClientProjects => '客户项目';

  @override
  String get onboardingWorkContentCalendar => '内容日历';

  @override
  String get onboardingWorkEventManagement => '活动管理';

  @override
  String get onboardingWorkDigitalAssetManagement => '数字资产管理';

  @override
  String get onboardingWorkRequestsAndApprovals => '请求与审批';

  @override
  String get onboardingWorkResourceManagement => '资源管理';

  @override
  String get onboardingWorkPortfolioManagement => '项目组合管理';

  @override
  String get onboardingWorkGoalsAndStrategy => '目标与战略';

  @override
  String get onboardingTermsNotice => '注册即表示您同意《使用条款》和《隐私政策》';

  @override
  String get onboardingCreateAccount => '创建您的账户';

  @override
  String get welcomeTagline => '随时随地完成工作';

  @override
  String get welcomeCreateAccount => '创建新账户';

  @override
  String get inviteJoining => '正在加入团队…';

  @override
  String get inviteFailedTitle => '无法使用此邀请';

  @override
  String get inviteGoHome => '前往主页';

  @override
  String get inviteJoinedTeam => '您已加入团队！';

  @override
  String inviteWelcomeTo(String account) {
    return '欢迎加入 $account！';
  }

  @override
  String inviteAllSet(String boards, String boardsCap) {
    return '一切就绪，团队的$boards正等着您。';
  }

  @override
  String get inviteTakeMeThere => '带我前往';

  @override
  String get supportTitle => '帮助与支持';

  @override
  String get supportFaqHeader => '常见问题';

  @override
  String get supportFaqInviteQuestion => '如何邀请我的团队？';

  @override
  String get supportFaqInviteAnswer =>
      '打开“更多”→“成员与邀请”，然后输入对方的邮箱。对方会通过邮件收到邀请链接；在安装了 Dayflow 的手机上打开该链接，即可直接加入您的账户。';

  @override
  String supportFaqBoardTypesQuestion(String board, String boardCap) {
    return '各类$board有什么区别？';
  }

  @override
  String supportFaqBoardTypesAnswer(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return '主$boards对账户中的所有人可见。私人$boards和可共享$boards仅对其$board成员和账户管理员可见。';
  }

  @override
  String get supportFaqNotificationsQuestion => '我的通知来自哪里？';

  @override
  String supportFaqNotificationsAnswer(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return '当有人 @提及您、回复您的$update或将您分配到某个$item时，您会收到通知。可以在“设置”→“通知”中关闭这些通知的邮件推送。';
  }

  @override
  String get supportFaqMyWorkQuestion => '“我的工作”如何划分分组？';

  @override
  String supportFaqMyWorkAnswer(
    String item,
    String itemCap,
    String boards,
    String boardsCap,
  ) {
    return '“我的工作”会汇总您可见的所有$boards中通过“人员”栏分配给您的每个$item，并按$item日期分组：已逾期、今天、本周、稍后或没有日期。';
  }

  @override
  String get supportFaqOfflineQuestion => '我可以离线使用 Dayflow 吗？';

  @override
  String supportFaqOfflineAnswer(String boards, String boardsCap) {
    return 'Dayflow 需要网络连接才能加载和保存工作。如果实时更新连接中断，$boards会每半分钟自动刷新一次，直到连接恢复。';
  }

  @override
  String supportFaqExportQuestion(String board, String boardCap) {
    return '如何导出$board？';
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
    return '打开$board，点按 ⋮ 菜单，然后选择“导出为 CSV”。文件包含所有$group、$item和栏。';
  }

  @override
  String get supportStillStuck => '仍有疑问？';

  @override
  String get supportContactUs => '联系我们';

  @override
  String get supportContactHint => '告诉我们发生了什么或您需要什么';

  @override
  String get supportMessageSent => '谢谢，您的消息已发送';

  @override
  String get supportContactSubtitle => '报告问题或提出疑问，团队会收到您的消息。';

  @override
  String moreAccountRole(String account, String role) {
    return '$account · $role';
  }

  @override
  String moreUpdateFeed(String update, String updateCap) {
    return '$update动态';
  }

  @override
  String moreNewBoard(String board) {
    return '新建$board';
  }

  @override
  String get moreMembers => '成员与邀请';

  @override
  String get moreArchive => '归档与回收站';

  @override
  String get moreAcceptInvite => '接受邀请';

  @override
  String get moreAcceptInviteBody => '粘贴您收到的邀请链接。';

  @override
  String get moreJoin => '加入';

  @override
  String moreJoinedAs(String account, String role) {
    return '您已以$role身份加入 $account';
  }

  @override
  String get widgetShowPassword => '显示密码';

  @override
  String get widgetHidePassword => '隐藏密码';

  @override
  String get settingsYourName => '您的姓名';

  @override
  String get settingsPhotoUpdated => '头像已更新';

  @override
  String get settingsChangePhoto => '更换头像';

  @override
  String get settingsChangePassword => '更改密码';

  @override
  String get settingsCurrentPassword => '当前密码';

  @override
  String get settingsNewPassword => '新密码（至少 8 个字符）';

  @override
  String get settingsChangePasswordNote => '更改密码后，您的其他会话将被注销。';

  @override
  String get settingsChange => '更改';

  @override
  String get settingsPasswordChanged => '密码已更改';

  @override
  String get settingsSendFeedback => '发送反馈';

  @override
  String get settingsFeedbackHint => '您有什么想法？';

  @override
  String get settingsFeedbackSent => '您的请求已发送';

  @override
  String settingsDeleteAccountTitle(String name) {
    return '删除 $name？';
  }

  @override
  String settingsDeleteAccountBody(int days, String boards, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days 天',
    );
    return '此账户中的所有内容（$boards、$items、文件和成员）将在 $_temp0后被永久删除。在此之前，任何管理员都可以在此页面取消。';
  }

  @override
  String get settingsKeepAccount => '保留账户';

  @override
  String get settingsScheduleDeletion => '安排删除';

  @override
  String settingsDeletionScheduled(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '已安排删除，可在接下来的 $days 天内随时取消',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeletionCancelled => '已取消删除，账户将保留';

  @override
  String get settingsSetStatus => '设置您的状态';

  @override
  String get settingsStatusNone => '无状态';

  @override
  String get settingsStatusWorkingFromHome => '居家办公';

  @override
  String get settingsStatusOutSick => '病假';

  @override
  String get settingsStatusOnBreak => '休息中';

  @override
  String get settingsStatusOutOfOffice => '不在办公室';

  @override
  String get settingsStatusWorkingOutside => '外出办公';

  @override
  String get settingsStatusFamilyTime => '家庭时间';

  @override
  String get settingsStatusDoNotDisturb => '请勿打扰';

  @override
  String get settingsRoleAdmin => '管理员';

  @override
  String get settingsRoleMember => '成员';

  @override
  String get settingsRoleViewer => '查看者';

  @override
  String get settingsRoleGuest => '访客';

  @override
  String get settingsProfile => '个人资料';

  @override
  String get settingsName => '姓名';

  @override
  String get settingsStatus => '状态';

  @override
  String get settingsEmail => '电子邮件';

  @override
  String get settingsPassword => '密码';

  @override
  String get settingsNotificationsSection => '通知';

  @override
  String get settingsPushNotifications => '推送通知';

  @override
  String get settingsPushNotificationsSubtitle => '提及、分配和回复';

  @override
  String get settingsEmailNotifications => '邮件通知';

  @override
  String get settingsEmailNotificationsSubtitle => '您不在时发送摘要';

  @override
  String get settingsPreferences => '偏好设置';

  @override
  String get settingsSupport => '支持';

  @override
  String get settingsAccount => '账户';

  @override
  String get settingsYourRole => '您的角色';

  @override
  String get settingsMembers => '成员';

  @override
  String get settingsManage => '管理';

  @override
  String get settingsSwitchAccount => '切换账户';

  @override
  String settingsSwitchedTo(String name) {
    return '已切换到 $name';
  }

  @override
  String get settingsDangerZone => '危险区域';

  @override
  String get settingsDeleteThisAccount => '删除此账户';

  @override
  String settingsGracePeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days 天宽限期',
    );
    return '$_temp0';
  }

  @override
  String settingsDeletionDate(String date) {
    return '此账户将于 $date 被永久删除。';
  }

  @override
  String get settingsCancelDeletion => '取消删除';

  @override
  String get settingsLogOut => '退出登录';

  @override
  String get boardViewTypeTable => '表格';

  @override
  String get boardViewTypeList => '列表';

  @override
  String get boardViewTypeKanban => '看板';

  @override
  String get boardViewTypeCalendar => '日历';

  @override
  String get boardViewTypeDashboard => '仪表板';

  @override
  String get boardTableViewTooltip => '表格视图';

  @override
  String get boardBackToTable => '返回表格';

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
      other: '$count 个$items',
    );
    return '$view · $_temp0';
  }

  @override
  String boardViewOnlyToast(String board, String boardCap) {
    return '您只能查看此$board';
  }

  @override
  String get boardFieldName => '名称';

  @override
  String get boardViewsTitle => '视图';

  @override
  String get boardNewView => '新视图';

  @override
  String boardNoSavedViews(String item, String itemCap) {
    return '还没有已保存的视图。表格会显示所有$item。';
  }

  @override
  String get boardViewOptions => '视图选项';

  @override
  String get boardViewSetDefault => '设为默认';

  @override
  String boardViewKeepOne(String board, String boardCap) {
    return '$board至少保留一个视图';
  }

  @override
  String get boardRenameView => '重命名视图';

  @override
  String boardDeleteViewTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String boardDeleteViewBody(String items, String itemsCap) {
    return '其筛选、排序和栏设置将丢失。$items不受影响。';
  }

  @override
  String get boardCreateView => '创建视图';

  @override
  String get boardDuplicateModeStructure => '仅结构';

  @override
  String boardDuplicateModeStructureBlurb(
    String groups,
    String groupsCap,
    String items,
    String itemsCap,
  ) {
    return '栏、$groups和视图——不含$items';
  }

  @override
  String boardDuplicateModeItems(String items, String itemsCap) {
    return '结构和$items';
  }

  @override
  String boardDuplicateModeItemsBlurb(
    String item,
    String itemCap,
    String subitem,
    String subitemCap,
  ) {
    return '以上全部内容，外加所有$item和$subitem';
  }

  @override
  String boardDuplicateModeItemsAndUpdates(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return '结构、$items和$updates';
  }

  @override
  String boardDuplicateModeItemsAndUpdatesBlurb(String item, String itemCap) {
    return '同时复制每个$item的对话';
  }

  @override
  String boardDuplicatedAs(String name) {
    return '已复制为“$name”';
  }

  @override
  String boardDuplicateCopyName(String name) {
    return '$name（副本）';
  }

  @override
  String boardDuplicateTitle(String board, String boardCap) {
    return '复制$board';
  }

  @override
  String get boardDuplicateWhatToCopy => '复制内容';

  @override
  String get boardSavedAsTemplate => '已另存为模板';

  @override
  String get boardSaveAsTemplateTitle => '另存为模板';

  @override
  String boardSaveAsTemplateSubtitle(String board, String boardCap) {
    return '您账户中的任何人都可以用它创建$board';
  }

  @override
  String get boardTemplateNameLabel => '模板名称';

  @override
  String get boardTemplateDescriptionLabel => '描述（可选）';

  @override
  String boardTemplateIncludeItems(String items, String itemsCap) {
    return '包含$items';
  }

  @override
  String boardTemplateNoItems(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return '此$board还没有$items';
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
      other: '将 $count 个$items复制为示例行（不含$subitems和$updates）',
    );
    return '$_temp0';
  }

  @override
  String get boardSaveTemplateButton => '保存模板';

  @override
  String boardMovedTo(String board) {
    return '已移至 $board';
  }

  @override
  String boardMoveToAnotherBoard(String board, String boardCap) {
    return '移至另一个$board';
  }

  @override
  String boardQuotedName(String name) {
    return '“$name”';
  }

  @override
  String boardSearchBoards(String boards, String boardsCap) {
    return '搜索$boards';
  }

  @override
  String boardMoveNoOtherBoard(
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return '没有其他$board可以移动此$item。';
  }

  @override
  String boardMoveNoBoardsMatch(String query, String boards, String boardsCap) {
    return '没有与“$query”匹配的$boards。';
  }

  @override
  String boardMoveToTitle(String board) {
    return '移至 $board';
  }

  @override
  String boardMoveGroup(String group, String groupCap) {
    return '$group';
  }

  @override
  String boardMoveTargetNoGroups(
    String board,
    String boardCap,
    String groups,
    String groupsCap,
  ) {
    return '该$board还没有$groups。';
  }

  @override
  String get boardMoveWhatMoves => '移动内容';

  @override
  String boardMoveNoValues(String item, String itemCap) {
    return '只会移动$item名称；它没有可带过去的栏值。';
  }

  @override
  String boardMoveColumnLost(String column) {
    return '$column 将会丢失';
  }

  @override
  String boardMoveNoMatchingColumn(String type, String board) {
    return '$board 上没有匹配的$type栏';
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
      other: '$count 个$subitems会一起移动，并对应到目标$board的$subitem栏。',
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
    return '$updates、文件和活动会随$item一起移动。';
  }

  @override
  String get boardMove => '移动';

  @override
  String get boardColumnTypeStatus => '状态';

  @override
  String get boardColumnTypePeople => '人员';

  @override
  String get boardColumnTypeDate => '日期';

  @override
  String get boardColumnTypeTimeline => '时间线';

  @override
  String get boardColumnTypeText => '文本';

  @override
  String get boardColumnTypeLongText => '长文本';

  @override
  String get boardColumnTypeNumber => '数字';

  @override
  String get boardColumnTypeCheckbox => '复选框';

  @override
  String get boardColumnTypeDropdown => '下拉列表';

  @override
  String get boardColumnTypeTags => '标签';

  @override
  String get boardColumnTypeLink => '链接';

  @override
  String get boardColumnTypeEmail => '电子邮件';

  @override
  String get boardColumnTypePhone => '电话';

  @override
  String get boardColumnTypeLocation => '位置';

  @override
  String get boardColumnTypeFiles => '文件';

  @override
  String get boardColumnTypeRating => '评分';

  @override
  String get boardColumnTypeVote => '投票';

  @override
  String boardColumnTypeItemId(String item, String itemCap) {
    return '$item ID';
  }

  @override
  String get boardColumnTypeCreationLog => '创建日志';

  @override
  String get boardColumnTypeLastUpdated => '最后更新';

  @override
  String get boardColumnTypeAutoNumber => '自动编号';

  @override
  String get boardKanbanLanesBy => '泳道依据';

  @override
  String get boardKanbanFilteredByView => '已按视图筛选';

  @override
  String boardKanbanNoValueLane(String column) {
    return '无$column';
  }

  @override
  String get boardKanbanDropHere => '拖放到此处';

  @override
  String get boardKanbanEmptyLane => '空';

  @override
  String get boardKanbanNoStatusTitle => '没有状态栏';

  @override
  String get boardKanbanNoStatusBody => '看板泳道来自状态栏或下拉栏。\n请在表格视图中添加一个后再使用。';

  @override
  String get boardCalendarDatesFrom => '日期来源';

  @override
  String boardCalendarSelectDay(String items, String itemsCap) {
    return '选择一天以查看其$items';
  }

  @override
  String boardCalendarNothingDue(String date) {
    return '$date没有到期项目';
  }

  @override
  String get boardCalendarPreviousMonth => '上个月';

  @override
  String get boardCalendarNextMonth => '下个月';

  @override
  String get boardCalendarNoDateTitle => '没有日期栏';

  @override
  String boardCalendarNoDateBody(String items, String itemsCap) {
    return '日历会按日期栏放置$items。\n请在表格视图中添加一个后再使用。';
  }

  @override
  String get boardDashboardEmptyTitle => '还没有可绘制图表的内容';

  @override
  String boardDashboardEmptyBody(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return '向$board添加$items，此仪表板就会自动填充。';
  }

  @override
  String boardDashboardItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get boardDashboardDone => '已完成';

  @override
  String boardDashboardDoneOf(int done, int total) {
    return '$done / $total';
  }

  @override
  String get boardDashboardOverdue => '已逾期';

  @override
  String get boardDashboardStatus => '状态';

  @override
  String boardDashboardItemsPerGroup(
    String items,
    String itemsCap,
    String group,
    String groupCap,
  ) {
    return '每个$group的$items';
  }

  @override
  String get boardDashboardNumbers => '数字';

  @override
  String boardDashboardSum(String value) {
    return 'Σ $value';
  }

  @override
  String boardDashboardAverage(String value) {
    return '平均 $value';
  }

  @override
  String get boardDashboardComingUp => '即将到来';

  @override
  String boardDashboardNothingScheduled(String items, String itemsCap) {
    return '没有已安排的内容——有日期的$items会显示在这里。';
  }

  @override
  String get boardTypeMain => '主要';

  @override
  String get boardTypeMainDescription => '对您账户中的所有人可见';

  @override
  String get boardTypePrivate => '私人';

  @override
  String get boardTypePrivateDescription => '只有您邀请的人才能看到';

  @override
  String get boardTypeShareable => '可共享';

  @override
  String boardTypeShareableDescription(String board, String boardCap) {
    return '仅限受邀者——访客可以加入的$board类型';
  }

  @override
  String boardDeleteTemplateTitle(String name) {
    return '删除模板“$name”？';
  }

  @override
  String boardDeleteTemplateBody(String boards, String boardsCap) {
    return '已用它创建的$boards不受影响。';
  }

  @override
  String get boardTemplateDeleted => '模板已删除';

  @override
  String boardNewBoardTitle(String board) {
    return '新$board';
  }

  @override
  String boardNameLabel(String board, String boardCap) {
    return '$board名称';
  }

  @override
  String get boardNameHint => '例如：活动追踪';

  @override
  String boardWorkspaceLabel(String workspaceCap) {
    return '$workspaceCap';
  }

  @override
  String get boardPrivacy => '隐私';

  @override
  String get boardStartFromTemplate => '从模板开始';

  @override
  String get boardYourTemplates => '您的模板';

  @override
  String boardYourTemplatesSubtitle(String boards, String boardsCap) {
    return '从此账户中的$boards保存';
  }

  @override
  String boardCreateBoard(String board) {
    return '创建$board';
  }

  @override
  String boardTemplateColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个栏',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateGroupCount(int count, String group, String groups) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$groups',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$items',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateBy(String name) {
    return '由 $name 创建';
  }

  @override
  String get boardTemplateCustom => '自定义';

  @override
  String get boardTemplateOptions => '模板选项';

  @override
  String get boardDeleteTemplate => '删除模板';

  @override
  String get boardBatchSetStatus => '设置状态';

  @override
  String get boardBatchAssign => '分配';

  @override
  String get boardPeoplePickerTitle => '人员';

  @override
  String get boardPeoplePickerMe => '我';

  @override
  String get boardPeoplePickerMeSubtitle => '正在查看此视图的人';

  @override
  String boardPeoplePickerEmpty(String board, String boardCap) {
    return '还没有人被添加到此$board。';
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
      other: '$count 个$subitems',
    );
    return '$_temp0 · $done 个已完成';
  }

  @override
  String boardAddSubitem(String subitem) {
    return '添加$subitem';
  }

  @override
  String boardSubitemOptions(String subitem, String subitemCap) {
    return '$subitem选项';
  }

  @override
  String get boardRoleOwner => '所有者';

  @override
  String boardRoleOwnerDescription(String board, String boardCap) {
    return '管理成员、设置和$board类型';
  }

  @override
  String get boardRoleMember => '成员';

  @override
  String boardRoleMemberDescription(String board, String boardCap) {
    return '可编辑$board上的所有内容';
  }

  @override
  String get boardRoleViewer => '查看者';

  @override
  String boardRoleViewerDescription(String board, String boardCap) {
    return '在此$board上只读';
  }

  @override
  String get boardRolePillOwner => '所有者';

  @override
  String get boardRolePillMember => '成员';

  @override
  String get boardRolePillViewer => '查看者';

  @override
  String boardMembersEveryoneAdded(String board, String boardCap) {
    return '账户中的所有人都已在此$board上';
  }

  @override
  String boardMembersAddToBoard(String board, String boardCap) {
    return '添加到$board';
  }

  @override
  String boardMembersCannotOwn(String boards, String boardsCap) {
    return '账户查看者和访客不能拥有$boards';
  }

  @override
  String boardMembersLeave(String board, String boardCap) {
    return '离开$board';
  }

  @override
  String boardMembersRemove(String board, String boardCap) {
    return '从$board中移除';
  }

  @override
  String boardMembersYouLeft(String board, String boardCap) {
    return '您已离开此$board';
  }

  @override
  String boardMembersTitle(String board, String boardCap) {
    return '$board成员';
  }

  @override
  String get boardMembersAddSomeone => '添加成员';

  @override
  String boardMembersManageHint(String board, String boardCap) {
    return '只有$board所有者和账户管理员可以更改此列表。';
  }

  @override
  String boardMembersYou(String name) {
    return '$name（您）';
  }

  @override
  String boardDiscussionTitle(String board, String boardCap) {
    return '$board讨论';
  }

  @override
  String boardDiscussionEmptyTitle(String board, String boardCap) {
    return '开始讨论此$board';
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
    return '这里的$updates针对整个$board，\n而非单个$item。';
  }

  @override
  String boardDiscussionHint(String board, String boardCap) {
    return '在$board上发言…（@姓名 可提及）';
  }

  @override
  String get boardDiscussionReplyHint => '撰写回复…';

  @override
  String get boardQuickFilters => '快速筛选';

  @override
  String get boardFilterPerson => '人员';

  @override
  String get cellEmailTooLong => '电子邮件地址过长';

  @override
  String get cellEmailInvalid => '请输入有效的电子邮件地址';

  @override
  String get cellPhoneInvalid => '请输入有效的电话号码';

  @override
  String cellReadOnly(String column) {
    return '$column会自动设置';
  }

  @override
  String cellSelectDate(String column) {
    return '选择$column';
  }

  @override
  String get cellEnterNumber => '请输入数字';

  @override
  String get cellLinkInvalid => '请输入完整的 http(s) 网址';

  @override
  String get cellLocationHint => '地址或地点';

  @override
  String get cellAddOptionsFirst => '请先为此栏添加选项';

  @override
  String get cellSignInToVote => '登录后即可投票';

  @override
  String cellOpenItemForFiles(String item, String itemCap) {
    return '打开$item以管理其文件';
  }

  @override
  String cellNotEditable(String column) {
    return '$column暂时无法编辑';
  }

  @override
  String cellNoBoardMembers(String board, String boardCap) {
    return '此$board还没有添加任何人。';
  }

  @override
  String get cellAddTime => '添加时间';

  @override
  String cellTimeValue(String time) {
    return '时间：$time';
  }

  @override
  String get cellOptional => '可选';

  @override
  String get cellRemoveTime => '移除时间';

  @override
  String cellLongTextTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return '请不要超过 $maxString 个字符';
  }

  @override
  String get cellLongTextHint => '写点什么…';

  @override
  String get cellCountryCodeInvalid => '请使用 2 个字母的代码（例如 CN）';

  @override
  String get cellCountry => '国家/地区';

  @override
  String get cellPhone => '电话';

  @override
  String cellRatingOf(int value, int max) {
    return '$value/$max';
  }

  @override
  String get cellRatingHint => '点按星星进行评分';

  @override
  String cellRatingCurrent(int value, int max) {
    return '$value/$max — 再次点按可清除';
  }

  @override
  String get cellTimelineSelectStart => '选择开始日期';

  @override
  String get cellTimelineSelectEnd => '选择结束日期';

  @override
  String get cellTimelinePickStart => '请选择开始日期';

  @override
  String get cellTimelineEndBeforeStart => '结束日期不能早于开始日期';

  @override
  String get cellPickDate => '选择日期';

  @override
  String get cellTimelineStart => '开始';

  @override
  String get cellTimelineEnd => '结束';

  @override
  String get cellNoFiles => '还没有文件。';

  @override
  String get cellAddFile => '添加文件';

  @override
  String cellFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
    );
    return '$_temp0';
  }

  @override
  String get cellChecked => '已完成';

  @override
  String get cellStatusNone => '无状态';

  @override
  String get cellColorBlue => '蓝色';

  @override
  String get cellColorPurple => '紫色';

  @override
  String get cellColorGreen => '绿色';

  @override
  String get cellColorPink => '粉色';

  @override
  String get cellColorAmber => '琥珀色';

  @override
  String get cellColorRed => '红色';

  @override
  String get cellColorTeal => '青色';

  @override
  String get cellColorIndigo => '靛蓝色';

  @override
  String get cellColorGrey => '灰色';

  @override
  String cellColorPick(String color) {
    return '颜色：$color';
  }

  @override
  String get colTypeStatus => '状态';

  @override
  String get colTypePeople => '人员';

  @override
  String get colTypeDate => '日期';

  @override
  String get colTypeTimeline => '时间线';

  @override
  String get colTypeText => '文本';

  @override
  String get colTypeLongText => '长文本';

  @override
  String get colTypeNumber => '数字';

  @override
  String get colTypeCheckbox => '复选框';

  @override
  String get colTypeDropdown => '下拉菜单';

  @override
  String get colTypeTags => '标签';

  @override
  String get colTypeLink => '链接';

  @override
  String get colTypeEmail => '电子邮件';

  @override
  String get colTypePhone => '电话';

  @override
  String get colTypeLocation => '位置';

  @override
  String get colTypeFiles => '文件';

  @override
  String get colTypeRating => '评分';

  @override
  String get colTypeVote => '投票';

  @override
  String colTypeItemId(String item, String itemCap) {
    return '$item ID';
  }

  @override
  String get colTypeCreationLog => '创建记录';

  @override
  String get colTypeLastUpdated => '最后更新';

  @override
  String get colTypeAutoNumber => '自动编号';

  @override
  String colTypeSectionBoardInfo(String board, String boardCap) {
    return '$board信息';
  }

  @override
  String get colTypeReadOnlyHint => '只读，自动填写';

  @override
  String get colTypePickerTitle => '添加栏';

  @override
  String colTypePickerTitleSubitem(String subitem, String subitemCap) {
    return '添加$subitem栏';
  }

  @override
  String get colTypeColumnName => '栏名称';

  @override
  String get columnsSheetTitle => '栏';

  @override
  String get columnsSheetAddColumn => '添加栏';

  @override
  String columnsSheetAddSubitemColumn(String subitem, String subitemCap) {
    return '添加$subitem栏';
  }

  @override
  String columnsSheetItemColumns(String item, String itemCap) {
    return '$item栏';
  }

  @override
  String columnsSheetSubitemColumns(String subitem, String subitemCap) {
    return '$subitem栏';
  }

  @override
  String columnsSheetHintEditable(String board, String boardCap) {
    return '拖动可重新排列$board。眼睛图标只会更改此视图。';
  }

  @override
  String get columnsSheetHintReadOnly => '眼睛图标只会更改此视图。';

  @override
  String columnsSheetEmptySubitems(String subitem, String subitemCap) {
    return '还没有$subitem栏——添加第一个$subitem后就会出现。';
  }

  @override
  String get columnsSheetEmpty => '还没有栏。';

  @override
  String get columnsSheetShowInView => '在此视图中显示';

  @override
  String get columnsSheetHideInView => '在此视图中隐藏';

  @override
  String get columnsSheetRenameColumn => '重命名栏';

  @override
  String get columnsSheetSettings => '设置';

  @override
  String columnsSheetDeleteTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String columnsSheetDeleteBodyItems(
    String item,
    String itemCap,
    String board,
    String boardCap,
  ) {
    return '此栏的值将从此$board上的所有$item中移除。';
  }

  @override
  String columnsSheetDeleteBodySubitems(
    String subitem,
    String subitemCap,
    String board,
    String boardCap,
  ) {
    return '此栏的值将从此$board上的所有$subitem中移除。';
  }

  @override
  String get colSettingsNewLabel => '新标签';

  @override
  String get colSettingsNewOption => '新选项';

  @override
  String get colSettingsNameHint => '名称';

  @override
  String colSettingsDescriptionTooLong(int max) {
    return '描述不能超过 $max 个字符';
  }

  @override
  String colSettingsUnitTooLong(int max) {
    return '单位不能超过 $max 个字符';
  }

  @override
  String get colSettingsKeepOne => '请至少保留一个条目';

  @override
  String colSettingsTitle(String column) {
    return '$column设置';
  }

  @override
  String get colSettingsSection => '设置';

  @override
  String get colSettingsDescription => '描述';

  @override
  String get colSettingsDescriptionHint => '此栏中填写什么内容？';

  @override
  String get colSettingsLabels => '标签';

  @override
  String get colSettingsOptions => '选项';

  @override
  String colSettingsDoneHint(String items, String itemsCap) {
    return '带有“完成”标签的$items将计为已完成。';
  }

  @override
  String get colSettingsAddLabel => '添加标签';

  @override
  String get colSettingsAddOption => '添加选项';

  @override
  String get colSettingsUnit => '单位';

  @override
  String get colSettingsPrefix => '前缀';

  @override
  String get colSettingsSuffix => '后缀';

  @override
  String get colSettingsDecimals => '小数位数';

  @override
  String get colSettingsAuto => '自动';

  @override
  String get colSettingsSummary => '汇总';

  @override
  String get colSettingsSummarySum => '总和';

  @override
  String get colSettingsSummaryAvg => '平均值';

  @override
  String get colSettingsSummaryMin => '最小值';

  @override
  String get colSettingsSummaryMax => '最大值';

  @override
  String get colSettingsSummaryCount => '计数';

  @override
  String get colSettingsMaxStars => '最多星数';

  @override
  String get colSettingsShowFooterSummary => '在底部显示汇总';

  @override
  String colSettingsFooterHintStatus(String group, String groupCap) {
    return '每个$group下的标签分布';
  }

  @override
  String get colSettingsFooterHintCheckbox => '已勾选数/总数，例如 3/8';

  @override
  String get colSettingsFooterHintPeople => '不同负责人的数量';

  @override
  String get colSettingsFooterHintDate => '从最早到最晚的日期';

  @override
  String get colSettingsFooterHintTimeline => '从最早开始到最晚结束';

  @override
  String get colSettingsCountsAsDone => '计为完成';

  @override
  String get ruleFieldName => '名称';

  @override
  String ruleFieldGroup(String group, String groupCap) {
    return '$group';
  }

  @override
  String get ruleFieldDeleted => '已删除的栏';

  @override
  String get ruleClearAll => '全部清除';

  @override
  String get filterOpContains => '包含';

  @override
  String get filterOpNotContains => '不包含';

  @override
  String get filterOpIs => '是';

  @override
  String get filterOpIsNot => '不是';

  @override
  String get filterOpIsAnyOf => '是其中之一';

  @override
  String get filterOpIsNoneOf => '不是其中任何一个';

  @override
  String get filterOpIsEmpty => '为空';

  @override
  String get filterOpIsNotEmpty => '不为空';

  @override
  String get filterOpIsBefore => '早于';

  @override
  String get filterOpIsAfter => '晚于';

  @override
  String get filterOpIsBetween => '介于';

  @override
  String get filterOpIsChecked => '已勾选';

  @override
  String get filterOpIsNotChecked => '未勾选';

  @override
  String get datePresetToday => '今天';

  @override
  String get datePresetYesterday => '昨天';

  @override
  String get datePresetTomorrow => '明天';

  @override
  String get datePresetThisWeek => '本周';

  @override
  String get datePresetLastWeek => '上周';

  @override
  String get datePresetNextWeek => '下周';

  @override
  String get datePresetThisMonth => '本月';

  @override
  String get datePresetLastMonth => '上个月';

  @override
  String get datePresetNextMonth => '下个月';

  @override
  String get datePresetPast => '过去';

  @override
  String get datePresetFuture => '未来';

  @override
  String get filterSheetValuePlaceholder => '值';

  @override
  String get filterSheetMe => '我';

  @override
  String get filterSheetTitle => '筛选';

  @override
  String filterSheetMatchLabel(String items, String itemsCap) {
    return '显示符合以下条件的$items';
  }

  @override
  String get filterSheetMatchAll => '全部';

  @override
  String get filterSheetMatchAny => '任一';

  @override
  String get filterSheetEmpty => '还没有筛选条件。添加一个以缩小此视图显示的范围。';

  @override
  String get filterSheetWhere => '条件';

  @override
  String get filterSheetAnd => '且';

  @override
  String get filterSheetOr => '或';

  @override
  String get filterSheetAddFilter => '添加筛选';

  @override
  String get filterSheetAddAnother => '再添加一个筛选';

  @override
  String get filterSheetField => '字段';

  @override
  String get filterSheetCondition => '条件';

  @override
  String get filterSheetValue => '值';

  @override
  String filterSheetGroups(String groups, String groupsCap) {
    return '$groups';
  }

  @override
  String get filterSheetNothingToChoose => '暂时没有可选择的内容。';

  @override
  String get filterSheetDate => '日期';

  @override
  String get filterSheetPickSpecificDay => '选择具体日期';

  @override
  String get filterSheetBetween => '介于';

  @override
  String get filterSheetFrom => '从';

  @override
  String get filterSheetTo => '到';

  @override
  String get filterSheetEndBeforeStart => '结束日期不能早于开始日期。';

  @override
  String get sortSheetFieldCreated => '创建时间';

  @override
  String get sortSheetFieldUpdated => '更新时间';

  @override
  String get sortSheetSortBy => '排序依据';

  @override
  String get sortSheetTitle => '排序';

  @override
  String sortSheetTieHint(String items, String itemsCap) {
    return '$items先按第一条规则排序，相同时再按下一条规则排序。';
  }

  @override
  String sortSheetEmpty(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return '$items按$board顺序排列。添加规则即可排序。';
  }

  @override
  String get sortSheetDesc => '降序';

  @override
  String get sortSheetAsc => '升序';

  @override
  String get sortSheetAddSort => '添加排序';

  @override
  String get sortSheetAddAnother => '再添加一个';

  @override
  String get condColorsColor => '颜色';

  @override
  String get condColorsTitle => '条件颜色';

  @override
  String condColorsHint(String item, String itemCap) {
    return '以第一条匹配的规则为准。行规则会为整个$item着色。';
  }

  @override
  String get condColorsEmpty => '还没有颜色规则。突出显示符合条件的单元格或行。';

  @override
  String get condColorsIf => '如果';

  @override
  String get condColorsCell => '单元格';

  @override
  String get condColorsRow => '行';

  @override
  String get condColorsAddRule => '添加规则';

  @override
  String get condColorsAddAnother => '再添加一条规则';

  @override
  String get summaryFooterAvg => '平均';

  @override
  String get summaryFooterMin => '最小';

  @override
  String get summaryFooterMax => '最大';

  @override
  String summaryFooterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return '$_temp0';
  }

  @override
  String summaryFooterStatusCount(String label, int count) {
    return '$label：$count';
  }

  @override
  String summaryFooterNoStatus(int count) {
    return '无状态：$count';
  }

  @override
  String summaryFooterDone(int done, int total) {
    return '$done/$total 已完成';
  }

  @override
  String get shellCreate => '新建';

  @override
  String shellNewBoard(String board) {
    return '新建$board';
  }

  @override
  String get shellNewBoardSubtitle => '从头开始或使用模板';

  @override
  String shellSearchSubtitle(String boards, String items) {
    return '按名称查找$boards或$items';
  }

  @override
  String get shellSearchHint => '在任何地方搜索';

  @override
  String get shellProfileTooltip => '个人资料和设置';

  @override
  String get shellSidebarCollapse => '收起侧边栏';

  @override
  String get shellSidebarExpand => '展开侧边栏';

  @override
  String shellNoBoards(String boards) {
    return '还没有$boards';
  }

  @override
  String get shellNavigation => '主导航';

  @override
  String get shortcutsTitle => '键盘快捷键';

  @override
  String get shortcutsSectionGeneral => '通用';

  @override
  String shortcutsSectionTable(String board, String boardCap) {
    return '$board表格';
  }

  @override
  String get shortcutsSearch => '搜索';

  @override
  String get shortcutsClose => '关闭面板或对话框';

  @override
  String get shortcutsHelp => '显示键盘快捷键';

  @override
  String get shortcutsMoveCell => '在单元格之间移动';

  @override
  String get shortcutsEditCell => '编辑当前单元格';

  @override
  String shortcutsOpenItem(String item, String itemCap) {
    return '打开当前$item';
  }

  @override
  String shortcutsAddBelow(String item, String itemCap) {
    return '在下方添加$item';
  }

  @override
  String get appMisconfiguredTitle => '此版本配置有误';

  @override
  String get appMisconfiguredBody =>
      '编译时未提供 API 地址。请使用以下参数重新编译：\n--dart-define=API_BASE_URL=https://…';

  @override
  String boardScreenTitleFallback(String board, String boardCap) {
    return '$board';
  }

  @override
  String get boardScreenCancelSelection => '取消选择';

  @override
  String boardScreenSelectedCount(int count) {
    return '已选择 $count 项';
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
      other: '$count 个$items',
    );
    return '$context · $_temp0';
  }

  @override
  String get boardScreenAddFavorite => '添加到收藏';

  @override
  String get boardScreenRemoveFavorite => '从收藏中移除';

  @override
  String get boardScreenViews => '视图';

  @override
  String boardScreenOptions(String board, String boardCap) {
    return '$board选项';
  }

  @override
  String boardScreenLiveSyncOffline(int seconds) {
    return '实时同步不可用 — 每 $seconds 秒刷新一次';
  }

  @override
  String get boardScreenQuickFind => '快速查找';

  @override
  String get boardScreenClearQuickFind => '清除搜索';

  @override
  String get boardScreenQuickFilters => '快速筛选';

  @override
  String get boardScreenFilters => '筛选';

  @override
  String get boardScreenSorted => '已排序';

  @override
  String get boardScreenViewSaved => '视图已保存';

  @override
  String get boardScreenUnsaved => '未保存的更改';

  @override
  String get boardScreenSaveToView => '保存到视图';

  @override
  String get boardScreenDiscard => '放弃';

  @override
  String boardScreenArchiveItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '归档 $count 个$items？',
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
    return '它们将从$board中消失，可以从“已归档的$items”中恢复。';
  }

  @override
  String boardScreenDeleteItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '删除 $count 个$items？',
    );
    return '$_temp0';
  }

  @override
  String get boardScreenTrashBody => '它们将移至回收站，30 天后永久删除。';

  @override
  String boardScreenItemsUpdated(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已更新 $count 个$items',
    );
    return '$_temp0';
  }

  @override
  String boardMenuAddGroup(String group) {
    return '添加$group';
  }

  @override
  String get boardMenuAddColumn => '添加栏';

  @override
  String get boardMenuColumns => '栏';

  @override
  String get boardMenuSort => '排序';

  @override
  String get boardMenuConditionalColors => '条件颜色';

  @override
  String boardMenuSelectItems(String items, String itemsCap) {
    return '选择$items';
  }

  @override
  String boardMenuMembers(String board, String boardCap) {
    return '$board成员';
  }

  @override
  String boardMenuDiscussion(String board, String boardCap) {
    return '$board讨论';
  }

  @override
  String get boardMenuActivity => '活动日志';

  @override
  String boardMenuArchived(String items, String itemsCap) {
    return '已归档的$items';
  }

  @override
  String boardMenuRename(String board, String boardCap) {
    return '重命名$board';
  }

  @override
  String boardMenuChangeType(String board, String boardCap) {
    return '更改$board类型';
  }

  @override
  String boardMenuDuplicate(String board, String boardCap) {
    return '复制$board';
  }

  @override
  String get boardMenuSaveTemplate => '另存为模板';

  @override
  String boardMenuInfo(String board, String boardCap) {
    return '$board信息';
  }

  @override
  String get boardMenuExport => '导出为 CSV';

  @override
  String boardMenuArchive(String board, String boardCap) {
    return '归档$board';
  }

  @override
  String boardMenuDelete(String board, String boardCap) {
    return '删除$board';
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
      other: '$count 个$groups',
    );
    return '$_temp0';
  }

  @override
  String boardScreenItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$items',
    );
    return '$_temp0';
  }

  @override
  String boardScreenColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个栏',
    );
    return '$_temp0';
  }

  @override
  String boardScreenSubitemColumnCount(int count, String subitem) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$subitem栏',
    );
    return '$_temp0';
  }

  @override
  String boardScreenViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个视图',
    );
    return '$_temp0';
  }

  @override
  String boardScreenCsvCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'CSV 已复制到剪贴板（$count 行）',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveNamed(String name) {
    return '归档“$name”？';
  }

  @override
  String boardScreenDeleteNamed(String name) {
    return '删除“$name”？';
  }

  @override
  String boardScreenArchiveBoardBody(String board, String boardCap) {
    return '该$board将从列表中消失。其数据会被保留，可随时恢复。';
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
      other: '该$board及其 $count 个$items将移至回收站，30 天后永久删除。',
      zero: '该$board将移至回收站，30 天后永久删除。',
    );
    return '$_temp0';
  }

  @override
  String boardScreenBoardType(String board, String boardCap) {
    return '$board类型';
  }

  @override
  String boardScreenNowMain(String board, String boardCap) {
    return '该$board现在对账户中的所有人可见';
  }

  @override
  String boardScreenNowPrivate(String board, String boardCap) {
    return '该$board现在为私有 — 仅限成员';
  }

  @override
  String boardScreenNowShareable(String board, String boardCap) {
    return '该$board现在可共享 — 仅限成员';
  }

  @override
  String boardScreenNewGroup(String group) {
    return '新建$group';
  }

  @override
  String boardScreenGroupName(String group, String groupCap) {
    return '$group名称';
  }

  @override
  String get boardScreenWhichStatus => '哪个状态栏？';

  @override
  String boardScreenExpandGroup(String group, String groupCap) {
    return '展开$group';
  }

  @override
  String boardScreenCollapseGroup(String group, String groupCap) {
    return '收起$group';
  }

  @override
  String boardScreenRenameGroup(String group, String groupCap) {
    return '重命名$group';
  }

  @override
  String boardScreenGroupOptions(String group, String groupCap) {
    return '$group选项';
  }

  @override
  String get boardScreenChangeColor => '更改颜色';

  @override
  String boardScreenDeleteGroup(String group, String groupCap) {
    return '删除$group';
  }

  @override
  String boardScreenDeleteGroupEmpty(String group, String groupCap) {
    return '该$group将被移除。';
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
      other: '这将删除该$group及其 $count 个$items。',
    );
    return '$_temp0';
  }

  @override
  String boardScreenGroupFiltered(int visible, int total) {
    return '$visible/$total';
  }

  @override
  String boardScreenGroupColor(String group, String groupCap) {
    return '$group颜色';
  }

  @override
  String boardScreenUpdatesCount(int count, String update, String updates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条$updates',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNewSubitem(String subitem, String subitemCap) {
    return '新建$subitem';
  }

  @override
  String boardScreenSubitemName(String subitem, String subitemCap) {
    return '$subitem名称';
  }

  @override
  String boardScreenNewItem(String item) {
    return '新建$item';
  }

  @override
  String boardScreenOpenItem(String item, String itemCap) {
    return '打开$item';
  }

  @override
  String boardScreenItemOptions(String item, String itemCap) {
    return '$item选项';
  }

  @override
  String boardScreenRenameItem(String item, String itemCap) {
    return '重命名$item';
  }

  @override
  String boardScreenRenameSubitem(String subitem, String subitemCap) {
    return '重命名$subitem';
  }

  @override
  String boardScreenAddSubitem(String subitem, String subitemCap) {
    return '添加$subitem';
  }

  @override
  String boardScreenMoveToGroup(String group, String groupCap) {
    return '移至$group';
  }

  @override
  String boardScreenMoveToBoard(String board, String boardCap) {
    return '移至$board';
  }

  @override
  String boardScreenArchiveSubtitle(String board, String boardCap) {
    return '从$board中隐藏，可随时恢复';
  }

  @override
  String boardScreenDeleteItemBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '它将移至回收站，30 天后永久删除。其 $count 个$subitems也会一并删除。',
      zero: '它将移至回收站，30 天后永久删除。',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNoOtherGroup(String group, String groupCap) {
    return '没有可移至的其他$group';
  }

  @override
  String get boardScreenMoveTo => '移至';

  @override
  String boardScreenAddItem(String item) {
    return '添加$item';
  }

  @override
  String boardScreenItemName(String item, String itemCap) {
    return '$item名称';
  }

  @override
  String gridItemColumn(String item, String itemCap) {
    return '$item';
  }

  @override
  String gridResizeColumn(String column) {
    return '调整“$column”宽度';
  }

  @override
  String gridSelectRow(String name) {
    return '选择 $name';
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
      other: '$rows 个$items',
    );
    return '$board表格，$_temp0';
  }

  @override
  String itemUpdateTimeEdited(String time) {
    return '$time · 已编辑';
  }

  @override
  String get itemUpdateBookmark => '收藏';

  @override
  String get itemUpdateRemoveBookmark => '取消收藏';

  @override
  String itemUpdateActions(String update, String updateCap) {
    return '$update操作';
  }

  @override
  String itemUpdateEditTitle(String update, String updateCap) {
    return '编辑$update';
  }

  @override
  String itemUpdateEditHint(String update, String updateCap) {
    return '编辑您的$update…';
  }

  @override
  String itemUpdateDeleteTitle(String update, String updateCap) {
    return '删除此$update？';
  }

  @override
  String itemUpdateDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '其 $count 条回复也将被删除。',
      zero: '此操作无法撤消。',
    );
    return '$_temp0';
  }

  @override
  String get itemUpdateLinkCopied => '链接已复制';

  @override
  String get itemUpdateReact => '回应';

  @override
  String get itemUpdateAddReaction => '添加回应';

  @override
  String get itemUpdateReply => '回复';

  @override
  String itemComposerReplyingTo(String name) {
    return '正在回复 $name';
  }

  @override
  String get itemComposerCancelReply => '取消回复';

  @override
  String get itemComposerAttach => '附加文件';

  @override
  String get itemComposerBold => '粗体';

  @override
  String get itemComposerItalic => '斜体';

  @override
  String get itemComposerStrikethrough => '删除线';

  @override
  String get itemComposerCode => '代码';

  @override
  String get itemComposerLink => '链接';

  @override
  String get itemComposerBulletList => '项目符号列表';

  @override
  String get itemComposerNumberedList => '编号列表';

  @override
  String itemComposerMentionEveryone(String board, String boardCap) {
    return '此$board上的所有人';
  }

  @override
  String itemComposerMentionEveryoneHint(String board, String boardCap) {
    return '通知此$board的每位成员';
  }

  @override
  String get homeSwitchAccount => '切换账户';

  @override
  String get homeGoodMorning => '早上好，';

  @override
  String get homeGoodAfternoon => '下午好，';

  @override
  String get homeGoodEvening => '晚上好，';

  @override
  String get homeYourAccounts => '您的账户';

  @override
  String get homeSetupTitle => '完成设置';

  @override
  String get homeSetupSubtitle => '只需几步，充分发挥 Dayflow 的作用';

  @override
  String homeSetupCreateFirstBoard(String board) {
    return '创建您的第一个$board';
  }

  @override
  String get homeSetupCreateFirstBoardHint => '每个出色的项目都始于一个计划';

  @override
  String get homeSetupGetStartedBasics => '从基础开始';

  @override
  String get homeSetupGetStartedBasicsHint => '了解如何创建工作流程';

  @override
  String get homeSetupUnlockFullExperience => '解锁完整体验';

  @override
  String get homeSetupUnlockFullExperienceHint => '在电脑上试用 Dayflow';

  @override
  String homeFavoritesEmptyTitle(String boards) {
    return '为最常用的$boards加星标';
  }

  @override
  String get homeFavoritesEmptyBody => '它们会显示在这里，方便快速访问';

  @override
  String get homeRecentlyVisited => '最近访问';

  @override
  String get homeAddToFavorites => '添加到收藏';

  @override
  String get homeRemoveFromFavorites => '从收藏中移除';

  @override
  String myWorkHideDone(String items, String itemsCap) {
    return '隐藏已完成$items';
  }

  @override
  String myWorkShowingDone(String items, String itemsCap) {
    return '正在显示已完成$items';
  }

  @override
  String myWorkBoards(String boards, String boardsCap) {
    return '$boards';
  }

  @override
  String myWorkBoardsFiltered(String boards, String boardsCap) {
    return '$boards（已筛选）';
  }

  @override
  String get myWorkOverdue => '逾期';

  @override
  String get myWorkToday => '今天';

  @override
  String get myWorkThisWeek => '本周';

  @override
  String get myWorkLater => '稍后';

  @override
  String get myWorkNoDate => '没有日期';

  @override
  String get myWorkDone => '已完成';

  @override
  String myWorkVisibleBoards(String boards, String boardsCap) {
    return '可见$boards';
  }

  @override
  String myWorkEmptyFilteredTitle(String boards, String boardsCap) {
    return '可见$boards上没有任何内容';
  }

  @override
  String myWorkEmptyFilteredBody(String boards, String boardsCap) {
    return '调整$boards筛选以查看更多内容。';
  }

  @override
  String myWorkEmptyTitle(String items, String itemsCap) {
    return '做得很好！\n这里没有您的任何$items。';
  }

  @override
  String myWorkEmptyBody(
    String items,
    String itemsCap,
    String boards,
    String boardsCap,
  ) {
    return '对于要显示于“我的工作”的$items，\n您需要相关$boards的“人员”栏。';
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
      other: '您已完成 $count 个$items。\n对于要显示于此处的$items，\n您需要相关$boards的“人员”栏。',
    );
    return '$_temp0';
  }

  @override
  String notificationsAssigned(String actor, String item) {
    return '$actor 将您分配到“$item”';
  }

  @override
  String notificationsMentioned(String actor, String item) {
    return '$actor 在“$item”中提及了您';
  }

  @override
  String notificationsReplied(String actor, String update, String updateCap) {
    return '$actor 回复了您的$update';
  }

  @override
  String notificationsNewUpdate(String item, String update, String updateCap) {
    return '“$item”有新$update';
  }

  @override
  String notificationsBoardInvite(String actor, String board) {
    return '$actor 邀请您加入“$board”';
  }

  @override
  String notificationsAccountInvite(String actor) {
    return '$actor 邀请您加入其账户';
  }

  @override
  String get notificationsFilterAll => '全部';

  @override
  String get notificationsFilterUnread => '未读';

  @override
  String get notificationsFilterMentioned => '提及我的';

  @override
  String get notificationsFilterAssigned => '分配给我的';

  @override
  String get notificationsSearchHint => '搜索通知';

  @override
  String get notificationsStopSearching => '停止搜索';

  @override
  String get notificationsMarkAllRead => '全部标为已读';

  @override
  String get notificationsEmptyFilteredTitle => '没有匹配的内容';

  @override
  String get notificationsEmptyTitle => '准备好接收通知吧！';

  @override
  String get notificationsEmptyFilteredBody => '请尝试其他筛选条件或搜索词。';

  @override
  String get notificationsEmptyBody => '每当发生重要事情时，\n您都会在这里收到通知。';

  @override
  String searchHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '搜索$boards和$items';
  }

  @override
  String get searchMinChars => '请至少输入两个字符';

  @override
  String searchNoMatches(String query) {
    return '没有与“$query”匹配的结果';
  }

  @override
  String searchBoards(String boards, String boardsCap) {
    return '$boards';
  }

  @override
  String searchItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String feedTitle(String update, String updateCap) {
    return '$update动态';
  }

  @override
  String feedTitleWithCount(int count, String update, String updateCap) {
    return '$update动态 ($count)';
  }

  @override
  String get feedShowEverything => '显示全部';

  @override
  String get feedBookmarksOnly => '仅显示收藏';

  @override
  String feedFilterByBoard(String board, String boardCap) {
    return '按$board筛选';
  }

  @override
  String get feedNoBookmarks => '暂无收藏';

  @override
  String feedNoUpdates(String updates, String updatesCap) {
    return '暂无$updates';
  }

  @override
  String feedNoBookmarksBody(String update, String updateCap) {
    return '收藏$update后，稍后即可在此处找到。';
  }

  @override
  String feedNoUpdatesBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
  ) {
    return '所有$board的$updates都会显示在这里。';
  }

  @override
  String feedAllBoards(String boards, String boardsCap) {
    return '所有$boards';
  }

  @override
  String get membersTitle => '成员';

  @override
  String get membersInvite => '邀请';

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 名成员',
    );
    return '$_temp0';
  }

  @override
  String membersActiveDeactivated(int active, int deactivated) {
    return '$active 名活跃 · $deactivated 名已停用';
  }

  @override
  String get membersPendingInvitations => '待处理的邀请';

  @override
  String get membersInviteTeammates => '邀请团队成员';

  @override
  String membersInvitationSent(String email) {
    return '已向 $email 发送邀请';
  }

  @override
  String get membersInviteTitle => '邀请团队成员';

  @override
  String get membersEmailLabel => '电子邮件地址';

  @override
  String get membersSendInvitation => '发送邀请';

  @override
  String get membersChangeRole => '更改角色';

  @override
  String get membersYouSuffix => '（您）';

  @override
  String get membersDeactivatedBadge => '已停用';

  @override
  String get membersOptions => '成员选项';

  @override
  String get membersReactivate => '重新激活';

  @override
  String get membersDeactivate => '停用';

  @override
  String get membersRemoveFromAccount => '从账户中移除';

  @override
  String membersRoleChanged(String name, String role) {
    return '$name 现在是$role';
  }

  @override
  String membersDeactivateTitle(String name) {
    return '停用 $name？';
  }

  @override
  String membersDeactivateBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return '在重新激活之前，此人将无法登录此账户。其$items和$updates将保留。';
  }

  @override
  String membersDeactivated(String name) {
    return '已停用 $name';
  }

  @override
  String membersReactivated(String name) {
    return '已重新激活 $name';
  }

  @override
  String membersRemoveTitle(String name) {
    return '移除 $name？';
  }

  @override
  String membersRemoveBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return '此人将失去对此账户的访问权限。其$items和$updates将保留。';
  }

  @override
  String membersRemoved(String name) {
    return '已移除 $name';
  }

  @override
  String membersInvitedAs(String role) {
    return '以$role身份邀请 · 待处理';
  }

  @override
  String get membersCopyInviteLink => '复制邀请链接';

  @override
  String get membersInviteLinkCopied => '邀请链接已复制';

  @override
  String get membersRevoke => '撤销';

  @override
  String get membersRoleAdmin => '管理员';

  @override
  String get membersRoleMember => '成员';

  @override
  String get membersRoleViewer => '查看者';

  @override
  String get membersRoleGuest => '访客';

  @override
  String get membersRoleAdminBlurb => '完全访问权限，可管理成员';

  @override
  String membersRoleMemberBlurb(String boards, String boardsCap) {
    return '可创建和编辑$boards';
  }

  @override
  String get membersRoleViewerBlurb => '只读访问权限';

  @override
  String membersRoleGuestBlurb(String boards, String boardsCap) {
    return '只能查看已添加其为成员的可共享$boards';
  }

  @override
  String get archiveTitle => '归档和回收站';

  @override
  String get archiveTabArchive => '归档';

  @override
  String get archiveTabTrash => '回收站';

  @override
  String archiveDeleteTitle(String name) {
    return '永久删除“$name”？';
  }

  @override
  String get archiveDeleteBody => '此操作无法撤消。';

  @override
  String get archiveDeletePermanently => '永久删除';

  @override
  String archiveRestored(String name) {
    return '已恢复“$name”';
  }

  @override
  String archiveDeleted(String name) {
    return '已永久删除“$name”';
  }

  @override
  String archiveBoards(String boards, String boardsCap) {
    return '$boards';
  }

  @override
  String archiveItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get archiveStampArchived => '已归档';

  @override
  String get archiveStampDeleted => '已删除';

  @override
  String get archiveStampArchivedJustNow => '刚刚归档';

  @override
  String get archiveStampDeletedJustNow => '刚刚删除';

  @override
  String archiveStampArchivedAgo(String time) {
    return '$time前归档';
  }

  @override
  String archiveStampDeletedAgo(String time) {
    return '$time前删除';
  }

  @override
  String get archiveStampArchivedYesterday => '昨天归档';

  @override
  String get archiveStampDeletedYesterday => '昨天删除';

  @override
  String archiveStampArchivedOn(String date) {
    return '于$date归档';
  }

  @override
  String archiveStampDeletedOn(String date) {
    return '于$date删除';
  }

  @override
  String get archivePurgedSoon => '即将清除';

  @override
  String archivePurgedIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天后清除',
    );
    return '$_temp0';
  }

  @override
  String archivePrivateBoard(String board, String boardCap) {
    return '私人$board';
  }

  @override
  String archiveShareableBoard(String board, String boardCap) {
    return '可共享$board';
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
      other: '$count 个$items',
    );
    return '$workspace · $_temp0';
  }

  @override
  String archiveInParent(String name) {
    return '在 $name 中';
  }

  @override
  String get archiveTrashEmptyTitle => '回收站为空';

  @override
  String get archiveEmptyTitle => '归档中没有任何内容';

  @override
  String archiveTrashEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '已删除的$boards和$items会在此保留 30 天，\n之后将被永久清除。';
  }

  @override
  String archiveEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '已归档的$boards和$items会显示在这里，\n可随时恢复。';
  }

  @override
  String get activityTitle => '活动';

  @override
  String get activityGroupAll => '全部';

  @override
  String activityGroupItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get activityGroupValues => '值';

  @override
  String get activityGroupStructure => '结构';

  @override
  String activityGroupBoard(String board, String boardCap) {
    return '$board';
  }

  @override
  String get activityPerson => '人员';

  @override
  String get activityFilterByPerson => '按人员筛选';

  @override
  String get activityAnyone => '任何人';

  @override
  String get activityUndoTitle => '撤消此更改？';

  @override
  String activityUndoBody(String change) {
    return '这将还原“$change”。撤消操作也会被记录。';
  }

  @override
  String get activityUndo => '撤消';

  @override
  String get activityChangeUndone => '已撤消更改';

  @override
  String get activityUndoneTag => '已撤消';

  @override
  String get activityLoading => '正在加载…';

  @override
  String get activityLoadMore => '加载更多';

  @override
  String get activityBeginningOfLog => '已到日志开头';

  @override
  String get activityEmptyFilteredTitle => '没有符合此筛选条件的内容';

  @override
  String get activityEmptyTitle => '暂无活动';

  @override
  String get activityEmptyFilteredBody => '请尝试其他分组或人员。';

  @override
  String activityEmptyBody(String board, String boardCap) {
    return '此$board上的每项更改都会记录在这里，\n最近的更改可以撤消。';
  }

  @override
  String get activityLoadOlder => '加载更早的活动';

  @override
  String get activityValueYes => '是';

  @override
  String get activityValueNo => '否';

  @override
  String get activityValueChecked => '已勾选';

  @override
  String get activityValueUnchecked => '未勾选';

  @override
  String activityValueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个值',
    );
    return '$_temp0';
  }

  @override
  String activityValuePeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return '$_temp0';
  }

  @override
  String activityValueTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个标签',
    );
    return '$_temp0';
  }

  @override
  String activityValueFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件',
    );
    return '$_temp0';
  }

  @override
  String activityItemCreated(String actor, String item, String itemCap) {
    return '$actor 创建了此$item';
  }

  @override
  String activitySubitemAdded(String actor, String subitem, String subitemCap) {
    return '$actor 添加了一个$subitem';
  }

  @override
  String activityItemRenamedTo(String actor, String name) {
    return '$actor 将其重命名为“$name”';
  }

  @override
  String activityItemMoved(String actor, String group, String groupCap) {
    return '$actor 将其移至另一个$group';
  }

  @override
  String activityItemMovedToBoard(String actor, String board, String boardCap) {
    return '$actor 将其移至另一个$board';
  }

  @override
  String activityItemDuplicated(String actor, String item, String itemCap) {
    return '$actor 复制了一个$item';
  }

  @override
  String activityItemArchived(String actor) {
    return '$actor 将其归档';
  }

  @override
  String activityItemTrashed(String actor) {
    return '$actor 将其删除';
  }

  @override
  String activityItemRestored(String actor) {
    return '$actor 将其恢复';
  }

  @override
  String activityColumnValueChanged(String actor, String column) {
    return '$actor 更改了$column';
  }

  @override
  String activityValueChanged(String actor) {
    return '$actor 更改了一个栏值';
  }

  @override
  String activityBoardCreated(String actor, String board, String boardCap) {
    return '$actor 创建了$board';
  }

  @override
  String activityBoardRenamed(
    String actor,
    String name,
    String board,
    String boardCap,
  ) {
    return '$actor 将$board重命名为“$name”';
  }

  @override
  String activityBoardArchived(String actor, String board, String boardCap) {
    return '$actor 归档了$board';
  }

  @override
  String activityBoardTrashed(String actor, String board, String boardCap) {
    return '$actor 删除了$board';
  }

  @override
  String activityBoardRestored(String actor, String board, String boardCap) {
    return '$actor 恢复了$board';
  }

  @override
  String activityGroupCreated(String actor, String group, String groupCap) {
    return '$actor 添加了一个$group';
  }

  @override
  String activityGroupRenamed(
    String actor,
    String name,
    String group,
    String groupCap,
  ) {
    return '$actor 将一个$group重命名为“$name”';
  }

  @override
  String activityGroupDeleted(String actor, String group, String groupCap) {
    return '$actor 删除了一个$group';
  }

  @override
  String activityColumnCreated(String actor, String name) {
    return '$actor 添加了栏“$name”';
  }

  @override
  String activityColumnRenamed(String actor, String name) {
    return '$actor 将一个栏重命名为“$name”';
  }

  @override
  String activityColumnMoved(String actor) {
    return '$actor 重新排列了栏';
  }

  @override
  String activityColumnDeleted(String actor, String name) {
    return '$actor 删除了栏“$name”';
  }

  @override
  String activityMemberAdded(String actor) {
    return '$actor 添加了一名成员';
  }

  @override
  String activityMemberRemoved(String actor) {
    return '$actor 移除了一名成员';
  }

  @override
  String activityUndone(String actor) {
    return '$actor 撤消了一项更改';
  }

  @override
  String activityOther(String actor, String event) {
    return '$actor $event';
  }

  @override
  String activityFeedItemCreated(String actor, String item) {
    return '$actor 创建了“$item”';
  }

  @override
  String activityFeedSubitemAdded(
    String actor,
    String item,
    String subitem,
    String subitemCap,
  ) {
    return '$actor 添加了$subitem“$item”';
  }

  @override
  String activityFeedItemRenamed(String actor, String from, String to) {
    return '$actor 将“$from”重命名为“$to”';
  }

  @override
  String activityFeedItemMoved(
    String actor,
    String item,
    String group,
    String groupCap,
  ) {
    return '$actor 将“$item”移至另一个$group';
  }

  @override
  String activityFeedItemArchived(String actor, String item) {
    return '$actor 归档了“$item”';
  }

  @override
  String activityFeedItemTrashed(String actor, String item) {
    return '$actor 删除了“$item”';
  }

  @override
  String activityFeedItemRestored(String actor, String item) {
    return '$actor 恢复了“$item”';
  }

  @override
  String activityFeedItemDuplicated(String actor, String name) {
    return '$actor 复制了“$name”';
  }

  @override
  String activityFeedColumnValueChanged(
    String actor,
    String column,
    String item,
  ) {
    return '$actor 更改了“$item”的$column';
  }

  @override
  String activityFeedValueChanged(String actor, String item) {
    return '$actor 更改了“$item”的一个值';
  }

  @override
  String itemRenameTitle(String item, String itemCap) {
    return '重命名$item';
  }

  @override
  String itemArchivedToast(String name) {
    return '已归档“$name”';
  }

  @override
  String itemTrashedToast(String name) {
    return '已将“$name”移至回收站';
  }

  @override
  String itemDeleteTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String itemDeleteBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '它及其 $count 个$subitems将被移至回收站，除非您将其恢复，否则将在 30 天后被永久删除。',
      zero: '它将被移至回收站，除非您将其恢复，否则将在 30 天后被永久删除。',
    );
    return '$_temp0';
  }

  @override
  String itemCreatedAgo(String time) {
    return '$time创建';
  }

  @override
  String itemTitleFallback(String item, String itemCap) {
    return '$item';
  }

  @override
  String itemOpenBoard(String board, String boardCap) {
    return '打开$board';
  }

  @override
  String get itemTabColumns => '栏';

  @override
  String itemTabUpdates(String updatesCap) {
    return '$updatesCap';
  }

  @override
  String itemTabUpdatesCount(int count, String updatesCap) {
    return '$updatesCap ($count)';
  }

  @override
  String get itemTabFiles => '文件';

  @override
  String itemTabSubitemsCount(int count, String subitemsCap) {
    return '$subitemsCap ($count)';
  }

  @override
  String itemInParent(String name) {
    return '在 $name 中';
  }

  @override
  String itemParentFallback(String item, String itemCap) {
    return '父$item';
  }

  @override
  String itemSetColumn(String column) {
    return '设置$column';
  }

  @override
  String get itemActivityUndone => '已撤消';

  @override
  String itemUpdatesEmptyTitle(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return '在此$item中撰写第一条$update';
  }

  @override
  String get itemUpdatesEmptyBody => '提及某人或上传文件，\n与您的团队共享';

  @override
  String itemWriteUpdateHint(String update, String updateCap) {
    return '撰写$update…（输入 @姓名 来提及）';
  }

  @override
  String get itemWriteReplyHint => '撰写回复…';

  @override
  String itemFilesEmptyTitle(String item, String itemCap) {
    return '此$item中没有文件';
  }

  @override
  String itemFilesEmptyBody(String item, String itemCap) {
    return '上传文件，\n将此$item的所有内容集中在一处。';
  }

  @override
  String get itemUploadFile => '上传文件';

  @override
  String get itemDeleteFile => '删除文件';

  @override
  String itemSubitemsEmptyTitle(String subitems, String subitemsCap) {
    return '暂无$subitems';
  }

  @override
  String itemSubitemsEmptyBody(String item, String itemCap) {
    return '将此$item拆分为更小的步骤，\n以便逐一跟踪。';
  }

  @override
  String itemSubitemsEmptyReadOnly(String item, String itemCap) {
    return '此$item尚未拆分为步骤。';
  }

  @override
  String itemSubitemActions(String subitem, String subitemCap) {
    return '$subitem操作';
  }

  @override
  String itemAddSubitem(String subitem, String subitemCap) {
    return '添加$subitem';
  }

  @override
  String get itemSetShort => '设置';

  @override
  String get termWorkspace => '工作区';

  @override
  String get termWorkspaces => '工作区';

  @override
  String get termBoard => '版面';

  @override
  String get termBoards => '版面';

  @override
  String get termGroup => '群组';

  @override
  String get termGroups => '群组';

  @override
  String get termItem => '项目';

  @override
  String get termItems => '项目';

  @override
  String get termSubitem => '子项目';

  @override
  String get termSubitems => '子项目';

  @override
  String get termUpdate => '更新';

  @override
  String get termUpdates => '更新';

  @override
  String get orgSettingsTitle => '组织设置';

  @override
  String get orgSettingsEntrySubtitle => '品牌、术语、区域和功能';

  @override
  String get orgReadOnly => '只有管理员可以更改这些设置。';

  @override
  String get orgBranding => '品牌';

  @override
  String get orgDisplayName => '显示名称';

  @override
  String get orgLogo => '标志';

  @override
  String get orgLogoUpload => '上传标志';

  @override
  String get orgLogoRemove => '移除标志';

  @override
  String get orgPrimaryColor => '主色';

  @override
  String get orgAccentColor => '强调色';

  @override
  String get orgColorHint => '#RRGGBB，留空使用默认值';

  @override
  String get orgColorInvalid => '请使用 #RRGGBB 颜色';

  @override
  String orgContrastLow(String ratio, String min) {
    return '与白色文字的对比度为 $ratio:1，需要 $min:1';
  }

  @override
  String orgContrastOk(String ratio) {
    return '与白色文字的对比度为 $ratio:1';
  }

  @override
  String get orgLoginMessage => '登录页面消息';

  @override
  String get orgTerminology => '术语';

  @override
  String get orgTerminologyHint => '为本组织的所有人重命名核心名词。留空则使用默认值。';

  @override
  String get orgTerminologyLanguage => '适用语言';

  @override
  String get orgSingular => '单数';

  @override
  String get orgPlural => '复数';

  @override
  String get orgLocale => '语言和区域';

  @override
  String get orgDefaultLanguage => '默认语言';

  @override
  String get orgTimezone => '时区';

  @override
  String get orgTimezoneHint => 'IANA 名称，例如 Africa/Addis_Ababa';

  @override
  String get orgCalendar => '日历';

  @override
  String get orgCalendarGregorian => '公历';

  @override
  String get orgCalendarEthiopian => '埃塞俄比亚历';

  @override
  String get orgCalendarBoth => '两者';

  @override
  String get orgWeekStart => '每周开始于';

  @override
  String get orgWeekMonday => '星期一';

  @override
  String get orgWeekSunday => '星期日';

  @override
  String get orgWeekSaturday => '星期六';

  @override
  String get orgDateFormat => '日期格式';

  @override
  String get orgNumberFormat => '数字格式';

  @override
  String get orgFormatLocale => '跟随语言';

  @override
  String get orgCurrency => '默认货币';

  @override
  String get orgCurrencyHint => 'ISO 4217 代码，例如 ETB';

  @override
  String get orgFeatures => '功能';

  @override
  String get orgFeaturesHint => '关闭的模块会在应用中隐藏，并被服务器拒绝。';

  @override
  String get orgFeatureAutomations => '自动化';

  @override
  String get orgFeatureAgile => '敏捷：冲刺和报告';

  @override
  String get orgFeatureTimeTracking => '时间跟踪';

  @override
  String get orgFeatureFormulas => '公式';

  @override
  String get orgFeaturePublicApi => '公共 API 和令牌';

  @override
  String get orgFeatureWebhooks => 'Webhook';

  @override
  String get orgFeatureImportExport => '导入和导出';

  @override
  String get orgFeatureSso => '单点登录';

  @override
  String get orgSave => '保存更改';

  @override
  String get orgSaved => '组织设置已保存';

  @override
  String get languageAmharic => 'አማርኛ（阿姆哈拉语）';

  @override
  String get settingsTimezone => '时区';

  @override
  String get settingsCalendarDisplay => '日历';

  @override
  String settingsFollowOrg(String value) {
    return '组织默认值（$value）';
  }

  @override
  String fileVersionBadge(int number) {
    return 'v$number';
  }

  @override
  String get fileVersionsTitle => '版本历史';

  @override
  String get fileVersionsOpen => '版本';

  @override
  String get fileVersionUpload => '上传新版本';

  @override
  String get fileVersionChangeNote => '变更说明';

  @override
  String get fileVersionChangeNoteHint => '此版本有哪些变更？';

  @override
  String get fileVersionCurrent => '当前';

  @override
  String get fileVersionRestore => '恢复';

  @override
  String fileVersionRestored(int number) {
    return '已将 v$number 恢复为当前版本';
  }

  @override
  String fileVersionRestoredFrom(int number) {
    return '从 v$number 恢复';
  }

  @override
  String get fileVersionDelete => '删除版本';

  @override
  String fileVersionDeleteConfirm(int number) {
    return '删除 v$number？此操作无法撤销。';
  }

  @override
  String get fileVersionDownload => '复制下载链接';

  @override
  String get fileVersionEditNote => '编辑说明';

  @override
  String fileVersionUploaded(int number) {
    return '已上传 v$number';
  }

  @override
  String fileVersionMeta(String name, String date, String size) {
    return '$name · $date · $size';
  }

  @override
  String get fileLockCheckOut => '签出';

  @override
  String get fileLockRelease => '释放';

  @override
  String get fileLockBreak => '解除锁定';

  @override
  String fileLockedBy(String name, String time) {
    return '$name 已签出，至 $time';
  }

  @override
  String fileLockedByYou(String time) {
    return '你已签出此文件，至 $time';
  }

  @override
  String fileLockHint(String board) {
    return '签出后，此$board上的其他人在你释放之前无法上传新版本。';
  }

  @override
  String activityFileVersionAdded(String actor, int number, String file) {
    return '$actor 上传了 $file 的 v$number';
  }

  @override
  String activityFileVersionRestored(
    String actor,
    int from,
    int number,
    String file,
  ) {
    return '$actor 将 $file 的 v$from 恢复为 v$number';
  }

  @override
  String get datePresetThisQuarter => '本季度';

  @override
  String get datePresetLastQuarter => '上季度';

  @override
  String get datePresetNextQuarter => '下季度';

  @override
  String get datePresetThisYear => '今年';

  @override
  String get datePresetLastYear => '去年';

  @override
  String get datePresetNextYear => '明年';

  @override
  String get datePresetThisEfy => '本财年 (EFY)';

  @override
  String get datePresetLastEfy => '上一财年 (EFY)';

  @override
  String get datePresetNextEfy => '下一财年 (EFY)';

  @override
  String get datePresetThisEfyQuarter => '本 EFY 季度';

  @override
  String get datePresetLastEfyQuarter => '上一 EFY 季度';

  @override
  String get datePresetNextEfyQuarter => '下一 EFY 季度';

  @override
  String get ecClockDay => '白天';

  @override
  String get ecClockNight => '夜间';

  @override
  String get ecPickerChooseMonth => '选择月份';

  @override
  String get ecPickerPreviousMonth => '上个月';

  @override
  String get ecPickerNextMonth => '下个月';

  @override
  String get ecPickerPreviousYear => '上一年';

  @override
  String get ecPickerNextYear => '下一年';

  @override
  String ecPickerGregorianHint(String date) {
    return '公历：$date';
  }

  @override
  String get packsTitle => '解决方案包';

  @override
  String get packsEntrySubtitle => '安装、升级和导出现成的配置';

  @override
  String get packsAdminOnly => '只有管理员可以管理解决方案包。';

  @override
  String get packsTabGallery => '图库';

  @override
  String get packsTabInstalled => '已安装';

  @override
  String get packsTabExport => '导出';

  @override
  String get packsTemplateBadge => '模板';

  @override
  String packsVersion(String version) {
    return '版本 $version';
  }

  @override
  String packsNounCount(int count, String one, String many) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$many',
    );
    return '$_temp0';
  }

  @override
  String packsColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个栏',
    );
    return '$_temp0';
  }

  @override
  String packsViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个视图',
    );
    return '$_temp0';
  }

  @override
  String packsAutomationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个自动化',
    );
    return '$_temp0';
  }

  @override
  String packsWorkflowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个工作流',
    );
    return '$_temp0';
  }

  @override
  String packsTeamCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个团队',
    );
    return '$_temp0';
  }

  @override
  String packsFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件夹',
    );
    return '$_temp0';
  }

  @override
  String get packsPreview => '预览';

  @override
  String get packsInstall => '安装';

  @override
  String packsUpgradeTo(String version) {
    return '升级到 $version';
  }

  @override
  String get packsImportFile => '从文件安装…';

  @override
  String get packsInvalidFile => '此文件不是解决方案包。';

  @override
  String packsPreviewTitle(String name) {
    return '安装 $name？';
  }

  @override
  String packsUpgradeTitle(String name, String from, String to) {
    return '将 $name 从 $from 升级到 $to？';
  }

  @override
  String get packsWillCreate => '将创建';

  @override
  String get packsNothingNew => '没有需要添加的新内容。';

  @override
  String packsMissingFeatures(String features) {
    return '此组织已关闭：$features。请先在组织设置中开启。';
  }

  @override
  String packsConflict(String noun, String name) {
    return '名为“$name”的$noun已存在。';
  }

  @override
  String get packsRenameOnConflict => '改用新名称创建';

  @override
  String packsRenamedTo(String name) {
    return '将创建为“$name”。';
  }

  @override
  String packsIncludeSampleItems(String items) {
    return '添加示例$items';
  }

  @override
  String packsSettingsChange(String sections) {
    return '更改组织设置：$sections';
  }

  @override
  String get packsUpgradeNote => '升级只会添加新内容。您所做的更改和所有数据都会保留。';

  @override
  String packsSkipped(String list) {
    return '自上次安装后已删除，不会重新创建：$list';
  }

  @override
  String get packsInstalling => '正在安装…';

  @override
  String packsInstalledToast(String name) {
    return '已安装 $name';
  }

  @override
  String get packsNoneInstalled => '尚未安装任何包。';

  @override
  String packsInstalledOn(String date) {
    return '安装于 $date';
  }

  @override
  String get packsUpToDate => '已是最新';

  @override
  String packsExportHint(String workspaces, String boards, String items) {
    return '选择要打包的$workspaces和$boards，供其他组织安装。不包括人员、文件以及$items之间的链接。';
  }

  @override
  String get packsExportName => '包名称';

  @override
  String get packsExportVersion => '版本';

  @override
  String packsExportIncludeItems(String items) {
    return '包含$items';
  }

  @override
  String get packsExportIncludeSettings => '包含术语、区域和功能设置';

  @override
  String get packsExportButton => '导出包';

  @override
  String get packsExportSaved => '包已保存';

  @override
  String get packsExportCopied => '包已复制到剪贴板';

  @override
  String packsExportNothing(String workspace, String board) {
    return '请至少选择一个$workspace或$board。';
  }

  @override
  String packsExportDone(String boards) {
    return '已导出 $boards';
  }

  @override
  String get packsRetry => '重试';

  @override
  String get colTypeApproval => '审批';

  @override
  String get boardColumnTypeApproval => '审批';

  @override
  String get colTypeCurrency => '货币';

  @override
  String get boardColumnTypeCurrency => '货币';

  @override
  String colSettingsFooterHintCurrency(String group, String groupCap) {
    return '每个$group按货币合计';
  }

  @override
  String get approvalStateNotStarted => '未开始';

  @override
  String get approvalStatePending => '待审批';

  @override
  String get approvalStateApproved => '已批准';

  @override
  String get approvalStateRejected => '已驳回';

  @override
  String get approvalStateWithdrawn => '已撤回';

  @override
  String approvalStepOf(int step, int count) {
    return '第 $step 步，共 $count 步';
  }

  @override
  String approvalChipPending(int step, int count, String name) {
    return '$step/$count · $name';
  }

  @override
  String get approvalSubmit => '提交审批';

  @override
  String approvalSubmitHint(String item) {
    return '提交此$item进行审批';
  }

  @override
  String get approvalResubmit => '重新提交';

  @override
  String get approvalApprove => '批准';

  @override
  String get approvalReject => '驳回';

  @override
  String get approvalWithdraw => '撤回';

  @override
  String get approvalReassign => '重新分配';

  @override
  String get approvalReassignTitle => '重新分配此步骤的审批人';

  @override
  String get approvalCommentHint => '备注（可选）';

  @override
  String get approvalCommentRequired => '驳回需填写备注';

  @override
  String get approvalRuleAny => '任一审批人';

  @override
  String get approvalRuleAll => '全部审批人';

  @override
  String approvalRound(int round) {
    return '第 $round 轮';
  }

  @override
  String approvalDecisionApproved(String name) {
    return '$name 已批准';
  }

  @override
  String approvalDecisionRejected(String name) {
    return '$name 已驳回';
  }

  @override
  String approvalWaitingFor(String names) {
    return '等待 $names';
  }

  @override
  String approvalSubmittedBy(String name) {
    return '由 $name 提交';
  }

  @override
  String approvalDue(String date) {
    return '截止 $date';
  }

  @override
  String get approvalOverdue => '已逾期';

  @override
  String get approvalHistory => '历史轮次';

  @override
  String get approvalNoSteps => '请先在列设置中添加审批步骤。';

  @override
  String get approvalLocked => '审批进行中，已锁定';

  @override
  String get approvalSettingsSteps => '步骤';

  @override
  String get approvalSettingsAddStep => '添加步骤';

  @override
  String get approvalSettingsStepName => '步骤名称';

  @override
  String get approvalSettingsApprovers => '审批人';

  @override
  String get approvalSettingsTeams => '团队';

  @override
  String approvalSettingsPeopleColumns(String item) {
    return '$item的人员列';
  }

  @override
  String approvalSettingsRoles(String board, String boardCap) {
    return '$board角色';
  }

  @override
  String approvalSettingsRoleOwners(String board, String boardCap) {
    return '$board所有者';
  }

  @override
  String approvalSettingsRoleMembers(String board, String boardCap) {
    return '$board成员';
  }

  @override
  String get approvalSettingsRule => '规则';

  @override
  String get approvalSettingsDueDays => '期限天数（可选）';

  @override
  String get approvalSettingsOnReject => '被驳回时';

  @override
  String get approvalSettingsOnRejectStop => '停止，直到重新提交';

  @override
  String get approvalSettingsOnRejectRestart => '返回第 1 步';

  @override
  String get approvalSettingsLockColumns => '审批中锁定的列';

  @override
  String get approvalSettingsRequireComment => '驳回时必须填写备注';

  @override
  String get approvalSettingsAllowSelf => '提交人可审批自己的申请';

  @override
  String get approvalSettingsNeedApprover => '每个步骤都需要名称和至少一个审批人';

  @override
  String get myWorkAwaitingApproval => '待我审批';

  @override
  String notificationsApprovalRequested(String actor, String item) {
    return '$actor 请你审批“$item”';
  }

  @override
  String notificationsApprovalReminder(String item) {
    return '你对“$item”的审批已逾期';
  }

  @override
  String notificationsApprovalApproved(String item) {
    return '“$item”已获批准';
  }

  @override
  String notificationsApprovalRejected(String actor, String item) {
    return '$actor 驳回了“$item”';
  }

  @override
  String activityApprovalSubmit(String actor, String column) {
    return '$actor 提交了$column审批';
  }

  @override
  String activityApprovalResubmit(String actor, String column) {
    return '$actor 重新提交了$column';
  }

  @override
  String activityApprovalApprove(String actor, String column) {
    return '$actor 批准了$column';
  }

  @override
  String activityApprovalReject(String actor, String column) {
    return '$actor 驳回了$column';
  }

  @override
  String activityApprovalWithdraw(String actor, String column) {
    return '$actor 撤回了$column';
  }

  @override
  String activityApprovalReassign(String actor, String column) {
    return '$actor 重新分配了$column的审批人';
  }

  @override
  String get currencyEnterAmount => '请输入金额，例如 1250.50';

  @override
  String get currencySettingsCode => '货币（ISO 4217）';

  @override
  String get currencySettingsCodeInvalid => '请使用三位字母代码，如 ETB';

  @override
  String get currencySettingsDisplay => '显示';

  @override
  String get currencyDisplaySymbol => '符号';

  @override
  String get currencyDisplayCode => '代码';

  @override
  String get currencySettingsBudgetRole => '预算报表';

  @override
  String get budgetRoleNone => '不计入';

  @override
  String get budgetRoleBudget => '预算';

  @override
  String get budgetRoleCommitted => '已承诺';

  @override
  String get budgetRoleActual => '实际';

  @override
  String get budgetAvailable => '可用';

  @override
  String budgetPerGroup(String group) {
    return '按$group';
  }

  @override
  String get budgetEmpty => '将货币列标记为预算、已承诺或实际即可查看汇总。';

  @override
  String get boardMenuAgile => '待办与冲刺';

  @override
  String get colTypeSprint => '冲刺';

  @override
  String get boardColumnTypeSprint => '冲刺';

  @override
  String colTypeItemType(String item, String itemCap) {
    return '$item类型';
  }

  @override
  String boardColumnTypeItemType(String item, String itemCap) {
    return '$item类型';
  }

  @override
  String get agileTitle => '敏捷';

  @override
  String get agileBacklog => '待办列表';

  @override
  String get agileReleases => '版本';

  @override
  String get agileReports => '报表';

  @override
  String get agileFeatureOff => '你的组织已关闭敏捷功能。';

  @override
  String agileOwnersOnly(String board) {
    return '只有$board所有者可以更改敏捷设置。';
  }

  @override
  String get agileSetupTitle => '敏捷设置';

  @override
  String get agileSettingsSaved => '敏捷设置已保存';

  @override
  String get agileSprintsSection => '冲刺';

  @override
  String get agileEnableSprints => '启用冲刺';

  @override
  String get agileEnableSprintsHint => '添加“冲刺”列和冲刺规划待办列表。';

  @override
  String get agileEstimateColumn => '估算（故事点）列';

  @override
  String get agileEstimateColumnHint => '一个数字列；用于容量和以点数计的报表。';

  @override
  String get agileStatusColumn => '报表使用的状态列';

  @override
  String get agileStatusColumnHint => '其“完成”标签决定哪些算作已完成。';

  @override
  String get agileFirstStatusColumn => '第一个状态列';

  @override
  String agileItemTypes(String item, String itemCap) {
    return '$item类型';
  }

  @override
  String agileItemTypesHint(String items) {
    return '例如故事或缺陷等类型。$items在设为该类型前必须填写必填列。';
  }

  @override
  String agileNoItemTypes(String item, String itemCap) {
    return '还没有$item类型。';
  }

  @override
  String get agileAddItemType => '添加类型';

  @override
  String get agileEditItemType => '编辑类型';

  @override
  String get agileItemTypeName => '名称';

  @override
  String get agileItemTypeNameRequired => '请输入名称';

  @override
  String get agileItemTypeIcon => '图标';

  @override
  String get agileItemTypeColor => '颜色';

  @override
  String get agileRequiredColumns => '必填列';

  @override
  String get agileRequiredColumnsHint => '设置此类型前必须填写。';

  @override
  String agileRequires(String columns) {
    return '必填：$columns';
  }

  @override
  String agileDefaultType(String items, String itemsCap) {
    return '新$items的默认类型';
  }

  @override
  String agileFlaggedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个历史遗留$items',
    );
    return '$_temp0';
  }

  @override
  String get agileFlaggedHint => '这些事项在规则添加前创建，仍缺少必填列。它们不会被阻止。';

  @override
  String agileMissing(String columns) {
    return '缺少：$columns';
  }

  @override
  String agileMissingRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '缺少 $count 个必填列',
    );
    return '$_temp0';
  }

  @override
  String get agileClearType => '清除类型';

  @override
  String get agileNoType => '无类型';

  @override
  String get agileOtherType => '其他';

  @override
  String agileBacklogEmpty(String items) {
    return '这里没有$items。拖入$items进行规划。';
  }

  @override
  String agileSprintEmpty(String items, String itemsCap) {
    return '将$items拖到此处以规划此冲刺。';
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
      other: '$count 个$items',
    );
    return '$_temp0 · $points 点';
  }

  @override
  String get agileCreateSprint => '创建冲刺';

  @override
  String get agileFilterAssignee => '负责人';

  @override
  String get agileFilterLabel => '标签';

  @override
  String get agileClearFilters => '清除筛选';

  @override
  String get agileDragToRank => '拖动以排序';

  @override
  String agileItemOptions(String item, String itemCap) {
    return '$item选项';
  }

  @override
  String get agileNotEstimated => '未估算';

  @override
  String agileEstimateLabel(String points) {
    return '估算 $points';
  }

  @override
  String get agileMoveToTop => '移到顶部';

  @override
  String get agileMoveToBottom => '移到底部';

  @override
  String get agileMoveToBacklog => '移到待办列表';

  @override
  String agileMoveToSprint(String name) {
    return '移到 $name';
  }

  @override
  String get agileFixVersions => '修复版本';

  @override
  String get agileSprintActive => '进行中';

  @override
  String get agileSprintPlanned => '已计划';

  @override
  String get agileSprintOptions => '冲刺选项';

  @override
  String get agileNewSprint => '新冲刺';

  @override
  String get agileEditSprint => '编辑冲刺';

  @override
  String get agileSprintName => '名称';

  @override
  String get agileSprintNameHint => '冲刺 1';

  @override
  String get agileSprintGoal => '冲刺目标';

  @override
  String get agileSprintStartDate => '开始日期';

  @override
  String get agileSprintEndDate => '结束日期';

  @override
  String get agileSprintCapacity => '容量（点数）';

  @override
  String get agileSprintCapacityHint => '可选。承诺点数超出时发出警告。';

  @override
  String get agileCapacityInvalid => '请输入点数';

  @override
  String get agileSprintDatesOrder => '开始日期不能晚于结束日期。';

  @override
  String get agileSprintDatesRequired => '请设置开始和结束日期以开始冲刺。';

  @override
  String get agileNoDate => '无日期';

  @override
  String get agileStartSprint => '开始冲刺';

  @override
  String get agileCompleteSprint => '完成冲刺';

  @override
  String get agileCannotStartSprint => '无法开始此冲刺';

  @override
  String agileSprintAlreadyActive(String board, String boardCap) {
    return '此$board上已有一个进行中的冲刺。请先完成它再开始新的冲刺。';
  }

  @override
  String agileSprintAlreadyActiveNamed(String name) {
    return '“$name”正在进行中。同一时间只能有一个冲刺——请先完成它。';
  }

  @override
  String agileSprintStarted(String name) {
    return '$name 已开始';
  }

  @override
  String agileSprintCompleted(String name) {
    return '$name 已完成';
  }

  @override
  String agileDeleteSprintTitle(String name) {
    return '删除 $name？';
  }

  @override
  String agileDeleteSprintBody(String items, String itemsCap) {
    return '其中的$items将回到待办列表。';
  }

  @override
  String agileCompleteSprintTitle(String name) {
    return '完成 $name';
  }

  @override
  String agileCompleteSummary(
    int done,
    int total,
    String donePoints,
    String points,
  ) {
    return '已完成 $done/$total · $donePoints/$points 点';
  }

  @override
  String get agileCompleteAllDone => '此冲刺中的所有事项均已完成。';

  @override
  String agileCompleteMoveOpen(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将 $count 个未完成的$items移到：',
    );
    return '$_temp0';
  }

  @override
  String get agileMoveToNewSprint => '新冲刺';

  @override
  String agileDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '剩余 $count 天',
    );
    return '$_temp0';
  }

  @override
  String get agileEndsToday => '今天结束';

  @override
  String agileOverdueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已逾期 $count 天',
    );
    return '$_temp0';
  }

  @override
  String agileProgressLabel(int percent) {
    return '已完成 $percent%';
  }

  @override
  String agilePointsDone(String done, String total) {
    return '已完成 $done/$total 点';
  }

  @override
  String agileItemsDone(int done, int total) {
    return '已完成 $done/$total';
  }

  @override
  String agileCommittedPoints(String points) {
    return '已承诺 $points 点';
  }

  @override
  String agileCommittedOfCapacity(String points, String capacity) {
    return '已承诺 $points / 容量 $capacity 点';
  }

  @override
  String agileOverCapacity(String points) {
    return '超出容量 $points 点';
  }

  @override
  String agileUnestimated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个未估算',
    );
    return '$_temp0';
  }

  @override
  String get agileNewRelease => '新版本';

  @override
  String get agileEditRelease => '编辑版本';

  @override
  String get agileReleaseName => '版本名称';

  @override
  String get agileReleaseNameRequired => '请输入版本名称';

  @override
  String get agileReleaseDescription => '描述';

  @override
  String get agileReleaseStartDate => '开始日期';

  @override
  String get agileReleaseDate => '发布日期';

  @override
  String agileNoReleases(String items) {
    return '还没有版本。创建一个，然后将其作为修复版本添加到$items。';
  }

  @override
  String get agileReleased => '已发布';

  @override
  String get agileUnreleased => '未发布';

  @override
  String get agileRelease => '发布';

  @override
  String get agileUnrelease => '标记为未发布';

  @override
  String get agileReleaseOptions => '版本选项';

  @override
  String get agileReleaseNotes => '发布说明';

  @override
  String agileReleaseDone(String name) {
    return '$name 已发布';
  }

  @override
  String agileDeleteReleaseTitle(String name) {
    return '删除 $name？';
  }

  @override
  String agileDeleteReleaseBody(String items, String itemsCap) {
    return '$items会保留其他修复版本。';
  }

  @override
  String agileUnresolvedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个未解决的$items',
    );
    return '$_temp0';
  }

  @override
  String agileUnresolvedBody(String name, String items, String itemsCap) {
    return '$name 中的这些$items尚未完成。要如何处理？';
  }

  @override
  String get agileUnresolvedMove => '移到另一个版本';

  @override
  String get agileUnresolvedRemove => '从此版本中移除';

  @override
  String get agileUnresolvedKeep => '保留在此版本中';

  @override
  String agileAndMore(int count) {
    return '还有 $count 项';
  }

  @override
  String get agileCopyText => '复制为文本';

  @override
  String get agileCopyMarkdown => '复制为 Markdown';

  @override
  String get agileCopied => '已复制到剪贴板';

  @override
  String agileReleaseNoItems(String items) {
    return '此版本中还没有$items。';
  }

  @override
  String get agileDone => '已完成';

  @override
  String get agileNotDone => '未完成';

  @override
  String get agileReportPeriod => '时间范围';

  @override
  String agileLastDays(int days) {
    return '$days 天';
  }

  @override
  String get agileUnitPoints => '点';

  @override
  String get agileUnitPointsCap => '点数';

  @override
  String get agileReportBurndown => '燃尽图';

  @override
  String get agileReportBurnup => '燃起图';

  @override
  String get agileReportVelocity => '速率';

  @override
  String get agileReportCumulativeFlow => '累积流';

  @override
  String get agileReportCreatedResolved => '创建与解决';

  @override
  String get agileCycleTime => '周期时间';

  @override
  String get agileLeadTime => '前置时间';

  @override
  String get agileGroupDay => '按天';

  @override
  String get agileGroupMonth => '按月';

  @override
  String get agileGroupQuarter => '按季度';

  @override
  String get agileGroupEcMonth => '按埃塞俄比亚月';

  @override
  String get agileGroupEfyQuarter => '按埃塞俄比亚财年季度';

  @override
  String get agileReportNoStartedSprint => '开始一个冲刺以查看其燃尽图。';

  @override
  String get agileReportNoSprintData => '此冲刺暂无数据。';

  @override
  String get agileReportNoClosedSprints => '完成一个冲刺以查看速率。';

  @override
  String get agileReportNoData => '此时间范围内没有数据。';

  @override
  String get agileReportNoDoneItems => '此时间范围内没有完成的事项。';

  @override
  String get agileSeriesRemaining => '剩余';

  @override
  String get agileSeriesIdeal => '理想';

  @override
  String get agileSeriesScope => '范围';

  @override
  String get agileSeriesCompleted => '已完成';

  @override
  String get agileSeriesCommitted => '已承诺';

  @override
  String get agileSeriesScopeChange => '范围变更';

  @override
  String agileSeriesAverage(String value) {
    return '平均 $value';
  }

  @override
  String get agileSeriesCreated => '已创建';

  @override
  String get agileSeriesResolved => '已解决';

  @override
  String agileSeriesItemsByDays(String items, String itemsCap) {
    return '按完成天数的$items';
  }

  @override
  String get agileSeriesAboveP85 => '慢于 p85';

  @override
  String agileStatItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get agileNoStatus => '无状态';

  @override
  String agileDays(String days) {
    return '$days 天';
  }

  @override
  String agileScopeChanges(String added, String removed, String unit) {
    return '范围变更：+$added / −$removed $unit';
  }

  @override
  String agileBurndownSummary(String remaining, String committed, String unit) {
    return '燃尽图：$committed $unit中剩余 $remaining。';
  }

  @override
  String agileBurnupSummary(String completed, String scope, String unit) {
    return '燃起图：$scope $unit中已完成 $completed。';
  }

  @override
  String agileVelocitySummary(int count, String average, String unit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '速率图：$count 个冲刺',
    );
    return '$_temp0，平均完成 $average $unit。';
  }

  @override
  String agileFlowSummary(String counts) {
    return '累积流图。当前：$counts。';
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
    return '$count 个$items的$kind：中位数 $p50，第 85 百分位 $p85，第 95 百分位 $p95。';
  }

  @override
  String agileCreatedResolvedSummary(int created, int resolved) {
    return '创建与解决：已创建 $created，已解决 $resolved。';
  }

  @override
  String get errStaleVersion => '其他人已更改此内容，已重新加载';

  @override
  String get errFileLocked => '此文件已被其他人签出';

  @override
  String get errFeatureDisabled => '你的组织已关闭此功能';

  @override
  String errApprovalLocked(String columns) {
    return '$columns 在审批待处理期间被锁定';
  }

  @override
  String get errApprovalNotApprover => '你不是此步骤的审批人';

  @override
  String get errApprovalSelfApproval => '你不能审批自己的请求';

  @override
  String get errApprovalForbidden => '只有申请人或所有者可以执行此操作';

  @override
  String get errApprovalInvalidState => '此审批状态已变化，请刷新查看';

  @override
  String get errApprovalNotConfigured => '此审批列尚未配置步骤';

  @override
  String get errApprovalNoApprovers => '此步骤暂无审批人';

  @override
  String get errApprovalCommentRequired => '请添加评论后继续';

  @override
  String errWorkflowTransition(String from, String to) {
    return '工作流不允许从 $from 变更为 $to';
  }

  @override
  String get errWorkflowConditionFailed => '此状态变更不满足工作流条件';

  @override
  String errRequiredColumns(String columns) {
    return '请先填写 $columns。';
  }

  @override
  String get errAccountReadOnly => '你的账户角色仅可查看';

  @override
  String errBoardViewer(String board, String boardCap) {
    return '你只能查看此$board';
  }

  @override
  String errBoardViewOnly(String board, String boardCap) {
    return '目前只有所有者可以编辑此$board';
  }

  @override
  String errBoardStructureLocked(String groups, String groupsCap) {
    return '只有所有者可以更改此处的列、$groups和视图';
  }

  @override
  String get errBoardAssignedRowsOnly => '你只能编辑分配给你或你团队的行';

  @override
  String errBoardOwnerRequired(String board, String boardCap) {
    return '只有$board所有者可以执行此操作';
  }

  @override
  String get errColumnEditRestricted => '你无权编辑此列';

  @override
  String get errColumnViewRestricted => '你无权查看此列';

  @override
  String errWorkspaceClosed(String workspace, String workspaceCap) {
    return '此$workspace不对非成员开放';
  }

  @override
  String errWorkspaceOwnerRequired(String workspace, String workspaceCap) {
    return '只有$workspace所有者可以执行此操作';
  }

  @override
  String get errTeamManagerRequired => '只有团队所有者可以执行此操作';

  @override
  String get errAdminRequired => '只有管理员可以执行此操作';

  @override
  String errAutomationCreatorLostAccess(String board, String boardCap) {
    return '该自动化的所有者已无法编辑此$board';
  }

  @override
  String get errRateLimited => '请求过多，请稍后再试';

  @override
  String get errWorkflowOnlyAssignees => '只有负责人可以进行此更改。';

  @override
  String errWorkflowOnlyOwners(String board, String boardCap) {
    return '只有$board所有者可以进行此更改。';
  }

  @override
  String get errWorkflowBlocked => '此项被未完成的工作阻塞。';

  @override
  String errWorkflowApprovalRequired(String columns) {
    return '$columns 需要先通过审批。';
  }

  @override
  String get errUnknownColumn => '某列';

  @override
  String get errNoStatus => '无状态';

  @override
  String presenceViewingNow(String names) {
    return '正在查看：$names';
  }

  @override
  String get workflowPickerHint => '仅显示此工作流允许的变更';

  @override
  String get workflowPickerNoMoves => '工作流不允许从此处变更为其他状态';

  @override
  String get autoMissingColumn => '已删除的列';

  @override
  String get autoMissingLabel => '已删除的标签';

  @override
  String autoMissingGroup(String group, String groupCap) {
    return '已删除的$group';
  }

  @override
  String get autoValueEmpty => '空';

  @override
  String get autoValueChecked => '已勾选';

  @override
  String get autoValueSet => '某个值';

  @override
  String get autoAnd => '和';

  @override
  String autoTrigItemCreated(String item) {
    return '当新建$item时';
  }

  @override
  String autoTrigColumnChanged(String column) {
    return '当 $column 变化时';
  }

  @override
  String autoTrigColumnCleared(String column) {
    return '当 $column 被清空时';
  }

  @override
  String autoTrigColumnChangedTo(String column, String value) {
    return '当 $column 变为 $value 时';
  }

  @override
  String autoTrigStatusFromTo(String column, String from, String to) {
    return '当 $column 从 $from 变为 $to 时';
  }

  @override
  String autoTrigStatusFrom(String column, String from) {
    return '当 $column 从 $from 变更时';
  }

  @override
  String autoTrigMovedAnyGroup(String item, String group) {
    return '当$item移到另一个$group时';
  }

  @override
  String autoTrigMovedToGroup(String item, String group) {
    return '当$item移到 $group 时';
  }

  @override
  String autoTrigPersonAssigned(String column) {
    return '当有人被分配到 $column 时';
  }

  @override
  String autoTrigUserAssigned(String user, String column) {
    return '当 $user 被分配到 $column 时';
  }

  @override
  String autoTrigUpdatePosted(String update) {
    return '当发布新$update时';
  }

  @override
  String autoTrigDateArrives(String column) {
    return '当 $column 到达时';
  }

  @override
  String autoTrigDaysBefore(int count, String column) {
    return '$column 前 $count 天';
  }

  @override
  String autoTrigDaysAfter(int count, String column) {
    return '$column 后 $count 天';
  }

  @override
  String autoAtTime(String sentence, String time) {
    return '$sentence，$time';
  }

  @override
  String autoTrigEveryDay(String time) {
    return '每天 $time';
  }

  @override
  String autoTrigEveryWeek(String days, String time) {
    return '每周$days $time';
  }

  @override
  String autoTrigEveryMonth(String day, String time) {
    return '每月 $day 日 $time';
  }

  @override
  String autoTrigItemArchived(String item) {
    return '当$item被归档时';
  }

  @override
  String get autoTrigFileVersion => '当上传新的文件版本时';

  @override
  String autoTrigFileVersionIn(String column) {
    return '当在 $column 中上传新的文件版本时';
  }

  @override
  String autoTrigApproved(String column) {
    return '当 $column 通过审批时';
  }

  @override
  String autoTrigRejected(String column) {
    return '当 $column 被驳回时';
  }

  @override
  String autoTrigAnyStep(String column) {
    return '当 $column 进入任一步骤时';
  }

  @override
  String autoTrigStep(String column, int step) {
    return '当 $column 进入第 $step 步时';
  }

  @override
  String autoActNotify(String recipients) {
    return '通知 $recipients';
  }

  @override
  String autoActSetToday(String column) {
    return '将 $column 设为今天';
  }

  @override
  String autoActSetTodayPlus(String column, int count) {
    return '将 $column 设为今天 + $count 天';
  }

  @override
  String autoActSetTodayMinus(String column, int count) {
    return '将 $column 设为今天 − $count 天';
  }

  @override
  String autoActAssignTriggerUser(String column) {
    return '在 $column 中分配触发者';
  }

  @override
  String autoActAssignCreator(String item, String column) {
    return '在 $column 中分配$item的创建者';
  }

  @override
  String autoActSetColumn(String column, String value) {
    return '将 $column 设为 $value';
  }

  @override
  String autoActClear(String column) {
    return '清空 $column';
  }

  @override
  String autoActMoveToGroup(String item, String group) {
    return '将$item移到 $group';
  }

  @override
  String autoActMoveToBoard(String item, String board) {
    return '将$item移到 $board';
  }

  @override
  String autoAnotherBoard(String board) {
    return '另一个$board';
  }

  @override
  String autoActDuplicate(String item) {
    return '复制$item';
  }

  @override
  String autoActCreateItem(String item, String group) {
    return '在 $group 中新建$item';
  }

  @override
  String autoActCreateSubitem(String subitem) {
    return '新建$subitem';
  }

  @override
  String autoActArchive(String item) {
    return '归档$item';
  }

  @override
  String autoActDelete(String item) {
    return '删除$item';
  }

  @override
  String autoActPostUpdate(String update) {
    return '发布新$update';
  }

  @override
  String autoActSubmitApproval(String column) {
    return '提交 $column 审批';
  }

  @override
  String autoRecipientColumn(String column) {
    return '$column 中的人员';
  }

  @override
  String autoRecipientCreator(String item) {
    return '$item的创建者';
  }

  @override
  String get autoRecipientTriggerUser => '触发者';

  @override
  String get autoRecipientNobody => '暂无人员';

  @override
  String autoRuleSentence(String when, String then) {
    return '$when，$then';
  }

  @override
  String autoRuleSentenceIf(String when, int count, String then) {
    return '$when，若满足 $count 个条件，$then';
  }

  @override
  String get autoErrPickColumn => '请选择类型正确的列';

  @override
  String get autoErrColumnGone => '此列已不存在';

  @override
  String get autoErrLabelGone => '此标签已不存在';

  @override
  String autoErrPickGroup(String group) {
    return '请选择$group';
  }

  @override
  String autoErrGroupGone(String group) {
    return '此$group已不存在';
  }

  @override
  String get autoErrText => '请在此填写内容';

  @override
  String get autoErrTooLong => '内容过长';

  @override
  String get autoErrReadOnlyColumn => '自动化无法更改此列';

  @override
  String get autoErrOffset => '请输入 −365 到 365 之间的天数';

  @override
  String get autoErrTime => '请使用 09:00 这样的时间';

  @override
  String get autoErrValue => '请选择一个值';

  @override
  String get autoErrWeekdays => '请至少选择一个工作日';

  @override
  String get autoErrDayOfMonth => '请选择 1 到 31 之间的日期';

  @override
  String get autoErrStep => '此审批没有该步骤';

  @override
  String autoErrNoConditions(String item, String itemCap) {
    return '没有$item的定时规则不能设置条件';
  }

  @override
  String autoErrTooMany(int count) {
    return '最多可添加 $count 个';
  }

  @override
  String get autoErrNoActions => '请至少添加一个操作';

  @override
  String autoErrAfterTerminal(String item, String board, String boardCap) {
    return '上一个操作之后不能再有操作——$item已离开$board';
  }

  @override
  String autoErrNeedsItem(String item) {
    return '请先在此之前添加“新建$item”操作';
  }

  @override
  String autoErrArchived(String item) {
    return '此操作无法作用于已归档的$item';
  }

  @override
  String get autoErrNoTriggerUser => '定时规则没有“触发者”';

  @override
  String autoErrNoItemYet(String item) {
    return '尚无可获取收件人的$item';
  }

  @override
  String get autoErrRecipients => '请至少选择一位收件人';

  @override
  String autoErrSubitemMove(String subitems) {
    return '$subitems会随父项一起移动';
  }

  @override
  String autoErrPickBoard(String board) {
    return '请选择$board';
  }

  @override
  String autoErrSameBoard(String item, String board) {
    return '$item已在此$board上';
  }

  @override
  String autoErrNestedSubitems(String subitems) {
    return '$subitems不能嵌套';
  }

  @override
  String recipeStatusChangeNotify(String status, String label, String people) {
    return '当 $status 变为 $label 时，通知 $people';
  }

  @override
  String recipeStatusChangeMoveGroup(
    String status,
    String label,
    String item,
    String group,
  ) {
    return '当 $status 变为 $label 时，将$item移到 $group';
  }

  @override
  String recipeStatusChangeNotifyAndMove(
    String status,
    String label,
    String people,
    String item,
    String group,
  ) {
    return '当 $status 变为 $label 时，通知 $people 并将$item移到 $group';
  }

  @override
  String recipeStatusChangeArchive(String status, String label, String item) {
    return '当 $status 变为 $label 时，归档$item';
  }

  @override
  String recipeStatusChangeMoveBoard(
    String status,
    String label,
    String item,
    String target,
  ) {
    return '当 $status 变为 $label 时，将$item移到 $target';
  }

  @override
  String recipeStatusFromToNotify(
    String status,
    String from,
    String to,
    String people,
  ) {
    return '当 $status 从 $from 变为 $to 时，通知 $people';
  }

  @override
  String recipeStatusChangeCreateItem(
    String status,
    String label,
    String item,
    String group,
  ) {
    return '当 $status 变为 $label 时，在 $group 中新建$item';
  }

  @override
  String recipeStatusChangeDuplicate(String status, String label, String item) {
    return '当 $status 变为 $label 时，复制$item';
  }

  @override
  String recipeItemCreatedAssignCreator(String item, String peopleColumn) {
    return '当新建$item时，在 $peopleColumn 中分配其创建者';
  }

  @override
  String recipeItemCreatedNotify(String item, String people) {
    return '当新建$item时，通知 $people';
  }

  @override
  String recipeItemCreatedSetStatus(String item, String status, String label) {
    return '当新建$item时，将 $status 设为 $label';
  }

  @override
  String recipeItemCreatedSetDate(String item, String date, String days) {
    return '当新建$item时，将 $date 设为今天加 $days 天';
  }

  @override
  String recipePersonAssignedNotify(String peopleColumn) {
    return '当有人被分配到 $peopleColumn 时，通知该人';
  }

  @override
  String recipeDateArrivesNotify(String date, String peopleColumn) {
    return '当 $date 到达时，通知 $peopleColumn';
  }

  @override
  String recipeDateBeforeNotify(
    String days,
    String date,
    String time,
    String peopleColumn,
  ) {
    return '在 $date 前 $days 天的 $time，通知 $peopleColumn';
  }

  @override
  String recipeDatePassedNotDoneNotify(
    String date,
    String status,
    String label,
    String peopleColumn,
  ) {
    return '当 $date 已过且 $status 不是 $label 时，通知 $peopleColumn';
  }

  @override
  String recipeDateArrivesSetStatus(String date, String status, String label) {
    return '当 $date 到达时，将 $status 设为 $label';
  }

  @override
  String recipeRecurringCreateItem(
    String frequency,
    String time,
    String item,
    String group,
    String name,
  ) {
    return '每$frequency $time，在 $group 中新建名为 $name 的$item';
  }

  @override
  String recipeMovedToGroupSetStatus(
    String item,
    String group,
    String status,
    String label,
  ) {
    return '当$item移到 $group 时，将 $status 设为 $label';
  }

  @override
  String recipeMovedToGroupNotify(String item, String group, String people) {
    return '当$item移到 $group 时，通知 $people';
  }

  @override
  String recipeSubitemCreatedNotify(String subitem, String people) {
    return '当新建$subitem时，通知 $people';
  }

  @override
  String recipeUpdatePostedNotify(String update, String peopleColumn) {
    return '当发布新$update时，通知 $peopleColumn';
  }

  @override
  String recipeColumnChangeNotify(String column, String people) {
    return '当 $column 变化时，通知 $people';
  }

  @override
  String recipeCheckboxCheckedSetStatus(
    String checkbox,
    String status,
    String label,
  ) {
    return '当勾选 $checkbox 时，将 $status 设为 $label';
  }

  @override
  String recipeItemArchivedNotify(String item, String people) {
    return '当$item被归档时，通知 $people';
  }

  @override
  String get autoPickerEmpty => '暂无可选项';

  @override
  String get autoPickColumn => '选择列';

  @override
  String autoPickColumnNone(String board, String boardCap) {
    return '此$board尚无合适类型的列';
  }

  @override
  String get autoPickLabel => '选择标签';

  @override
  String get autoPickLabelFirst => '请先选择状态列';

  @override
  String autoPickGroup(String group) {
    return '选择$group';
  }

  @override
  String get autoPickPeople => '选择人员';

  @override
  String get autoPickTeams => '团队';

  @override
  String get autoPickTeamHint => '添加团队所有成员';

  @override
  String get autoTeamLoadFailed => '无法加载团队';

  @override
  String autoErrRange(int min, int max) {
    return '请输入 $min 到 $max 之间的整数';
  }

  @override
  String get autoPickWeekdays => '选择星期';

  @override
  String get autoPickFrequency => '频率';

  @override
  String get autoFreqDaily => '天';

  @override
  String get autoFreqWeekly => '周';

  @override
  String get autoFreqMonthly => '月';

  @override
  String autoPickBoard(String board) {
    return '选择$board';
  }

  @override
  String get autoCatStatus => '状态';

  @override
  String autoCatItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get autoCatDates => '日期';

  @override
  String get autoCatRecurring => '周期性';

  @override
  String get autoCatNotifications => '通知';

  @override
  String get autoCatAssignments => '分配';

  @override
  String get autoCatAll => '全部';

  @override
  String get recipeFieldMessage => '消息';

  @override
  String get recipeFieldName => '名称';

  @override
  String get recipeFieldTime => '时间';

  @override
  String get recipeFieldWeekdays => '星期';

  @override
  String get recipeFieldDayOfMonth => '每月日期';

  @override
  String get recipeFieldDays => '天数';

  @override
  String get recipeOptions => '选项';

  @override
  String get recipeDefaultHint => '留空则使用默认值';

  @override
  String get recipeUse => '使用此模板';

  @override
  String get recipeCreate => '创建自动化';

  @override
  String get recipeFillBlanks => '点按每个空白处进行填写';

  @override
  String get recipeSearch => '搜索模板';

  @override
  String get autoBlankColumn => '列';

  @override
  String get autoBlankLabel => '某个状态';

  @override
  String get autoBlankSomeone => '某人';

  @override
  String get autoBlankStatus => '状态';

  @override
  String get autoBlankPerson => '人员';

  @override
  String get autoBlankDate => '日期';

  @override
  String get autoBlankCheckbox => '复选框';

  @override
  String get autoFixFields => '请修正标出的字段后继续';

  @override
  String get autoWhen => '当';

  @override
  String get autoIf => '如果';

  @override
  String get autoThen => '则';

  @override
  String get autoAnyColumn => '任意列';

  @override
  String get autoAnyLabel => '任意';

  @override
  String get autoChangesTo => '变为';

  @override
  String get autoAnyChange => '任意变化';

  @override
  String get autoIsCleared => '被清空';

  @override
  String get autoSpecificValue => '特定值…';

  @override
  String get autoWhenExactly => '具体时间';

  @override
  String get autoCustomDays => '自定义…';

  @override
  String get autoCustomDaysHint => '天数（负数表示之前）';

  @override
  String get autoTimeFromCell => '日期自带的时间，否则 09:00';

  @override
  String get autoTimePick => '选择时间…';

  @override
  String get autoPickStep => '步骤';

  @override
  String get autoAnyStep => '任意步骤';

  @override
  String autoStepN(int n) {
    return '第 $n 步';
  }

  @override
  String get autoFieldColumn => '列';

  @override
  String get autoFieldStatusColumn => '状态列';

  @override
  String get autoFieldFrom => '从';

  @override
  String get autoFieldTo => '到';

  @override
  String autoAnyGroup(String group) {
    return '任意$group';
  }

  @override
  String get autoFieldPeopleColumn => '人员列';

  @override
  String get autoFieldPerson => '人员';

  @override
  String get autoAnyone => '任何人';

  @override
  String get autoFieldDateColumn => '日期列';

  @override
  String get autoFieldFilesColumn => '文件列';

  @override
  String get autoFieldApprovalColumn => '审批列';

  @override
  String autoDefaultMessage(String token) {
    return '“$token”需要你关注';
  }

  @override
  String autoDefaultItemName(String token) {
    return '跟进：$token';
  }

  @override
  String get autoFieldValue => '值';

  @override
  String get autoValueToday => '今天';

  @override
  String get autoValueTodayPlus => '今天加若干天…';

  @override
  String get autoValueFixed => '特定日期…';

  @override
  String get autoValuePeople => '特定人员…';

  @override
  String autoValueTodayOffset(String offset) {
    return '今天 $offset 天';
  }

  @override
  String autoTemplateHint(String tokens) {
    return '可使用 $tokens';
  }

  @override
  String get autoFieldRecipients => '收件人';

  @override
  String get autoAddPeopleMode => '追加到现有人员';

  @override
  String get autoFieldBody => '内容';

  @override
  String get autoTimezone => '时区';

  @override
  String get autoName => '名称';

  @override
  String get autoNameHint => '可选——默认使用规则语句';

  @override
  String get autoNoConditions => '无条件——每次都运行';

  @override
  String get autoAddCondition => '添加条件';

  @override
  String get autoAddAction => '添加操作';

  @override
  String get autoEnabled => '已启用';

  @override
  String get autoTest => '测试';

  @override
  String get autoPickTrigStatus => '当状态变化时';

  @override
  String get autoPickTrigColumn => '当某列变化时';

  @override
  String get autoPickTrigPerson => '当有人被分配时';

  @override
  String get autoPickTrigDate => '当日期到达时';

  @override
  String get autoPickTrigSchedule => '按计划';

  @override
  String get autoPickTrigApproved => '当审批通过时';

  @override
  String get autoPickTrigRejected => '当审批被驳回时';

  @override
  String get autoPickTrigStep => '当审批步骤开始时';

  @override
  String get autoPickActNotify => '通知';

  @override
  String get autoPickActSet => '设置列';

  @override
  String get autoPickActClear => '清空列';

  @override
  String get autoPickActAssignCreator => '分配创建者';

  @override
  String autoPickActMoveGroup(String group) {
    return '移到$group';
  }

  @override
  String autoPickActMoveBoard(String board) {
    return '移到另一个$board';
  }

  @override
  String autoPickActCreate(String item) {
    return '新建$item';
  }

  @override
  String get autoPickActSubmit => '提交审批';

  @override
  String get autoOnTheDay => '当天';

  @override
  String autoDaysBefore(int count) {
    return '提前 $count 天';
  }

  @override
  String autoDaysAfter(int count) {
    return '延后 $count 天';
  }

  @override
  String get autoEveryDay => '每天';

  @override
  String get autoEveryWeek => '每周';

  @override
  String get autoEveryMonth => '每月';

  @override
  String get autoMoveUp => '上移';

  @override
  String get autoMoveDown => '下移';

  @override
  String get autoDryRunTitle => '试运行';

  @override
  String autoDryRunPick(String item) {
    return '选择一个$item查看会发生什么。不会做任何更改。';
  }

  @override
  String autoDryRunFor(String name) {
    return '对“$name”试运行';
  }

  @override
  String get autoDryRunNothingWritten => '这只是预览——未做任何更改或发送。';

  @override
  String get autoDryRunWouldRun => '条件满足——将执行以下操作';

  @override
  String get autoDryRunWouldSkip => '条件不满足——规则将被跳过';

  @override
  String autoDryRunFireAt(String date, String time) {
    return '将于 $date $time 触发';
  }

  @override
  String autoDryRunRecipients(String names) {
    return '发送给：$names';
  }

  @override
  String get autoRunSucceeded => '成功';

  @override
  String get autoRunFailed => '失败';

  @override
  String get autoRunSkipped => '已跳过';

  @override
  String get autoRunStopped => '已停止';

  @override
  String get autoRunRunning => '运行中';

  @override
  String get autoReasonCondition => '条件不满足';

  @override
  String autoReasonItemGone(String item, String itemCap) {
    return '$item已不存在';
  }

  @override
  String get autoReasonLoop => '已阻止自动化循环';

  @override
  String get autoReasonRateLimited => '本分钟运行次数过多';

  @override
  String get autoReasonCreatorLost => '所有者失去访问权限，已停用';

  @override
  String autoReasonInvalidConfig(String board, String boardCap) {
    return '规则已不适用于$board，已停用';
  }

  @override
  String autoReasonBoardInactive(String board, String boardCap) {
    return '$board已归档或删除';
  }

  @override
  String get autoReasonActionFailed => '某个操作被拒绝';

  @override
  String get autoRunsEmpty => '暂无运行记录';

  @override
  String autoRunNoItem(String item) {
    return '无$item';
  }

  @override
  String autoRunItemGone(String item) {
    return '已移除的$item';
  }

  @override
  String get autoRunNoActions => '未执行任何操作';

  @override
  String get autoTitle => '自动化';

  @override
  String get autoFeatureOff => '自动化已关闭';

  @override
  String get autoLoadFailed => '无法加载自动化';

  @override
  String get autoNew => '新建自动化';

  @override
  String get autoEdit => '编辑自动化';

  @override
  String get autoRunLog => '运行日志';

  @override
  String get autoSaved => '自动化已保存';

  @override
  String get autoDeleteTitle => '删除此自动化？';

  @override
  String get autoTabRules => '规则';

  @override
  String get autoTabRecipes => '模板';

  @override
  String get autoEmptyTitle => '暂无自动化';

  @override
  String autoEmptyBody(String board) {
    return '让此$board处理重复工作：从模板开始或自建规则。';
  }

  @override
  String get autoBrowseRecipes => '浏览模板';

  @override
  String autoRunCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已运行 $count 次',
      zero: '尚未运行',
    );
    return '$_temp0';
  }

  @override
  String autoLastRun(String when) {
    return '上次 $when';
  }

  @override
  String autoNextRun(String when) {
    return '下次 $when';
  }

  @override
  String autoDisabledCreator(String board, String boardCap) {
    return '已停用：其所有者已无法编辑此$board。重新启用后你将成为所有者。';
  }

  @override
  String autoDisabledInvalid(String message) {
    return '已停用：$message 请编辑修复。';
  }

  @override
  String get wfMenu => '工作流';

  @override
  String wfTitle(String column) {
    return '工作流 · $column';
  }

  @override
  String wfIntro(String items) {
    return '决定状态之间的流转顺序，以及谁可以推进$items。';
  }

  @override
  String get wfEnforce => '启用此工作流';

  @override
  String get wfStartLabels => '起始标签';

  @override
  String wfStartHint(String items) {
    return '无状态时可选；新$items从第一个开始。未选择 = 任意标签。';
  }

  @override
  String get wfDoneLabels => '完成标签';

  @override
  String get wfDoneHint => '用于报表和“完成”判断。';

  @override
  String get wfAllowClear => '允许清空状态';

  @override
  String get wfTransitions => '允许的流转';

  @override
  String get wfNoTransitions => '尚无允许的流转——只能设置起始标签。';

  @override
  String get wfAddTransition => '添加流转';

  @override
  String get wfRemove => '移除工作流';

  @override
  String get wfRemoveTitle => '移除此工作流？';

  @override
  String get wfRemoveBody => '所有可编辑的人将能再次设置任意状态。';

  @override
  String get wfSaved => '工作流已保存';

  @override
  String get wfErrEmptyTargets => '每条流转至少需要一个目标标签';

  @override
  String get wfAny => '任意';

  @override
  String get wfAnyIncludingEmpty => '任意（包括无状态）';

  @override
  String get wfFromTo => '从 ↓ / 到 →';

  @override
  String get wfTransition => '流转';

  @override
  String get wfFrom => '从';

  @override
  String get wfTo => '到';

  @override
  String get wfConditions => '仅当';

  @override
  String get wfOnlyAssignees => '仅负责人';

  @override
  String wfOnlyAssigneesIn(String columns) {
    return '仅 $columns 中的人员';
  }

  @override
  String wfOnlyOwners(String board, String boardCap) {
    return '仅$board所有者';
  }

  @override
  String wfRequiredFilled(String columns) {
    return '已填写 $columns';
  }

  @override
  String wfApprovedFirst(String columns) {
    return '$columns 已审批通过';
  }

  @override
  String get wfNotBlocked => '未被阻塞';

  @override
  String wfNotBlockedHint(String item) {
    return '若阻塞它的$item未完成则拒绝';
  }

  @override
  String get wfNone => '无';

  @override
  String get wfAssigneeColumn => '负责人列';

  @override
  String get wfAnyPeopleColumn => '任意人员列';

  @override
  String get wfRequiredColumns => '必填列已填写';

  @override
  String get wfRequiresApproval => '需审批通过';

  @override
  String get acctSecurityTitle => '安全与登录';

  @override
  String get acct2faTitle => '双重验证';

  @override
  String get acct2faBlurb => '使用密码登录时，要求输入身份验证器应用中的验证码。';

  @override
  String get acct2faTurnOn => '开启双重验证';

  @override
  String get acct2faDisable => '关闭双重验证';

  @override
  String get acct2faDisabled => '双重验证已关闭';

  @override
  String get acct2faScan =>
      '用身份验证器应用（Google Authenticator、Microsoft Authenticator、1Password 等）扫描此二维码，或手动输入密钥。';

  @override
  String get acct2faManualKey => '设置密钥';

  @override
  String get acct2faCodeLabel => '6 位验证码';

  @override
  String get acct2faConfirm => '确认并开启';

  @override
  String get acct2faVerify => '验证';

  @override
  String get acct2faSetupTitle => '设置双重验证';

  @override
  String get acct2faRequiredByOrg => '你的组织要求开启双重验证。完成设置后即可登录。';

  @override
  String get acct2faEnterCode => '请输入身份验证器应用中的验证码。';

  @override
  String get acct2faEnterRecovery => '请输入一个恢复码。每个恢复码只能使用一次。';

  @override
  String get acct2faUseRecovery => '使用恢复码';

  @override
  String get acct2faUseApp => '使用身份验证器应用';

  @override
  String get acct2faExpired => '此登录步骤已过期，请重新开始。';

  @override
  String get acctRecoveryCodeLabel => '恢复码';

  @override
  String get acctRecoveryTitle => '恢复码';

  @override
  String get acctRecoveryIntro => '请把这些恢复码保存在安全的地方。手机丢失时，每个恢复码可登录一次。它们不会再次显示。';

  @override
  String get acctRecoverySaved => '我已保存恢复码';

  @override
  String get acctRecoveryRegenerate => '生成新恢复码';

  @override
  String acctRecoveryRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '剩余 $count 个恢复码',
    );
    return '$_temp0';
  }

  @override
  String get acctCodeOrRecovery => '验证码或恢复码';

  @override
  String get acctUsePasswordInstead => '改用密码';

  @override
  String get acctUseCodeInstead => '改用验证码';

  @override
  String get acctSessionsTitle => '已登录的设备';

  @override
  String get acctSessionsBlurb => '退出你不认识的设备。';

  @override
  String get acctSignOut => '退出';

  @override
  String get acctSignOutSession => '退出此会话？';

  @override
  String get acctSignOutOthers => '退出其他所有设备';

  @override
  String get acctSignOutOthersBody => '其他所有设备将在下次请求时退出，本设备保持登录。';

  @override
  String get acctThisSession => '本设备';

  @override
  String get acctUnknownDevice => '未知设备';

  @override
  String get acctMethodPassword => '密码';

  @override
  String get acctMethodOtp => '邮箱验证码';

  @override
  String get acctMethodGoogle => 'Google';

  @override
  String get acctMethodTelegram => 'Telegram';

  @override
  String get acctMethodSsoOidc => 'SSO（OIDC）';

  @override
  String get acctMethodSsoSaml => 'SSO（SAML）';

  @override
  String get acctMethodSignup => '注册';

  @override
  String get acctMethodOther => '其他';

  @override
  String get acctErrInvalidCode => '验证码不正确，请重试。';

  @override
  String get acctErr2faLocked => '错误次数过多，请 15 分钟后重试。';

  @override
  String get acctErrInvalidPassword => '当前密码不正确。';

  @override
  String get loginSsoTitle => '使用你的组织账号登录';

  @override
  String get loginSsoBlurb => '输入工作邮箱，我们会把你带到组织的登录页面。';

  @override
  String get loginSsoRequired => '你的组织要求使用单点登录，请使用组织账号继续。';

  @override
  String get loginSsoContinue => '使用组织账号继续';

  @override
  String loginSsoOpened(String name) {
    return '请在浏览器中完成 $name 的登录，完成后会自动返回这里。';
  }

  @override
  String get loginSsoNotUsed => '该邮箱所属组织未使用单点登录。';

  @override
  String get loginSsoUsePassword => '改用密码登录';

  @override
  String get loginSsoBrowserFailed => '无法打开浏览器。';

  @override
  String get loginSsoSigningIn => '正在登录…';

  @override
  String get loginSsoFailed => '登录未完成';

  @override
  String get loginSsoTryAgain => '重试';

  @override
  String get loginSsoErrDomain => '你的邮箱域名未在该组织中验证。';

  @override
  String get loginSsoErrNotProvisioned => '你在该组织中还没有账号，请联系管理员添加。';

  @override
  String get loginSsoErrInactive => '你在该组织的访问已被停用。';

  @override
  String get loginSsoErrDisabled => '该组织已关闭单点登录。';

  @override
  String get loginSsoErrExpired => '登录超时，请重新开始。';

  @override
  String get loginSsoErrGeneric => '身份提供方拒绝了此次登录。';

  @override
  String get admTitle => '管理';

  @override
  String get admAdminOnly => '只有管理员可以打开管理控制台。';

  @override
  String get admSectionMembers => '成员';

  @override
  String get admSectionMembersBlurb => '角色、状态、最近活动、邀请';

  @override
  String get admSectionTeams => '团队';

  @override
  String get admSectionTeamsBlurb => '创建团队并管理成员和负责人';

  @override
  String get admSectionSecurity => '安全';

  @override
  String get admSectionSecurityBlurb => '双重验证策略、IP 白名单、会话';

  @override
  String get admSectionSso => '单点登录';

  @override
  String get admSectionSsoBlurb => 'OIDC / SAML、域名、自动开通、SCIM';

  @override
  String get admSectionAudit => '审计日志';

  @override
  String get admSectionAuditBlurb => '谁在何时何地做了什么';

  @override
  String get admSectionApi => 'API 令牌';

  @override
  String get admSectionApiBlurb => '用于集成的个人令牌和账户令牌';

  @override
  String get admSectionWebhooks => 'Webhook';

  @override
  String get admSectionWebhooksBlurb => '将事件推送到其他系统';

  @override
  String get admSectionData => '导入与导出';

  @override
  String admSectionDataBlurb(String board) {
    return '导入数据、将$board导出为 Excel、存储用量';
  }

  @override
  String get admAdd => '添加';

  @override
  String get admCreate => '创建';

  @override
  String get admNext => '下一步';

  @override
  String get admBack => '返回';

  @override
  String get admRename => '重命名';

  @override
  String get admRevoke => '撤销';

  @override
  String get admRefresh => '刷新';

  @override
  String get admDownload => '下载';

  @override
  String get admTurnOn => '开启';

  @override
  String get admLoadMore => '加载更多';

  @override
  String get admCopied => '已复制';

  @override
  String get admSecret => '密钥';

  @override
  String get admSecretShownOnce => '请立即复制：它只显示一次，无法找回。';

  @override
  String get admSecretSaved => '我已复制';

  @override
  String admFileSaved(String name) {
    return '已保存 $name';
  }

  @override
  String get admFileCopied => '已复制到剪贴板';

  @override
  String get admStatusActive => '启用';

  @override
  String get adm2faOn => '双重验证';

  @override
  String get admNeverActive => '从未';

  @override
  String get admNeverUsed => '从未使用';

  @override
  String admLastActive(String when) {
    return '最近活动 $when';
  }

  @override
  String admDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String admErrInvalidCidr(String list) {
    return '不是有效的 IP 地址或 CIDR 网段：$list';
  }

  @override
  String admErrExcludesYou(String ip) {
    return '此列表会把你锁在外面：你当前的地址 $ip 不在其中。';
  }

  @override
  String get admErrOidcDiscovery => '无法读取签发方的 OpenID 配置，请检查签发方 URL。';

  @override
  String get admErrSamlMetadata => '无法读取 SAML 元数据。';

  @override
  String get admErrNoVerifiedDomain => '强制单点登录前，请至少验证一个邮箱域名。';

  @override
  String get admErrTxtNotFound => '尚未找到 DNS TXT 记录。DNS 变更可能需要一段时间，请稍后再试。';

  @override
  String get admErrDomainClaimed => '其他组织已验证此域名。';

  @override
  String get admErrLastVerifiedDomain => '这是强制单点登录时最后一个已验证域名，请先关闭强制。';

  @override
  String get admErrWebhookChallenge => '该 URL 未通过验证：必须在 10 秒内返回 challenge 值。';

  @override
  String get admErrInvalidUrl => '请输入有效的 https 地址。';

  @override
  String get admErrFeatureDisabled => '你的组织已关闭此功能。';

  @override
  String get admSearchMembers => '搜索成员';

  @override
  String get admFilterAll => '全部';

  @override
  String get admFilterActive => '启用';

  @override
  String admFilterDeactivated(int count) {
    return '已停用（$count）';
  }

  @override
  String get admRevokeSessions => '退出所有设备';

  @override
  String admRevokeSessionsTitle(String name) {
    return '让 $name 退出所有设备？';
  }

  @override
  String get admRevokeSessionsBody => '其所有设备将立即退出本组织，之后可以重新登录。';

  @override
  String admSessionsRevoked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已退出 $count 个会话',
    );
    return '$_temp0';
  }

  @override
  String get admTeamCreate => '新建团队';

  @override
  String get admTeamName => '团队名称';

  @override
  String get admTeamDescription => '描述';

  @override
  String admTeamCreated(String name) {
    return '已创建团队 $name';
  }

  @override
  String get admTeamsEmpty => '暂无团队。';

  @override
  String admTeamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 名成员',
    );
    return '$_temp0';
  }

  @override
  String get admTeamOwner => '负责人';

  @override
  String get admTeamMember => '成员';

  @override
  String get admTeamMakeOwner => '设为负责人';

  @override
  String get admTeamMakeMember => '设为成员';

  @override
  String get admTeamAddMembers => '添加成员';

  @override
  String admTeamDeleteTitle(String name) {
    return '删除 $name？';
  }

  @override
  String admTeamDeleteBody(String board, String boardCap) {
    return '团队及其$board访问权限将被删除，成员仍保留在组织中。';
  }

  @override
  String get admNobodyToAdd => '所有人都已在该团队中。';

  @override
  String get admRequire2fa => '要求双重验证';

  @override
  String get admRequire2faBlurb => '使用密码登录时需要身份验证器应用中的验证码。';

  @override
  String get admRequire2faNote => '未开启双重验证的成员将在下次用密码登录时进行设置。单点登录遵循身份提供方的规则。';

  @override
  String get admRequire2faConfirm => '未开启双重验证的成员需在下次密码登录时完成设置。';

  @override
  String get admPasswordPolicy => '密码策略';

  @override
  String get admPasswordPolicyBlurb => '由服务器运维方设置，适用于所有新密码。';

  @override
  String admPasswordMinLength(int count) {
    return '至少 $count 个字符';
  }

  @override
  String admPasswordHistory(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '不能重复使用最近 $count 个密码',
      zero: '可以重复使用旧密码',
    );
    return '$_temp0';
  }

  @override
  String get admPasswordBreachOn => '拒绝出现在已知泄露数据中的密码';

  @override
  String get admPasswordBreachOff => '未启用泄露密码检查';

  @override
  String get admIpAllowlist => 'IP 白名单';

  @override
  String get admIpAllowlistBlurb =>
      '只有这些地址或 CIDR 网段可以访问本组织：登录、应用、API 令牌和 SCIM。';

  @override
  String get admIpAllowlistEmpty => '无限制：允许所有地址。';

  @override
  String get admIpHint => '203.0.113.0/24 或 2001:db8::/32';

  @override
  String admYourIp(String ip) {
    return '你当前的地址：$ip';
  }

  @override
  String get admAddMyIp => '添加我的地址';

  @override
  String get admOrgSessions => '活动会话';

  @override
  String get admOrgSessionsBlurb => '本组织中所有已登录的设备。';

  @override
  String get admNoSessions => '没有活动会话。';

  @override
  String admRevokeOneBody(String name) {
    return '$name 将立即在该设备上退出。';
  }

  @override
  String get admSsoConnection => '身份提供方';

  @override
  String get admSsoConnectionBlurb =>
      '允许成员使用组织账号登录（Microsoft Entra ID、Okta、Keycloak、Google Workspace 等）。';

  @override
  String get admSsoNotConfigured => '尚未设置。';

  @override
  String get admSsoEnabled => '已开启';

  @override
  String get admSsoDisabled => '已关闭';

  @override
  String get admSsoEnforced => '强制';

  @override
  String get admSsoSetUp => '设置单点登录';

  @override
  String get admSsoEdit => '编辑连接';

  @override
  String get admSsoRemove => '移除连接';

  @override
  String get admSsoRemoveBody => '成员将重新使用密码或邮箱验证码登录。';

  @override
  String get admSsoSaved => '单点登录连接已保存';

  @override
  String get admSsoStepProtocol => '协议';

  @override
  String get admSsoStepIdp => '配置身份提供方';

  @override
  String get admSsoStepDetails => '身份提供方信息';

  @override
  String get admSsoStepReview => '检查并保存';

  @override
  String get admSsoOidcBlurb => '推荐用于 Entra ID、Okta、Keycloak 和 Google。';

  @override
  String get admSsoSamlBlurb => '适用于仅支持 SAML 的身份提供方（ADFS、Shibboleth 等）。';

  @override
  String get admSsoIdpOidcIntro => '在身份提供方中将 Dayflow 注册为 Web 应用，并使用以下重定向 URI：';

  @override
  String get admSsoIdpSamlIntro => '在身份提供方中用以下值创建 SAML 应用，或提供元数据 URL：';

  @override
  String get admSsoRedirectUri => '重定向 URI';

  @override
  String get admSsoScopes => '作用域';

  @override
  String get admSsoSpEntityId => '实体 ID（Audience）';

  @override
  String get admSsoAcsUrl => '断言消费服务 URL';

  @override
  String get admSsoSpMetadataUrl => '服务提供方元数据';

  @override
  String get admSsoSamlAttributes =>
      '请在 email 或 mail 属性中（或以邮箱形式的 NameID）发送邮箱，并对断言签名。';

  @override
  String get admSsoIssuer => '签发方 URL';

  @override
  String get admSsoClientId => '客户端 ID';

  @override
  String get admSsoClientSecret => '客户端密钥';

  @override
  String get admSsoSecretKeep => '留空则保留已保存的密钥';

  @override
  String get admSsoOidcDiscoveryNote => '保存时会校验签发方；客户端密钥加密存储，不会再次显示。';

  @override
  String get admSsoMetadataUrl => '元数据 URL';

  @override
  String get admSsoMetadataXml => '元数据 XML';

  @override
  String get admSsoManual => '手动';

  @override
  String get admSsoIdpEntityId => '身份提供方实体 ID';

  @override
  String get admSsoIdpSsoUrl => '单点登录 URL';

  @override
  String get admSsoCertificate => '签名证书（PEM）';

  @override
  String admSsoCertInfo(String subject, String date) {
    return '证书 $subject，有效期至 $date';
  }

  @override
  String get admSsoReviewNote => '保存时会检查身份提供方。在开启单点登录并验证域名之前，成员不受影响。';

  @override
  String get admSsoEnableNow => '开启单点登录';

  @override
  String get admSsoEnableNowBlurb => '已验证域名的成员可使用“使用组织账号继续”。';

  @override
  String get admSsoDomains => '邮箱域名';

  @override
  String get admSsoDomainsBlurb => '通过 DNS TXT 记录证明域名归属。只有已验证域名的邮箱可以通过身份提供方登录。';

  @override
  String get admSsoVerified => '已验证';

  @override
  String get admSsoPending => '未验证';

  @override
  String get admSsoTxtInstructions => '在 DNS 服务商处添加以下 TXT 记录，然后点击“验证”：';

  @override
  String get admSsoTxtName => '名称（主机）';

  @override
  String get admSsoTxtValue => '值';

  @override
  String get admSsoVerify => '验证';

  @override
  String admSsoDomainVerified(String domain) {
    return '$domain 已验证';
  }

  @override
  String admSsoLastChecked(String when) {
    return '上次检查 $when';
  }

  @override
  String get admSsoAddDomain => '添加域名';

  @override
  String admSsoRemoveDomain(String domain) {
    return '移除 $domain？';
  }

  @override
  String get admSsoRemoveDomainBody => '该域名的成员将无法再通过身份提供方登录。';

  @override
  String get admSsoOptions => '登录选项';

  @override
  String get admSsoJit => '即时开通';

  @override
  String get admSsoJitBlurb => '已验证域名的人员首次登录时自动创建成员身份。';

  @override
  String get admSsoDefaultRole => '新成员的角色';

  @override
  String get admSsoEnforce => '强制单点登录';

  @override
  String get admSsoEnforceBlurb => '本组织将拒绝密码、邮箱验证码和 Telegram 登录。';

  @override
  String get admSsoEnforceNeeds => '请先开启单点登录并验证域名。';

  @override
  String get admSsoEnforceConfirmTitle => '强制单点登录？';

  @override
  String get admSsoEnforceConfirmBody =>
      '所有人都必须通过身份提供方登录。若其配置错误或不可用，成员将无法登录。请先测试一次登录。';

  @override
  String get admSsoBreakGlass =>
      '应急通道：身份提供方故障时，管理员仍可用邮件一次性验证码登录。每次此类登录都会记入审计日志（auth.login.break_glass）。';

  @override
  String get admScim => 'SCIM 自动开通';

  @override
  String get admScimBlurb => '让身份提供方自动创建、更新、停用成员和团队。';

  @override
  String get admScimBaseUrl => 'SCIM 基础 URL';

  @override
  String admScimActive(String hint, String when) {
    return '令牌 $hint 已启用 · 最近使用 $when';
  }

  @override
  String get admScimNone => '尚无 SCIM 令牌。';

  @override
  String get admScimCreate => '生成令牌';

  @override
  String get admScimRotate => '轮换令牌';

  @override
  String get admScimRotateBody => '当前令牌会立即失效，请在身份提供方中更新为新令牌。';

  @override
  String get admScimTokenTitle => 'SCIM 令牌';

  @override
  String get admScimRevokeTitle => '撤销 SCIM 令牌？';

  @override
  String get admScimRevokeBody => '在生成新令牌之前，身份提供方的自动开通将停止。';

  @override
  String get admAuditActor => '操作人';

  @override
  String get admAuditAnyone => '任何人';

  @override
  String get admAuditAction => '操作';

  @override
  String get admAuditPresets => '常用操作';

  @override
  String get admAuditFrom => '开始';

  @override
  String get admAuditTo => '结束';

  @override
  String get admClearFilters => '清除筛选';

  @override
  String get admExportCsv => '导出 CSV';

  @override
  String get admAuditEmpty => '没有符合筛选条件的记录。';

  @override
  String get admAuditTarget => '对象';

  @override
  String get admAuditIp => 'IP 地址';

  @override
  String get admAuditDevice => '设备';

  @override
  String get admAuditRequest => '请求 ID';

  @override
  String admActorToken(String name) {
    return '$name 的 API 令牌';
  }

  @override
  String get admActorScim => 'SCIM 自动开通';

  @override
  String get admActorSystem => '系统';

  @override
  String get admActorUnknown => '未知';

  @override
  String get admTokenCreate => '新建令牌';

  @override
  String get admTokenShowAll => '所有成员的令牌';

  @override
  String get admTokenIntro => '令牌以创建者身份操作，权限不会超过创建者；作用域可进一步收窄权限。';

  @override
  String get admTokensEmpty => '暂无 API 令牌。';

  @override
  String get admTokenPersonal => '个人';

  @override
  String get admTokenAccount => '账户';

  @override
  String get admTokenPersonalBlurb => '以你的身份和当前角色操作。';

  @override
  String get admTokenAccountBlurb => '用于全组织集成；如果你不再是管理员，令牌将失效。';

  @override
  String get admTokenName => '名称';

  @override
  String get admTokenNameHint => '例如：报表看板';

  @override
  String get admTokenScopes => '作用域';

  @override
  String get admTokenExpiry => '有效期';

  @override
  String get admTokenNoExpiry => '永不过期';

  @override
  String admTokenCreated(String name) {
    return '已创建令牌 $name';
  }

  @override
  String admTokenExpires(String date) {
    return '$date 过期';
  }

  @override
  String admTokenLastUsed(String when, String ip) {
    return '最近于 $when 从 $ip 使用';
  }

  @override
  String get admTokenExpired => '已过期';

  @override
  String get admTokenRevoked => '已撤销';

  @override
  String admTokenRevokeTitle(String name) {
    return '撤销 $name？';
  }

  @override
  String get admTokenRevokeBody => '使用此令牌的集成将立即停止工作。';

  @override
  String get admWebhookCreate => '新建 Webhook';

  @override
  String get admWebhooksEmpty => '暂无 Webhook。';

  @override
  String get admWebhookUrl => '端点 URL';

  @override
  String get admWebhookChallengeNote => '我们会先发送 challenge，你的端点必须返回相同的值。';

  @override
  String get admWebhookDescription => '描述';

  @override
  String get admWebhookAccountWide => '整个组织';

  @override
  String admWebhookBoard(String name) {
    return '仅 $name';
  }

  @override
  String get admWebhookAllEvents => '所有事件';

  @override
  String admWebhookEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个事件',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookDisabled => '已停用';

  @override
  String get admWebhookDisabledFailures => '多次投递失败后已自动停用。';

  @override
  String get admWebhookDisabledCreator => '创建者已离开组织，因此已停用。';

  @override
  String get admWebhookDisabledManual => '已被管理员停用。';

  @override
  String get admWebhookReenable => '重新启用';

  @override
  String get admWebhookReenabled => 'Webhook 已重新启用';

  @override
  String admWebhookFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '连续失败 $count 次',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookSecretTitle => '签名密钥';

  @override
  String get admWebhookSecretNote => '用于验证 Dayflow-Signature 请求头。它只显示一次。';

  @override
  String get admWebhookSendTest => '发送测试事件';

  @override
  String admWebhookTestResult(String status, int ms) {
    return '测试已发送：$status，耗时 $ms 毫秒';
  }

  @override
  String get admWebhookRotate => '轮换密钥';

  @override
  String get admWebhookRotateBody => '旧密钥不再用于新的投递，请更新你的端点。';

  @override
  String get admWebhookDeleteTitle => '删除此 Webhook？';

  @override
  String get admWebhookDeleteBody => '将不再向此 URL 发送事件。';

  @override
  String get admWebhookDeliveries => '最近投递';

  @override
  String get admWebhookNoDeliveries => '暂无投递记录。';

  @override
  String get admWebhookTest => '测试';

  @override
  String get admWebhookRedeliver => '重新投递';

  @override
  String get admWebhookRedelivered => '已加入重新投递队列';

  @override
  String admLatency(int ms) {
    return '$ms 毫秒';
  }

  @override
  String admAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 次尝试',
    );
    return '$_temp0';
  }

  @override
  String get admImportTitle => '导入数据';

  @override
  String get admImportBlurb =>
      '支持 CSV、Excel、Jira CSV 或 monday.com 导出的 Excel（最大 20 MB、50,000 行）。';

  @override
  String get admImportStepUpload => '上传';

  @override
  String get admImportStepMap => '映射列';

  @override
  String get admImportStepConfirm => '确认';

  @override
  String get admImportStepRun => '导入';

  @override
  String get admImportFormats => '系统会自动识别文件类型；识别有误时可手动选择。';

  @override
  String get admImportSource => '文件类型';

  @override
  String get admImportSourceAuto => '自动识别';

  @override
  String get admImportChooseFile => '选择文件';

  @override
  String admImportDetected(String file, String source) {
    return '$file · $source';
  }

  @override
  String admImportNewBoard(String board) {
    return '新$board';
  }

  @override
  String admImportExistingBoard(String board) {
    return '已有$board';
  }

  @override
  String admImportBoardName(String board) {
    return '$board名称';
  }

  @override
  String admImportDefaultWorkspace(String workspace, String workspaceCap) {
    return '默认$workspace';
  }

  @override
  String admImportNameColumn(String item) {
    return '$item名称列';
  }

  @override
  String admImportGroupColumn(String groups) {
    return '按此列分为$groups';
  }

  @override
  String get admImportNoGrouping => '不分组';

  @override
  String get admImportColumns => '列';

  @override
  String admImportDetectedType(String type) {
    return '识别为：$type';
  }

  @override
  String admImportDateRate(int percent) {
    return '$percent% 的日期可识别';
  }

  @override
  String admImportPeopleRate(int percent) {
    return '$percent% 匹配到成员';
  }

  @override
  String admImportEmpty(int count) {
    return '$count 个空值';
  }

  @override
  String get admImportMappedExisting => '导入到同名的已有列。';

  @override
  String get admImportType => '类型';

  @override
  String get admImportColumnTitle => '列标题';

  @override
  String admImportLabelValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个标签',
    );
    return '$_temp0';
  }

  @override
  String get admImportLabelHint => '导入前可重命名或合并标签（Done、Closed、Resolved 会标记为完成）。';

  @override
  String admImportPeopleValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return '$_temp0';
  }

  @override
  String get admImportPeopleHint => '将姓名对应到成员邮箱；未匹配的姓名会记为行错误。';

  @override
  String admImportIntoNew(String name, String board, String boardCap) {
    return '导入新建$board：$name';
  }

  @override
  String admImportIntoExisting(String name) {
    return '导入到 $name';
  }

  @override
  String admImportSummary(int created, int skipped) {
    return '导入 $created 列，跳过 $skipped 列。';
  }

  @override
  String admImportValuesRemapped(int count) {
    return '已重命名或匹配 $count 个值。';
  }

  @override
  String get admImportWorkflowNote => '流程规则仍然生效：被流程拒绝的状态会记为行错误。';

  @override
  String get admImportStart => '开始导入';

  @override
  String admImportProgress(int done, int total) {
    return '$done / $total 行';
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
    return '已导入 $itemCount 个$items和 $subitemCount 个$subitems';
  }

  @override
  String admImportFailed(String reason) {
    return '失败：$reason';
  }

  @override
  String admImportRowErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个行错误',
    );
    return '$_temp0';
  }

  @override
  String admImportRowError(int row, String message) {
    return '第 $row 行：$message';
  }

  @override
  String admImportCellError(int row, String column, String message) {
    return '第 $row 行，$column：$message';
  }

  @override
  String admImportOpenBoard(String board) {
    return '打开$board';
  }

  @override
  String get admImportAnother => '导入其他文件';

  @override
  String admExportTitle(String board) {
    return '将$board导出为 Excel';
  }

  @override
  String get admExportBlurb => '格式与 monday.com 导出一致，可再次导入。文件保留 7 天。';

  @override
  String admExportIncludeUpdates(String updates) {
    return '包含$updates';
  }

  @override
  String get admExportStart => '导出为 Excel';

  @override
  String get admExportRunning => '正在生成文件…';

  @override
  String admExportReady(String file, String size) {
    return '$file（$size）已就绪';
  }

  @override
  String get admStorageTitle => '存储';

  @override
  String get admStorageStored => '已存储';

  @override
  String get admStorageFiles => '文件';

  @override
  String get admStorageVersions => '版本';

  @override
  String get admStorageAllVersions => '所有版本';

  @override
  String get admTypeText => '文本';

  @override
  String get admTypeLongText => '长文本';

  @override
  String get admTypeNumber => '数字';

  @override
  String get admTypeStatus => '状态';

  @override
  String get admTypeDropdown => '下拉';

  @override
  String get admTypeTags => '标签';

  @override
  String get admTypePeople => '人员';

  @override
  String get admTypeDate => '日期';

  @override
  String get admTypeTimeline => '时间线';

  @override
  String get admTypeCheckbox => '复选框';

  @override
  String get admTypeEmail => '邮箱';

  @override
  String get admTypePhone => '电话';

  @override
  String get admTypeLink => '链接';

  @override
  String get admTypeLocation => '位置';

  @override
  String get admTypeRating => '评分';

  @override
  String offlineBannerSince(String time) {
    return '离线 — 显示已保存的数据，上次同步 $time';
  }

  @override
  String get offlineBanner => '离线 — 显示已保存的数据';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项更改等待同步',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项更改未能保存',
    );
    return '$_temp0';
  }

  @override
  String get syncStatusSynced => '所有更改已保存';

  @override
  String get syncStatusSyncing => '正在同步…';

  @override
  String get syncStatusOffline => '离线';

  @override
  String get syncStatusReview => '查看';

  @override
  String get pendingChangesTitle => '待同步的更改';

  @override
  String get pendingChangesEmpty => '全部已同步。';

  @override
  String get pendingChangesHint => '无网络时所做的更改保存在本设备上，恢复联网后按顺序发送。';

  @override
  String get pendingChangesSyncNow => '立即同步';

  @override
  String get pendingChangesRetry => '重试';

  @override
  String get pendingChangesKeepMine => '保留我的';

  @override
  String get pendingChangesDiscard => '放弃';

  @override
  String get pendingChangesWaiting => '等待同步';

  @override
  String get pendingChangesSending => '正在发送…';

  @override
  String pendingChangesFailed(String reason) {
    return '未保存：$reason';
  }

  @override
  String get pendingChangesConflictHint =>
      '其他人先修改了此内容。“保留我的”会覆盖他们的更改；“放弃”则显示他们的版本。';

  @override
  String get outboxKindCell => '单元格编辑';

  @override
  String outboxKindItemCreate(String item) {
    return '新$item';
  }

  @override
  String get outboxKindItemRename => '重命名';

  @override
  String get outboxKindItemMove => '移动';

  @override
  String outboxKindUpdate(String update, String updateCap) {
    return '$update';
  }

  @override
  String get outboxKindApproval => '审批';

  @override
  String get outboxKindUpload => '文件上传';

  @override
  String get outboxKindOther => '更改';

  @override
  String get offlineSavedToast => '已保存在本设备上 — 恢复联网后将自动同步';

  @override
  String get pendingSyncMarkPending => '等待同步';

  @override
  String get pendingSyncMarkFailed => '未保存 — 打开待同步的更改';

  @override
  String wsNew(Object noun) {
    return '新建$noun';
  }

  @override
  String wsCreateTitle(Object noun) {
    return '创建$noun';
  }

  @override
  String get wsNameLabel => '名称';

  @override
  String get wsDescriptionLabel => '描述（可选）';

  @override
  String get wsKindOpen => '开放';

  @override
  String wsKindOpenBlurb(Object boards) {
    return '账户中的所有人都能找到它及其中的$boards。';
  }

  @override
  String get wsKindClosed => '封闭';

  @override
  String wsKindClosedBlurb(Object boards) {
    return '只有成员能看到它及其中的主$boards。私有和可共享的$boards保留各自的成员。';
  }

  @override
  String wsClosedBadge(Object noun) {
    return '封闭$noun';
  }

  @override
  String wsNotMemberHint(Object boards, Object noun) {
    return '你因被添加到其中的$boards而能看到此$noun。';
  }

  @override
  String wsMenuOptions(Object noun) {
    return '$noun选项';
  }

  @override
  String get wsMenuNewFolder => '新建文件夹';

  @override
  String get wsMenuSettings => '重命名和设置';

  @override
  String get wsMenuMembers => '成员';

  @override
  String wsMenuDelete(Object noun) {
    return '删除$noun';
  }

  @override
  String wsSettingsTitle(Object noun) {
    return '$noun设置';
  }

  @override
  String wsDeleteTitle(Object name) {
    return '删除“$name”？';
  }

  @override
  String wsDeleteBody(Object noun) {
    return '该$noun及其文件夹将被删除，此操作无法撤销。';
  }

  @override
  String wsDeleteHasBoards(int count, Object many, Object one) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '其中仍有 $count 个$many。请选择移动到哪里：',
      one: '其中仍有 1 个$one。请选择移动到哪里：',
    );
    return '$_temp0';
  }

  @override
  String wsDeleteMoveTo(Object boards) {
    return '将$boards移动到';
  }

  @override
  String wsDeleteNoTarget(Object boards, Object noun) {
    return '请先创建另一个$noun，以便安置其中的$boards。';
  }

  @override
  String wsDeleted(Object name) {
    return '已删除“$name”';
  }

  @override
  String wsMembersTitle(Object name) {
    return '“$name”的成员';
  }

  @override
  String get wsMembersAdd => '添加成员';

  @override
  String get wsMembersEmpty => '暂无成员';

  @override
  String get wsEveryoneAdded => '所有人都已是成员';

  @override
  String get wsAddAs => '添加为';

  @override
  String get wsRoleOwner => '所有者';

  @override
  String get wsRoleMember => '成员';

  @override
  String get wsMakeOwner => '设为所有者';

  @override
  String get wsMakeMember => '设为成员';

  @override
  String wsRemoveMember(Object noun) {
    return '从$noun中移除';
  }

  @override
  String wsLeave(Object noun) {
    return '退出$noun';
  }

  @override
  String wsYouSuffix(Object name) {
    return '$name（你）';
  }

  @override
  String get wsFolderNew => '新建文件夹';

  @override
  String get wsFolderNewSub => '新建子文件夹';

  @override
  String get wsFolderRename => '重命名文件夹';

  @override
  String get wsFolderDelete => '删除文件夹';

  @override
  String wsFolderDeleteTitle(Object name) {
    return '删除“$name”？';
  }

  @override
  String wsFolderDeleteBody(Object boards) {
    return '其中的$boards和子文件夹将上移一级。';
  }

  @override
  String get wsFolderName => '文件夹名称';

  @override
  String get wsFolderOptions => '文件夹选项';

  @override
  String get wsFolderEmpty => '空文件夹';

  @override
  String get wsTopLevel => '顶层';

  @override
  String wsBoardOptions(Object noun) {
    return '$noun选项';
  }

  @override
  String get wsMoveBoardMenu => '移动到…';

  @override
  String wsMoveBoardTitle(Object name) {
    return '移动“$name”';
  }

  @override
  String wsMoveBoardHint(Object noun) {
    return '选择一个$noun，也可以选择文件夹。';
  }

  @override
  String get wsMoveBoardSubmit => '移动';

  @override
  String get wsMoveBoardCurrent => '当前位置';

  @override
  String wsMovedToast(Object name) {
    return '已移动“$name”';
  }

  @override
  String get colTypeDependency => '依赖';

  @override
  String get boardColumnTypeDependency => '依赖';

  @override
  String colTypeConnectBoards(String boards, String boardsCap) {
    return '关联$boards';
  }

  @override
  String boardColumnTypeConnectBoards(String boards, String boardsCap) {
    return '关联$boards';
  }

  @override
  String get colTypeMirror => '镜像';

  @override
  String get boardColumnTypeMirror => '镜像';

  @override
  String get colTypeFormula => '公式';

  @override
  String get boardColumnTypeFormula => '公式';

  @override
  String get colTypeTimeTracking => '时间跟踪';

  @override
  String get boardColumnTypeTimeTracking => '时间跟踪';

  @override
  String get colTypeProgress => '进度';

  @override
  String get boardColumnTypeProgress => '进度';

  @override
  String colSettingsFooterHintTimeTracking(String group, String groupCap) {
    return '每个$group下的总时间';
  }

  @override
  String colSettingsFooterHintProgress(String group, String groupCap) {
    return '每个$group下的平均进度';
  }

  @override
  String colSettingsFooterHintFormula(String group, String groupCap) {
    return '每个$group下数字结果的总和';
  }

  @override
  String colSettingsFooterHintMirror(String group, String groupCap) {
    return '每个$group下镜像数字的总和';
  }

  @override
  String get dependencyColBlockedBy => '被阻塞于';

  @override
  String dependencyColConflicts(int count, String item) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个阻塞项在此$item开始后才结束',
    );
    return '$_temp0';
  }

  @override
  String get dependencyColMode => '模式';

  @override
  String get dependencyColModeNone => '无约束';

  @override
  String get dependencyColModeNoneHint => '仅建立关联，不检查日期。';

  @override
  String get dependencyColModeFlexible => '灵活';

  @override
  String get dependencyColModeFlexibleHint => '标记冲突，但不会拒绝任何更改。';

  @override
  String get dependencyColModeStrict => '严格';

  @override
  String dependencyColModeStrictHint(String items, String itemsCap) {
    return '$items不能在其阻塞项结束前开始，阻塞项移动时会随之顺延。';
  }

  @override
  String get dependencyColDateColumn => '日期列';

  @override
  String get dependencyColDateAuto => '第一个时间线或日期列';

  @override
  String dependencyColPickTitle(String item) {
    return '$item 的阻塞项';
  }

  @override
  String connectColBoards(String boards, String boardsCap) {
    return '关联的$boards';
  }

  @override
  String connectColBoardsHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return '最多选择 10 个$boards，可关联其中的$items。';
  }

  @override
  String get connectColTwoWay => '双向关联';

  @override
  String connectColTwoWayHint(String board, String boardCap) {
    return '在关联$board上添加对应的列，使关联在两边都可见。';
  }

  @override
  String connectColPaired(String board, String boardCap) {
    return '已与关联$board上的列配对';
  }

  @override
  String connectColAllowMultiple(String items, String itemsCap) {
    return '允许关联多个$items';
  }

  @override
  String connectColRestricted(int count) {
    return '$count 个受限';
  }

  @override
  String connectColNoBoards(String boards, String boardsCap) {
    return '请先在列设置中选择关联的$boards。';
  }

  @override
  String connectColSearchHint(String items, String itemsCap) {
    return '搜索$items';
  }

  @override
  String connectColNoResults(String items, String itemsCap) {
    return '没有匹配的$items';
  }

  @override
  String connectColItems(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个$items',
    );
    return '$_temp0';
  }

  @override
  String get mirrorColConnectColumn => '关联列';

  @override
  String mirrorColNoConnect(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return '请先在此$board上添加“关联$boards”列。';
  }

  @override
  String mirrorColTarget(String board) {
    return '$board 上的列';
  }

  @override
  String get mirrorColAggregation => '显示方式';

  @override
  String get mirrorColAggSum => '求和';

  @override
  String get mirrorColAggAvg => '平均值';

  @override
  String get mirrorColAggMin => '最小值';

  @override
  String get mirrorColAggMax => '最大值';

  @override
  String get mirrorColAggCount => '计数';

  @override
  String get mirrorColAggList => '标签';

  @override
  String get mirrorColAggBattery => '进度条';

  @override
  String get mirrorColAggEarliest => '最早';

  @override
  String get mirrorColAggLatest => '最晚';

  @override
  String get mirrorColAggRange => '范围';

  @override
  String get mirrorColAggUnion => '所有人';

  @override
  String get mirrorColAggJoin => '合并文本';

  @override
  String mirrorColDone(int done, int total) {
    return '已完成 $done/$total';
  }

  @override
  String get formulaColEditorTitle => '公式';

  @override
  String formulaColHint(String example) {
    return '例如 $example';
  }

  @override
  String formulaColValid(String type) {
    return '有效 · 结果：$type';
  }

  @override
  String get formulaColChecking => '正在检查…';

  @override
  String get formulaColFunctions => '函数';

  @override
  String get formulaColColumns => '列';

  @override
  String formulaColColumnsHint(String brace) {
    return '输入 $brace 以引用列。';
  }

  @override
  String get formulaColEmpty => '公式为空：该列保持空白。';

  @override
  String get formulaColResultNumber => '数字';

  @override
  String get formulaColResultText => '文本';

  @override
  String get formulaColResultBoolean => '真/假';

  @override
  String get formulaColResultDate => '日期';

  @override
  String get formulaColResultAny => '混合';

  @override
  String get timeTrackStart => '开始计时';

  @override
  String get timeTrackStop => '停止计时';

  @override
  String get timeTrackAddManual => '添加时间';

  @override
  String get timeTrackManualTitle => '手动添加时间';

  @override
  String get timeTrackEditTitle => '编辑时间记录';

  @override
  String get timeTrackHours => '小时';

  @override
  String get timeTrackMinutes => '分钟';

  @override
  String get timeTrackNote => '备注';

  @override
  String get timeTrackDate => '日期';

  @override
  String get timeTrackEntries => '记录';

  @override
  String get timeTrackNoEntries => '尚未记录时间';

  @override
  String get timeTrackRunning => '计时中';

  @override
  String get timeTrackTotal => '合计';

  @override
  String get timeTrackManual => '手动';

  @override
  String get timeTrackDeleteConfirm => '删除此时间记录？';

  @override
  String get timeTrackInvalidDuration => '请输入大于零的时长';

  @override
  String timeTrackOthersRunning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个计时器正在运行',
    );
    return '$_temp0';
  }

  @override
  String get progressColColumns => '状态列';

  @override
  String get progressColColumnsHint => '当某列的标签标记为完成时即计为完成。权重决定每列所占的比重。';

  @override
  String get progressColWeight => '权重';

  @override
  String get progressColNoStatus => '请先添加一个状态列。';

  @override
  String get linksTitle => '关联';

  @override
  String get linksAdd => '添加关联';

  @override
  String get linksEmpty => '暂无关联。可关联阻塞项、相关工作、重复项或父项。';

  @override
  String get linksTypeBlocks => '阻塞';

  @override
  String get linksTypeBlockedBy => '被阻塞于';

  @override
  String get linksTypeRelates => '相关';

  @override
  String get linksTypeDuplicates => '重复了';

  @override
  String get linksTypeDuplicatedBy => '被重复于';

  @override
  String get linksTypeClones => '克隆了';

  @override
  String get linksTypeClonedBy => '被克隆于';

  @override
  String get linksTypeParent => '父项';

  @override
  String get linksTypeChild => '子项';

  @override
  String get linksTypeChildren => '子项';

  @override
  String linksRestricted(String item, String itemCap) {
    return '受限$item';
  }

  @override
  String linksRestrictedHint(String board, String boardCap) {
    return '位于你无法查看的$board上';
  }

  @override
  String linksChildProgress(int done, int total) {
    return '$total 个子项中已完成 $done 个';
  }

  @override
  String get linksRemove => '移除关联';

  @override
  String get linksRemoved => '已移除关联';

  @override
  String get linksAdded => '已添加关联';

  @override
  String get linksType => '关联类型';

  @override
  String linksSearchHint(String boards, String boardsCap) {
    return '搜索你可查看的$boards';
  }

  @override
  String linksNoResults(String items, String itemsCap) {
    return '没有匹配的$items';
  }

  @override
  String get linksLoadFailed => '无法加载关联';

  @override
  String get errLinkCycle => '该关联会形成循环';

  @override
  String errLinkMaxDepth(int max) {
    return '层级最多只能有 $max 层';
  }

  @override
  String errLinkHasParent(String item, String itemCap) {
    return '该$item已有父项，请先移除。';
  }

  @override
  String errLinkDuplicate(String items, String itemsCap) {
    return '这些$items已按此方式关联';
  }

  @override
  String get permMenu => '权限';

  @override
  String permTitle(String board, String boardCap) {
    return '$board权限';
  }

  @override
  String get permIntro => '选择成员可以更改的内容。所有者和管理员始终可以编辑所有内容。';

  @override
  String get permModeEditEverything => '编辑全部';

  @override
  String permModeEditEverythingBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return '成员可以编辑$items、列、$groups、视图和$board设置。';
  }

  @override
  String get permModeEditContent => '编辑内容';

  @override
  String permModeEditContentBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return '成员可以添加和编辑$items。只有所有者可以更改列、$groups、视图和$board设置。';
  }

  @override
  String get permModeAssigned => '编辑分配的行';

  @override
  String get permModeAssignedBody => '成员只能编辑分配给自己或所在团队的行。只有所有者可以添加行或更改结构。';

  @override
  String get permModeViewOnly => '仅查看';

  @override
  String permModeViewOnlyBody(String updates, String updatesCap) {
    return '只有所有者可以编辑。成员仍可查看并发布$updates。';
  }

  @override
  String get permAssignedColumn => '分配依据';

  @override
  String get permAssignedAnyPeople => '任意人员列';

  @override
  String get permAssignedNoPeople => '请添加人员列以便分配行。';

  @override
  String get permSaved => '权限已更新';

  @override
  String permBannerViewOnly(String board, String boardCap) {
    return '此$board为只读，只有所有者可以更改。';
  }

  @override
  String permBannerContent(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
  ) {
    return '你可以编辑$items，只有所有者可以更改列、$groups和视图。';
  }

  @override
  String get permBannerAssigned => '你可以编辑分配给你或你所在团队的行。';

  @override
  String get permColumnMenu => '列权限';

  @override
  String permColumnTitle(String column) {
    return '“$column”的权限';
  }

  @override
  String get permColumnEdit => '谁可以编辑';

  @override
  String get permColumnView => '谁可以查看';

  @override
  String permEveryone(String board, String boardCap) {
    return '$board上的所有人';
  }

  @override
  String get permOnlySelected => '仅限选定的人员和团队';

  @override
  String permColumnHint(String board, String boardCap) {
    return '$board所有者和管理员永远不受限制。';
  }

  @override
  String permColumnViewHint(String board, String boardCap) {
    return '无法查看此列的人在任何地方都看不到其值：$board、搜索、导出或通知。';
  }

  @override
  String get permTeams => '团队';

  @override
  String get permPeople => '人员';

  @override
  String get permNoTeams => '暂无团队';

  @override
  String get permRestricted => '受限';

  @override
  String get permColumnSaved => '列权限已更新';

  @override
  String get permPickSomeone => '请至少选择一个人或一个团队';

  @override
  String get boardTeamsTitle => '团队';

  @override
  String get boardTeamsAdd => '添加团队';

  @override
  String boardTeamsAddTitle(String board, String boardCap) {
    return '将团队添加到此$board';
  }

  @override
  String get boardTeamsRoleHint => '团队中的每个人都会获得此角色；若本人角色更高则保留本人角色。';

  @override
  String get boardTeamsYours => '你的团队';

  @override
  String get boardTeamsRemove => '移除团队';

  @override
  String boardTeamsAllAdded(String board, String boardCap) {
    return '所有团队都已在此$board上';
  }

  @override
  String get colTypeGeo => '地理';

  @override
  String get boardColumnTypeGeo => '地理';

  @override
  String geoSummaryPoint(String lat, String lng) {
    return '点 $lat, $lng';
  }

  @override
  String geoSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '线 · $count 个点',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '多边形 · $count 个点',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryShapes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个图形',
    );
    return '$_temp0';
  }

  @override
  String get geoModePoint => '点';

  @override
  String get geoModeLine => '线';

  @override
  String get geoModePolygon => '多边形';

  @override
  String get geoHintPoint => '点击地图放置点';

  @override
  String get geoHintPointMove => '点击其他位置可移动该点';

  @override
  String geoHintLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个点',
      one: '1 个点 · 至少再添加 1 个',
      zero: '点击地图添加点（至少 2 个）',
    );
    return '$_temp0';
  }

  @override
  String geoHintPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个顶点 · 保存时自动闭合',
      two: '2 个顶点 · 至少再添加 1 个',
      one: '1 个顶点 · 至少再添加 2 个',
      zero: '点击地图添加顶点（至少 3 个）',
    );
    return '$_temp0';
  }

  @override
  String get geoUndo => '撤销上一个点';

  @override
  String get geoLabel => '标签';

  @override
  String get geoLabelHint => '可选，例如 A 场地';

  @override
  String get boardViewTypeMap => '地图';

  @override
  String get boardViewTypeForm => '表单';

  @override
  String mapNoGeoColumns(String board, String boardCap) {
    return '添加一个“地理”列（或带坐标的“位置”列），即可在地图上查看此$board。';
  }

  @override
  String get mapAddGeoColumn => '添加地理列';

  @override
  String get mapColorBy => '着色依据';

  @override
  String mapColorByColumn(String column) {
    return '颜色：$column';
  }

  @override
  String mapFitToItems(String items) {
    return '缩放至全部$items';
  }

  @override
  String get mapWmsOverlay => 'WMS 叠加图层';

  @override
  String get mapDrawOnItem => '绘制位置';

  @override
  String get mapDrawPickColumn => '哪一列？';

  @override
  String mapDrawPickItem(String item) {
    return '哪个$item？';
  }

  @override
  String get mapDrawWithoutGeometry => '尚未在地图上';

  @override
  String get mapDrawWithGeometry => '已在地图上';

  @override
  String mapNothingPlaced(String items) {
    return '此视图中还没有带位置的$items';
  }

  @override
  String get formSaved => '表单已保存';

  @override
  String get formAccepting => '正在接收回复';

  @override
  String get formClosed => '已关闭';

  @override
  String formResponses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条回复',
      zero: '暂无回复',
    );
    return '$_temp0';
  }

  @override
  String formLastResponse(String date) {
    return '最近回复：$date';
  }

  @override
  String get formShare => '分享';

  @override
  String get formPreview => '预览';

  @override
  String get formSectionForm => '表单';

  @override
  String get formTitle => '标题';

  @override
  String get formDescription => '说明';

  @override
  String get formThankYou => '感谢语';

  @override
  String get formThankYouHint => '提交后显示';

  @override
  String get formTargetGroup => '将回复添加到';

  @override
  String formFirstGroup(String group) {
    return '默认：第一个$group';
  }

  @override
  String get formQuestions => '问题';

  @override
  String get formNoQuestions => '还没有问题。请添加需要填写的字段。';

  @override
  String get formAddQuestion => '添加问题';

  @override
  String get formNoMoreFields => '所有可用字段都已添加为问题';

  @override
  String get formQuestionLabel => '问题';

  @override
  String get formQuestionHelp => '帮助文字';

  @override
  String get formRequired => '必填';

  @override
  String get formSectionSettings => '设置';

  @override
  String get formAcceptResponses => '接收回复';

  @override
  String get formCloseDate => '截止日期';

  @override
  String get formNoCloseDate => '无截止日期';

  @override
  String get formRequireSignIn => '需要登录';

  @override
  String get formRequireSignInHint => '仅组织成员可以回复';

  @override
  String get formAllowFiles => '允许上传文件';

  @override
  String formAllowFilesHint(int mb) {
    return '每个文件最大 $mb MB';
  }

  @override
  String get formShareTitle => '分享表单';

  @override
  String get formShareHint => '任何拥有链接的人都可以在浏览器中填写，无需安装应用。';

  @override
  String get formLinkCopied => '表单链接已复制';

  @override
  String get formOpenInBrowser => '在浏览器中打开';

  @override
  String get formRotate => '重置链接';

  @override
  String get formRotateTitle => '重置表单链接？';

  @override
  String get formRotateBody => '当前链接和二维码将失效。请将新链接分享给填写者。';

  @override
  String get formPreviewChoose => '请选择…';

  @override
  String get formPreviewMap => '在地图上选择';

  @override
  String get formPreviewFiles => '添加附件';

  @override
  String get formSubmit => '提交';

  @override
  String get orgFeatureMaps => '地图';

  @override
  String get orgFeatureForms => '表单';

  @override
  String get orgMaps => '地图';

  @override
  String get orgMapsHint => '地图瓦片从此服务器加载。在生产环境中，请自行托管瓦片，确保请求不会离开您的组织。';

  @override
  String get orgMapsTileUrl => '瓦片 URL 模板';

  @override
  String get orgMapsAttribution => '版权署名';

  @override
  String get orgMapsWmsUrl => 'WMS 叠加图层 URL';

  @override
  String get orgMapsWmsLayers => 'WMS 图层';

  @override
  String get orgMapsWmsLayersHint => '以逗号分隔的图层名称';

  @override
  String boardDuplicateInBackground(String board) {
    return '这是一个大型$board，正在后台复制。副本就绪后会通知你。';
  }

  @override
  String boardDuplicateProgress(String items, int done, int total) {
    return '正在复制$items… $done/$total';
  }

  @override
  String boardDuplicateFailed(String board, String reason) {
    return '无法复制$board：$reason';
  }

  @override
  String get boardDuplicateKeepWorking => '继续工作';

  @override
  String notificationsBoardCopied(String board) {
    return '副本“$board”已就绪';
  }

  @override
  String notificationsBoardCopyFailed(String board) {
    return '复制“$board”失败';
  }

  @override
  String autoTrigEveryEcMonth(String day, String time) {
    return '每个埃塞俄比亚月的第 $day 天 $time';
  }

  @override
  String autoTrigLastDayOfMonth(String time) {
    return '每月最后一天 $time';
  }

  @override
  String autoTrigLastDayOfEcMonth(String time) {
    return '每个埃塞俄比亚月的最后一天 $time';
  }

  @override
  String autoTrigQuarterDay(String day, String period, String time) {
    return '每个$period的第 $day 天 $time';
  }

  @override
  String autoTrigQuarterLastDay(String period, String time) {
    return '每个$period的最后一天 $time';
  }

  @override
  String get autoPeriodQuarter => '季度';

  @override
  String get autoPeriodEcQuarter => '埃塞俄比亚季度';

  @override
  String get autoPeriodEfyQuarter => '埃塞俄比亚财年（EFY）季度';

  @override
  String get boardViewTypeTimeline => '时间线';

  @override
  String get boardViewTypeWorkload => '工作量';

  @override
  String scheduleNoDateBody(String items) {
    return '此视图按日期放置$items。\n请在表格视图中添加日期或时间线栏后使用。';
  }

  @override
  String schedulePartial(String loaded, String total, String items) {
    return '显示 $loaded/$total 个$items';
  }

  @override
  String get scheduleLoadAll => '全部加载';

  @override
  String get timelineZoomDay => '日';

  @override
  String get timelineZoomWeek => '周';

  @override
  String get timelineZoomMonth => '月';

  @override
  String get timelineNoDates => '无日期';

  @override
  String get workloadNoPeopleTitle => '没有人员栏';

  @override
  String workloadNoPeopleBody(String items) {
    return '工作量按人员统计$items。\n请在表格视图中添加人员栏后使用。';
  }

  @override
  String get workloadPeopleFrom => '人员来自';

  @override
  String get workloadEffortFrom => '工作量来自';

  @override
  String workloadCountItems(String items) {
    return '统计$items数量';
  }

  @override
  String workloadCapacity(String value) {
    return '产能：每周 $value';
  }

  @override
  String get workloadCapacityTitle => '每人每周产能';

  @override
  String workloadLeftOut(int unscheduled, int unassigned) {
    return '未计入：$unscheduled 个无日期，$unassigned 个未分配';
  }

  @override
  String get workloadNobody => '暂无人员';

  @override
  String get workloadFormerMember => '前成员';

  @override
  String get workloadOver => '超出产能';

  @override
  String get workloadEarlier => '更早的周';

  @override
  String get workloadLater => '更晚的周';

  @override
  String workloadWeekOf(String date) {
    return '$date当周';
  }

  @override
  String get navDashboards => '仪表板';

  @override
  String get dashNew => '新建仪表板';

  @override
  String get dashEmptyTitle => '暂无仪表板';

  @override
  String dashEmptyBody(String boards) {
    return '仪表板可汇总多个$boards的数据。';
  }

  @override
  String get dashShared => '已与所有人共享';

  @override
  String get dashShare => '与所有人共享';

  @override
  String get dashRefresh => '刷新';

  @override
  String get dashAddWidget => '添加组件';

  @override
  String get dashEditWidget => '编辑组件';

  @override
  String dashDeleteTitle(String name) {
    return '删除“$name”？';
  }

  @override
  String dashDeleteBody(String boards) {
    return '其数据来源的$boards不受影响。';
  }

  @override
  String get dashNoWidgetsTitle => '这里还没有内容';

  @override
  String dashNoWidgetsBody(String boards) {
    return '添加组件并选择其数据来源的$boards。';
  }

  @override
  String dashUnavailableBoards(int count, String boards) {
    return '所选$boards中有 $count 个您无法访问';
  }

  @override
  String get dashUnassigned => '未分配';

  @override
  String get dashOther => '其他';

  @override
  String get dashNothing => '没有可显示的内容';

  @override
  String dashMetricCount(String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get dashMetricSum => '总和';

  @override
  String get dashMetricAverage => '平均值';

  @override
  String get dashByPerson => '人员';

  @override
  String get dashTypeNumber => '数字';

  @override
  String get dashTypeChart => '图表';

  @override
  String get dashTypeBattery => '状态进度条';

  @override
  String get dashShow => '显示';

  @override
  String get dashGroupBy => '划分依据';

  @override
  String get dashChartBar => '条形图';

  @override
  String get dashChartPie => '环形图';

  @override
  String get dashWidgetTitle => '标题';

  @override
  String get dashWidgetTitleHint => '留空则自动命名';

  @override
  String get dashFullWidth => '全宽';

  @override
  String get dashNumberColumns => '要使用的数字栏';

  @override
  String get dashMoveEarlier => '前移';

  @override
  String get dashMoveLater => '后移';

  @override
  String get authHelpTitle => '登录遇到问题？';

  @override
  String get authHelpBody =>
      '输入邮箱后，我们会发送 6 位验证码，10 分钟内有效。\n\n没有收到？请检查垃圾邮件和邮箱拼写，然后重新获取。\n\n受团队邀请？请使用收到邀请的邮箱。';

  @override
  String get legalTerms => '使用条款';

  @override
  String get legalPrivacy => '隐私政策';

  @override
  String get legalDraftNotice => '草稿：本文尚未经过法律审核。';

  @override
  String get statusHistoryTitle => '状态历史';

  @override
  String get statusHistoryEmpty => '尚无状态变更记录';

  @override
  String get statusHistoryRemovedLabel => '已删除的标签';

  @override
  String get statusHistoryAutomatic => '自动';

  @override
  String statusHistoryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String get agileBackfill => '导入较早的状态历史';

  @override
  String get agileBackfillHint => '用开始记录历史之前的变更补全报告，可安全重复执行。';

  @override
  String agileBackfillDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已添加 $count 项变更',
      zero: '没有可添加的内容',
    );
    return '$_temp0';
  }

  @override
  String get mapGeoJsonExport => '导出 GeoJSON';

  @override
  String get mapGeoJsonImport => '导入 GeoJSON';

  @override
  String get mapGeoJsonInvalid => '该文件不是 GeoJSON FeatureCollection';

  @override
  String get mapGeoJsonProblems => '部分要素存在问题：';

  @override
  String mapGeoJsonImported(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已创建 $count 个$items',
    );
    return '$_temp0';
  }

  @override
  String get navDocuments => '文档';

  @override
  String get docNew => '新建文档';

  @override
  String get docEmptyTitle => '暂无文档';

  @override
  String get docEmptyBody => '撰写笔记、计划和会议纪要，并与团队共享。';

  @override
  String get docHint => '开始撰写。输入 # 创建标题，输入 - 创建列表。';

  @override
  String get docParagraph => '正文';

  @override
  String docHeading(int level) {
    return '标题 $level';
  }

  @override
  String get docBullet => '项目符号列表';

  @override
  String get docNumbered => '编号列表';

  @override
  String get docCheck => '待办清单';

  @override
  String get docQuote => '引用';

  @override
  String get docCode => '代码';

  @override
  String get docDivider => '分隔线';

  @override
  String get docBlockType => '块类型';

  @override
  String get docBold => '粗体';

  @override
  String get docItalic => '斜体';

  @override
  String get docStrike => '删除线';

  @override
  String docAddBoard(String board) {
    return '链接$board';
  }

  @override
  String get docMoveUp => '上移';

  @override
  String get docMoveDown => '下移';

  @override
  String get docDeleteBlock => '删除块';

  @override
  String docBoardUnavailable(String board) {
    return '您无法打开的$board';
  }

  @override
  String get docShare => '谁可以打开';

  @override
  String get docAccessPrivate => '仅自己';

  @override
  String get docAccessView => '所有人可阅读';

  @override
  String get docAccessEdit => '所有人可编辑';

  @override
  String get docReadOnly => '只读';

  @override
  String get docSaving => '正在保存…';

  @override
  String get docNotSaved => '未保存';

  @override
  String docConflict(String name) {
    return '您撰写期间，$name 更改了此文档。';
  }

  @override
  String get docUseTheirs => '使用对方版本';

  @override
  String get docKeepMine => '保留我的版本';

  @override
  String get docErrChanged => '其他人更改了此文档。请重新加载后再试。';

  @override
  String get docHistory => '历史记录';

  @override
  String get docHistoryEmpty => '暂无早期版本。';

  @override
  String get docExport => '导出为 Markdown';

  @override
  String docDeleteTitle(String title) {
    return '删除“$title”？';
  }

  @override
  String get docDeleteBody => '该文档及其历史记录将对所有人删除。';

  @override
  String get docLeaveTitle => '不保存就离开？';

  @override
  String get docLeaveBody => '您最近的更改尚未保存。';

  @override
  String get docLeave => '离开';

  @override
  String get billTitle => '套餐与账单';

  @override
  String get billBlurb => '您的套餐、席位和发票。';

  @override
  String get billDemoNotice => '演示账单：不会扣款，也不会要求提供银行卡。';

  @override
  String get billPlanFree => '免费版';

  @override
  String get billPlanPro => '专业版';

  @override
  String get billPlanTrial => '专业版试用';

  @override
  String get billCurrentPlan => '当前套餐';

  @override
  String billEnds(String date) {
    return '$date 到期，不会自动续订。';
  }

  @override
  String get billSeats => '席位';

  @override
  String get billSeatsNote => '查看者和访客不占用席位。';

  @override
  String billOfLimit(String used, String limit) {
    return '$used / $limit';
  }

  @override
  String billUnlimited(String used) {
    return '$used，无限制';
  }

  @override
  String billStartTrial(int days) {
    return '免费试用专业版 $days 天';
  }

  @override
  String get billUpgrade => '升级到专业版';

  @override
  String get billRenew => '续订';

  @override
  String get billAddSeats => '增加席位';

  @override
  String get billMonthly => '按月';

  @override
  String get billYearly => '按年';

  @override
  String billPerSeat(String price) {
    return '每席位 $price';
  }

  @override
  String get billNewTotal => '新的席位总数';

  @override
  String billSeatsRange(int min, int max) {
    return '请输入 $min 到 $max 之间的数字';
  }

  @override
  String billTotal(String amount) {
    return '合计：$amount';
  }

  @override
  String get billProrated => '您只需支付本周期剩余时间的费用。付款前会显示金额。';

  @override
  String get billContinue => '继续';

  @override
  String billPayTitle(String amount) {
    return '支付 $amount？';
  }

  @override
  String get billPayDemo => '支付（演示）';

  @override
  String get billPaidToast => '您的套餐已更新。';

  @override
  String get billInvoices => '发票';

  @override
  String get billNoInvoices => '暂无发票。';

  @override
  String get billPaid => '已支付';

  @override
  String get billPending => '未支付';

  @override
  String billInvoiceSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个席位',
    );
    return '$_temp0';
  }

  @override
  String billErrSeats(int limit) {
    return '您的套餐包含 $limit 个席位，已全部使用。管理员可在“套餐与账单”中增加席位。';
  }

  @override
  String billErrBoards(int limit, String boards) {
    return '免费版包含 $limit 个$boards。管理员可在“套餐与账单”中升级。';
  }

  @override
  String get billErrTrialUsed => '免费试用已使用过。';

  @override
  String get billErrSeatsFixed => '续订会保留现有席位数。请单独增加席位。';

  @override
  String get billErrSeatsTooFew => '席位数少于当前使用席位的人数。';

  @override
  String get billErrInvoiceExpired => '此发票已失效，请重新开始。';
}
