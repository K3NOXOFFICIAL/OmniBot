import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';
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
/// import 'generated/app_localizations.dart';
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
    Locale('ar'),
    Locale('en'),
    Locale('pt'),
    Locale('zh'),
  ];

  /// No description provided for @memoryShortRetention.
  ///
  /// In zh, this message translates to:
  /// **'短期记忆持续保存在本地，不会自动过期。长按条目可删除单条或多选删除。'**
  String get memoryShortRetention;

  /// No description provided for @memoryShortDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'删除短期记忆？'**
  String get memoryShortDeleteConfirm;

  /// No description provided for @memoryShortDeleteScope.
  ///
  /// In zh, this message translates to:
  /// **'仅删除选中的短期原文及其检索索引，不可撤销。不会删除聊天记录、随手记原件或已提炼的长期记忆，也不会清空当前对话上下文。'**
  String get memoryShortDeleteScope;

  /// No description provided for @memoryShortDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除未完成，列表已刷新，请重新选择后重试。'**
  String get memoryShortDeleteFailed;

  /// No description provided for @memoryShortDeleted.
  ///
  /// In zh, this message translates to:
  /// **'短期记忆已删除'**
  String get memoryShortDeleted;

  /// No description provided for @appName.
  ///
  /// In zh, this message translates to:
  /// **'小万'**
  String get appName;

  /// No description provided for @brandName.
  ///
  /// In zh, this message translates to:
  /// **'小万'**
  String get brandName;

  /// No description provided for @brandNameEnglish.
  ///
  /// In zh, this message translates to:
  /// **'Omnibot'**
  String get brandNameEnglish;

  /// No description provided for @commonLoading.
  ///
  /// In zh, this message translates to:
  /// **'加载中'**
  String get commonLoading;

  /// No description provided for @homeDrawerSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索全部对话'**
  String get homeDrawerSearchHint;

  /// No description provided for @homeDrawerClearSearch.
  ///
  /// In zh, this message translates to:
  /// **'清空搜索'**
  String get homeDrawerClearSearch;

  /// No description provided for @themeModeTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题模式'**
  String get themeModeTitle;

  /// No description provided for @themeModeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'切换浅色、深色或跟随系统外观'**
  String get themeModeSubtitle;

  /// No description provided for @themeModeLight.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get themeModeDark;

  /// No description provided for @themeModeSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统'**
  String get themeModeSystem;

  /// No description provided for @themePresetTitle.
  ///
  /// In zh, this message translates to:
  /// **'主题预设'**
  String get themePresetTitle;

  /// No description provided for @themePresetSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'适用于浅色和深色的完整外观'**
  String get themePresetSubtitle;

  /// No description provided for @themePresetOriginal.
  ///
  /// In zh, this message translates to:
  /// **'原始'**
  String get themePresetOriginal;

  /// No description provided for @themePresetTrueBlack.
  ///
  /// In zh, this message translates to:
  /// **'纯黑'**
  String get themePresetTrueBlack;

  /// No description provided for @themePresetPink.
  ///
  /// In zh, this message translates to:
  /// **'粉色'**
  String get themePresetPink;

  /// No description provided for @themePresetOcean.
  ///
  /// In zh, this message translates to:
  /// **'海洋'**
  String get themePresetOcean;

  /// No description provided for @themePresetForest.
  ///
  /// In zh, this message translates to:
  /// **'森林'**
  String get themePresetForest;

  /// No description provided for @themePresetSunset.
  ///
  /// In zh, this message translates to:
  /// **'日落'**
  String get themePresetSunset;

  /// No description provided for @themeAccentTitle.
  ///
  /// In zh, this message translates to:
  /// **'强调色'**
  String get themeAccentTitle;

  /// No description provided for @themeAccentSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自动调整明度以保持文字清晰'**
  String get themeAccentSubtitle;

  /// No description provided for @themeAccentHexLabel.
  ///
  /// In zh, this message translates to:
  /// **'十六进制颜色'**
  String get themeAccentHexLabel;

  /// No description provided for @themeAccentHexError.
  ///
  /// In zh, this message translates to:
  /// **'请输入 6 位十六进制数，例如 #2C7FEB'**
  String get themeAccentHexError;

  /// No description provided for @themeResetTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认主题'**
  String get themeResetTitle;

  /// No description provided for @lookTextScaleTitle.
  ///
  /// In zh, this message translates to:
  /// **'界面文字大小'**
  String get lookTextScaleTitle;

  /// No description provided for @lookTextScaleSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在系统字体大小的基础上缩放应用内所有文字'**
  String get lookTextScaleSubtitle;

  /// No description provided for @lookSpacingTitle.
  ///
  /// In zh, this message translates to:
  /// **'消息间距'**
  String get lookSpacingTitle;

  /// No description provided for @lookSpacingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天消息之间的距离'**
  String get lookSpacingSubtitle;

  /// No description provided for @lookSpacingComfortable.
  ///
  /// In zh, this message translates to:
  /// **'舒适'**
  String get lookSpacingComfortable;

  /// No description provided for @lookSpacingCompact.
  ///
  /// In zh, this message translates to:
  /// **'紧凑'**
  String get lookSpacingCompact;

  /// No description provided for @lookBubbleRadiusTitle.
  ///
  /// In zh, this message translates to:
  /// **'气泡圆角'**
  String get lookBubbleRadiusTitle;

  /// No description provided for @lookBubbleRadiusSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'你的消息气泡的圆角大小'**
  String get lookBubbleRadiusSubtitle;

  /// No description provided for @lookCodeSizeTitle.
  ///
  /// In zh, this message translates to:
  /// **'代码块文字大小'**
  String get lookCodeSizeTitle;

  /// No description provided for @lookCodeSizeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'相对于聊天文字大小'**
  String get lookCodeSizeSubtitle;

  /// No description provided for @lookShowTokensTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示 Token 用量'**
  String get lookShowTokensTitle;

  /// No description provided for @lookShowTokensSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在回答下方显示输入、输出和缓存数量'**
  String get lookShowTokensSubtitle;

  /// No description provided for @lookShowTimesTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示回答时间'**
  String get lookShowTimesTitle;

  /// No description provided for @lookShowTimesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在回答下方显示耗时和完成时间'**
  String get lookShowTimesSubtitle;

  /// No description provided for @lookResetTitle.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认文字与聊天外观'**
  String get lookResetTitle;

  /// No description provided for @languageTitle.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get languageTitle;

  /// No description provided for @languageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'设置应用界面、Agent 提示词与工具文案的显示语言'**
  String get languageSubtitle;

  /// No description provided for @languageFollowSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get languageFollowSystem;

  /// No description provided for @languageZhHans.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get languageZhHans;

  /// No description provided for @languageEnglish.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languagePortugueseBr.
  ///
  /// In zh, this message translates to:
  /// **'Português (Brasil)'**
  String get languagePortugueseBr;

  /// No description provided for @languageArabic.
  ///
  /// In zh, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @settingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// No description provided for @settingsSectionModelMemory.
  ///
  /// In zh, this message translates to:
  /// **'模型与记忆'**
  String get settingsSectionModelMemory;

  /// No description provided for @settingsSectionServiceEnvironment.
  ///
  /// In zh, this message translates to:
  /// **'服务与环境'**
  String get settingsSectionServiceEnvironment;

  /// No description provided for @settingsSectionExperienceAppearance.
  ///
  /// In zh, this message translates to:
  /// **'体验与外观'**
  String get settingsSectionExperienceAppearance;

  /// No description provided for @settingsSectionPermissionInfo.
  ///
  /// In zh, this message translates to:
  /// **'权限与信息'**
  String get settingsSectionPermissionInfo;

  /// No description provided for @settingsModelProviderTitle.
  ///
  /// In zh, this message translates to:
  /// **'模型提供商'**
  String get settingsModelProviderTitle;

  /// No description provided for @settingsModelProviderSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'配置模型地址、密钥与模型列表'**
  String get settingsModelProviderSubtitle;

  /// No description provided for @settingsSceneModelTitle.
  ///
  /// In zh, this message translates to:
  /// **'场景模型配置'**
  String get settingsSceneModelTitle;

  /// No description provided for @settingsSceneModelSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'按场景绑定模型，未绑定场景使用默认模型'**
  String get settingsSceneModelSubtitle;

  /// No description provided for @settingsWorkspaceMemoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 记忆配置'**
  String get settingsWorkspaceMemoryTitle;

  /// No description provided for @settingsWorkspaceMemoryLoading.
  ///
  /// In zh, this message translates to:
  /// **'加载中...'**
  String get settingsWorkspaceMemoryLoading;

  /// No description provided for @settingsWorkspaceMemoryEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用 workspace 记忆（嵌入检索可用）'**
  String get settingsWorkspaceMemoryEnabled;

  /// No description provided for @settingsWorkspaceMemoryLexical.
  ///
  /// In zh, this message translates to:
  /// **'使用 workspace 记忆（当前为词法检索）'**
  String get settingsWorkspaceMemoryLexical;

  /// No description provided for @settingsMcpToolsTitle.
  ///
  /// In zh, this message translates to:
  /// **'MCP 工具'**
  String get settingsMcpToolsTitle;

  /// No description provided for @settingsMcpToolsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'添加、启停和管理远端 MCP 服务'**
  String get settingsMcpToolsSubtitle;

  /// No description provided for @settingsLocalServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机服务'**
  String get settingsLocalServiceTitle;

  /// No description provided for @settingsLocalServiceSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'在局域网内访问小万 MCP 和 webchat 服务'**
  String get settingsLocalServiceSubtitle;

  /// No description provided for @settingsAlpineTitle.
  ///
  /// In zh, this message translates to:
  /// **'终端环境'**
  String get settingsAlpineTitle;

  /// No description provided for @settingsAlpineSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'选择并管理应用内 Alpine 或 Ubuntu 终端系统'**
  String get settingsAlpineSubtitle;

  /// No description provided for @settingsHideRecentsTitle.
  ///
  /// In zh, this message translates to:
  /// **'后台隐藏'**
  String get settingsHideRecentsTitle;

  /// No description provided for @settingsHideRecentsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开启后应用将从最近任务列表中隐藏'**
  String get settingsHideRecentsSubtitle;

  /// No description provided for @settingsAssistantTitle.
  ///
  /// In zh, this message translates to:
  /// **'默认数字助理'**
  String get settingsAssistantTitle;

  /// No description provided for @settingsAssistantSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'从系统手势或按键启动语音助手'**
  String get settingsAssistantSubtitle;

  /// No description provided for @settingsAssistantSelected.
  ///
  /// In zh, this message translates to:
  /// **'已选择'**
  String get settingsAssistantSelected;

  /// No description provided for @settingsAssistantNotSelected.
  ///
  /// In zh, this message translates to:
  /// **'未选择'**
  String get settingsAssistantNotSelected;

  /// No description provided for @settingsAssistantNote.
  ///
  /// In zh, this message translates to:
  /// **'Android 会向默认数字助理授予短信和通话记录权限。不支持语音唤醒词。'**
  String get settingsAssistantNote;

  /// No description provided for @settingsAssistantOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开系统助理设置'**
  String get settingsAssistantOpenFailed;

  /// No description provided for @settingsRecentConversationsOnlyTitle.
  ///
  /// In zh, this message translates to:
  /// **'仅显示近7天会话'**
  String get settingsRecentConversationsOnlyTitle;

  /// No description provided for @settingsRecentConversationsOnlySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'自动归档超过 7 天未更新的会话，减少侧边栏加载卡顿'**
  String get settingsRecentConversationsOnlySubtitle;

  /// No description provided for @settingsAlarmTitle.
  ///
  /// In zh, this message translates to:
  /// **'闹钟设置'**
  String get settingsAlarmTitle;

  /// No description provided for @settingsAlarmSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'配置默认铃声、本地 mp3 或 mp3 直链'**
  String get settingsAlarmSubtitle;

  /// No description provided for @settingsAppearanceTitle.
  ///
  /// In zh, this message translates to:
  /// **'外观设置'**
  String get settingsAppearanceTitle;

  /// No description provided for @settingsAppearanceSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'配置主题模式、语言、共享背景图、聊天字号和文本颜色'**
  String get settingsAppearanceSubtitle;

  /// No description provided for @settingsVibrationTitle.
  ///
  /// In zh, this message translates to:
  /// **'振动反馈'**
  String get settingsVibrationTitle;

  /// No description provided for @settingsVibrationSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'执行任务时，通过振动进行操作提醒'**
  String get settingsVibrationSubtitle;

  /// No description provided for @settingsIndependentSendButtonTitle.
  ///
  /// In zh, this message translates to:
  /// **'使用独立的发送按钮'**
  String get settingsIndependentSendButtonTitle;

  /// No description provided for @settingsIndependentSendButtonSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开启后，聊天页键盘回车为换行；关闭后，回车直接发送'**
  String get settingsIndependentSendButtonSubtitle;

  /// No description provided for @settingsHabitualHandTitle.
  ///
  /// In zh, this message translates to:
  /// **'惯用手'**
  String get settingsHabitualHandTitle;

  /// No description provided for @settingsHabitualHandSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'影响聊天历史记录的侧滑菜单方向'**
  String get settingsHabitualHandSubtitle;

  /// No description provided for @settingsHabitualHandLeft.
  ///
  /// In zh, this message translates to:
  /// **'左手'**
  String get settingsHabitualHandLeft;

  /// No description provided for @settingsHabitualHandRight.
  ///
  /// In zh, this message translates to:
  /// **'右手'**
  String get settingsHabitualHandRight;

  /// No description provided for @settingsAboutTitle.
  ///
  /// In zh, this message translates to:
  /// **'关于小万'**
  String get settingsAboutTitle;

  /// No description provided for @settingsHideRecentsFailed.
  ///
  /// In zh, this message translates to:
  /// **'设置后台隐藏失败'**
  String get settingsHideRecentsFailed;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'设置失败'**
  String get settingsSaveFailed;

  /// No description provided for @settingsMcpEnabledToast.
  ///
  /// In zh, this message translates to:
  /// **'MCP 已开启：{endpoint}'**
  String settingsMcpEnabledToast(Object endpoint);

  /// No description provided for @settingsMcpDisabledToast.
  ///
  /// In zh, this message translates to:
  /// **'MCP 已关闭'**
  String get settingsMcpDisabledToast;

  /// No description provided for @settingsMcpToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'MCP 开关失败'**
  String get settingsMcpToggleFailed;

  /// No description provided for @settingsCopiedAddress.
  ///
  /// In zh, this message translates to:
  /// **'已复制访问地址'**
  String get settingsCopiedAddress;

  /// No description provided for @settingsCopiedToken.
  ///
  /// In zh, this message translates to:
  /// **'已复制 Token'**
  String get settingsCopiedToken;

  /// No description provided for @settingsTokenRefreshed.
  ///
  /// In zh, this message translates to:
  /// **'已刷新 Token'**
  String get settingsTokenRefreshed;

  /// No description provided for @settingsTokenRefreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'刷新 Token 失败'**
  String get settingsTokenRefreshFailed;

  /// No description provided for @settingsMcpLocalService.
  ///
  /// In zh, this message translates to:
  /// **'本机服务'**
  String get settingsMcpLocalService;

  /// No description provided for @settingsWebUiFirstUse.
  ///
  /// In zh, this message translates to:
  /// **'手机首次联网下载 WebUI 后，无需外网即可在局域网内打开。'**
  String get settingsWebUiFirstUse;

  /// No description provided for @settingsWebUiPreparing.
  ///
  /// In zh, this message translates to:
  /// **'正在准备 WebUI'**
  String get settingsWebUiPreparing;

  /// No description provided for @settingsWebUiDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载 WebUI'**
  String get settingsWebUiDownloading;

  /// No description provided for @settingsWebUiVerifying.
  ///
  /// In zh, this message translates to:
  /// **'正在校验 WebUI'**
  String get settingsWebUiVerifying;

  /// No description provided for @settingsWebUiReady.
  ///
  /// In zh, this message translates to:
  /// **'WebUI 已就绪'**
  String get settingsWebUiReady;

  /// No description provided for @settingsWebUiOffline.
  ///
  /// In zh, this message translates to:
  /// **'无需外网，即可在局域网内访问。'**
  String get settingsWebUiOffline;

  /// No description provided for @settingsWebUiFailed.
  ///
  /// In zh, this message translates to:
  /// **'WebUI 下载或校验失败'**
  String get settingsWebUiFailed;

  /// No description provided for @settingsWebUiRetryHint.
  ///
  /// In zh, this message translates to:
  /// **'请检查网络和存储空间，或切换安装包下载源。'**
  String get settingsWebUiRetryHint;

  /// No description provided for @settingsWebUiPrevious.
  ///
  /// In zh, this message translates to:
  /// **'仍可使用已缓存的版本。'**
  String get settingsWebUiPrevious;

  /// No description provided for @settingsMcpAddress.
  ///
  /// In zh, this message translates to:
  /// **'地址'**
  String get settingsMcpAddress;

  /// No description provided for @settingsMcpToken.
  ///
  /// In zh, this message translates to:
  /// **'Token'**
  String get settingsMcpToken;

  /// No description provided for @settingsNotGenerated.
  ///
  /// In zh, this message translates to:
  /// **'未生成'**
  String get settingsNotGenerated;

  /// No description provided for @settingsCopyAddress.
  ///
  /// In zh, this message translates to:
  /// **'复制地址'**
  String get settingsCopyAddress;

  /// No description provided for @settingsCopyToken.
  ///
  /// In zh, this message translates to:
  /// **'复制 Token'**
  String get settingsCopyToken;

  /// No description provided for @settingsRefreshToken.
  ///
  /// In zh, this message translates to:
  /// **'刷新 Token'**
  String get settingsRefreshToken;

  /// No description provided for @settingsSetToken.
  ///
  /// In zh, this message translates to:
  /// **'设置 Token'**
  String get settingsSetToken;

  /// No description provided for @settingsTokenHint.
  ///
  /// In zh, this message translates to:
  /// **'输入新的 Token'**
  String get settingsTokenHint;

  /// No description provided for @settingsTokenNotice.
  ///
  /// In zh, this message translates to:
  /// **'建议使用长随机串。更改后，客户端需用新 Token 重新连接。'**
  String get settingsTokenNotice;

  /// No description provided for @settingsTokenInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入英文字母、数字或 - . _ ~ + /，等号只能放在末尾。'**
  String get settingsTokenInvalid;

  /// No description provided for @settingsTokenSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存 Token'**
  String get settingsTokenSaved;

  /// No description provided for @dialogSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get dialogSave;

  /// No description provided for @settingsShowToken.
  ///
  /// In zh, this message translates to:
  /// **'显示 Token'**
  String get settingsShowToken;

  /// No description provided for @settingsHideToken.
  ///
  /// In zh, this message translates to:
  /// **'隐藏 Token'**
  String get settingsHideToken;

  /// No description provided for @settingsMcpSecurityNotice.
  ///
  /// In zh, this message translates to:
  /// **'请在同一局域网内使用 Authorization: Bearer <Token> 调用本机 MCP 服务，避免将地址或 Token 暴露到公网。'**
  String get settingsMcpSecurityNotice;

  /// No description provided for @settingsInstalledAppsPermissionFailed.
  ///
  /// In zh, this message translates to:
  /// **'请求应用列表权限失败'**
  String get settingsInstalledAppsPermissionFailed;

  /// No description provided for @appearanceTitle.
  ///
  /// In zh, this message translates to:
  /// **'外观设置'**
  String get appearanceTitle;

  /// No description provided for @appearanceAppIconTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用图标'**
  String get appearanceAppIconTitle;

  /// No description provided for @appearanceAppIconSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'同步更换桌面图标、开屏动画和应用内图标。'**
  String get appearanceAppIconSubtitle;

  /// No description provided for @appearanceAppIconSparkle.
  ///
  /// In zh, this message translates to:
  /// **'灵光星芒'**
  String get appearanceAppIconSparkle;

  /// No description provided for @appearanceAppIconDot.
  ///
  /// In zh, this message translates to:
  /// **'在线圆点'**
  String get appearanceAppIconDot;

  /// No description provided for @appearanceAppIconCursor.
  ///
  /// In zh, this message translates to:
  /// **'终端光标'**
  String get appearanceAppIconCursor;

  /// No description provided for @appearanceAppIconWave.
  ///
  /// In zh, this message translates to:
  /// **'倾听声波'**
  String get appearanceAppIconWave;

  /// No description provided for @appearanceAppIconOpen.
  ///
  /// In zh, this message translates to:
  /// **'纯净断口'**
  String get appearanceAppIconOpen;

  /// No description provided for @appearanceAppIconClassic.
  ///
  /// In zh, this message translates to:
  /// **'经典侧耳'**
  String get appearanceAppIconClassic;

  /// No description provided for @appearanceAppIconDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get appearanceAppIconDefault;

  /// No description provided for @appearanceAppIconUpdateFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法更换应用图标，请重试。'**
  String get appearanceAppIconUpdateFailed;

  /// No description provided for @appearanceAutoSaving.
  ///
  /// In zh, this message translates to:
  /// **'正在自动保存…'**
  String get appearanceAutoSaving;

  /// No description provided for @appearanceAutosaveHint.
  ///
  /// In zh, this message translates to:
  /// **'更改会自动保存'**
  String get appearanceAutosaveHint;

  /// No description provided for @appearanceBackgroundSource.
  ///
  /// In zh, this message translates to:
  /// **'背景来源'**
  String get appearanceBackgroundSource;

  /// No description provided for @appearancePreview.
  ///
  /// In zh, this message translates to:
  /// **'效果预览'**
  String get appearancePreview;

  /// No description provided for @appearanceAdjustments.
  ///
  /// In zh, this message translates to:
  /// **'效果调整'**
  String get appearanceAdjustments;

  /// No description provided for @appearancePreviewChat.
  ///
  /// In zh, this message translates to:
  /// **'聊天'**
  String get appearancePreviewChat;

  /// No description provided for @appearancePreviewWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'工作区'**
  String get appearancePreviewWorkspace;

  /// No description provided for @appearanceEnableBackground.
  ///
  /// In zh, this message translates to:
  /// **'启用背景图'**
  String get appearanceEnableBackground;

  /// No description provided for @appearanceEnableBackgroundSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'同时作用于聊天页和 Workspace 页面，并自动保存'**
  String get appearanceEnableBackgroundSubtitle;

  /// No description provided for @appearanceSourceLocal.
  ///
  /// In zh, this message translates to:
  /// **'本地图片'**
  String get appearanceSourceLocal;

  /// No description provided for @appearanceSourceRemote.
  ///
  /// In zh, this message translates to:
  /// **'图片直链'**
  String get appearanceSourceRemote;

  /// No description provided for @appearanceNoLocalImage.
  ///
  /// In zh, this message translates to:
  /// **'尚未选择本地图片'**
  String get appearanceNoLocalImage;

  /// No description provided for @appearancePickImage.
  ///
  /// In zh, this message translates to:
  /// **'选择图片'**
  String get appearancePickImage;

  /// No description provided for @appearanceRepickImage.
  ///
  /// In zh, this message translates to:
  /// **'重新选择'**
  String get appearanceRepickImage;

  /// No description provided for @appearanceRemoteImageUrl.
  ///
  /// In zh, this message translates to:
  /// **'图片直链'**
  String get appearanceRemoteImageUrl;

  /// No description provided for @appearanceRemoteImageUrlHint.
  ///
  /// In zh, this message translates to:
  /// **'https://example.com/background.jpg'**
  String get appearanceRemoteImageUrlHint;

  /// No description provided for @appearanceBackgroundBlur.
  ///
  /// In zh, this message translates to:
  /// **'背景柔化'**
  String get appearanceBackgroundBlur;

  /// No description provided for @appearanceBackgroundBlurSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'调节图片上方蒙版的柔化程度'**
  String get appearanceBackgroundBlurSubtitle;

  /// No description provided for @appearanceOverlayIntensity.
  ///
  /// In zh, this message translates to:
  /// **'蒙版强度'**
  String get appearanceOverlayIntensity;

  /// No description provided for @appearanceOverlayIntensitySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'增强统一蒙版，让页面元素更干净'**
  String get appearanceOverlayIntensitySubtitle;

  /// No description provided for @appearanceOverlayBrightness.
  ///
  /// In zh, this message translates to:
  /// **'蒙版明暗'**
  String get appearanceOverlayBrightness;

  /// No description provided for @appearanceOverlayBrightnessSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'提亮或压暗蒙版，不会直接修改原图'**
  String get appearanceOverlayBrightnessSubtitle;

  /// No description provided for @appearanceChatTextSize.
  ///
  /// In zh, this message translates to:
  /// **'聊天文本大小'**
  String get appearanceChatTextSize;

  /// No description provided for @appearanceChatTextSizeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'仅调整用户消息、AI 回复与思考区字号'**
  String get appearanceChatTextSizeSubtitle;

  /// No description provided for @appearanceTextColorTitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天文本颜色'**
  String get appearanceTextColorTitle;

  /// No description provided for @appearanceTextColorSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'默认会自动跟随背景明暗，也可以改成固定颜色'**
  String get appearanceTextColorSubtitle;

  /// No description provided for @appearanceTextColorAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get appearanceTextColorAuto;

  /// No description provided for @appearanceCustomColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'自定义色号'**
  String get appearanceCustomColorLabel;

  /// No description provided for @appearanceCustomColorHint.
  ///
  /// In zh, this message translates to:
  /// **'#FFFFFF 或 #FF112233'**
  String get appearanceCustomColorHint;

  /// No description provided for @appearancePreviewTip.
  ///
  /// In zh, this message translates to:
  /// **'图片可直接在上方预览里拖动和双指缩放，预览会尽量贴近实际效果。'**
  String get appearancePreviewTip;

  /// No description provided for @appearanceColorWhite.
  ///
  /// In zh, this message translates to:
  /// **'白'**
  String get appearanceColorWhite;

  /// No description provided for @appearanceColorDarkGray.
  ///
  /// In zh, this message translates to:
  /// **'深灰'**
  String get appearanceColorDarkGray;

  /// No description provided for @appearanceColorLightBlue.
  ///
  /// In zh, this message translates to:
  /// **'浅蓝'**
  String get appearanceColorLightBlue;

  /// No description provided for @appearanceColorNavy.
  ///
  /// In zh, this message translates to:
  /// **'藏蓝'**
  String get appearanceColorNavy;

  /// No description provided for @appearanceColorTeal.
  ///
  /// In zh, this message translates to:
  /// **'青绿'**
  String get appearanceColorTeal;

  /// No description provided for @appearanceColorWarmYellow.
  ///
  /// In zh, this message translates to:
  /// **'暖黄'**
  String get appearanceColorWarmYellow;

  /// No description provided for @appearanceInvalidHttpUrl.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) 图片直链'**
  String get appearanceInvalidHttpUrl;

  /// No description provided for @appearanceInvalidHexColor.
  ///
  /// In zh, this message translates to:
  /// **'请输入 #RRGGBB 或 #AARRGGBB'**
  String get appearanceInvalidHexColor;

  /// No description provided for @appearanceInvalidHexColorFormat.
  ///
  /// In zh, this message translates to:
  /// **'色号格式不正确'**
  String get appearanceInvalidHexColorFormat;

  /// No description provided for @appearancePickImageFailed.
  ///
  /// In zh, this message translates to:
  /// **'选择图片失败：{error}'**
  String appearancePickImageFailed(Object error);

  /// No description provided for @appearancePickLocalImageFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先选择本地图片'**
  String get appearancePickLocalImageFirst;

  /// No description provided for @appearanceLocalImageMissing.
  ///
  /// In zh, this message translates to:
  /// **'本地图片不存在，请重新选择'**
  String get appearanceLocalImageMissing;

  /// No description provided for @appearanceAutosaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'自动保存失败：{error}'**
  String appearanceAutosaveFailed(Object error);

  /// No description provided for @chatToolCalling.
  ///
  /// In zh, this message translates to:
  /// **'正在调用工具'**
  String get chatToolCalling;

  /// No description provided for @chatFallbackReply.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法生成回复，请重试。'**
  String get chatFallbackReply;

  /// No description provided for @chatPermissionRequired.
  ///
  /// In zh, this message translates to:
  /// **'执行任务前需要先开启权限'**
  String get chatPermissionRequired;

  /// No description provided for @chatPermissionRequiredWithNames.
  ///
  /// In zh, this message translates to:
  /// **'执行任务前，请先开启：{names}'**
  String chatPermissionRequiredWithNames(Object names);

  /// No description provided for @chatRecentTerminalOutputNotice.
  ///
  /// In zh, this message translates to:
  /// **'[只显示最近的部分终端输出]\n'**
  String get chatRecentTerminalOutputNotice;

  /// No description provided for @chatUserPrefix.
  ///
  /// In zh, this message translates to:
  /// **'用户: {text}\n'**
  String chatUserPrefix(Object text);

  /// No description provided for @permissionOverlay.
  ///
  /// In zh, this message translates to:
  /// **'悬浮窗权限'**
  String get permissionOverlay;

  /// No description provided for @permissionInstalledApps.
  ///
  /// In zh, this message translates to:
  /// **'应用列表读取权限'**
  String get permissionInstalledApps;

  /// No description provided for @permissionPublicStorage.
  ///
  /// In zh, this message translates to:
  /// **'公共文件访问'**
  String get permissionPublicStorage;

  /// No description provided for @browserOverlayTitle.
  ///
  /// In zh, this message translates to:
  /// **'Agent Browser'**
  String get browserOverlayTitle;

  /// No description provided for @browserOverlayClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭浏览器窗口'**
  String get browserOverlayClose;

  /// No description provided for @browserOverlayUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前平台暂不支持浏览器工具视图'**
  String get browserOverlayUnsupported;

  /// No description provided for @networkErrorMessage.
  ///
  /// In zh, this message translates to:
  /// **'抱歉，刚刚网络开小差了。再发一次试试？'**
  String get networkErrorMessage;

  /// No description provided for @rateLimitErrorMessage.
  ///
  /// In zh, this message translates to:
  /// **'小万忙不过来了，等会儿再试试吧'**
  String get rateLimitErrorMessage;

  /// No description provided for @chatHistoryArchivedTitle.
  ///
  /// In zh, this message translates to:
  /// **'归档对话'**
  String get chatHistoryArchivedTitle;

  /// No description provided for @chatHistoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天记录'**
  String get chatHistoryTitle;

  /// No description provided for @chatHistoryNoArchived.
  ///
  /// In zh, this message translates to:
  /// **'暂无归档对话'**
  String get chatHistoryNoArchived;

  /// No description provided for @chatHistoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无聊天记录'**
  String get chatHistoryEmpty;

  /// No description provided for @chatHistoryArchivedToast.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get chatHistoryArchivedToast;

  /// No description provided for @chatHistoryUnarchivedToast.
  ///
  /// In zh, this message translates to:
  /// **'已移出归档'**
  String get chatHistoryUnarchivedToast;

  /// No description provided for @chatHistoryArchiveFailed.
  ///
  /// In zh, this message translates to:
  /// **'归档对话失败'**
  String get chatHistoryArchiveFailed;

  /// No description provided for @chatHistoryUnarchiveFailed.
  ///
  /// In zh, this message translates to:
  /// **'移出归档失败'**
  String get chatHistoryUnarchiveFailed;

  /// No description provided for @chatHistoryArchiveHint.
  ///
  /// In zh, this message translates to:
  /// **'左滑对话即可归档'**
  String get chatHistoryArchiveHint;

  /// No description provided for @homeDrawerArchive.
  ///
  /// In zh, this message translates to:
  /// **'归档对话'**
  String get homeDrawerArchive;

  /// No description provided for @homeDrawerNewChat.
  ///
  /// In zh, this message translates to:
  /// **'新对话'**
  String get homeDrawerNewChat;

  /// No description provided for @webchatNoChats.
  ///
  /// In zh, this message translates to:
  /// **'开始一个新的对话吧'**
  String get webchatNoChats;

  /// No description provided for @memoryCenterTitle.
  ///
  /// In zh, this message translates to:
  /// **'记忆中心'**
  String get memoryCenterTitle;

  /// No description provided for @memoryShortTermTitle.
  ///
  /// In zh, this message translates to:
  /// **'短期记忆'**
  String get memoryShortTermTitle;

  /// No description provided for @memoryLongTermTitle.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆'**
  String get memoryLongTermTitle;

  /// No description provided for @memoryNoShortTerm.
  ///
  /// In zh, this message translates to:
  /// **'还没有短期记忆'**
  String get memoryNoShortTerm;

  /// No description provided for @memoryNoShortTermDesc.
  ///
  /// In zh, this message translates to:
  /// **'会话中的过程性信息会沉淀到短期记忆，并在后续整理后转入长期记忆。'**
  String get memoryNoShortTermDesc;

  /// No description provided for @memoryFilteredNoShortTerm.
  ///
  /// In zh, this message translates to:
  /// **'当前筛选下还没有短期记忆'**
  String get memoryFilteredNoShortTerm;

  /// No description provided for @memoryFilteredNoShortTermDesc.
  ///
  /// In zh, this message translates to:
  /// **'稍后再来看看，新的短期记忆会逐步出现。'**
  String get memoryFilteredNoShortTermDesc;

  /// No description provided for @memoryNoLongTerm.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆还未初始化'**
  String get memoryNoLongTerm;

  /// No description provided for @memoryNoLongTermDesc.
  ///
  /// In zh, this message translates to:
  /// **'记忆能力启用后，你的跨会话长期记忆会在这里持续沉淀。'**
  String get memoryNoLongTermDesc;

  /// No description provided for @memoryDeleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定删除吗？'**
  String get memoryDeleteConfirmTitle;

  /// No description provided for @memoryDeleteWarning.
  ///
  /// In zh, this message translates to:
  /// **'删除后该内容将不可找回'**
  String get memoryDeleteWarning;

  /// No description provided for @memoryEditDisabled.
  ///
  /// In zh, this message translates to:
  /// **'短期记忆暂不支持编辑'**
  String get memoryEditDisabled;

  /// No description provided for @memoryDeleteDisabled.
  ///
  /// In zh, this message translates to:
  /// **'短期记忆暂不支持删除'**
  String get memoryDeleteDisabled;

  /// No description provided for @memoryGreeting.
  ///
  /// In zh, this message translates to:
  /// **'你好呀，\n欢迎回来，我们会在这里慢慢整理你的记忆。'**
  String get memoryGreeting;

  /// No description provided for @memorySelectedCount.
  ///
  /// In zh, this message translates to:
  /// **'已选择{n}项'**
  String memorySelectedCount(Object n);

  /// No description provided for @memoryDeselectAll.
  ///
  /// In zh, this message translates to:
  /// **'全不选'**
  String get memoryDeselectAll;

  /// No description provided for @memoryEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑记忆'**
  String get memoryEditTitle;

  /// No description provided for @memoryIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'记忆 ID'**
  String get memoryIdLabel;

  /// No description provided for @memoryMatchScore.
  ///
  /// In zh, this message translates to:
  /// **'匹配度'**
  String get memoryMatchScore;

  /// No description provided for @memoryAdditionalInfo.
  ///
  /// In zh, this message translates to:
  /// **'附加信息'**
  String get memoryAdditionalInfo;

  /// No description provided for @memoryAddLongTerm.
  ///
  /// In zh, this message translates to:
  /// **'新增长期记忆'**
  String get memoryAddLongTerm;

  /// No description provided for @memorySaveToLongTerm.
  ///
  /// In zh, this message translates to:
  /// **'保存到长期记忆'**
  String get memorySaveToLongTerm;

  /// No description provided for @memoryLongTermAdded.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆已新增'**
  String get memoryLongTermAdded;

  /// No description provided for @memoryEditLongTerm.
  ///
  /// In zh, this message translates to:
  /// **'编辑长期记忆'**
  String get memoryEditLongTerm;

  /// No description provided for @memorySaveChanges.
  ///
  /// In zh, this message translates to:
  /// **'保存修改'**
  String get memorySaveChanges;

  /// No description provided for @memoryDeleteLongTermConfirm.
  ///
  /// In zh, this message translates to:
  /// **'删除这条长期记忆？'**
  String get memoryDeleteLongTermConfirm;

  /// No description provided for @memoryLongTermDeleted.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆已删除'**
  String get memoryLongTermDeleted;

  /// No description provided for @memoryLongTermFailed.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆操作失败：{error}'**
  String memoryLongTermFailed(Object error);

  /// No description provided for @memoryNoMemories.
  ///
  /// In zh, this message translates to:
  /// **'暂无记忆'**
  String get memoryNoMemories;

  /// No description provided for @memoryNoMemoriesDesc.
  ///
  /// In zh, this message translates to:
  /// **'快去探索，添加喜欢的内容吧'**
  String get memoryNoMemoriesDesc;

  /// No description provided for @pluginMarketTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件市场'**
  String get pluginMarketTitle;

  /// No description provided for @pluginMarketEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用插件'**
  String get pluginMarketEmpty;

  /// No description provided for @pluginMarketEmptyDesc.
  ///
  /// In zh, this message translates to:
  /// **'官方插件接入后会显示在这里'**
  String get pluginMarketEmptyDesc;

  /// No description provided for @pluginInstall.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get pluginInstall;

  /// No description provided for @pluginUpdate.
  ///
  /// In zh, this message translates to:
  /// **'更新'**
  String get pluginUpdate;

  /// No description provided for @pluginUninstall.
  ///
  /// In zh, this message translates to:
  /// **'卸载'**
  String get pluginUninstall;

  /// No description provided for @pluginCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get pluginCancel;

  /// No description provided for @pluginNoDescription.
  ///
  /// In zh, this message translates to:
  /// **'暂无描述'**
  String get pluginNoDescription;

  /// No description provided for @pluginIncompatible.
  ///
  /// In zh, this message translates to:
  /// **'此插件与当前版本不兼容'**
  String get pluginIncompatible;

  /// No description provided for @pluginLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载插件市场失败'**
  String get pluginLoadFailed;

  /// No description provided for @pluginInstallFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件安装失败'**
  String get pluginInstallFailed;

  /// No description provided for @pluginUpdateFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件更新失败'**
  String get pluginUpdateFailed;

  /// No description provided for @pluginToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件启停失败'**
  String get pluginToggleFailed;

  /// No description provided for @pluginUninstallFailed.
  ///
  /// In zh, this message translates to:
  /// **'插件卸载失败'**
  String get pluginUninstallFailed;

  /// No description provided for @pluginUninstallTitle.
  ///
  /// In zh, this message translates to:
  /// **'卸载插件'**
  String get pluginUninstallTitle;

  /// No description provided for @pluginUninstallConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'确认卸载\"{name}\"？'**
  String pluginUninstallConfirmMsg(Object name);

  /// No description provided for @pluginInstalledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {name}'**
  String pluginInstalledMsg(Object name);

  /// No description provided for @pluginUpdatedMsg.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {name}'**
  String pluginUpdatedMsg(Object name);

  /// No description provided for @pluginEnabledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已启用 {name}'**
  String pluginEnabledMsg(Object name);

  /// No description provided for @pluginDisabledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已停用 {name}'**
  String pluginDisabledMsg(Object name);

  /// No description provided for @pluginUninstalledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已卸载 {name}'**
  String pluginUninstalledMsg(Object name);

  /// No description provided for @pluginKindBundledModule.
  ///
  /// In zh, this message translates to:
  /// **'内置模块'**
  String get pluginKindBundledModule;

  /// No description provided for @pluginKindRuntimeBundle.
  ///
  /// In zh, this message translates to:
  /// **'运行时包'**
  String get pluginKindRuntimeBundle;

  /// No description provided for @pluginKindCompanionApp.
  ///
  /// In zh, this message translates to:
  /// **'伴生应用'**
  String get pluginKindCompanionApp;

  /// No description provided for @pluginDetailTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件详情'**
  String get pluginDetailTitle;

  /// No description provided for @pluginSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索插件名称、描述或能力'**
  String get pluginSearchHint;

  /// No description provided for @pluginSearchEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未找到匹配的插件'**
  String get pluginSearchEmpty;

  /// No description provided for @pluginAboutTitle.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get pluginAboutTitle;

  /// No description provided for @pluginCapabilitiesTitle.
  ///
  /// In zh, this message translates to:
  /// **'能力'**
  String get pluginCapabilitiesTitle;

  /// No description provided for @pluginNoCapabilities.
  ///
  /// In zh, this message translates to:
  /// **'此插件未声明额外能力'**
  String get pluginNoCapabilities;

  /// No description provided for @pluginInformationTitle.
  ///
  /// In zh, this message translates to:
  /// **'信息'**
  String get pluginInformationTitle;

  /// No description provided for @pluginPublisherLabel.
  ///
  /// In zh, this message translates to:
  /// **'开发者'**
  String get pluginPublisherLabel;

  /// No description provided for @pluginVersionLabel.
  ///
  /// In zh, this message translates to:
  /// **'版本'**
  String get pluginVersionLabel;

  /// No description provided for @pluginTypeLabel.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get pluginTypeLabel;

  /// No description provided for @pluginDownloadSizeLabel.
  ///
  /// In zh, this message translates to:
  /// **'下载大小'**
  String get pluginDownloadSizeLabel;

  /// No description provided for @pluginInterfaceVersionLabel.
  ///
  /// In zh, this message translates to:
  /// **'接口版本'**
  String get pluginInterfaceVersionLabel;

  /// No description provided for @pluginStatusInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get pluginStatusInstalled;

  /// No description provided for @pluginStatusEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get pluginStatusEnabled;

  /// No description provided for @pluginStatusNotInstalled.
  ///
  /// In zh, this message translates to:
  /// **'未安装'**
  String get pluginStatusNotInstalled;

  /// No description provided for @pluginEnableTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用插件'**
  String get pluginEnableTitle;

  /// No description provided for @pluginEnableDescription.
  ///
  /// In zh, this message translates to:
  /// **'允许 Agent 使用此插件提供的能力'**
  String get pluginEnableDescription;

  /// No description provided for @pluginRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get pluginRetry;

  /// No description provided for @skillStoreTitle.
  ///
  /// In zh, this message translates to:
  /// **'技能仓库'**
  String get skillStoreTitle;

  /// No description provided for @skillBuiltin.
  ///
  /// In zh, this message translates to:
  /// **'内置'**
  String get skillBuiltin;

  /// No description provided for @skillOfficial.
  ///
  /// In zh, this message translates to:
  /// **'官方'**
  String get skillOfficial;

  /// No description provided for @skillUser.
  ///
  /// In zh, this message translates to:
  /// **'用户'**
  String get skillUser;

  /// No description provided for @skillInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已安装'**
  String get skillInstalled;

  /// No description provided for @skillNotInstalled.
  ///
  /// In zh, this message translates to:
  /// **'未安装'**
  String get skillNotInstalled;

  /// No description provided for @skillEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用中'**
  String get skillEnabled;

  /// No description provided for @skillDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已禁用'**
  String get skillDisabled;

  /// No description provided for @skillInstall.
  ///
  /// In zh, this message translates to:
  /// **'安装'**
  String get skillInstall;

  /// No description provided for @skillDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get skillDelete;

  /// No description provided for @skillEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无已接入的技能'**
  String get skillEmpty;

  /// No description provided for @skillNoDescription.
  ///
  /// In zh, this message translates to:
  /// **'暂无描述'**
  String get skillNoDescription;

  /// No description provided for @skillBuiltinRemovedDesc.
  ///
  /// In zh, this message translates to:
  /// **'该内置技能已从工作区移除，可随时重新安装。'**
  String get skillBuiltinRemovedDesc;

  /// No description provided for @skillDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除技能'**
  String get skillDeleteTitle;

  /// No description provided for @skillDeleteConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'确认删除\"{name}\"？'**
  String skillDeleteConfirmMsg(Object name);

  /// No description provided for @skillDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除'**
  String get skillDeleted;

  /// No description provided for @skillDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除失败'**
  String get skillDeleteFailed;

  /// No description provided for @skillInstalledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已安装 {name}'**
  String skillInstalledMsg(Object name);

  /// No description provided for @skillInstallFailed.
  ///
  /// In zh, this message translates to:
  /// **'安装失败'**
  String get skillInstallFailed;

  /// No description provided for @skillEnabledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已启用 {name}'**
  String skillEnabledMsg(Object name);

  /// No description provided for @skillDisabledMsg.
  ///
  /// In zh, this message translates to:
  /// **'已禁用 {name}'**
  String skillDisabledMsg(Object name);

  /// No description provided for @skillToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'切换失败'**
  String get skillToggleFailed;

  /// No description provided for @skillSyncOfficialTooltip.
  ///
  /// In zh, this message translates to:
  /// **'安装/更新官方 Skills'**
  String get skillSyncOfficialTooltip;

  /// No description provided for @skillSyncOfficialSuccess.
  ///
  /// In zh, this message translates to:
  /// **'官方 Skills 已同步（{count} 个）'**
  String skillSyncOfficialSuccess(Object count);

  /// No description provided for @skillSyncOfficialFailed.
  ///
  /// In zh, this message translates to:
  /// **'同步官方 Skills 失败'**
  String get skillSyncOfficialFailed;

  /// No description provided for @skillLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载技能仓库失败'**
  String get skillLoadFailed;

  /// No description provided for @modelProviderConfigTitle.
  ///
  /// In zh, this message translates to:
  /// **'Provider 配置'**
  String get modelProviderConfigTitle;

  /// No description provided for @modelProviderConfigDesc.
  ///
  /// In zh, this message translates to:
  /// **'新增、切换并维护模型服务提供商的名称、地址与密钥。'**
  String get modelProviderConfigDesc;

  /// No description provided for @modelProviderName.
  ///
  /// In zh, this message translates to:
  /// **'Provider 名称'**
  String get modelProviderName;

  /// No description provided for @modelProviderNameHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：DeepSeek'**
  String get modelProviderNameHint;

  /// No description provided for @modelProviderBaseUrlHint.
  ///
  /// In zh, this message translates to:
  /// **'末尾加 # 可禁用自动补全请求路径'**
  String get modelProviderBaseUrlHint;

  /// No description provided for @modelProviderApiKeyHint.
  ///
  /// In zh, this message translates to:
  /// **'未填写 API Key 时，会以无鉴权方式请求 Provider。'**
  String get modelProviderApiKeyHint;

  /// No description provided for @modelListTitle.
  ///
  /// In zh, this message translates to:
  /// **'模型列表'**
  String get modelListTitle;

  /// No description provided for @modelListDesc.
  ///
  /// In zh, this message translates to:
  /// **'支持手动补充模型，也可从当前 Provider 拉取远端模型清单。'**
  String get modelListDesc;

  /// No description provided for @modelListCount.
  ///
  /// In zh, this message translates to:
  /// **'共 {count} 个模型'**
  String modelListCount(Object count);

  /// No description provided for @modelAddPrompt.
  ///
  /// In zh, this message translates to:
  /// **'请添加模型！'**
  String get modelAddPrompt;

  /// No description provided for @modelBuiltinProvider.
  ///
  /// In zh, this message translates to:
  /// **'内置 Provider'**
  String get modelBuiltinProvider;

  /// No description provided for @modelIdEmpty.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID 不能为空且不能以 scene. 开头'**
  String get modelIdEmpty;

  /// No description provided for @modelAlreadyExists.
  ///
  /// In zh, this message translates to:
  /// **'模型已存在'**
  String get modelAlreadyExists;

  /// No description provided for @modelAdded.
  ///
  /// In zh, this message translates to:
  /// **'已添加模型'**
  String get modelAdded;

  /// No description provided for @modelDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除模型'**
  String get modelDeleted;

  /// No description provided for @modelDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除模型失败'**
  String get modelDeleteFailed;

  /// No description provided for @modelIdHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入模型 ID'**
  String get modelIdHint;

  /// No description provided for @modelAddProviderTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增 Provider'**
  String get modelAddProviderTitle;

  /// No description provided for @modelAddButton.
  ///
  /// In zh, this message translates to:
  /// **'新增'**
  String get modelAddButton;

  /// No description provided for @modelProviderAdded.
  ///
  /// In zh, this message translates to:
  /// **'已新增 Provider'**
  String get modelProviderAdded;

  /// No description provided for @modelProviderAddFailed.
  ///
  /// In zh, this message translates to:
  /// **'新增 Provider 失败：{error}'**
  String modelProviderAddFailed(Object error);

  /// No description provided for @modelDeleteProviderTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除 Provider'**
  String get modelDeleteProviderTitle;

  /// No description provided for @modelDeleteProviderMsg.
  ///
  /// In zh, this message translates to:
  /// **'确定删除\"{name}\"吗？场景绑定会保留，但需要重新选择可用 Provider。'**
  String modelDeleteProviderMsg(Object name);

  /// No description provided for @modelProviderDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除 Provider'**
  String get modelProviderDeleted;

  /// No description provided for @modelProviderDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除 Provider 失败：{error}'**
  String modelProviderDeleteFailed(Object error);

  /// No description provided for @modelProviderLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载模型提供商配置失败'**
  String get modelProviderLoadFailed;

  /// No description provided for @modelProviderSwitchFailed.
  ///
  /// In zh, this message translates to:
  /// **'切换 Provider 失败：{error}'**
  String modelProviderSwitchFailed(Object error);

  /// No description provided for @modelProviderBaseUrlRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先填写 Base URL'**
  String get modelProviderBaseUrlRequired;

  /// No description provided for @modelProviderInvalidBaseUrl.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http(s) Base URL'**
  String get modelProviderInvalidBaseUrl;

  /// No description provided for @modelProviderAdvancedSummary.
  ///
  /// In zh, this message translates to:
  /// **'完整请求地址、自定义请求头、请求选项'**
  String get modelProviderAdvancedSummary;

  /// No description provided for @modelProviderRequestOptions.
  ///
  /// In zh, this message translates to:
  /// **'请求选项'**
  String get modelProviderRequestOptions;

  /// No description provided for @modelProviderRequestOptionDefault.
  ///
  /// In zh, this message translates to:
  /// **'留空则使用默认值'**
  String get modelProviderRequestOptionDefault;

  /// No description provided for @modelProviderRequestOptionsFixHint.
  ///
  /// In zh, this message translates to:
  /// **'请展开“高级设置”修正后再保存。'**
  String get modelProviderRequestOptionsFixHint;

  /// No description provided for @modelProviderExtraBodyLabel.
  ///
  /// In zh, this message translates to:
  /// **'额外请求字段（JSON）'**
  String get modelProviderExtraBodyLabel;

  /// No description provided for @modelProviderExtraBodyHelper.
  ///
  /// In zh, this message translates to:
  /// **'会添加到发往该服务商的每个请求中，并加密存储。'**
  String get modelProviderExtraBodyHelper;

  /// No description provided for @modelProviderExtraBodyUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'无法读取已保存的字段，留空则保持不变。'**
  String get modelProviderExtraBodyUnreadable;

  /// No description provided for @modelProviderExtraBodyInvalid.
  ///
  /// In zh, this message translates to:
  /// **'额外字段必须是有效的 JSON 对象'**
  String get modelProviderExtraBodyInvalid;

  /// No description provided for @modelProviderExtraBodyReserved.
  ///
  /// In zh, this message translates to:
  /// **'不能在此设置以下字段：{keys}'**
  String modelProviderExtraBodyReserved(Object keys);

  /// No description provided for @modelProviderTimeoutLabel.
  ///
  /// In zh, this message translates to:
  /// **'超时时间（秒）'**
  String get modelProviderTimeoutLabel;

  /// No description provided for @modelProviderTimeoutInvalid.
  ///
  /// In zh, this message translates to:
  /// **'超时时间必须是 1 到 3600 之间的整数'**
  String get modelProviderTimeoutInvalid;

  /// No description provided for @modelProviderMaxRetriesLabel.
  ///
  /// In zh, this message translates to:
  /// **'最大重试次数'**
  String get modelProviderMaxRetriesLabel;

  /// No description provided for @modelProviderMaxRetriesInvalid.
  ///
  /// In zh, this message translates to:
  /// **'最大重试次数必须是 0 到 5 之间的整数'**
  String get modelProviderMaxRetriesInvalid;

  /// No description provided for @modelProviderFetchedModels.
  ///
  /// In zh, this message translates to:
  /// **'已获取 {count} 个模型'**
  String modelProviderFetchedModels(Object count);

  /// No description provided for @modelProviderFetchingElapsed.
  ///
  /// In zh, this message translates to:
  /// **'正在获取模型… {seconds} 秒'**
  String modelProviderFetchingElapsed(int seconds);

  /// No description provided for @modelProviderFetchOutdated.
  ///
  /// In zh, this message translates to:
  /// **'获取期间连接已更改'**
  String get modelProviderFetchOutdated;

  /// No description provided for @modelProviderFetchAgain.
  ///
  /// In zh, this message translates to:
  /// **'重新获取'**
  String get modelProviderFetchAgain;

  /// No description provided for @modelProviderListHelp.
  ///
  /// In zh, this message translates to:
  /// **'显示该提供商为此密钥返回的模型。'**
  String get modelProviderListHelp;

  /// No description provided for @modelProviderEnableManyTitle.
  ///
  /// In zh, this message translates to:
  /// **'启用 {count} 个模型？'**
  String modelProviderEnableManyTitle(int count);

  /// No description provided for @modelProviderEnableManyMessage.
  ///
  /// In zh, this message translates to:
  /// **'这些模型将在场景和聊天中可用。'**
  String get modelProviderEnableManyMessage;

  /// No description provided for @modelProviderEnableManyConfirm.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get modelProviderEnableManyConfirm;

  /// No description provided for @modelProviderFetchFailed.
  ///
  /// In zh, this message translates to:
  /// **'拉取模型列表失败：{error}'**
  String modelProviderFetchFailed(Object error);

  /// No description provided for @sceneModelMapping.
  ///
  /// In zh, this message translates to:
  /// **'场景映射'**
  String get sceneModelMapping;

  /// No description provided for @sceneModelMappingDesc.
  ///
  /// In zh, this message translates to:
  /// **'按场景绑定 Provider 与模型，未绑定的场景会继续使用默认模型。'**
  String get sceneModelMappingDesc;

  /// No description provided for @sceneModelRefreshList.
  ///
  /// In zh, this message translates to:
  /// **'刷新模型列表'**
  String get sceneModelRefreshList;

  /// No description provided for @sceneModelSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'点击右侧按钮后，可按 Provider 搜索、折叠并选择模型；顶部搜索框固定不随列表滚动。'**
  String get sceneModelSearchHint;

  /// No description provided for @sceneModelNoScenes.
  ///
  /// In zh, this message translates to:
  /// **'暂无可配置场景'**
  String get sceneModelNoScenes;

  /// No description provided for @sceneModelLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载场景模型配置失败'**
  String get sceneModelLoadFailed;

  /// No description provided for @sceneModelPartialUpdateFailed.
  ///
  /// In zh, this message translates to:
  /// **'部分模型已更新，但这些 Provider 刷新失败：{profiles}'**
  String sceneModelPartialUpdateFailed(Object profiles);

  /// No description provided for @sceneModelUpdatedModels.
  ///
  /// In zh, this message translates to:
  /// **'已更新 {count} 个模型'**
  String sceneModelUpdatedModels(Object count);

  /// No description provided for @sceneModelRefreshFailed.
  ///
  /// In zh, this message translates to:
  /// **'刷新模型列表失败：{error}'**
  String sceneModelRefreshFailed(Object error);

  /// No description provided for @sceneModelInvalidModelId.
  ///
  /// In zh, this message translates to:
  /// **'模型 ID 不能以 scene. 开头'**
  String get sceneModelInvalidModelId;

  /// No description provided for @sceneModelBoundToast.
  ///
  /// In zh, this message translates to:
  /// **'已将 {scene} 绑定到 {model}'**
  String sceneModelBoundToast(Object scene, Object model);

  /// No description provided for @sceneModelSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存 {scene} 配置失败：{error}'**
  String sceneModelSaveFailed(Object scene, Object error);

  /// No description provided for @sceneModelBindingCleared.
  ///
  /// In zh, this message translates to:
  /// **'已清除 {scene} 的绑定'**
  String sceneModelBindingCleared(Object scene);

  /// No description provided for @sceneModelDefaultRestored.
  ///
  /// In zh, this message translates to:
  /// **'{scene} 已恢复为默认模型'**
  String sceneModelDefaultRestored(Object scene);

  /// No description provided for @sceneModelClearFailed.
  ///
  /// In zh, this message translates to:
  /// **'清除 {scene} 配置失败：{error}'**
  String sceneModelClearFailed(Object scene, Object error);

  /// No description provided for @modelsNoAvailableModels.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用模型'**
  String get modelsNoAvailableModels;

  /// No description provided for @alarmSaved.
  ///
  /// In zh, this message translates to:
  /// **'闹钟设置已保存'**
  String get alarmSaved;

  /// No description provided for @alarmRingtoneSource.
  ///
  /// In zh, this message translates to:
  /// **'铃声来源'**
  String get alarmRingtoneSource;

  /// No description provided for @alarmSystemDefault.
  ///
  /// In zh, this message translates to:
  /// **'系统默认铃声'**
  String get alarmSystemDefault;

  /// No description provided for @alarmSystemDefaultDesc.
  ///
  /// In zh, this message translates to:
  /// **'无需额外配置，兼容性最好'**
  String get alarmSystemDefaultDesc;

  /// No description provided for @alarmLocalMp3.
  ///
  /// In zh, this message translates to:
  /// **'本地 mp3'**
  String get alarmLocalMp3;

  /// No description provided for @alarmLocalMp3Desc.
  ///
  /// In zh, this message translates to:
  /// **'选择手机内 mp3 作为闹钟铃声'**
  String get alarmLocalMp3Desc;

  /// No description provided for @alarmMp3Url.
  ///
  /// In zh, this message translates to:
  /// **'mp3 直链'**
  String get alarmMp3Url;

  /// No description provided for @alarmMp3UrlDesc.
  ///
  /// In zh, this message translates to:
  /// **'使用 http(s) 直链播放在线 mp3'**
  String get alarmMp3UrlDesc;

  /// No description provided for @alarmAudioPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'读取音频权限未授予'**
  String get alarmAudioPermissionDenied;

  /// No description provided for @alarmInvalidFilePath.
  ///
  /// In zh, this message translates to:
  /// **'文件路径无效，请重新选择'**
  String get alarmInvalidFilePath;

  /// No description provided for @alarmSelectLocalFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先选择本地 mp3 文件'**
  String get alarmSelectLocalFirst;

  /// No description provided for @alarmEnterHttpsUrl.
  ///
  /// In zh, this message translates to:
  /// **'请输入 http(s) 开头的 mp3 直链'**
  String get alarmEnterHttpsUrl;

  /// No description provided for @alarmLocalFile.
  ///
  /// In zh, this message translates to:
  /// **'本地文件'**
  String get alarmLocalFile;

  /// No description provided for @alarmSelectMp3.
  ///
  /// In zh, this message translates to:
  /// **'选择 mp3 文件'**
  String get alarmSelectMp3;

  /// No description provided for @authorizePageTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用权限授权'**
  String get authorizePageTitle;

  /// No description provided for @authorizeReceiveNotifications.
  ///
  /// In zh, this message translates to:
  /// **'接收消息通知'**
  String get authorizeReceiveNotifications;

  /// No description provided for @authorizeNotificationsDesc.
  ///
  /// In zh, this message translates to:
  /// **'打开后可以及时了解任务进展'**
  String get authorizeNotificationsDesc;

  /// No description provided for @storageUsageTitle.
  ///
  /// In zh, this message translates to:
  /// **'存储占用'**
  String get storageUsageTitle;

  /// No description provided for @storageUsageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看空间占用明细，支持分项清理'**
  String get storageUsageSubtitle;

  /// No description provided for @storageAnalyzeFailed.
  ///
  /// In zh, this message translates to:
  /// **'存储分析失败，请重试'**
  String get storageAnalyzeFailed;

  /// No description provided for @storageCategoryCleaned.
  ///
  /// In zh, this message translates to:
  /// **'已清理{name}，释放 {size}'**
  String storageCategoryCleaned(Object name, Object size);

  /// No description provided for @storageCleanFailed.
  ///
  /// In zh, this message translates to:
  /// **'清理失败，请稍后重试'**
  String get storageCleanFailed;

  /// No description provided for @storageCleanCategory.
  ///
  /// In zh, this message translates to:
  /// **'清理{name}'**
  String storageCleanCategory(Object name);

  /// No description provided for @storageCleanConfirmMsg.
  ///
  /// In zh, this message translates to:
  /// **'确认清理该分类数据吗？'**
  String get storageCleanConfirmMsg;

  /// No description provided for @storageCleanScope.
  ///
  /// In zh, this message translates to:
  /// **'清理范围'**
  String get storageCleanScope;

  /// No description provided for @storageCleanAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get storageCleanAll;

  /// No description provided for @storageClean7Days.
  ///
  /// In zh, this message translates to:
  /// **'7天前'**
  String get storageClean7Days;

  /// No description provided for @storageClean30Days.
  ///
  /// In zh, this message translates to:
  /// **'30天前'**
  String get storageClean30Days;

  /// No description provided for @storageStrategyName.
  ///
  /// In zh, this message translates to:
  /// **'执行策略：{name}'**
  String storageStrategyName(Object name);

  /// No description provided for @storageStrategyDone.
  ///
  /// In zh, this message translates to:
  /// **'策略执行完成，释放 {size}'**
  String storageStrategyDone(Object size);

  /// No description provided for @storageStrategyPartialDone.
  ///
  /// In zh, this message translates to:
  /// **'策略完成，释放 {size}，{count} 项未完全成功'**
  String storageStrategyPartialDone(Object count, Object size);

  /// No description provided for @storageStrategyFailed.
  ///
  /// In zh, this message translates to:
  /// **'策略执行失败，请稍后重试'**
  String get storageStrategyFailed;

  /// No description provided for @storageLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载失败'**
  String get storageLoadFailed;

  /// No description provided for @storageReanalyze.
  ///
  /// In zh, this message translates to:
  /// **'重新分析'**
  String get storageReanalyze;

  /// No description provided for @storageTotalUsage.
  ///
  /// In zh, this message translates to:
  /// **'总占用'**
  String get storageTotalUsage;

  /// No description provided for @storageAppSize.
  ///
  /// In zh, this message translates to:
  /// **'应用大小'**
  String get storageAppSize;

  /// No description provided for @storageUserData.
  ///
  /// In zh, this message translates to:
  /// **'用户数据'**
  String get storageUserData;

  /// No description provided for @storageCleanable.
  ///
  /// In zh, this message translates to:
  /// **'可清理'**
  String get storageCleanable;

  /// No description provided for @storageStatsSource.
  ///
  /// In zh, this message translates to:
  /// **'统计口径：{source}'**
  String storageStatsSource(Object source);

  /// No description provided for @storagePackageName.
  ///
  /// In zh, this message translates to:
  /// **'当前包名：{name}'**
  String storagePackageName(Object name);

  /// No description provided for @storageTrendFirst.
  ///
  /// In zh, this message translates to:
  /// **'这是首次分析，后续将展示占用变化趋势'**
  String get storageTrendFirst;

  /// No description provided for @storageSmartCleanup.
  ///
  /// In zh, this message translates to:
  /// **'智能清理策略'**
  String get storageSmartCleanup;

  /// No description provided for @storageExecute.
  ///
  /// In zh, this message translates to:
  /// **'执行'**
  String get storageExecute;

  /// No description provided for @storageUsageAnalysis.
  ///
  /// In zh, this message translates to:
  /// **'占用分析'**
  String get storageUsageAnalysis;

  /// No description provided for @storageClean.
  ///
  /// In zh, this message translates to:
  /// **'清理'**
  String get storageClean;

  /// No description provided for @storageRiskLow.
  ///
  /// In zh, this message translates to:
  /// **'低风险'**
  String get storageRiskLow;

  /// No description provided for @storageRiskCaution.
  ///
  /// In zh, this message translates to:
  /// **'谨慎'**
  String get storageRiskCaution;

  /// No description provided for @storageRiskHigh.
  ///
  /// In zh, this message translates to:
  /// **'高风险'**
  String get storageRiskHigh;

  /// No description provided for @storageReadOnly.
  ///
  /// In zh, this message translates to:
  /// **'只读'**
  String get storageReadOnly;

  /// No description provided for @storageSystemStats.
  ///
  /// In zh, this message translates to:
  /// **'系统统计（与系统设置更接近）'**
  String get storageSystemStats;

  /// No description provided for @storageDirectoryScan.
  ///
  /// In zh, this message translates to:
  /// **'目录扫描估算'**
  String get storageDirectoryScan;

  /// No description provided for @storageAdditionalInfo.
  ///
  /// In zh, this message translates to:
  /// **'附加信息'**
  String get storageAdditionalInfo;

  /// No description provided for @storageCatAppBinary.
  ///
  /// In zh, this message translates to:
  /// **'应用安装包'**
  String get storageCatAppBinary;

  /// No description provided for @storageCatAppBinaryDesc.
  ///
  /// In zh, this message translates to:
  /// **'应用安装文件占用（APK/AAB split）'**
  String get storageCatAppBinaryDesc;

  /// No description provided for @storageCatCache.
  ///
  /// In zh, this message translates to:
  /// **'缓存'**
  String get storageCatCache;

  /// No description provided for @storageCatCacheDesc.
  ///
  /// In zh, this message translates to:
  /// **'临时文件与图片缓存，可安全清理'**
  String get storageCatCacheDesc;

  /// No description provided for @storageCatCacheHint.
  ///
  /// In zh, this message translates to:
  /// **'清理后会在使用中自动重新生成'**
  String get storageCatCacheHint;

  /// No description provided for @storageCatConversation.
  ///
  /// In zh, this message translates to:
  /// **'会话历史'**
  String get storageCatConversation;

  /// No description provided for @storageCatConversationDesc.
  ///
  /// In zh, this message translates to:
  /// **'对话与工具执行历史（估算）'**
  String get storageCatConversationDesc;

  /// No description provided for @storageCatConversationHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除历史消息记录，且不可恢复'**
  String get storageCatConversationHint;

  /// No description provided for @storageCatDatabaseOther.
  ///
  /// In zh, this message translates to:
  /// **'数据库其他占用'**
  String get storageCatDatabaseOther;

  /// No description provided for @storageCatDatabaseOtherDesc.
  ///
  /// In zh, this message translates to:
  /// **'索引与系统表等数据库占用'**
  String get storageCatDatabaseOtherDesc;

  /// No description provided for @storageCatWorkspaceBrowser.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 浏览器产物'**
  String get storageCatWorkspaceBrowser;

  /// No description provided for @storageCatWorkspaceBrowserDesc.
  ///
  /// In zh, this message translates to:
  /// **'浏览器截图、下载文件和中间产物'**
  String get storageCatWorkspaceBrowserDesc;

  /// No description provided for @storageCatWorkspaceBrowserHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除浏览器工具相关的中间文件'**
  String get storageCatWorkspaceBrowserHint;

  /// No description provided for @storageCatWorkspaceOffloads.
  ///
  /// In zh, this message translates to:
  /// **'Workspace Offloads'**
  String get storageCatWorkspaceOffloads;

  /// No description provided for @storageCatWorkspaceOffloadsDesc.
  ///
  /// In zh, this message translates to:
  /// **'工具离线输出与临时文件'**
  String get storageCatWorkspaceOffloadsDesc;

  /// No description provided for @storageCatWorkspaceOffloadsHint.
  ///
  /// In zh, this message translates to:
  /// **'仅删除离线产物，不影响核心功能'**
  String get storageCatWorkspaceOffloadsHint;

  /// No description provided for @storageCatWorkspaceAttachments.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 附件'**
  String get storageCatWorkspaceAttachments;

  /// No description provided for @storageCatWorkspaceAttachmentsDesc.
  ///
  /// In zh, this message translates to:
  /// **'历史任务使用的附件文件'**
  String get storageCatWorkspaceAttachmentsDesc;

  /// No description provided for @storageCatWorkspaceAttachmentsHint.
  ///
  /// In zh, this message translates to:
  /// **'可能影响历史任务对附件的回看'**
  String get storageCatWorkspaceAttachmentsHint;

  /// No description provided for @storageCatWorkspaceShared.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 共享区'**
  String get storageCatWorkspaceShared;

  /// No description provided for @storageCatWorkspaceSharedDesc.
  ///
  /// In zh, this message translates to:
  /// **'跨任务共享的工作区文件'**
  String get storageCatWorkspaceSharedDesc;

  /// No description provided for @storageCatWorkspaceSharedHint.
  ///
  /// In zh, this message translates to:
  /// **'可能影响后续任务复用共享文件'**
  String get storageCatWorkspaceSharedHint;

  /// No description provided for @storageCatWorkspaceMemory.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 记忆数据'**
  String get storageCatWorkspaceMemory;

  /// No description provided for @storageCatWorkspaceMemoryDesc.
  ///
  /// In zh, this message translates to:
  /// **'长期/短期记忆与索引数据'**
  String get storageCatWorkspaceMemoryDesc;

  /// No description provided for @storageCatWorkspaceUserFiles.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 用户文件'**
  String get storageCatWorkspaceUserFiles;

  /// No description provided for @storageCatWorkspaceUserFilesDesc.
  ///
  /// In zh, this message translates to:
  /// **'用户主动保存到 workspace 的文件'**
  String get storageCatWorkspaceUserFilesDesc;

  /// No description provided for @storageCatTerminalLocal.
  ///
  /// In zh, this message translates to:
  /// **'终端运行时（local）'**
  String get storageCatTerminalLocal;

  /// No description provided for @storageCatTerminalLocalDesc.
  ///
  /// In zh, this message translates to:
  /// **'Alpine/Ubuntu 终端 local 运行目录'**
  String get storageCatTerminalLocalDesc;

  /// No description provided for @storageCatTerminalLocalHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除终端 local 目录，需重新初始化'**
  String get storageCatTerminalLocalHint;

  /// No description provided for @storageCatTerminalBootstrap.
  ///
  /// In zh, this message translates to:
  /// **'终端运行时（引导文件）'**
  String get storageCatTerminalBootstrap;

  /// No description provided for @storageCatTerminalBootstrapDesc.
  ///
  /// In zh, this message translates to:
  /// **'proot/lib/rootfs 引导文件'**
  String get storageCatTerminalBootstrapDesc;

  /// No description provided for @storageCatTerminalBootstrapHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除终端引导文件，需重新初始化'**
  String get storageCatTerminalBootstrapHint;

  /// No description provided for @storageCatSharedDrafts.
  ///
  /// In zh, this message translates to:
  /// **'共享草稿'**
  String get storageCatSharedDrafts;

  /// No description provided for @storageCatSharedDraftsDesc.
  ///
  /// In zh, this message translates to:
  /// **'外部分享导入的草稿缓存'**
  String get storageCatSharedDraftsDesc;

  /// No description provided for @storageCatSharedDraftsHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除未发送的草稿附件'**
  String get storageCatSharedDraftsHint;

  /// No description provided for @storageCatMcpInbox.
  ///
  /// In zh, this message translates to:
  /// **'MCP 收件箱'**
  String get storageCatMcpInbox;

  /// No description provided for @storageCatMcpInboxDesc.
  ///
  /// In zh, this message translates to:
  /// **'MCP 文件传输接收目录'**
  String get storageCatMcpInboxDesc;

  /// No description provided for @storageCatMcpInboxHint.
  ///
  /// In zh, this message translates to:
  /// **'会删除 MCP 收件箱中的文件'**
  String get storageCatMcpInboxHint;

  /// No description provided for @storageCatLegacyWorkspace.
  ///
  /// In zh, this message translates to:
  /// **'旧版遗留数据'**
  String get storageCatLegacyWorkspace;

  /// No description provided for @storageCatLegacyWorkspaceDesc.
  ///
  /// In zh, this message translates to:
  /// **'升级后可能残留的旧 workspace 目录'**
  String get storageCatLegacyWorkspaceDesc;

  /// No description provided for @storageCatLegacyWorkspaceHint.
  ///
  /// In zh, this message translates to:
  /// **'建议确认无用后再清理'**
  String get storageCatLegacyWorkspaceHint;

  /// No description provided for @storageCatOtherUserData.
  ///
  /// In zh, this message translates to:
  /// **'其他数据'**
  String get storageCatOtherUserData;

  /// No description provided for @storageCatOtherUserDataDesc.
  ///
  /// In zh, this message translates to:
  /// **'未命中分类规则的数据'**
  String get storageCatOtherUserDataDesc;

  /// No description provided for @storageStrategySafeQuick.
  ///
  /// In zh, this message translates to:
  /// **'安全快速清理'**
  String get storageStrategySafeQuick;

  /// No description provided for @storageStrategySafeQuickDesc.
  ///
  /// In zh, this message translates to:
  /// **'优先清理低风险缓存与临时产物'**
  String get storageStrategySafeQuickDesc;

  /// No description provided for @storageStrategyBalanceDeep.
  ///
  /// In zh, this message translates to:
  /// **'平衡深度清理'**
  String get storageStrategyBalanceDeep;

  /// No description provided for @storageStrategyBalanceDeepDesc.
  ///
  /// In zh, this message translates to:
  /// **'释放更多空间，保留核心用户数据与文件'**
  String get storageStrategyBalanceDeepDesc;

  /// No description provided for @storageStrategyFree1gb.
  ///
  /// In zh, this message translates to:
  /// **'目标释放 1GB'**
  String get storageStrategyFree1gb;

  /// No description provided for @storageStrategyFree1gbDesc.
  ///
  /// In zh, this message translates to:
  /// **'按高收益顺序清理，尽量达到 1GB 释放目标'**
  String get storageStrategyFree1gbDesc;

  /// No description provided for @storageHintConversation.
  ///
  /// In zh, this message translates to:
  /// **'如历史未释放，请重新进入页面执行「重新分析」'**
  String get storageHintConversation;

  /// No description provided for @storageHintTerminal.
  ///
  /// In zh, this message translates to:
  /// **'终端运行时被清理后，可在终端环境页重新初始化'**
  String get storageHintTerminal;

  /// No description provided for @storageHintGeneral.
  ///
  /// In zh, this message translates to:
  /// **'若清理失败，可稍后重试或重启应用后再次清理'**
  String get storageHintGeneral;

  /// No description provided for @storageHintNotCleanable.
  ///
  /// In zh, this message translates to:
  /// **'该分类当前不可清理'**
  String get storageHintNotCleanable;

  /// No description provided for @storageHintSkipped.
  ///
  /// In zh, this message translates to:
  /// **'该分类已跳过（可选项）'**
  String get storageHintSkipped;

  /// No description provided for @storageCleanPartialFailed.
  ///
  /// In zh, this message translates to:
  /// **'部分清理失败：{hint}'**
  String storageCleanPartialFailed(Object hint);

  /// No description provided for @storageCleanPartialFailedGeneric.
  ///
  /// In zh, this message translates to:
  /// **'部分文件清理失败，请稍后重试'**
  String get storageCleanPartialFailedGeneric;

  /// No description provided for @storageTrendVsLast.
  ///
  /// In zh, this message translates to:
  /// **'对比上次分析：总计 {total}，可清理 {cleanable}'**
  String storageTrendVsLast(Object cleanable, Object total);

  /// No description provided for @storageLastAnalyzed.
  ///
  /// In zh, this message translates to:
  /// **'上次分析时间：{time}'**
  String storageLastAnalyzed(Object time);

  /// No description provided for @aboutDescription.
  ///
  /// In zh, this message translates to:
  /// **'小万，是一款以智能对话为核心的手机AI助\n手，通过语义理解与持续学习能力，协助用户\n完成信息处理、决策辅助和日常管理。'**
  String get aboutDescription;

  /// No description provided for @aboutBetaProgramTitle.
  ///
  /// In zh, this message translates to:
  /// **'加入 beta 测试'**
  String get aboutBetaProgramTitle;

  /// No description provided for @aboutBetaProgramDescription.
  ///
  /// In zh, this message translates to:
  /// **'接收更快的四段版更新。'**
  String get aboutBetaProgramDescription;

  /// No description provided for @aboutBetaProgramToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'beta 测试设置更新失败'**
  String get aboutBetaProgramToggleFailed;

  /// No description provided for @aboutPreferencesSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'更新与测试'**
  String get aboutPreferencesSectionTitle;

  /// No description provided for @aboutApkSourceTitle.
  ///
  /// In zh, this message translates to:
  /// **'安装包下载源'**
  String get aboutApkSourceTitle;

  /// No description provided for @aboutApkSourceDescription.
  ///
  /// In zh, this message translates to:
  /// **'用于下载应用更新和本机服务 WebUI。'**
  String get aboutApkSourceDescription;

  /// No description provided for @aboutApkSourceDisclaimer.
  ///
  /// In zh, this message translates to:
  /// **'使用本软件即表示您同意我们的隐私政策，并同意我们通过开源的网站后端收集匿名使用信息，以持续改进软件。因使用本软件产生的任何损失或后果由您自行承担。'**
  String get aboutApkSourceDisclaimer;

  /// No description provided for @aboutApkSourceOptionCnb.
  ///
  /// In zh, this message translates to:
  /// **'小万官网'**
  String get aboutApkSourceOptionCnb;

  /// No description provided for @aboutApkSourceOptionCnbDescription.
  ///
  /// In zh, this message translates to:
  /// **'通过小万官网分发'**
  String get aboutApkSourceOptionCnbDescription;

  /// No description provided for @aboutApkSourceOptionGithub.
  ///
  /// In zh, this message translates to:
  /// **'GitHub'**
  String get aboutApkSourceOptionGithub;

  /// No description provided for @aboutApkSourceOptionGithubDescription.
  ///
  /// In zh, this message translates to:
  /// **'官方 Release'**
  String get aboutApkSourceOptionGithubDescription;

  /// No description provided for @aboutApkSourceSwitchFailed.
  ///
  /// In zh, this message translates to:
  /// **'安装包下载源切换失败'**
  String get aboutApkSourceSwitchFailed;

  /// No description provided for @aboutUpdateHintDefault.
  ///
  /// In zh, this message translates to:
  /// **'检查更新获取最新版本'**
  String get aboutUpdateHintDefault;

  /// No description provided for @workspaceMemoryLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载 workspace 记忆配置失败'**
  String get workspaceMemoryLoadFailed;

  /// No description provided for @agentSoulSaved.
  ///
  /// In zh, this message translates to:
  /// **'Agent 灵魂设置已保存'**
  String get agentSoulSaved;

  /// No description provided for @agentSoulSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'Agent 灵魂设置保存失败'**
  String get agentSoulSaveFailed;

  /// No description provided for @chatPromptSaved.
  ///
  /// In zh, this message translates to:
  /// **'纯聊天系统提示词已保存'**
  String get chatPromptSaved;

  /// No description provided for @chatPromptSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'纯聊天系统提示词保存失败'**
  String get chatPromptSaveFailed;

  /// No description provided for @workspaceMemorySaved.
  ///
  /// In zh, this message translates to:
  /// **'MEMORY.md 已保存'**
  String get workspaceMemorySaved;

  /// No description provided for @workspaceMemorySaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'MEMORY.md 保存失败'**
  String get workspaceMemorySaveFailed;

  /// No description provided for @workspaceEmbeddingToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'记忆嵌入开关更新失败'**
  String get workspaceEmbeddingToggleFailed;

  /// No description provided for @workspaceRollupToggleFailed.
  ///
  /// In zh, this message translates to:
  /// **'夜间整理开关更新失败'**
  String get workspaceRollupToggleFailed;

  /// No description provided for @workspaceRollupDone.
  ///
  /// In zh, this message translates to:
  /// **'整理完成'**
  String get workspaceRollupDone;

  /// No description provided for @workspaceRollupFailed.
  ///
  /// In zh, this message translates to:
  /// **'立即整理失败'**
  String get workspaceRollupFailed;

  /// No description provided for @workspaceNone.
  ///
  /// In zh, this message translates to:
  /// **'暂无'**
  String get workspaceNone;

  /// No description provided for @workspaceMemoryTitle.
  ///
  /// In zh, this message translates to:
  /// **'Workspace 记忆'**
  String get workspaceMemoryTitle;

  /// No description provided for @workspaceMemoryCapability.
  ///
  /// In zh, this message translates to:
  /// **'记忆能力'**
  String get workspaceMemoryCapability;

  /// No description provided for @workspaceEmbeddingReady.
  ///
  /// In zh, this message translates to:
  /// **'已配置，可使用向量检索'**
  String get workspaceEmbeddingReady;

  /// No description provided for @workspaceEmbeddingNotReady.
  ///
  /// In zh, this message translates to:
  /// **'未配置，将自动降级为词法检索'**
  String get workspaceEmbeddingNotReady;

  /// No description provided for @workspaceGoToConfig.
  ///
  /// In zh, this message translates to:
  /// **'去场景模型配置记忆嵌入模型'**
  String get workspaceGoToConfig;

  /// No description provided for @workspaceNightlyRollup.
  ///
  /// In zh, this message translates to:
  /// **'夜间记忆整理（22:00）'**
  String get workspaceNightlyRollup;

  /// No description provided for @workspaceLastRun.
  ///
  /// In zh, this message translates to:
  /// **'最近运行：{time}'**
  String workspaceLastRun(Object time);

  /// No description provided for @workspaceNextRun.
  ///
  /// In zh, this message translates to:
  /// **'下次运行：{time}'**
  String workspaceNextRun(Object time);

  /// No description provided for @workspaceRollupNow.
  ///
  /// In zh, this message translates to:
  /// **'立即整理一次'**
  String get workspaceRollupNow;

  /// No description provided for @workspaceSettingsAndMemory.
  ///
  /// In zh, this message translates to:
  /// **'Agent 设置与记忆'**
  String get workspaceSettingsAndMemory;

  /// No description provided for @agentSoulSetting.
  ///
  /// In zh, this message translates to:
  /// **'Agent 灵魂'**
  String get agentSoulSetting;

  /// No description provided for @chatPromptSetting.
  ///
  /// In zh, this message translates to:
  /// **'纯聊天系统提示词'**
  String get chatPromptSetting;

  /// No description provided for @workspaceMemoryMd.
  ///
  /// In zh, this message translates to:
  /// **'MEMORY.md（长期记忆）'**
  String get workspaceMemoryMd;

  /// No description provided for @personalizationTitle.
  ///
  /// In zh, this message translates to:
  /// **'个性与指令'**
  String get personalizationTitle;

  /// No description provided for @personalizationSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'设置 Agent 的回答方式'**
  String get personalizationSubtitle;

  /// No description provided for @personalizationAppliesNote.
  ///
  /// In zh, this message translates to:
  /// **'从你的下一条消息起生效，新会话和已有会话均适用。'**
  String get personalizationAppliesNote;

  /// No description provided for @personalizationLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载个性设置失败'**
  String get personalizationLoadFailed;

  /// No description provided for @personalizationRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get personalizationRetry;

  /// No description provided for @personalizationSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get personalizationSave;

  /// No description provided for @personalizationSaved.
  ///
  /// In zh, this message translates to:
  /// **'个性设置已保存'**
  String get personalizationSaved;

  /// No description provided for @personalizationSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存失败。你的更改仍在此处，请重试。'**
  String get personalizationSaveFailed;

  /// No description provided for @personalizationGlobalSection.
  ///
  /// In zh, this message translates to:
  /// **'所有 Agent'**
  String get personalizationGlobalSection;

  /// No description provided for @personalizationPreset.
  ///
  /// In zh, this message translates to:
  /// **'预设个性'**
  String get personalizationPreset;

  /// No description provided for @personalizationPresetBalanced.
  ///
  /// In zh, this message translates to:
  /// **'均衡'**
  String get personalizationPresetBalanced;

  /// No description provided for @personalizationPresetConcise.
  ///
  /// In zh, this message translates to:
  /// **'简洁'**
  String get personalizationPresetConcise;

  /// No description provided for @personalizationPresetFriendly.
  ///
  /// In zh, this message translates to:
  /// **'友好'**
  String get personalizationPresetFriendly;

  /// No description provided for @personalizationPresetCriticalReviewer.
  ///
  /// In zh, this message translates to:
  /// **'严格评审'**
  String get personalizationPresetCriticalReviewer;

  /// No description provided for @personalizationPresetTeacher.
  ///
  /// In zh, this message translates to:
  /// **'老师'**
  String get personalizationPresetTeacher;

  /// No description provided for @personalizationPersonality.
  ///
  /// In zh, this message translates to:
  /// **'自定义个性'**
  String get personalizationPersonality;

  /// No description provided for @personalizationPersonalityHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：好奇、沉稳、带点冷幽默'**
  String get personalizationPersonalityHint;

  /// No description provided for @personalizationTone.
  ///
  /// In zh, this message translates to:
  /// **'语气'**
  String get personalizationTone;

  /// No description provided for @personalizationToneNeutral.
  ///
  /// In zh, this message translates to:
  /// **'中性'**
  String get personalizationToneNeutral;

  /// No description provided for @personalizationToneWarm.
  ///
  /// In zh, this message translates to:
  /// **'温暖'**
  String get personalizationToneWarm;

  /// No description provided for @personalizationToneDirect.
  ///
  /// In zh, this message translates to:
  /// **'直接'**
  String get personalizationToneDirect;

  /// No description provided for @personalizationToneFormal.
  ///
  /// In zh, this message translates to:
  /// **'正式'**
  String get personalizationToneFormal;

  /// No description provided for @personalizationLength.
  ///
  /// In zh, this message translates to:
  /// **'回答长度'**
  String get personalizationLength;

  /// No description provided for @personalizationLengthShort.
  ///
  /// In zh, this message translates to:
  /// **'简短'**
  String get personalizationLengthShort;

  /// No description provided for @personalizationLengthMedium.
  ///
  /// In zh, this message translates to:
  /// **'适中'**
  String get personalizationLengthMedium;

  /// No description provided for @personalizationLengthDetailed.
  ///
  /// In zh, this message translates to:
  /// **'详细'**
  String get personalizationLengthDetailed;

  /// No description provided for @personalizationLanguage.
  ///
  /// In zh, this message translates to:
  /// **'回答语言'**
  String get personalizationLanguage;

  /// No description provided for @personalizationLanguageHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：中文'**
  String get personalizationLanguageHint;

  /// No description provided for @personalizationInstructions.
  ///
  /// In zh, this message translates to:
  /// **'自定义指令'**
  String get personalizationInstructions;

  /// No description provided for @personalizationInstructionsHint.
  ///
  /// In zh, this message translates to:
  /// **'Agent 应该了解什么，或始终怎么做？'**
  String get personalizationInstructionsHint;

  /// No description provided for @personalizationNotSet.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get personalizationNotSet;

  /// No description provided for @personalizationUseGlobal.
  ///
  /// In zh, this message translates to:
  /// **'与所有 Agent 相同'**
  String get personalizationUseGlobal;

  /// No description provided for @personalizationOverridesSection.
  ///
  /// In zh, this message translates to:
  /// **'按 Agent 设置'**
  String get personalizationOverridesSection;

  /// No description provided for @personalizationOverridesNote.
  ///
  /// In zh, this message translates to:
  /// **'留空的项使用所有 Agent 的设置。'**
  String get personalizationOverridesNote;

  /// No description provided for @personalizationOverrideActive.
  ///
  /// In zh, this message translates to:
  /// **'已单独设置'**
  String get personalizationOverrideActive;

  /// No description provided for @personalizationOverrideClear.
  ///
  /// In zh, this message translates to:
  /// **'清除单独设置'**
  String get personalizationOverrideClear;

  /// No description provided for @personalizationOverrideLimit.
  ///
  /// In zh, this message translates to:
  /// **'最多可为 {count} 个 Agent 单独设置。'**
  String personalizationOverrideLimit(Object count);

  /// No description provided for @personalizationAgentsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载 Agent 列表。'**
  String get personalizationAgentsLoadFailed;

  /// No description provided for @personalizationTooLong.
  ///
  /// In zh, this message translates to:
  /// **'内容过长，请缩短后再保存。'**
  String get personalizationTooLong;

  /// No description provided for @personalizationUnsavedTitle.
  ///
  /// In zh, this message translates to:
  /// **'放弃更改？'**
  String get personalizationUnsavedTitle;

  /// No description provided for @personalizationUnsavedBody.
  ///
  /// In zh, this message translates to:
  /// **'你的更改尚未保存。'**
  String get personalizationUnsavedBody;

  /// No description provided for @personalizationKeepEditing.
  ///
  /// In zh, this message translates to:
  /// **'继续编辑'**
  String get personalizationKeepEditing;

  /// No description provided for @personalizationDiscard.
  ///
  /// In zh, this message translates to:
  /// **'放弃'**
  String get personalizationDiscard;

  /// No description provided for @alpineNodeJs.
  ///
  /// In zh, this message translates to:
  /// **'Node.js 运行时'**
  String get alpineNodeJs;

  /// No description provided for @alpineNpm.
  ///
  /// In zh, this message translates to:
  /// **'Node.js 包管理器'**
  String get alpineNpm;

  /// No description provided for @alpineGit.
  ///
  /// In zh, this message translates to:
  /// **'Git 版本控制'**
  String get alpineGit;

  /// No description provided for @alpinePython.
  ///
  /// In zh, this message translates to:
  /// **'Python 解释器'**
  String get alpinePython;

  /// No description provided for @alpinePip.
  ///
  /// In zh, this message translates to:
  /// **'Python 项目与包工具'**
  String get alpinePip;

  /// No description provided for @alpinePipInstall.
  ///
  /// In zh, this message translates to:
  /// **'Python 包安装器'**
  String get alpinePipInstall;

  /// No description provided for @alpineCodex.
  ///
  /// In zh, this message translates to:
  /// **'OpenAI Codex CLI（供 ACP Agent 使用）'**
  String get alpineCodex;

  /// No description provided for @alpineClaudeCode.
  ///
  /// In zh, this message translates to:
  /// **'Anthropic Claude Code CLI（供 ACP Agent 使用）'**
  String get alpineClaudeCode;

  /// No description provided for @alpineOpenCode.
  ///
  /// In zh, this message translates to:
  /// **'OpenCode CLI（内置 ACP 支持）'**
  String get alpineOpenCode;

  /// No description provided for @alpineKimiCode.
  ///
  /// In zh, this message translates to:
  /// **'Kimi Code 官方 CLI 与本地 Web 界面'**
  String get alpineKimiCode;

  /// No description provided for @alpinePi.
  ///
  /// In zh, this message translates to:
  /// **'Pi Agent 与 MCP 工具支持'**
  String get alpinePi;

  /// No description provided for @alpineSshClient.
  ///
  /// In zh, this message translates to:
  /// **'SSH 客户端'**
  String get alpineSshClient;

  /// No description provided for @alpineSshpass.
  ///
  /// In zh, this message translates to:
  /// **'SSH 密码辅助工具'**
  String get alpineSshpass;

  /// No description provided for @alpineOpenSshServer.
  ///
  /// In zh, this message translates to:
  /// **'OpenSSH 服务器'**
  String get alpineOpenSshServer;

  /// No description provided for @alpineDetectFailed.
  ///
  /// In zh, this message translates to:
  /// **'检测终端环境失败'**
  String get alpineDetectFailed;

  /// No description provided for @alpineBootTasksLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载服务失败'**
  String get alpineBootTasksLoadFailed;

  /// No description provided for @alpineConfigOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'打开终端环境配置失败'**
  String get alpineConfigOpenFailed;

  /// No description provided for @alpineBootTaskAdded.
  ///
  /// In zh, this message translates to:
  /// **'服务已添加'**
  String get alpineBootTaskAdded;

  /// No description provided for @alpineBootTaskUpdated.
  ///
  /// In zh, this message translates to:
  /// **'服务已更新'**
  String get alpineBootTaskUpdated;

  /// No description provided for @alpineBootTaskSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存服务失败'**
  String get alpineBootTaskSaveFailed;

  /// No description provided for @alpineBootEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已开启应用启动时自启动'**
  String get alpineBootEnabled;

  /// No description provided for @alpineBootDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已关闭自动启动'**
  String get alpineBootDisabled;

  /// No description provided for @alpineBootTaskUpdateFailed.
  ///
  /// In zh, this message translates to:
  /// **'更新服务失败'**
  String get alpineBootTaskUpdateFailed;

  /// No description provided for @alpineDeleteBootTask.
  ///
  /// In zh, this message translates to:
  /// **'删除服务'**
  String get alpineDeleteBootTask;

  /// No description provided for @alpineDeleteBootTaskMsg.
  ///
  /// In zh, this message translates to:
  /// **'确认删除\"{name}\"吗？'**
  String alpineDeleteBootTaskMsg(Object name);

  /// No description provided for @alpineBootTaskDeleted.
  ///
  /// In zh, this message translates to:
  /// **'服务已删除'**
  String get alpineBootTaskDeleted;

  /// No description provided for @alpineBootTaskDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除服务失败'**
  String get alpineBootTaskDeleteFailed;

  /// No description provided for @alpineCommandSent.
  ///
  /// In zh, this message translates to:
  /// **'启动命令已发送'**
  String get alpineCommandSent;

  /// No description provided for @alpineStartFailed.
  ///
  /// In zh, this message translates to:
  /// **'启动服务失败'**
  String get alpineStartFailed;

  /// No description provided for @alpineDetecting.
  ///
  /// In zh, this message translates to:
  /// **'正在检测环境'**
  String get alpineDetecting;

  /// No description provided for @alpineStartConfig.
  ///
  /// In zh, this message translates to:
  /// **'开始配置（{count} 项）'**
  String alpineStartConfig(Object count);

  /// No description provided for @alpineAllReady.
  ///
  /// In zh, this message translates to:
  /// **'全部已就绪'**
  String get alpineAllReady;

  /// No description provided for @alpineDetectingDesc.
  ///
  /// In zh, this message translates to:
  /// **'正在后台检测当前终端系统内常见开发环境的版本信息。'**
  String get alpineDetectingDesc;

  /// No description provided for @alpineReadyCount.
  ///
  /// In zh, this message translates to:
  /// **'当前终端系统已就绪 {ready}/{total} 项，可直接勾选缺失项并进入 ReTerminal 自动配置。'**
  String alpineReadyCount(Object ready, Object total);

  /// No description provided for @alpineBootTasks.
  ///
  /// In zh, this message translates to:
  /// **'服务'**
  String get alpineBootTasks;

  /// No description provided for @alpineBootTasksDesc.
  ///
  /// In zh, this message translates to:
  /// **'在终端中持续运行的命令。打开 Omnibot 时会启动已启用的服务。'**
  String get alpineBootTasksDesc;

  /// No description provided for @alpineAddTask.
  ///
  /// In zh, this message translates to:
  /// **'新增服务'**
  String get alpineAddTask;

  /// No description provided for @alpineOpenTerminal.
  ///
  /// In zh, this message translates to:
  /// **'打开终端'**
  String get alpineOpenTerminal;

  /// No description provided for @alpineNoTasksDesc.
  ///
  /// In zh, this message translates to:
  /// **'暂无服务。你可以添加需要持续运行的命令，例如 `python app.py` 或 `node server.js`。'**
  String get alpineNoTasksDesc;

  /// No description provided for @alpineBootOnAppOpen.
  ///
  /// In zh, this message translates to:
  /// **'随应用启动'**
  String get alpineBootOnAppOpen;

  /// No description provided for @alpineNotEnabled.
  ///
  /// In zh, this message translates to:
  /// **'未启用'**
  String get alpineNotEnabled;

  /// No description provided for @alpineRunning.
  ///
  /// In zh, this message translates to:
  /// **'运行中'**
  String get alpineRunning;

  /// No description provided for @alpineStartNow.
  ///
  /// In zh, this message translates to:
  /// **'启动'**
  String get alpineStartNow;

  /// No description provided for @alpineEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get alpineEdit;

  /// No description provided for @alpineVersionDetected.
  ///
  /// In zh, this message translates to:
  /// **'已检测到可用版本'**
  String get alpineVersionDetected;

  /// No description provided for @alpineVersionNotFound.
  ///
  /// In zh, this message translates to:
  /// **'未检测到'**
  String get alpineVersionNotFound;

  /// No description provided for @alpineTaskNameHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入服务名称'**
  String get alpineTaskNameHint;

  /// No description provided for @alpineCommandHint.
  ///
  /// In zh, this message translates to:
  /// **'请输入启动命令'**
  String get alpineCommandHint;

  /// No description provided for @alpineEditBootTask.
  ///
  /// In zh, this message translates to:
  /// **'编辑服务'**
  String get alpineEditBootTask;

  /// No description provided for @alpineAddBootTask.
  ///
  /// In zh, this message translates to:
  /// **'新增服务'**
  String get alpineAddBootTask;

  /// No description provided for @alpineTaskName.
  ///
  /// In zh, this message translates to:
  /// **'服务名称'**
  String get alpineTaskName;

  /// No description provided for @alpineTaskNameExample.
  ///
  /// In zh, this message translates to:
  /// **'例如：本地 API 服务'**
  String get alpineTaskNameExample;

  /// No description provided for @alpineStartCommand.
  ///
  /// In zh, this message translates to:
  /// **'启动命令'**
  String get alpineStartCommand;

  /// No description provided for @alpineCommandExample.
  ///
  /// In zh, this message translates to:
  /// **'例如：python app.py 或 pnpm start'**
  String get alpineCommandExample;

  /// No description provided for @alpineWorkDir.
  ///
  /// In zh, this message translates to:
  /// **'工作目录'**
  String get alpineWorkDir;

  /// No description provided for @alpineBootAutoStart.
  ///
  /// In zh, this message translates to:
  /// **'打开小万时自动启动'**
  String get alpineBootAutoStart;

  /// No description provided for @alpineDevEnv.
  ///
  /// In zh, this message translates to:
  /// **'开发环境'**
  String get alpineDevEnv;

  /// No description provided for @alpineAiAgent.
  ///
  /// In zh, this message translates to:
  /// **'AI Agent'**
  String get alpineAiAgent;

  /// No description provided for @alpineEnvConfig.
  ///
  /// In zh, this message translates to:
  /// **'环境配置'**
  String get alpineEnvConfig;

  /// No description provided for @alpineWorkDirValue.
  ///
  /// In zh, this message translates to:
  /// **'工作目录：{dir}'**
  String alpineWorkDirValue(Object dir);

  /// No description provided for @workspaceEmbeddingRetrieval.
  ///
  /// In zh, this message translates to:
  /// **'记忆嵌入检索'**
  String get workspaceEmbeddingRetrieval;

  /// No description provided for @chatHistoryStartConversation.
  ///
  /// In zh, this message translates to:
  /// **'开始对话'**
  String get chatHistoryStartConversation;

  /// No description provided for @homeDrawerSearching.
  ///
  /// In zh, this message translates to:
  /// **'正在搜索对话内容…'**
  String get homeDrawerSearching;

  /// No description provided for @homeDrawerNoResults.
  ///
  /// In zh, this message translates to:
  /// **'没有找到相关对话'**
  String get homeDrawerNoResults;

  /// No description provided for @homeDrawerSearchHint2.
  ///
  /// In zh, this message translates to:
  /// **'试试更短的关键词，或换一种说法'**
  String get homeDrawerSearchHint2;

  /// No description provided for @homeDrawerSearchResults.
  ///
  /// In zh, this message translates to:
  /// **'搜索结果'**
  String get homeDrawerSearchResults;

  /// No description provided for @homeDrawerResultCount.
  ///
  /// In zh, this message translates to:
  /// **'条'**
  String get homeDrawerResultCount;

  /// No description provided for @homeDrawerScheduled.
  ///
  /// In zh, this message translates to:
  /// **'定时'**
  String get homeDrawerScheduled;

  /// No description provided for @agentGroupChatYou.
  ///
  /// In zh, this message translates to:
  /// **'你'**
  String get agentGroupChatYou;

  /// No description provided for @agentGroupChatFormerMember.
  ///
  /// In zh, this message translates to:
  /// **'已离开的成员'**
  String get agentGroupChatFormerMember;

  /// No description provided for @agentGroupChatEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有消息，发一条开始吧。'**
  String get agentGroupChatEmpty;

  /// No description provided for @agentGroupChatInputHint.
  ///
  /// In zh, this message translates to:
  /// **'给群聊发消息，用 @ 提及成员'**
  String get agentGroupChatInputHint;

  /// No description provided for @agentGroupChatSend.
  ///
  /// In zh, this message translates to:
  /// **'发送'**
  String get agentGroupChatSend;

  /// No description provided for @agentGroupChatAnswering.
  ///
  /// In zh, this message translates to:
  /// **'{name} 正在回答'**
  String agentGroupChatAnswering(String name);

  /// No description provided for @agentGroupChatTurns.
  ///
  /// In zh, this message translates to:
  /// **'第 {used} / {max} 轮'**
  String agentGroupChatTurns(int used, int max);

  /// No description provided for @agentGroupChatStop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get agentGroupChatStop;

  /// No description provided for @agentGroupChatResume.
  ///
  /// In zh, this message translates to:
  /// **'继续'**
  String get agentGroupChatResume;

  /// No description provided for @agentGroupChatConsent.
  ///
  /// In zh, this message translates to:
  /// **'接下来由另一个智能体 {name} 回复。它会收到可能包含个人数据的消息。点击“继续”即表示允许，直到你发送下一条消息。'**
  String agentGroupChatConsent(String name);

  /// No description provided for @agentGroupChatApproval.
  ///
  /// In zh, this message translates to:
  /// **'{name} 正在等待你的审批'**
  String agentGroupChatApproval(String name);

  /// No description provided for @agentGroupChatOpenConversation.
  ///
  /// In zh, this message translates to:
  /// **'打开对话'**
  String get agentGroupChatOpenConversation;

  /// No description provided for @agentGroupChatPassed.
  ///
  /// In zh, this message translates to:
  /// **'{name} 没有补充'**
  String agentGroupChatPassed(String name);

  /// No description provided for @agentGroupChatMessageFailed.
  ///
  /// In zh, this message translates to:
  /// **'这条消息失败了。'**
  String get agentGroupChatMessageFailed;

  /// No description provided for @agentGroupChatMute.
  ///
  /// In zh, this message translates to:
  /// **'静音'**
  String get agentGroupChatMute;

  /// No description provided for @agentGroupChatUnmute.
  ///
  /// In zh, this message translates to:
  /// **'取消静音'**
  String get agentGroupChatUnmute;

  /// No description provided for @agentGroupChatRename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get agentGroupChatRename;

  /// No description provided for @agentGroupChatRemove.
  ///
  /// In zh, this message translates to:
  /// **'移除'**
  String get agentGroupChatRemove;

  /// No description provided for @agentGroupChatRemoveConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将 {name} 移出群聊？该成员的对话会被归档。'**
  String agentGroupChatRemoveConfirm(String name);

  /// No description provided for @agentGroupChatDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除群聊'**
  String get agentGroupChatDelete;

  /// No description provided for @agentGroupChatDeleteConfirm.
  ///
  /// In zh, this message translates to:
  /// **'群聊及其消息会被删除，成员的对话会被归档。'**
  String get agentGroupChatDeleteConfirm;

  /// No description provided for @agentGroupChatNobodyAnswers.
  ///
  /// In zh, this message translates to:
  /// **'这条消息询问的智能体都已静音。请取消静音或提及其他智能体。'**
  String get agentGroupChatNobodyAnswers;

  /// No description provided for @agentGroupChatActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试。'**
  String get agentGroupChatActionFailed;

  /// No description provided for @agentGroupsTitle.
  ///
  /// In zh, this message translates to:
  /// **'群聊'**
  String get agentGroupsTitle;

  /// No description provided for @agentGroupsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有群聊。'**
  String get agentGroupsEmpty;

  /// No description provided for @agentGroupsUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前版本的应用不支持群聊。'**
  String get agentGroupsUnavailable;

  /// No description provided for @agentGroupsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载群聊。'**
  String get agentGroupsLoadFailed;

  /// No description provided for @agentGroupsRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get agentGroupsRetry;

  /// No description provided for @agentGroupsStateRunning.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get agentGroupsStateRunning;

  /// No description provided for @agentGroupsStateApproval.
  ///
  /// In zh, this message translates to:
  /// **'等待审批'**
  String get agentGroupsStateApproval;

  /// No description provided for @agentGroupsStatePaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get agentGroupsStatePaused;

  /// No description provided for @agentGroupNew.
  ///
  /// In zh, this message translates to:
  /// **'新建群聊'**
  String get agentGroupNew;

  /// No description provided for @agentGroupEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑群聊'**
  String get agentGroupEdit;

  /// No description provided for @agentGroupTitleLabel.
  ///
  /// In zh, this message translates to:
  /// **'群聊名称'**
  String get agentGroupTitleLabel;

  /// No description provided for @agentGroupTitleRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入群聊名称。'**
  String get agentGroupTitleRequired;

  /// No description provided for @agentGroupMembers.
  ///
  /// In zh, this message translates to:
  /// **'成员'**
  String get agentGroupMembers;

  /// No description provided for @agentGroupMembersHint.
  ///
  /// In zh, this message translates to:
  /// **'选择 2 到 6 个智能体，同一个智能体可以多次加入。'**
  String get agentGroupMembersHint;

  /// No description provided for @agentGroupMemberName.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get agentGroupMemberName;

  /// No description provided for @agentGroupMemberRole.
  ///
  /// In zh, this message translates to:
  /// **'角色（可选）'**
  String get agentGroupMemberRole;

  /// No description provided for @agentGroupNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请输入名称。'**
  String get agentGroupNameRequired;

  /// No description provided for @agentGroupNameDuplicate.
  ///
  /// In zh, this message translates to:
  /// **'已有成员使用此名称。'**
  String get agentGroupNameDuplicate;

  /// No description provided for @agentGroupRemoveMember.
  ///
  /// In zh, this message translates to:
  /// **'移除成员'**
  String get agentGroupRemoveMember;

  /// No description provided for @agentGroupAddAgent.
  ///
  /// In zh, this message translates to:
  /// **'添加智能体'**
  String get agentGroupAddAgent;

  /// No description provided for @agentGroupAgentUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'此智能体无法加入群聊。'**
  String get agentGroupAgentUnavailable;

  /// No description provided for @agentGroupAgentsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载智能体。'**
  String get agentGroupAgentsLoadFailed;

  /// No description provided for @agentGroupTurnPolicy.
  ///
  /// In zh, this message translates to:
  /// **'由谁回复'**
  String get agentGroupTurnPolicy;

  /// No description provided for @agentGroupPolicyMention.
  ///
  /// In zh, this message translates to:
  /// **'被提及时'**
  String get agentGroupPolicyMention;

  /// No description provided for @agentGroupPolicyMentionHint.
  ///
  /// In zh, this message translates to:
  /// **'被 @ 提及的智能体会回复。未提及任何智能体时，所有未静音的智能体都会回复。'**
  String get agentGroupPolicyMentionHint;

  /// No description provided for @agentGroupPolicyRoundRobin.
  ///
  /// In zh, this message translates to:
  /// **'轮流'**
  String get agentGroupPolicyRoundRobin;

  /// No description provided for @agentGroupPolicyRoundRobinHint.
  ///
  /// In zh, this message translates to:
  /// **'智能体依次回复。'**
  String get agentGroupPolicyRoundRobinHint;

  /// No description provided for @agentGroupMaxTurns.
  ///
  /// In zh, this message translates to:
  /// **'轮次上限'**
  String get agentGroupMaxTurns;

  /// No description provided for @agentGroupMaxTurnsHint.
  ///
  /// In zh, this message translates to:
  /// **'智能体停止前最多回复的次数。'**
  String get agentGroupMaxTurnsHint;

  /// No description provided for @agentGroupTokenBudget.
  ///
  /// In zh, this message translates to:
  /// **'Token 上限（可选）'**
  String get agentGroupTokenBudget;

  /// No description provided for @agentGroupTokenBudgetNone.
  ///
  /// In zh, this message translates to:
  /// **'不限制'**
  String get agentGroupTokenBudgetNone;

  /// No description provided for @agentGroupCreate.
  ///
  /// In zh, this message translates to:
  /// **'创建群聊'**
  String get agentGroupCreate;

  /// No description provided for @agentGroupSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get agentGroupSave;

  /// No description provided for @agentGroupSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法保存群聊。'**
  String get agentGroupSaveFailed;

  /// No description provided for @homeDrawerScheduledTasks.
  ///
  /// In zh, this message translates to:
  /// **'定时任务'**
  String get homeDrawerScheduledTasks;

  /// No description provided for @scheduleTaskAskBeforePrivileged.
  ///
  /// In zh, this message translates to:
  /// **'执行特权操作前询问'**
  String get scheduleTaskAskBeforePrivileged;

  /// No description provided for @scheduleTaskCreate.
  ///
  /// In zh, this message translates to:
  /// **'新建定时任务'**
  String get scheduleTaskCreate;

  /// No description provided for @scheduleTaskTitleLabel.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get scheduleTaskTitleLabel;

  /// No description provided for @scheduleTaskPromptLabel.
  ///
  /// In zh, this message translates to:
  /// **'提示词'**
  String get scheduleTaskPromptLabel;

  /// No description provided for @scheduleTaskPromptRequired.
  ///
  /// In zh, this message translates to:
  /// **'必填：智能体要执行的内容'**
  String get scheduleTaskPromptRequired;

  /// No description provided for @homeDrawerPinnedConversations.
  ///
  /// In zh, this message translates to:
  /// **'置顶会话'**
  String get homeDrawerPinnedConversations;

  /// No description provided for @homeDrawerAgentSection.
  ///
  /// In zh, this message translates to:
  /// **'Agent'**
  String get homeDrawerAgentSection;

  /// No description provided for @homeDrawerOmniAiSection.
  ///
  /// In zh, this message translates to:
  /// **'小万'**
  String get homeDrawerOmniAiSection;

  /// No description provided for @homeDrawerChatOnlySection.
  ///
  /// In zh, this message translates to:
  /// **'纯聊天'**
  String get homeDrawerChatOnlySection;

  /// No description provided for @homeDrawerAgentNoProject.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get homeDrawerAgentNoProject;

  /// No description provided for @homeDrawerGreeting.
  ///
  /// In zh, this message translates to:
  /// **'你好！'**
  String get homeDrawerGreeting;

  /// No description provided for @homeDrawerWelcome.
  ///
  /// In zh, this message translates to:
  /// **'欢迎使用小万'**
  String get homeDrawerWelcome;

  /// No description provided for @homeDrawerDawnGreeting.
  ///
  /// In zh, this message translates to:
  /// **'凌晨啦'**
  String get homeDrawerDawnGreeting;

  /// No description provided for @homeDrawerDawnSub.
  ///
  /// In zh, this message translates to:
  /// **'还没休息吗？'**
  String get homeDrawerDawnSub;

  /// No description provided for @homeDrawerDawnGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'天还没亮'**
  String get homeDrawerDawnGreeting2;

  /// No description provided for @homeDrawerDawnSub2.
  ///
  /// In zh, this message translates to:
  /// **'早起的你辛苦啦～'**
  String get homeDrawerDawnSub2;

  /// No description provided for @homeDrawerDawnGreeting3.
  ///
  /// In zh, this message translates to:
  /// **'深夜的时光很静'**
  String get homeDrawerDawnGreeting3;

  /// No description provided for @homeDrawerDawnSub3.
  ///
  /// In zh, this message translates to:
  /// **'但也要记得给身体留些休息呀～'**
  String get homeDrawerDawnSub3;

  /// No description provided for @homeDrawerMorningGreeting.
  ///
  /// In zh, this message translates to:
  /// **'早安！'**
  String get homeDrawerMorningGreeting;

  /// No description provided for @homeDrawerMorningSub.
  ///
  /// In zh, this message translates to:
  /// **'开启元气一天'**
  String get homeDrawerMorningSub;

  /// No description provided for @homeDrawerMorningGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'早呀！'**
  String get homeDrawerMorningGreeting2;

  /// No description provided for @homeDrawerMorningSub2.
  ///
  /// In zh, this message translates to:
  /// **'新的一天开始啦'**
  String get homeDrawerMorningSub2;

  /// No description provided for @homeDrawerForenoonGreeting.
  ///
  /// In zh, this message translates to:
  /// **'上午好！'**
  String get homeDrawerForenoonGreeting;

  /// No description provided for @homeDrawerForenoonSub.
  ///
  /// In zh, this message translates to:
  /// **'再忙也别忘了活动下肩膀'**
  String get homeDrawerForenoonSub;

  /// No description provided for @homeDrawerForenoonGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'上午的效率超棒！'**
  String get homeDrawerForenoonGreeting2;

  /// No description provided for @homeDrawerForenoonSub2.
  ///
  /// In zh, this message translates to:
  /// **'继续加油'**
  String get homeDrawerForenoonSub2;

  /// No description provided for @homeDrawerLunchGreeting.
  ///
  /// In zh, this message translates to:
  /// **'午饭时间到！'**
  String get homeDrawerLunchGreeting;

  /// No description provided for @homeDrawerLunchSub.
  ///
  /// In zh, this message translates to:
  /// **'好好吃饭，别凑合'**
  String get homeDrawerLunchSub;

  /// No description provided for @homeDrawerLunchGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'午安～'**
  String get homeDrawerLunchGreeting2;

  /// No description provided for @homeDrawerLunchSub2.
  ///
  /// In zh, this message translates to:
  /// **'吃完记得歇会儿'**
  String get homeDrawerLunchSub2;

  /// No description provided for @homeDrawerLunchGreeting3.
  ///
  /// In zh, this message translates to:
  /// **'午餐不知道吃什么？'**
  String get homeDrawerLunchGreeting3;

  /// No description provided for @homeDrawerLunchSub3.
  ///
  /// In zh, this message translates to:
  /// **'让小万帮你推荐吧！'**
  String get homeDrawerLunchSub3;

  /// No description provided for @homeDrawerAfternoonGreeting.
  ///
  /// In zh, this message translates to:
  /// **'喝杯茶提提神'**
  String get homeDrawerAfternoonGreeting;

  /// No description provided for @homeDrawerAfternoonSub.
  ///
  /// In zh, this message translates to:
  /// **'剩下的任务也能轻松搞定～'**
  String get homeDrawerAfternoonSub;

  /// No description provided for @homeDrawerAfternoonGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'工作间隙看看窗外'**
  String get homeDrawerAfternoonGreeting2;

  /// No description provided for @homeDrawerAfternoonSub2.
  ///
  /// In zh, this message translates to:
  /// **'让眼睛歇一歇～'**
  String get homeDrawerAfternoonSub2;

  /// No description provided for @homeDrawerEveningGreeting.
  ///
  /// In zh, this message translates to:
  /// **'回家路上慢点'**
  String get homeDrawerEveningGreeting;

  /// No description provided for @homeDrawerEveningSub.
  ///
  /// In zh, this message translates to:
  /// **'今晚好好放松～'**
  String get homeDrawerEveningSub;

  /// No description provided for @homeDrawerEveningGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'傍晚了'**
  String get homeDrawerEveningGreeting2;

  /// No description provided for @homeDrawerEveningSub2.
  ///
  /// In zh, this message translates to:
  /// **'吹来的晚风很舒服呀！～'**
  String get homeDrawerEveningSub2;

  /// No description provided for @homeDrawerEveningGreeting3.
  ///
  /// In zh, this message translates to:
  /// **'忙了一天'**
  String get homeDrawerEveningGreeting3;

  /// No description provided for @homeDrawerEveningSub3.
  ///
  /// In zh, this message translates to:
  /// **'吃顿好的犒劳自己～'**
  String get homeDrawerEveningSub3;

  /// No description provided for @homeDrawerNightGreeting.
  ///
  /// In zh, this message translates to:
  /// **'晚上好！'**
  String get homeDrawerNightGreeting;

  /// No description provided for @homeDrawerNightSub.
  ///
  /// In zh, this message translates to:
  /// **'享受属于自己的时光吧～'**
  String get homeDrawerNightSub;

  /// No description provided for @homeDrawerNightGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'夜色渐浓'**
  String get homeDrawerNightGreeting2;

  /// No description provided for @homeDrawerNightSub2.
  ///
  /// In zh, this message translates to:
  /// **'准备下早点休息啦～'**
  String get homeDrawerNightSub2;

  /// No description provided for @homeDrawerNightGreeting3.
  ///
  /// In zh, this message translates to:
  /// **'该休息了'**
  String get homeDrawerNightGreeting3;

  /// No description provided for @homeDrawerNightSub3.
  ///
  /// In zh, this message translates to:
  /// **'让小万帮你定个闹钟吧！'**
  String get homeDrawerNightSub3;

  /// No description provided for @homeDrawerLateNightGreeting.
  ///
  /// In zh, this message translates to:
  /// **'放下手机早点睡'**
  String get homeDrawerLateNightGreeting;

  /// No description provided for @homeDrawerLateNightSub.
  ///
  /// In zh, this message translates to:
  /// **'明天才能元气满满～'**
  String get homeDrawerLateNightSub;

  /// No description provided for @homeDrawerLateNightGreeting2.
  ///
  /// In zh, this message translates to:
  /// **'深夜了'**
  String get homeDrawerLateNightGreeting2;

  /// No description provided for @homeDrawerLateNightSub2.
  ///
  /// In zh, this message translates to:
  /// **'好好和今天说晚安～'**
  String get homeDrawerLateNightSub2;

  /// No description provided for @dialogCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get dialogCancel;

  /// No description provided for @dialogConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get dialogConfirm;

  /// No description provided for @dialogOk.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get dialogOk;

  /// No description provided for @dialogLoading.
  ///
  /// In zh, this message translates to:
  /// **'加载中'**
  String get dialogLoading;

  /// No description provided for @dialogPleaseWait.
  ///
  /// In zh, this message translates to:
  /// **'请稍候...'**
  String get dialogPleaseWait;

  /// No description provided for @webviewDownloading.
  ///
  /// In zh, this message translates to:
  /// **'正在下载中，请稍候...'**
  String get webviewDownloading;

  /// No description provided for @webviewDownloadStarted.
  ///
  /// In zh, this message translates to:
  /// **'开始下载...'**
  String get webviewDownloadStarted;

  /// No description provided for @webviewImageSaved.
  ///
  /// In zh, this message translates to:
  /// **'图片已保存到相册'**
  String get webviewImageSaved;

  /// No description provided for @webviewFileSavedDownloads.
  ///
  /// In zh, this message translates to:
  /// **'文件已保存到下载目录'**
  String get webviewFileSavedDownloads;

  /// No description provided for @webviewFileSaved.
  ///
  /// In zh, this message translates to:
  /// **'文件已下载：{fileName}'**
  String webviewFileSaved(Object fileName);

  /// No description provided for @webviewDownloadFailed.
  ///
  /// In zh, this message translates to:
  /// **'下载失败'**
  String get webviewDownloadFailed;

  /// No description provided for @webviewBrowse.
  ///
  /// In zh, this message translates to:
  /// **'网页浏览'**
  String get webviewBrowse;

  /// No description provided for @webviewRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get webviewRefresh;

  /// No description provided for @webviewLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'页面加载失败'**
  String get webviewLoadFailed;

  /// No description provided for @webviewUnknownError.
  ///
  /// In zh, this message translates to:
  /// **'未知错误'**
  String get webviewUnknownError;

  /// No description provided for @webviewReload.
  ///
  /// In zh, this message translates to:
  /// **'重新加载'**
  String get webviewReload;

  /// No description provided for @openclawBaseUrlEmpty.
  ///
  /// In zh, this message translates to:
  /// **'OpenClaw Base URL 为空，请先配置'**
  String get openclawBaseUrlEmpty;

  /// No description provided for @openclawConnected.
  ///
  /// In zh, this message translates to:
  /// **'OpenClaw 连接成功，Gateway 协议正常'**
  String get openclawConnected;

  /// No description provided for @openclawConnectedNoChallenge.
  ///
  /// In zh, this message translates to:
  /// **'OpenClaw 已连接但未收到 challenge，请检查 Gateway 版本'**
  String get openclawConnectedNoChallenge;

  /// No description provided for @openclawTimeout.
  ///
  /// In zh, this message translates to:
  /// **'OpenClaw 连接超时，请检查服务地址和网络'**
  String get openclawTimeout;

  /// No description provided for @openclawFailed.
  ///
  /// In zh, this message translates to:
  /// **'OpenClaw 连接失败：{error}'**
  String openclawFailed(Object error);

  /// No description provided for @chatHistoryExpandAll.
  ///
  /// In zh, this message translates to:
  /// **'展开全部日期'**
  String get chatHistoryExpandAll;

  /// No description provided for @chatHistoryCollapseAll.
  ///
  /// In zh, this message translates to:
  /// **'折叠全部日期'**
  String get chatHistoryCollapseAll;

  /// No description provided for @chatHistoryMessageCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条消息'**
  String chatHistoryMessageCount(Object count);

  /// No description provided for @chatHistoryUntitled.
  ///
  /// In zh, this message translates to:
  /// **'未命名对话'**
  String get chatHistoryUntitled;

  /// No description provided for @authContinueTaskRequires.
  ///
  /// In zh, this message translates to:
  /// **'继续任务仅要求：{permissions}'**
  String authContinueTaskRequires(Object permissions);

  /// No description provided for @authSetPermissions.
  ///
  /// In zh, this message translates to:
  /// **'设置权限'**
  String get authSetPermissions;

  /// No description provided for @authPermissionsSafe.
  ///
  /// In zh, this message translates to:
  /// **'请放心，这些权限你随时可以收回'**
  String get authPermissionsSafe;

  /// No description provided for @authCheckingPermissions.
  ///
  /// In zh, this message translates to:
  /// **'权限检查中...'**
  String get authCheckingPermissions;

  /// No description provided for @authContinueTask.
  ///
  /// In zh, this message translates to:
  /// **'继续任务'**
  String get authContinueTask;

  /// No description provided for @permissionAccessibility.
  ///
  /// In zh, this message translates to:
  /// **'无障碍权限'**
  String get permissionAccessibility;

  /// No description provided for @permissionAccessibilityAndroidGui.
  ///
  /// In zh, this message translates to:
  /// **'Android GUI 无障碍权限'**
  String get permissionAccessibilityAndroidGui;

  /// No description provided for @backupTitle.
  ///
  /// In zh, this message translates to:
  /// **'导出与导入'**
  String get backupTitle;

  /// No description provided for @backupSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'备份或恢复提供商、工具与设置'**
  String get backupSubtitle;

  /// No description provided for @backupExportSection.
  ///
  /// In zh, this message translates to:
  /// **'导出'**
  String get backupExportSection;

  /// No description provided for @backupImportSection.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get backupImportSection;

  /// No description provided for @backupEverything.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get backupEverything;

  /// No description provided for @backupCategoryProviders.
  ///
  /// In zh, this message translates to:
  /// **'模型提供商'**
  String get backupCategoryProviders;

  /// No description provided for @backupCategoryMcp.
  ///
  /// In zh, this message translates to:
  /// **'MCP 服务器'**
  String get backupCategoryMcp;

  /// No description provided for @backupCategoryModels.
  ///
  /// In zh, this message translates to:
  /// **'模型设置'**
  String get backupCategoryModels;

  /// No description provided for @backupCategorySettings.
  ///
  /// In zh, this message translates to:
  /// **'应用设置'**
  String get backupCategorySettings;

  /// No description provided for @backupCategoryVariables.
  ///
  /// In zh, this message translates to:
  /// **'环境变量'**
  String get backupCategoryVariables;

  /// No description provided for @backupIncludeSecrets.
  ///
  /// In zh, this message translates to:
  /// **'包含密钥'**
  String get backupIncludeSecrets;

  /// No description provided for @backupSecretsHint.
  ///
  /// In zh, this message translates to:
  /// **'不包含密钥时，API Key、令牌和变量值不会写入文件。包含密钥时，文件会用你的密码加密。密码丢失后无法找回。'**
  String get backupSecretsHint;

  /// No description provided for @backupPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get backupPassword;

  /// No description provided for @backupPasswordRepeat.
  ///
  /// In zh, this message translates to:
  /// **'再次输入密码'**
  String get backupPasswordRepeat;

  /// No description provided for @backupPasswordTitle.
  ///
  /// In zh, this message translates to:
  /// **'此备份已加密'**
  String get backupPasswordTitle;

  /// No description provided for @backupPasswordTooShort.
  ///
  /// In zh, this message translates to:
  /// **'密码至少需要 8 个字符'**
  String get backupPasswordTooShort;

  /// No description provided for @backupPasswordMismatch.
  ///
  /// In zh, this message translates to:
  /// **'两次输入的密码不一致'**
  String get backupPasswordMismatch;

  /// No description provided for @backupExportAction.
  ///
  /// In zh, this message translates to:
  /// **'导出到文件'**
  String get backupExportAction;

  /// No description provided for @backupExported.
  ///
  /// In zh, this message translates to:
  /// **'备份已保存'**
  String get backupExported;

  /// No description provided for @backupChooseFile.
  ///
  /// In zh, this message translates to:
  /// **'选择备份文件'**
  String get backupChooseFile;

  /// No description provided for @backupImportHint.
  ///
  /// In zh, this message translates to:
  /// **'导入前会先显示将要更改的内容。'**
  String get backupImportHint;

  /// No description provided for @backupPreviewTitle.
  ///
  /// In zh, this message translates to:
  /// **'导入此备份？'**
  String get backupPreviewTitle;

  /// No description provided for @backupNoOverwrites.
  ///
  /// In zh, this message translates to:
  /// **'不会覆盖现有条目。'**
  String get backupNoOverwrites;

  /// No description provided for @backupOverwrites.
  ///
  /// In zh, this message translates to:
  /// **'以下条目将被覆盖：'**
  String get backupOverwrites;

  /// No description provided for @backupWarnings.
  ///
  /// In zh, this message translates to:
  /// **'请注意：'**
  String get backupWarnings;

  /// No description provided for @backupMcpWarning.
  ///
  /// In zh, this message translates to:
  /// **'MCP 服务器将发生更改，正在运行的 Agent 会断开连接。'**
  String get backupMcpWarning;

  /// No description provided for @backupImportAction.
  ///
  /// In zh, this message translates to:
  /// **'导入'**
  String get backupImportAction;

  /// No description provided for @backupContinue.
  ///
  /// In zh, this message translates to:
  /// **'继续'**
  String get backupContinue;

  /// No description provided for @backupCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get backupCancel;

  /// No description provided for @backupOk.
  ///
  /// In zh, this message translates to:
  /// **'确定'**
  String get backupOk;

  /// No description provided for @backupImported.
  ///
  /// In zh, this message translates to:
  /// **'备份已导入'**
  String get backupImported;

  /// No description provided for @backupImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导入失败'**
  String get backupImportFailed;

  /// No description provided for @backupRestartHint.
  ///
  /// In zh, this message translates to:
  /// **'请重启应用，使所有更改生效。'**
  String get backupRestartHint;

  /// No description provided for @backupWarningInvalid.
  ///
  /// In zh, this message translates to:
  /// **'条目无效，已跳过'**
  String get backupWarningInvalid;

  /// No description provided for @backupWarningAccount.
  ///
  /// In zh, this message translates to:
  /// **'账号类提供商，请重新登录'**
  String get backupWarningAccount;

  /// No description provided for @backupWarningProviderMissing.
  ///
  /// In zh, this message translates to:
  /// **'缺少对应的模型提供商'**
  String get backupWarningProviderMissing;

  /// No description provided for @backupWarningCredential.
  ///
  /// In zh, this message translates to:
  /// **'需要重新填写密钥'**
  String get backupWarningCredential;

  /// No description provided for @backupWarningVariable.
  ///
  /// In zh, this message translates to:
  /// **'需要重新填写变量值'**
  String get backupWarningVariable;

  /// No description provided for @backupWarningBuiltin.
  ///
  /// In zh, this message translates to:
  /// **'已改用内置服务'**
  String get backupWarningBuiltin;

  /// No description provided for @backupErrorNotABackup.
  ///
  /// In zh, this message translates to:
  /// **'该文件不是 OmniBot 备份'**
  String get backupErrorNotABackup;

  /// No description provided for @backupErrorVersion.
  ///
  /// In zh, this message translates to:
  /// **'此备份需要更新版本的应用'**
  String get backupErrorVersion;

  /// No description provided for @backupErrorCorrupt.
  ///
  /// In zh, this message translates to:
  /// **'备份文件已损坏'**
  String get backupErrorCorrupt;

  /// No description provided for @backupErrorWrongPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码错误，或文件已被修改'**
  String get backupErrorWrongPassword;

  /// No description provided for @backupErrorWrite.
  ///
  /// In zh, this message translates to:
  /// **'导入失败，已恢复原有设置。'**
  String get backupErrorWrite;

  /// No description provided for @backupErrorRestore.
  ///
  /// In zh, this message translates to:
  /// **'导入失败，且原有设置未能完全恢复，请检查设置。'**
  String get backupErrorRestore;

  /// No description provided for @backupErrorGeneric.
  ///
  /// In zh, this message translates to:
  /// **'备份操作失败'**
  String get backupErrorGeneric;

  /// No description provided for @chatQueueCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条待发送'**
  String chatQueueCount(Object count);

  /// No description provided for @chatQueuePaused.
  ///
  /// In zh, this message translates to:
  /// **'队列已暂停'**
  String get chatQueuePaused;

  /// No description provided for @chatQueueSendNow.
  ///
  /// In zh, this message translates to:
  /// **'立即发送'**
  String get chatQueueSendNow;

  /// No description provided for @chatQueueEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑排队消息'**
  String get chatQueueEdit;

  /// No description provided for @chatQueueRemove.
  ///
  /// In zh, this message translates to:
  /// **'移出队列'**
  String get chatQueueRemove;

  /// No description provided for @chatQueueAttachment.
  ///
  /// In zh, this message translates to:
  /// **'附件'**
  String get chatQueueAttachment;

  /// No description provided for @chatQueueAdded.
  ///
  /// In zh, this message translates to:
  /// **'已加入队列'**
  String get chatQueueAdded;

  /// No description provided for @chatQueueAlreadySent.
  ///
  /// In zh, this message translates to:
  /// **'该消息已发送'**
  String get chatQueueAlreadySent;

  /// No description provided for @chatQueueSentToTask.
  ///
  /// In zh, this message translates to:
  /// **'已发送，智能体将在下一步读取。'**
  String get chatQueueSentToTask;

  /// No description provided for @chatQueueUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'消息无法加入队列，请等待当前回复结束'**
  String get chatQueueUnavailable;

  /// No description provided for @chatQueueNext.
  ///
  /// In zh, this message translates to:
  /// **'排队发送'**
  String get chatQueueNext;

  /// No description provided for @chatQueueSteer.
  ///
  /// In zh, this message translates to:
  /// **'引导'**
  String get chatQueueSteer;

  /// No description provided for @chatQueueHint.
  ///
  /// In zh, this message translates to:
  /// **'继续输入任务或补充要求…'**
  String get chatQueueHint;

  /// No description provided for @chatStopAndSend.
  ///
  /// In zh, this message translates to:
  /// **'停止并立即发送'**
  String get chatStopAndSend;

  /// No description provided for @chatQueueNextDescription.
  ///
  /// In zh, this message translates to:
  /// **'当前回复结束后发送消息'**
  String get chatQueueNextDescription;

  /// No description provided for @chatQueueSteerDescription.
  ///
  /// In zh, this message translates to:
  /// **'把消息加入正在运行的任务；智能体不支持时改为排队'**
  String get chatQueueSteerDescription;

  /// No description provided for @chatStopAndSendDescription.
  ///
  /// In zh, this message translates to:
  /// **'停止当前任务，然后发送消息'**
  String get chatStopAndSendDescription;

  /// No description provided for @chatBusySendSetDefault.
  ///
  /// In zh, this message translates to:
  /// **'设为默认'**
  String get chatBusySendSetDefault;

  /// No description provided for @settingsDefaultAgentTitle.
  ///
  /// In zh, this message translates to:
  /// **'默认智能体'**
  String get settingsDefaultAgentTitle;

  /// No description provided for @settingsDefaultAgentSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'新对话和首页默认使用'**
  String get settingsDefaultAgentSubtitle;

  /// No description provided for @settingsDefaultAgentBuiltIn.
  ///
  /// In zh, this message translates to:
  /// **'小万'**
  String get settingsDefaultAgentBuiltIn;

  /// No description provided for @settingsDefaultAgentPureChat.
  ///
  /// In zh, this message translates to:
  /// **'纯聊天'**
  String get settingsDefaultAgentPureChat;

  /// No description provided for @settingsBusySendTitle.
  ///
  /// In zh, this message translates to:
  /// **'智能体工作时'**
  String get settingsBusySendTitle;

  /// No description provided for @settingsBusySendFollowDefault.
  ///
  /// In zh, this message translates to:
  /// **'使用默认设置'**
  String get settingsBusySendFollowDefault;

  /// No description provided for @chatSteerQueuedInstead.
  ///
  /// In zh, this message translates to:
  /// **'当前任务暂时无法补充，消息已加入队列'**
  String get chatSteerQueuedInstead;

  /// No description provided for @chatStopFailedQueued.
  ///
  /// In zh, this message translates to:
  /// **'无法停止当前任务，消息已加入队列'**
  String get chatStopFailedQueued;

  /// No description provided for @chatSteeringWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待加入当前任务'**
  String get chatSteeringWaiting;

  /// No description provided for @chatSteeringUnconfirmed.
  ///
  /// In zh, this message translates to:
  /// **'补充状态待确认'**
  String get chatSteeringUnconfirmed;

  /// No description provided for @chatSteeringReviewed.
  ///
  /// In zh, this message translates to:
  /// **'已查看'**
  String get chatSteeringReviewed;

  /// No description provided for @chatSteeringCheck.
  ///
  /// In zh, this message translates to:
  /// **'请先查看对话记录，再决定是否重发'**
  String get chatSteeringCheck;

  /// No description provided for @vscreenTitle.
  ///
  /// In zh, this message translates to:
  /// **'虚拟屏幕'**
  String get vscreenTitle;

  /// No description provided for @vscreenSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'让 Agent 在私有屏幕上使用应用'**
  String get vscreenSubtitle;

  /// No description provided for @vscreenSwitchDesc.
  ///
  /// In zh, this message translates to:
  /// **'Agent 在私有屏幕上使用应用，不影响你的屏幕。'**
  String get vscreenSwitchDesc;

  /// No description provided for @vscreenUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'虚拟屏幕需要 Shizuku 或 root 权限。'**
  String get vscreenUnavailable;

  /// No description provided for @vscreenOpenPermissions.
  ///
  /// In zh, this message translates to:
  /// **'打开权限设置'**
  String get vscreenOpenPermissions;

  /// No description provided for @vscreenLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载虚拟屏幕。'**
  String get vscreenLoadFailed;

  /// No description provided for @vscreenRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get vscreenRetry;

  /// No description provided for @vscreenActionFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试。'**
  String get vscreenActionFailed;

  /// No description provided for @vscreenNoApp.
  ///
  /// In zh, this message translates to:
  /// **'未打开应用'**
  String get vscreenNoApp;

  /// No description provided for @vscreenOwner.
  ///
  /// In zh, this message translates to:
  /// **'使用者：{name}'**
  String vscreenOwner(String name);

  /// No description provided for @vscreenLastAction.
  ///
  /// In zh, this message translates to:
  /// **'上次操作：{action}'**
  String vscreenLastAction(String action);

  /// No description provided for @vscreenYouControl.
  ///
  /// In zh, this message translates to:
  /// **'你正在控制，Agent 正在等待。'**
  String get vscreenYouControl;

  /// No description provided for @vscreenTakeControl.
  ///
  /// In zh, this message translates to:
  /// **'接管控制'**
  String get vscreenTakeControl;

  /// No description provided for @vscreenHandBack.
  ///
  /// In zh, this message translates to:
  /// **'交还控制'**
  String get vscreenHandBack;

  /// No description provided for @vscreenStop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get vscreenStop;

  /// No description provided for @vscreenPictureLabel.
  ///
  /// In zh, this message translates to:
  /// **'虚拟屏幕实时画面：{app}'**
  String vscreenPictureLabel(String app);

  /// No description provided for @vscreenNoPicture.
  ///
  /// In zh, this message translates to:
  /// **'没有画面'**
  String get vscreenNoPicture;

  /// No description provided for @vscreenBlockedTitle.
  ///
  /// In zh, this message translates to:
  /// **'此应用已被屏蔽'**
  String get vscreenBlockedTitle;

  /// No description provided for @vscreenBlockedDesc.
  ///
  /// In zh, this message translates to:
  /// **'不会显示其画面，Agent 也无法使用。'**
  String get vscreenBlockedDesc;

  /// No description provided for @vscreenTextHint.
  ///
  /// In zh, this message translates to:
  /// **'要输入的文字'**
  String get vscreenTextHint;

  /// No description provided for @vscreenSendText.
  ///
  /// In zh, this message translates to:
  /// **'发送文字'**
  String get vscreenSendText;

  /// No description provided for @vscreenKeyBack.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get vscreenKeyBack;

  /// No description provided for @vscreenKeyRecents.
  ///
  /// In zh, this message translates to:
  /// **'最近任务'**
  String get vscreenKeyRecents;

  /// No description provided for @vscreenKeyDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get vscreenKeyDelete;

  /// No description provided for @vscreenKeyEnter.
  ///
  /// In zh, this message translates to:
  /// **'回车'**
  String get vscreenKeyEnter;

  /// No description provided for @vscreenBlockedApps.
  ///
  /// In zh, this message translates to:
  /// **'已屏蔽的应用'**
  String get vscreenBlockedApps;

  /// No description provided for @vscreenBlockedAppsDesc.
  ///
  /// In zh, this message translates to:
  /// **'Agent 无法打开或查看这些应用。'**
  String get vscreenBlockedAppsDesc;

  /// No description provided for @vscreenBlockApp.
  ///
  /// In zh, this message translates to:
  /// **'屏蔽应用'**
  String get vscreenBlockApp;

  /// No description provided for @vscreenSearchApps.
  ///
  /// In zh, this message translates to:
  /// **'搜索应用'**
  String get vscreenSearchApps;

  /// No description provided for @vscreenNoApps.
  ///
  /// In zh, this message translates to:
  /// **'未找到应用'**
  String get vscreenNoApps;

  /// No description provided for @vscreenAppsLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法加载应用列表。'**
  String get vscreenAppsLoadFailed;

  /// No description provided for @vscreenAlwaysBlocked.
  ///
  /// In zh, this message translates to:
  /// **'始终屏蔽'**
  String get vscreenAlwaysBlocked;

  /// No description provided for @vscreenUnblockApp.
  ///
  /// In zh, this message translates to:
  /// **'取消屏蔽 {name}'**
  String vscreenUnblockApp(String name);

  /// No description provided for @vscreenUnblockTitle.
  ///
  /// In zh, this message translates to:
  /// **'取消屏蔽 {name}？'**
  String vscreenUnblockTitle(String name);

  /// No description provided for @vscreenUnblockDesc.
  ///
  /// In zh, this message translates to:
  /// **'之后 Agent 可以打开此应用并查看其内容。'**
  String get vscreenUnblockDesc;

  /// No description provided for @vscreenUnblock.
  ///
  /// In zh, this message translates to:
  /// **'取消屏蔽'**
  String get vscreenUnblock;

  /// No description provided for @agentFeedbackTitle.
  ///
  /// In zh, this message translates to:
  /// **'反馈'**
  String get agentFeedbackTitle;

  /// No description provided for @agentFeedbackDescription.
  ///
  /// In zh, this message translates to:
  /// **'来自你对回答的评价。已启用且有文字的备注会随提示词发送给 Agent。'**
  String get agentFeedbackDescription;

  /// No description provided for @agentFeedbackEmpty.
  ///
  /// In zh, this message translates to:
  /// **'在对话中评价回答后，备注会显示在这里。'**
  String get agentFeedbackEmpty;

  /// No description provided for @chatReplyMore.
  ///
  /// In zh, this message translates to:
  /// **'更多操作'**
  String get chatReplyMore;

  /// No description provided for @chatReplyCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get chatReplyCopy;

  /// No description provided for @chatReplyRegenerate.
  ///
  /// In zh, this message translates to:
  /// **'重新生成'**
  String get chatReplyRegenerate;

  /// No description provided for @chatReplyShorter.
  ///
  /// In zh, this message translates to:
  /// **'更简短'**
  String get chatReplyShorter;

  /// No description provided for @chatReplyEasier.
  ///
  /// In zh, this message translates to:
  /// **'更易懂'**
  String get chatReplyEasier;

  /// No description provided for @chatReplyChangeStyle.
  ///
  /// In zh, this message translates to:
  /// **'更改风格'**
  String get chatReplyChangeStyle;

  /// No description provided for @chatReplyDetailed.
  ///
  /// In zh, this message translates to:
  /// **'更详细'**
  String get chatReplyDetailed;

  /// No description provided for @chatReplyBullets.
  ///
  /// In zh, this message translates to:
  /// **'要点列表'**
  String get chatReplyBullets;

  /// No description provided for @chatReplySteps.
  ///
  /// In zh, this message translates to:
  /// **'分步说明'**
  String get chatReplySteps;

  /// No description provided for @chatReplyFriendly.
  ///
  /// In zh, this message translates to:
  /// **'亲切'**
  String get chatReplyFriendly;

  /// No description provided for @chatReplyFormal.
  ///
  /// In zh, this message translates to:
  /// **'正式'**
  String get chatReplyFormal;

  /// No description provided for @chatReplyBranch.
  ///
  /// In zh, this message translates to:
  /// **'从此处创建分支'**
  String get chatReplyBranch;

  /// No description provided for @chatMessageDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get chatMessageDelete;

  /// No description provided for @chatDeleteTurnTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除消息和回复？'**
  String get chatDeleteTurnTitle;

  /// No description provided for @chatDeleteReplyTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除回复？'**
  String get chatDeleteReplyTitle;

  /// No description provided for @chatDeleteTurnBody.
  ///
  /// In zh, this message translates to:
  /// **'将删除你的消息及其回复，且无法撤销。Agent 会根据剩余消息开始新会话。'**
  String get chatDeleteTurnBody;

  /// No description provided for @chatDeleteReplyBody.
  ///
  /// In zh, this message translates to:
  /// **'仅删除回复，你的消息会保留。此操作无法撤销。Agent 会根据剩余消息开始新会话。'**
  String get chatDeleteReplyBody;

  /// No description provided for @chatDeleteFailed.
  ///
  /// In zh, this message translates to:
  /// **'删除失败：{reason}'**
  String chatDeleteFailed(Object reason);

  /// No description provided for @chatDeleteHistoryUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'无法加载更早的消息'**
  String get chatDeleteHistoryUnavailable;

  /// No description provided for @chatBranchOpened.
  ///
  /// In zh, this message translates to:
  /// **'已打开分支'**
  String get chatBranchOpened;

  /// No description provided for @chatBranchFailed.
  ///
  /// In zh, this message translates to:
  /// **'创建分支失败：{reason}'**
  String chatBranchFailed(Object reason);

  /// No description provided for @chatStylePromptLast.
  ///
  /// In zh, this message translates to:
  /// **'请改写你的上一条回复：{style}。不要运行任何工具，也不要重复之前的工作。请使用与原回复相同的语言作答。'**
  String chatStylePromptLast(Object style);

  /// No description provided for @chatStylePromptEarlier.
  ///
  /// In zh, this message translates to:
  /// **'请改写你之前以下方引文开头的回复：{style}。不要运行任何工具，也不要重复之前的工作。请使用与原回复相同的语言作答。'**
  String chatStylePromptEarlier(Object style);

  /// No description provided for @chatStyleShorter.
  ///
  /// In zh, this message translates to:
  /// **'更简短，只保留要点'**
  String get chatStyleShorter;

  /// No description provided for @chatStyleEasier.
  ///
  /// In zh, this message translates to:
  /// **'更易懂，用词简单，避免术语'**
  String get chatStyleEasier;

  /// No description provided for @chatStyleDetailed.
  ///
  /// In zh, this message translates to:
  /// **'更详细，附上解释和示例'**
  String get chatStyleDetailed;

  /// No description provided for @chatStyleBullets.
  ///
  /// In zh, this message translates to:
  /// **'以要点列表的形式'**
  String get chatStyleBullets;

  /// No description provided for @chatStyleSteps.
  ///
  /// In zh, this message translates to:
  /// **'以分步说明的形式'**
  String get chatStyleSteps;

  /// No description provided for @chatStyleFriendly.
  ///
  /// In zh, this message translates to:
  /// **'使用亲切、轻松的语气'**
  String get chatStyleFriendly;

  /// No description provided for @chatStyleFormal.
  ///
  /// In zh, this message translates to:
  /// **'使用正式、专业的语气'**
  String get chatStyleFormal;

  /// No description provided for @agentFeedbackGood.
  ///
  /// In zh, this message translates to:
  /// **'回答不错'**
  String get agentFeedbackGood;

  /// No description provided for @agentFeedbackBad.
  ///
  /// In zh, this message translates to:
  /// **'回答不好'**
  String get agentFeedbackBad;

  /// No description provided for @agentFeedbackNoteHint.
  ///
  /// In zh, this message translates to:
  /// **'希望 Agent 记住什么？（可选）'**
  String get agentFeedbackNoteHint;

  /// No description provided for @agentFeedbackNoNote.
  ///
  /// In zh, this message translates to:
  /// **'没有备注，不会发送给 Agent'**
  String get agentFeedbackNoNote;

  /// No description provided for @agentFeedbackOnlyThisAgent.
  ///
  /// In zh, this message translates to:
  /// **'仅用于此 Agent'**
  String get agentFeedbackOnlyThisAgent;

  /// No description provided for @agentFeedbackSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get agentFeedbackSave;

  /// No description provided for @agentFeedbackDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get agentFeedbackDelete;

  /// No description provided for @agentFeedbackSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存反馈失败'**
  String get agentFeedbackSaveFailed;

  /// No description provided for @agentFeedbackLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载反馈失败'**
  String get agentFeedbackLoadFailed;

  /// No description provided for @advancedTitle.
  ///
  /// In zh, this message translates to:
  /// **'高级'**
  String get advancedTitle;

  /// No description provided for @advancedWarning.
  ///
  /// In zh, this message translates to:
  /// **'这些数值会改变智能体在此设备上的运行方式。设置不当可能导致变慢或不稳定；出现问题时请恢复默认值。'**
  String get advancedWarning;

  /// No description provided for @advancedSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索设置'**
  String get advancedSearchHint;

  /// No description provided for @advancedNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'没有匹配的设置'**
  String get advancedNoMatch;

  /// No description provided for @advancedLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载失败，点击重试。'**
  String get advancedLoadFailed;

  /// No description provided for @advancedDefault.
  ///
  /// In zh, this message translates to:
  /// **'默认 {value}'**
  String advancedDefault(String value);

  /// No description provided for @advancedRange.
  ///
  /// In zh, this message translates to:
  /// **'范围 {min}–{max}'**
  String advancedRange(String min, String max);

  /// No description provided for @advancedAppliesLive.
  ///
  /// In zh, this message translates to:
  /// **'立即生效'**
  String get advancedAppliesLive;

  /// No description provided for @advancedAppliesNextTurn.
  ///
  /// In zh, this message translates to:
  /// **'下一条消息起生效'**
  String get advancedAppliesNextTurn;

  /// No description provided for @advancedAppliesAgentRestart.
  ///
  /// In zh, this message translates to:
  /// **'智能体重启后生效'**
  String get advancedAppliesAgentRestart;

  /// No description provided for @advancedAdjusted.
  ///
  /// In zh, this message translates to:
  /// **'已设为 {value}，允许范围 {min}–{max}。'**
  String advancedAdjusted(String value, String min, String max);

  /// No description provided for @advancedOn.
  ///
  /// In zh, this message translates to:
  /// **'开'**
  String get advancedOn;

  /// No description provided for @advancedOff.
  ///
  /// In zh, this message translates to:
  /// **'关'**
  String get advancedOff;

  /// No description provided for @advancedSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get advancedSave;

  /// No description provided for @advancedReset.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get advancedReset;

  /// No description provided for @advancedResetAll.
  ///
  /// In zh, this message translates to:
  /// **'全部恢复默认'**
  String get advancedResetAll;

  /// No description provided for @advancedResetAllConfirm.
  ///
  /// In zh, this message translates to:
  /// **'将此页的所有数值恢复为默认值？'**
  String get advancedResetAllConfirm;

  /// No description provided for @agentQuestionAnswer.
  ///
  /// In zh, this message translates to:
  /// **'回答'**
  String get agentQuestionAnswer;

  /// No description provided for @agentQuestionAnswered.
  ///
  /// In zh, this message translates to:
  /// **'已回答'**
  String get agentQuestionAnswered;

  /// No description provided for @agentQuestionDismiss.
  ///
  /// In zh, this message translates to:
  /// **'忽略'**
  String get agentQuestionDismiss;

  /// No description provided for @agentQuestionNext.
  ///
  /// In zh, this message translates to:
  /// **'下一个'**
  String get agentQuestionNext;

  /// No description provided for @agentQuestionRecommended.
  ///
  /// In zh, this message translates to:
  /// **'推荐'**
  String get agentQuestionRecommended;

  /// No description provided for @agentQuestionSelectMany.
  ///
  /// In zh, this message translates to:
  /// **'可多选'**
  String get agentQuestionSelectMany;

  /// No description provided for @agentQuestionSendFailed.
  ///
  /// In zh, this message translates to:
  /// **'回复未送达，可以重试'**
  String get agentQuestionSendFailed;

  /// No description provided for @agentQuestionSubmit.
  ///
  /// In zh, this message translates to:
  /// **'提交'**
  String get agentQuestionSubmit;

  /// No description provided for @agentQuestionTypeAnswer.
  ///
  /// In zh, this message translates to:
  /// **'输入你的回答'**
  String get agentQuestionTypeAnswer;

  /// No description provided for @diagnosticsCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制诊断信息'**
  String get diagnosticsCopy;

  /// No description provided for @diagnosticsCopied.
  ///
  /// In zh, this message translates to:
  /// **'已复制诊断信息'**
  String get diagnosticsCopied;

  /// No description provided for @diagnosticsOverlay.
  ///
  /// In zh, this message translates to:
  /// **'性能浮层'**
  String get diagnosticsOverlay;

  /// No description provided for @diagnosticsOverlayHint.
  ///
  /// In zh, this message translates to:
  /// **'显示帧耗时图表，应用重启后恢复关闭。'**
  String get diagnosticsOverlayHint;

  /// No description provided for @serviceStateStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止'**
  String get serviceStateStopped;

  /// No description provided for @serviceStateUnhealthy.
  ///
  /// In zh, this message translates to:
  /// **'异常'**
  String get serviceStateUnhealthy;

  /// No description provided for @serviceStateRestarting.
  ///
  /// In zh, this message translates to:
  /// **'正在重启'**
  String get serviceStateRestarting;

  /// No description provided for @serviceStateGaveUp.
  ///
  /// In zh, this message translates to:
  /// **'已放弃重启'**
  String get serviceStateGaveUp;

  /// No description provided for @serviceRestartCount.
  ///
  /// In zh, this message translates to:
  /// **'重启次数：{count}'**
  String serviceRestartCount(int count);

  /// No description provided for @serviceStop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get serviceStop;

  /// No description provided for @serviceRestart.
  ///
  /// In zh, this message translates to:
  /// **'重启'**
  String get serviceRestart;

  /// No description provided for @serviceStopFailed.
  ///
  /// In zh, this message translates to:
  /// **'停止服务失败'**
  String get serviceStopFailed;

  /// No description provided for @serviceRestartFailed.
  ///
  /// In zh, this message translates to:
  /// **'重启服务失败'**
  String get serviceRestartFailed;

  /// No description provided for @serviceGaveUpDesc.
  ///
  /// In zh, this message translates to:
  /// **'重启次数过多，守护已停止。'**
  String get serviceGaveUpDesc;

  /// No description provided for @serviceExitCode.
  ///
  /// In zh, this message translates to:
  /// **'退出码 {code}。'**
  String serviceExitCode(int code);

  /// No description provided for @serviceStartAfterReboot.
  ///
  /// In zh, this message translates to:
  /// **'重启设备后启动'**
  String get serviceStartAfterReboot;

  /// No description provided for @serviceStartAfterRebootDesc.
  ///
  /// In zh, this message translates to:
  /// **'适用于已启用且开启守护的服务。'**
  String get serviceStartAfterRebootDesc;

  /// No description provided for @serviceStartAfterRebootFailed.
  ///
  /// In zh, this message translates to:
  /// **'更改重启设置失败'**
  String get serviceStartAfterRebootFailed;

  /// No description provided for @serviceWatchdog.
  ///
  /// In zh, this message translates to:
  /// **'守护'**
  String get serviceWatchdog;

  /// No description provided for @serviceWatchdogDesc.
  ///
  /// In zh, this message translates to:
  /// **'服务崩溃或健康检查失败时自动重启。正常结束的服务保持停止。'**
  String get serviceWatchdogDesc;

  /// No description provided for @serviceRestartDelay.
  ///
  /// In zh, this message translates to:
  /// **'重启延迟（秒）'**
  String get serviceRestartDelay;

  /// No description provided for @serviceRestartDelayHelp.
  ///
  /// In zh, this message translates to:
  /// **'首次重启前的等待时间，之后会逐渐延长。'**
  String get serviceRestartDelayHelp;

  /// No description provided for @serviceMaxRestarts.
  ///
  /// In zh, this message translates to:
  /// **'最大重启次数'**
  String get serviceMaxRestarts;

  /// No description provided for @serviceWindowMinutes.
  ///
  /// In zh, this message translates to:
  /// **'时间窗口（分钟）'**
  String get serviceWindowMinutes;

  /// No description provided for @serviceMaxRestartsHelp.
  ///
  /// In zh, this message translates to:
  /// **'在该时间内超过此次数后，守护将放弃重启。'**
  String get serviceMaxRestartsHelp;

  /// No description provided for @serviceHealthCheck.
  ///
  /// In zh, this message translates to:
  /// **'健康检查'**
  String get serviceHealthCheck;

  /// No description provided for @serviceHealthNone.
  ///
  /// In zh, this message translates to:
  /// **'无'**
  String get serviceHealthNone;

  /// No description provided for @serviceHealthTcp.
  ///
  /// In zh, this message translates to:
  /// **'端口'**
  String get serviceHealthTcp;

  /// No description provided for @serviceHealthHttp.
  ///
  /// In zh, this message translates to:
  /// **'URL'**
  String get serviceHealthHttp;

  /// No description provided for @serviceHealthCommand.
  ///
  /// In zh, this message translates to:
  /// **'命令'**
  String get serviceHealthCommand;

  /// No description provided for @serviceHealthTcpHelp.
  ///
  /// In zh, this message translates to:
  /// **'设备上的该端口可连接即为正常。'**
  String get serviceHealthTcpHelp;

  /// No description provided for @serviceHealthHttpHelp.
  ///
  /// In zh, this message translates to:
  /// **'该地址正常响应即为正常。'**
  String get serviceHealthHttpHelp;

  /// No description provided for @serviceHealthCheckCommand.
  ///
  /// In zh, this message translates to:
  /// **'检查命令'**
  String get serviceHealthCheckCommand;

  /// No description provided for @serviceHealthCommandHelp.
  ///
  /// In zh, this message translates to:
  /// **'命令以退出码 0 结束即为正常。'**
  String get serviceHealthCommandHelp;

  /// No description provided for @serviceHealthInterval.
  ///
  /// In zh, this message translates to:
  /// **'检查间隔（秒）'**
  String get serviceHealthInterval;

  /// No description provided for @serviceHealthFailures.
  ///
  /// In zh, this message translates to:
  /// **'重启前的失败次数'**
  String get serviceHealthFailures;

  /// No description provided for @serviceHealthFailuresHelp.
  ///
  /// In zh, this message translates to:
  /// **'连续失败达到此次数后重启。'**
  String get serviceHealthFailuresHelp;

  /// No description provided for @serviceRangeError.
  ///
  /// In zh, this message translates to:
  /// **'请输入 {min} 到 {max} 之间的数字'**
  String serviceRangeError(int min, int max);

  /// No description provided for @serviceUrlError.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效的 http 或 https 地址'**
  String get serviceUrlError;

  /// No description provided for @serviceHealthCommandError.
  ///
  /// In zh, this message translates to:
  /// **'请输入检查命令'**
  String get serviceHealthCommandError;

  /// No description provided for @serviceRestartNowTitle.
  ///
  /// In zh, this message translates to:
  /// **'现在重启？'**
  String get serviceRestartNowTitle;

  /// No description provided for @serviceRestartNowDesc.
  ///
  /// In zh, this message translates to:
  /// **'“{name}”重启后才会使用新的命令或目录。'**
  String serviceRestartNowDesc(String name);

  /// No description provided for @serviceRestartLater.
  ///
  /// In zh, this message translates to:
  /// **'稍后'**
  String get serviceRestartLater;

  /// No description provided for @speechTitle.
  ///
  /// In zh, this message translates to:
  /// **'语音'**
  String get speechTitle;

  /// No description provided for @speechSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'听写与朗读回复'**
  String get speechSubtitle;

  /// No description provided for @speechDictation.
  ///
  /// In zh, this message translates to:
  /// **'语音输入'**
  String get speechDictation;

  /// No description provided for @speechDictationHint.
  ///
  /// In zh, this message translates to:
  /// **'点击听写或长按说话'**
  String get speechDictationHint;

  /// No description provided for @speechDictationPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'结束听写后，录音会发送给 {name} 转写。'**
  String speechDictationPrivacy(String name);

  /// No description provided for @speechProvider.
  ///
  /// In zh, this message translates to:
  /// **'服务商'**
  String get speechProvider;

  /// No description provided for @speechModel.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get speechModel;

  /// No description provided for @speechLanguage.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get speechLanguage;

  /// No description provided for @speechLanguageAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动'**
  String get speechLanguageAuto;

  /// No description provided for @speechLanguageChinese.
  ///
  /// In zh, this message translates to:
  /// **'中文'**
  String get speechLanguageChinese;

  /// No description provided for @speechLanguageJapanese.
  ///
  /// In zh, this message translates to:
  /// **'日语'**
  String get speechLanguageJapanese;

  /// No description provided for @speechReadAloud.
  ///
  /// In zh, this message translates to:
  /// **'朗读'**
  String get speechReadAloud;

  /// No description provided for @speechSceneModel.
  ///
  /// In zh, this message translates to:
  /// **'场景模型'**
  String get speechSceneModel;

  /// No description provided for @speechCustomCurl.
  ///
  /// In zh, this message translates to:
  /// **'自定义 cURL'**
  String get speechCustomCurl;

  /// No description provided for @speechVoice.
  ///
  /// In zh, this message translates to:
  /// **'音色'**
  String get speechVoice;

  /// No description provided for @speechVoiceOther.
  ///
  /// In zh, this message translates to:
  /// **'其他音色名称'**
  String get speechVoiceOther;

  /// No description provided for @speechSpeed.
  ///
  /// In zh, this message translates to:
  /// **'语速'**
  String get speechSpeed;

  /// No description provided for @speechSpeedReset.
  ///
  /// In zh, this message translates to:
  /// **'重置语速'**
  String get speechSpeedReset;

  /// No description provided for @speechStyle.
  ///
  /// In zh, this message translates to:
  /// **'说话风格'**
  String get speechStyle;

  /// No description provided for @speechStyleHint.
  ///
  /// In zh, this message translates to:
  /// **'例如：平静、亲切'**
  String get speechStyleHint;

  /// No description provided for @speechSaveText.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get speechSaveText;

  /// No description provided for @speechAutoPlay.
  ///
  /// In zh, this message translates to:
  /// **'自动朗读回复'**
  String get speechAutoPlay;

  /// No description provided for @speechAutoPlayUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'需先配置可用的语音合成服务'**
  String get speechAutoPlayUnavailable;

  /// No description provided for @speechReadAloudPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'播放回复或开启自动朗读时，回复文本会发送给 {name}。'**
  String speechReadAloudPrivacy(String name);

  /// No description provided for @speechPlaybackReady.
  ///
  /// In zh, this message translates to:
  /// **'助手回复支持手动播放和自动朗读。'**
  String get speechPlaybackReady;

  /// No description provided for @speechPlaybackUnbound.
  ///
  /// In zh, this message translates to:
  /// **'选择服务商或绑定场景模型后即可播放。'**
  String get speechPlaybackUnbound;

  /// No description provided for @speechSceneLink.
  ///
  /// In zh, this message translates to:
  /// **'选择场景模型'**
  String get speechSceneLink;

  /// No description provided for @speechApiKey.
  ///
  /// In zh, this message translates to:
  /// **'配置模型提供商 API Key'**
  String get speechApiKey;

  /// No description provided for @speechApiKeyDesc.
  ///
  /// In zh, this message translates to:
  /// **'语音能力复用已配置的模型提供商 API Key'**
  String get speechApiKeyDesc;

  /// No description provided for @speechProviderDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已保存的服务商已不存在，请重新选择。'**
  String get speechProviderDeleted;

  /// No description provided for @speechProviderNotReady.
  ///
  /// In zh, this message translates to:
  /// **'{name} 需要 API Key。'**
  String speechProviderNotReady(String name);

  /// No description provided for @speechNotSet.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get speechNotSet;

  /// No description provided for @speechSaved.
  ///
  /// In zh, this message translates to:
  /// **'语音设置已保存'**
  String get speechSaved;

  /// No description provided for @speechSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'语音设置保存失败：{error}'**
  String speechSaveFailed(String error);

  /// No description provided for @speechLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'语音设置加载失败。'**
  String get speechLoadFailed;

  /// No description provided for @speechRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get speechRetry;

  /// No description provided for @speechModelSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索或输入模型 ID'**
  String get speechModelSearch;

  /// No description provided for @speechModelUseId.
  ///
  /// In zh, this message translates to:
  /// **'使用“{id}”'**
  String speechModelUseId(String id);

  /// No description provided for @speechModelFetch.
  ///
  /// In zh, this message translates to:
  /// **'获取模型'**
  String get speechModelFetch;

  /// No description provided for @speechModelNone.
  ///
  /// In zh, this message translates to:
  /// **'此服务商没有已保存的模型'**
  String get speechModelNone;

  /// No description provided for @speechModelNoMatch.
  ///
  /// In zh, this message translates to:
  /// **'未找到模型'**
  String get speechModelNoMatch;

  /// No description provided for @speechModelLikely.
  ///
  /// In zh, this message translates to:
  /// **'语音模型'**
  String get speechModelLikely;

  /// No description provided for @speechTestReadAloud.
  ///
  /// In zh, this message translates to:
  /// **'测试朗读'**
  String get speechTestReadAloud;

  /// No description provided for @speechTestDictation.
  ///
  /// In zh, this message translates to:
  /// **'测试听写'**
  String get speechTestDictation;

  /// No description provided for @speechTestStop.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get speechTestStop;

  /// No description provided for @speechTestSample.
  ///
  /// In zh, this message translates to:
  /// **'这就是朗读回复时的声音。'**
  String get speechTestSample;

  /// No description provided for @speechTestListening.
  ///
  /// In zh, this message translates to:
  /// **'正在聆听… {seconds} 秒'**
  String speechTestListening(int seconds);

  /// No description provided for @speechTestTranscribing.
  ///
  /// In zh, this message translates to:
  /// **'正在转写…'**
  String get speechTestTranscribing;

  /// No description provided for @speechTestNothingHeard.
  ///
  /// In zh, this message translates to:
  /// **'没有听到声音'**
  String get speechTestNothingHeard;

  /// No description provided for @speechTestPermission.
  ///
  /// In zh, this message translates to:
  /// **'请允许使用麦克风以测试听写。'**
  String get speechTestPermission;

  /// No description provided for @speechTestFailed.
  ///
  /// In zh, this message translates to:
  /// **'测试失败，请重试。'**
  String get speechTestFailed;

  /// No description provided for @chatAttachPhotoLibrary.
  ///
  /// In zh, this message translates to:
  /// **'图库'**
  String get chatAttachPhotoLibrary;

  /// No description provided for @chatAttachTakePhoto.
  ///
  /// In zh, this message translates to:
  /// **'拍照'**
  String get chatAttachTakePhoto;

  /// No description provided for @chatAttachFilesAndApps.
  ///
  /// In zh, this message translates to:
  /// **'文件和应用'**
  String get chatAttachFilesAndApps;

  /// No description provided for @chatAttachFolder.
  ///
  /// In zh, this message translates to:
  /// **'文件夹'**
  String get chatAttachFolder;

  /// No description provided for @chatAttachCopying.
  ///
  /// In zh, this message translates to:
  /// **'正在复制附件'**
  String get chatAttachCopying;

  /// No description provided for @chatAttachCopyProgress.
  ///
  /// In zh, this message translates to:
  /// **'文件：{files}，{megabytes} MB'**
  String chatAttachCopyProgress(int files, String megabytes);

  /// No description provided for @chatAttachFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法添加附件，请重试。'**
  String get chatAttachFailed;

  /// No description provided for @chatAttachUnreadable.
  ///
  /// In zh, this message translates to:
  /// **'无法读取 {name}。请检查来源应用的连接。'**
  String chatAttachUnreadable(String name);

  /// No description provided for @chatAttachNoPicker.
  ///
  /// In zh, this message translates to:
  /// **'此手机没有文件选择器。'**
  String get chatAttachNoPicker;

  /// No description provided for @chatPhotoPermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'请在应用设置中允许使用相机后再拍照。'**
  String get chatPhotoPermissionDenied;

  /// No description provided for @chatPhotoNoCamera.
  ///
  /// In zh, this message translates to:
  /// **'未找到相机应用。'**
  String get chatPhotoNoCamera;

  /// No description provided for @chatFolderFileCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个文件'**
  String chatFolderFileCount(int count);

  /// No description provided for @chatFolderSkipped.
  ///
  /// In zh, this message translates to:
  /// **'无法读取的文件或文件夹：{count}'**
  String chatFolderSkipped(int count);

  /// No description provided for @chatFolderLimitFiles.
  ///
  /// In zh, this message translates to:
  /// **'文件夹超过 500 个文件，未添加任何内容。'**
  String get chatFolderLimitFiles;

  /// No description provided for @chatFolderLimitSize.
  ///
  /// In zh, this message translates to:
  /// **'文件夹超过 200 MB，未添加任何内容。'**
  String get chatFolderLimitSize;

  /// No description provided for @chatFolderLimitDepth.
  ///
  /// In zh, this message translates to:
  /// **'文件夹超过 12 层，未添加任何内容。'**
  String get chatFolderLimitDepth;

  /// No description provided for @chatFolderLocalOnly.
  ///
  /// In zh, this message translates to:
  /// **'此智能体无法读取手机上的文件夹。请移除文件夹或添加单个文件。'**
  String get chatFolderLocalOnly;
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
      <String>['ar', 'en', 'pt', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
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
