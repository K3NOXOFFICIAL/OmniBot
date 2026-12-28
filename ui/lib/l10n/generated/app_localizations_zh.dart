// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get memoryShortRetention => '短期记忆持续保存在本地，不会自动过期。长按条目可删除单条或多选删除。';

  @override
  String get memoryShortDeleteConfirm => '删除短期记忆？';

  @override
  String get memoryShortDeleteScope =>
      '仅删除选中的短期原文及其检索索引，不可撤销。不会删除聊天记录、随手记原件或已提炼的长期记忆，也不会清空当前对话上下文。';

  @override
  String get memoryShortDeleteFailed => '删除未完成，列表已刷新，请重新选择后重试。';

  @override
  String get memoryShortDeleted => '短期记忆已删除';

  @override
  String get appName => '小万';

  @override
  String get brandName => '小万';

  @override
  String get brandNameEnglish => 'Omnibot';

  @override
  String get commonLoading => '加载中';

  @override
  String get homeDrawerSearchHint => '搜索全部对话';

  @override
  String get homeDrawerClearSearch => '清空搜索';

  @override
  String get themeModeTitle => '主题模式';

  @override
  String get themeModeSubtitle => '切换浅色、深色或跟随系统外观';

  @override
  String get themeModeLight => '浅色';

  @override
  String get themeModeDark => '深色';

  @override
  String get themeModeSystem => '系统';

  @override
  String get themePresetTitle => '主题预设';

  @override
  String get themePresetSubtitle => '适用于浅色和深色的完整外观';

  @override
  String get themePresetOriginal => '原始';

  @override
  String get themePresetTrueBlack => '纯黑';

  @override
  String get themePresetPink => '粉色';

  @override
  String get themePresetOcean => '海洋';

  @override
  String get themePresetForest => '森林';

  @override
  String get themePresetSunset => '日落';

  @override
  String get themeAccentTitle => '强调色';

  @override
  String get themeAccentSubtitle => '自动调整明度以保持文字清晰';

  @override
  String get themeAccentHexLabel => '十六进制颜色';

  @override
  String get themeAccentHexError => '请输入 6 位十六进制数，例如 #2C7FEB';

  @override
  String get themeResetTitle => '恢复默认主题';

  @override
  String get lookTextScaleTitle => '界面文字大小';

  @override
  String get lookTextScaleSubtitle => '在系统字体大小的基础上缩放应用内所有文字';

  @override
  String get lookSpacingTitle => '消息间距';

  @override
  String get lookSpacingSubtitle => '聊天消息之间的距离';

  @override
  String get lookSpacingComfortable => '舒适';

  @override
  String get lookSpacingCompact => '紧凑';

  @override
  String get lookBubbleRadiusTitle => '气泡圆角';

  @override
  String get lookBubbleRadiusSubtitle => '你的消息气泡的圆角大小';

  @override
  String get lookCodeSizeTitle => '代码块文字大小';

  @override
  String get lookCodeSizeSubtitle => '相对于聊天文字大小';

  @override
  String get lookShowTokensTitle => '显示 Token 用量';

  @override
  String get lookShowTokensSubtitle => '在回答下方显示输入、输出和缓存数量';

  @override
  String get lookShowTimesTitle => '显示回答时间';

  @override
  String get lookShowTimesSubtitle => '在回答下方显示耗时和完成时间';

  @override
  String get lookResetTitle => '恢复默认文字与聊天外观';

  @override
  String get languageTitle => '语言';

  @override
  String get languageSubtitle => '设置应用界面、Agent 提示词与工具文案的显示语言';

  @override
  String get languageFollowSystem => '跟随系统';

  @override
  String get languageZhHans => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortugueseBr => 'Português (Brasil)';

  @override
  String get languageArabic => 'العربية';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsSectionModelMemory => '模型与记忆';

  @override
  String get settingsSectionServiceEnvironment => '服务与环境';

  @override
  String get settingsSectionExperienceAppearance => '体验与外观';

  @override
  String get settingsSectionPermissionInfo => '权限与信息';

  @override
  String get settingsModelProviderTitle => '模型提供商';

  @override
  String get settingsModelProviderSubtitle => '配置模型地址、密钥与模型列表';

  @override
  String get settingsSceneModelTitle => '场景模型配置';

  @override
  String get settingsSceneModelSubtitle => '按场景绑定模型，未绑定场景使用默认模型';

  @override
  String get settingsWorkspaceMemoryTitle => 'Workspace 记忆配置';

  @override
  String get settingsWorkspaceMemoryLoading => '加载中...';

  @override
  String get settingsWorkspaceMemoryEnabled => '已启用 workspace 记忆（嵌入检索可用）';

  @override
  String get settingsWorkspaceMemoryLexical => '使用 workspace 记忆（当前为词法检索）';

  @override
  String get settingsMcpToolsTitle => 'MCP 工具';

  @override
  String get settingsMcpToolsSubtitle => '添加、启停和管理远端 MCP 服务';

  @override
  String get settingsLocalServiceTitle => '本机服务';

  @override
  String get settingsLocalServiceSubtitle => '在局域网内访问小万 MCP 和 webchat 服务';

  @override
  String get settingsAlpineTitle => '终端环境';

  @override
  String get settingsAlpineSubtitle => '选择并管理应用内 Alpine 或 Ubuntu 终端系统';

  @override
  String get settingsHideRecentsTitle => '后台隐藏';

  @override
  String get settingsHideRecentsSubtitle => '开启后应用将从最近任务列表中隐藏';

  @override
  String get settingsAssistantTitle => '默认数字助理';

  @override
  String get settingsAssistantSubtitle => '从系统手势或按键启动语音助手';

  @override
  String get settingsAssistantSelected => '已选择';

  @override
  String get settingsAssistantNotSelected => '未选择';

  @override
  String get settingsAssistantNote => 'Android 会向默认数字助理授予短信和通话记录权限。不支持语音唤醒词。';

  @override
  String get settingsAssistantOpenFailed => '无法打开系统助理设置';

  @override
  String get settingsRecentConversationsOnlyTitle => '仅显示近7天会话';

  @override
  String get settingsRecentConversationsOnlySubtitle =>
      '自动归档超过 7 天未更新的会话，减少侧边栏加载卡顿';

  @override
  String get settingsAlarmTitle => '闹钟设置';

  @override
  String get settingsAlarmSubtitle => '配置默认铃声、本地 mp3 或 mp3 直链';

  @override
  String get settingsAppearanceTitle => '外观设置';

  @override
  String get settingsAppearanceSubtitle => '配置主题模式、语言、共享背景图、聊天字号和文本颜色';

  @override
  String get settingsVibrationTitle => '振动反馈';

  @override
  String get settingsVibrationSubtitle => '执行任务时，通过振动进行操作提醒';

  @override
  String get settingsIndependentSendButtonTitle => '使用独立的发送按钮';

  @override
  String get settingsIndependentSendButtonSubtitle =>
      '开启后，聊天页键盘回车为换行；关闭后，回车直接发送';

  @override
  String get settingsHabitualHandTitle => '惯用手';

  @override
  String get settingsHabitualHandSubtitle => '影响聊天历史记录的侧滑菜单方向';

  @override
  String get settingsHabitualHandLeft => '左手';

  @override
  String get settingsHabitualHandRight => '右手';

  @override
  String get settingsAboutTitle => '关于小万';

  @override
  String get settingsHideRecentsFailed => '设置后台隐藏失败';

  @override
  String get settingsSaveFailed => '设置失败';

  @override
  String settingsMcpEnabledToast(Object endpoint) {
    return 'MCP 已开启：$endpoint';
  }

  @override
  String get settingsMcpDisabledToast => 'MCP 已关闭';

  @override
  String get settingsMcpToggleFailed => 'MCP 开关失败';

  @override
  String get settingsCopiedAddress => '已复制访问地址';

  @override
  String get settingsCopiedToken => '已复制 Token';

  @override
  String get settingsTokenRefreshed => '已刷新 Token';

  @override
  String get settingsTokenRefreshFailed => '刷新 Token 失败';

  @override
  String get settingsMcpLocalService => '本机服务';

  @override
  String get settingsWebUiFirstUse => '手机首次联网下载 WebUI 后，无需外网即可在局域网内打开。';

  @override
  String get settingsWebUiPreparing => '正在准备 WebUI';

  @override
  String get settingsWebUiDownloading => '正在下载 WebUI';

  @override
  String get settingsWebUiVerifying => '正在校验 WebUI';

  @override
  String get settingsWebUiReady => 'WebUI 已就绪';

  @override
  String get settingsWebUiOffline => '无需外网，即可在局域网内访问。';

  @override
  String get settingsWebUiFailed => 'WebUI 下载或校验失败';

  @override
  String get settingsWebUiRetryHint => '请检查网络和存储空间，或切换安装包下载源。';

  @override
  String get settingsWebUiPrevious => '仍可使用已缓存的版本。';

  @override
  String get settingsMcpAddress => '地址';

  @override
  String get settingsMcpToken => 'Token';

  @override
  String get settingsNotGenerated => '未生成';

  @override
  String get settingsCopyAddress => '复制地址';

  @override
  String get settingsCopyToken => '复制 Token';

  @override
  String get settingsRefreshToken => '刷新 Token';

  @override
  String get settingsSetToken => '设置 Token';

  @override
  String get settingsTokenHint => '输入新的 Token';

  @override
  String get settingsTokenNotice => '建议使用长随机串。更改后，客户端需用新 Token 重新连接。';

  @override
  String get settingsTokenInvalid => '请输入英文字母、数字或 - . _ ~ + /，等号只能放在末尾。';

  @override
  String get settingsTokenSaved => '已保存 Token';

  @override
  String get dialogSave => '保存';

  @override
  String get settingsShowToken => '显示 Token';

  @override
  String get settingsHideToken => '隐藏 Token';

  @override
  String get settingsMcpSecurityNotice =>
      '请在同一局域网内使用 Authorization: Bearer <Token> 调用本机 MCP 服务，避免将地址或 Token 暴露到公网。';

  @override
  String get settingsInstalledAppsPermissionFailed => '请求应用列表权限失败';

  @override
  String get appearanceTitle => '外观设置';

  @override
  String get appearanceAppIconTitle => '应用图标';

  @override
  String get appearanceAppIconSubtitle => '同步更换桌面图标、开屏动画和应用内图标。';

  @override
  String get appearanceAppIconSparkle => '灵光星芒';

  @override
  String get appearanceAppIconDot => '在线圆点';

  @override
  String get appearanceAppIconCursor => '终端光标';

  @override
  String get appearanceAppIconWave => '倾听声波';

  @override
  String get appearanceAppIconOpen => '纯净断口';

  @override
  String get appearanceAppIconClassic => '经典侧耳';

  @override
  String get appearanceAppIconDefault => '默认';

  @override
  String get appearanceAppIconUpdateFailed => '无法更换应用图标，请重试。';

  @override
  String get appearanceAutoSaving => '正在自动保存…';

  @override
  String get appearanceAutosaveHint => '更改会自动保存';

  @override
  String get appearanceBackgroundSource => '背景来源';

  @override
  String get appearancePreview => '效果预览';

  @override
  String get appearanceAdjustments => '效果调整';

  @override
  String get appearancePreviewChat => '聊天';

  @override
  String get appearancePreviewWorkspace => '工作区';

  @override
  String get appearanceEnableBackground => '启用背景图';

  @override
  String get appearanceEnableBackgroundSubtitle =>
      '同时作用于聊天页和 Workspace 页面，并自动保存';

  @override
  String get appearanceSourceLocal => '本地图片';

  @override
  String get appearanceSourceRemote => '图片直链';

  @override
  String get appearanceNoLocalImage => '尚未选择本地图片';

  @override
  String get appearancePickImage => '选择图片';

  @override
  String get appearanceRepickImage => '重新选择';

  @override
  String get appearanceRemoteImageUrl => '图片直链';

  @override
  String get appearanceRemoteImageUrlHint =>
      'https://example.com/background.jpg';

  @override
  String get appearanceBackgroundBlur => '背景柔化';

  @override
  String get appearanceBackgroundBlurSubtitle => '调节图片上方蒙版的柔化程度';

  @override
  String get appearanceOverlayIntensity => '蒙版强度';

  @override
  String get appearanceOverlayIntensitySubtitle => '增强统一蒙版，让页面元素更干净';

  @override
  String get appearanceOverlayBrightness => '蒙版明暗';

  @override
  String get appearanceOverlayBrightnessSubtitle => '提亮或压暗蒙版，不会直接修改原图';

  @override
  String get appearanceChatTextSize => '聊天文本大小';

  @override
  String get appearanceChatTextSizeSubtitle => '仅调整用户消息、AI 回复与思考区字号';

  @override
  String get appearanceTextColorTitle => '聊天文本颜色';

  @override
  String get appearanceTextColorSubtitle => '默认会自动跟随背景明暗，也可以改成固定颜色';

  @override
  String get appearanceTextColorAuto => '自动';

  @override
  String get appearanceCustomColorLabel => '自定义色号';

  @override
  String get appearanceCustomColorHint => '#FFFFFF 或 #FF112233';

  @override
  String get appearancePreviewTip => '图片可直接在上方预览里拖动和双指缩放，预览会尽量贴近实际效果。';

  @override
  String get appearanceColorWhite => '白';

  @override
  String get appearanceColorDarkGray => '深灰';

  @override
  String get appearanceColorLightBlue => '浅蓝';

  @override
  String get appearanceColorNavy => '藏蓝';

  @override
  String get appearanceColorTeal => '青绿';

  @override
  String get appearanceColorWarmYellow => '暖黄';

  @override
  String get appearanceInvalidHttpUrl => '请输入有效的 http(s) 图片直链';

  @override
  String get appearanceInvalidHexColor => '请输入 #RRGGBB 或 #AARRGGBB';

  @override
  String get appearanceInvalidHexColorFormat => '色号格式不正确';

  @override
  String appearancePickImageFailed(Object error) {
    return '选择图片失败：$error';
  }

  @override
  String get appearancePickLocalImageFirst => '请先选择本地图片';

  @override
  String get appearanceLocalImageMissing => '本地图片不存在，请重新选择';

  @override
  String appearanceAutosaveFailed(Object error) {
    return '自动保存失败：$error';
  }

  @override
  String get chatToolCalling => '正在调用工具';

  @override
  String get chatFallbackReply => '暂时无法生成回复，请重试。';

  @override
  String get chatPermissionRequired => '执行任务前需要先开启权限';

  @override
  String chatPermissionRequiredWithNames(Object names) {
    return '执行任务前，请先开启：$names';
  }

  @override
  String get chatRecentTerminalOutputNotice => '[只显示最近的部分终端输出]\n';

  @override
  String chatUserPrefix(Object text) {
    return '用户: $text\n';
  }

  @override
  String get permissionOverlay => '悬浮窗权限';

  @override
  String get permissionInstalledApps => '应用列表读取权限';

  @override
  String get permissionPublicStorage => '公共文件访问';

  @override
  String get browserOverlayTitle => 'Agent Browser';

  @override
  String get browserOverlayClose => '关闭浏览器窗口';

  @override
  String get browserOverlayUnsupported => '当前平台暂不支持浏览器工具视图';

  @override
  String get networkErrorMessage => '抱歉，刚刚网络开小差了。再发一次试试？';

  @override
  String get rateLimitErrorMessage => '小万忙不过来了，等会儿再试试吧';

  @override
  String get chatHistoryArchivedTitle => '归档对话';

  @override
  String get chatHistoryTitle => '聊天记录';

  @override
  String get chatHistoryNoArchived => '暂无归档对话';

  @override
  String get chatHistoryEmpty => '暂无聊天记录';

  @override
  String get chatHistoryArchivedToast => '已归档';

  @override
  String get chatHistoryUnarchivedToast => '已移出归档';

  @override
  String get chatHistoryArchiveFailed => '归档对话失败';

  @override
  String get chatHistoryUnarchiveFailed => '移出归档失败';

  @override
  String get chatHistoryArchiveHint => '左滑对话即可归档';

  @override
  String get homeDrawerArchive => '归档对话';

  @override
  String get homeDrawerNewChat => '新对话';

  @override
  String get webchatNoChats => '开始一个新的对话吧';

  @override
  String get memoryCenterTitle => '记忆中心';

  @override
  String get memoryShortTermTitle => '短期记忆';

  @override
  String get memoryLongTermTitle => '长期记忆';

  @override
  String get memoryNoShortTerm => '还没有短期记忆';

  @override
  String get memoryNoShortTermDesc => '会话中的过程性信息会沉淀到短期记忆，并在后续整理后转入长期记忆。';

  @override
  String get memoryFilteredNoShortTerm => '当前筛选下还没有短期记忆';

  @override
  String get memoryFilteredNoShortTermDesc => '稍后再来看看，新的短期记忆会逐步出现。';

  @override
  String get memoryNoLongTerm => '长期记忆还未初始化';

  @override
  String get memoryNoLongTermDesc => '记忆能力启用后，你的跨会话长期记忆会在这里持续沉淀。';

  @override
  String get memoryDeleteConfirmTitle => '确定删除吗？';

  @override
  String get memoryDeleteWarning => '删除后该内容将不可找回';

  @override
  String get memoryEditDisabled => '短期记忆暂不支持编辑';

  @override
  String get memoryDeleteDisabled => '短期记忆暂不支持删除';

  @override
  String get memoryGreeting => '你好呀，\n欢迎回来，我们会在这里慢慢整理你的记忆。';

  @override
  String memorySelectedCount(Object n) {
    return '已选择$n项';
  }

  @override
  String get memoryDeselectAll => '全不选';

  @override
  String get memoryEditTitle => '编辑记忆';

  @override
  String get memoryIdLabel => '记忆 ID';

  @override
  String get memoryMatchScore => '匹配度';

  @override
  String get memoryAdditionalInfo => '附加信息';

  @override
  String get memoryAddLongTerm => '新增长期记忆';

  @override
  String get memorySaveToLongTerm => '保存到长期记忆';

  @override
  String get memoryLongTermAdded => '长期记忆已新增';

  @override
  String get memoryEditLongTerm => '编辑长期记忆';

  @override
  String get memorySaveChanges => '保存修改';

  @override
  String get memoryDeleteLongTermConfirm => '删除这条长期记忆？';

  @override
  String get memoryLongTermDeleted => '长期记忆已删除';

  @override
  String memoryLongTermFailed(Object error) {
    return '长期记忆操作失败：$error';
  }

  @override
  String get memoryNoMemories => '暂无记忆';

  @override
  String get memoryNoMemoriesDesc => '快去探索，添加喜欢的内容吧';

  @override
  String get pluginMarketTitle => '插件市场';

  @override
  String get pluginMarketEmpty => '暂无可用插件';

  @override
  String get pluginMarketEmptyDesc => '官方插件接入后会显示在这里';

  @override
  String get pluginInstall => '安装';

  @override
  String get pluginUpdate => '更新';

  @override
  String get pluginUninstall => '卸载';

  @override
  String get pluginCancel => '取消';

  @override
  String get pluginNoDescription => '暂无描述';

  @override
  String get pluginIncompatible => '此插件与当前版本不兼容';

  @override
  String get pluginLoadFailed => '加载插件市场失败';

  @override
  String get pluginInstallFailed => '插件安装失败';

  @override
  String get pluginUpdateFailed => '插件更新失败';

  @override
  String get pluginToggleFailed => '插件启停失败';

  @override
  String get pluginUninstallFailed => '插件卸载失败';

  @override
  String get pluginUninstallTitle => '卸载插件';

  @override
  String pluginUninstallConfirmMsg(Object name) {
    return '确认卸载\"$name\"？';
  }

  @override
  String pluginInstalledMsg(Object name) {
    return '已安装 $name';
  }

  @override
  String pluginUpdatedMsg(Object name) {
    return '已更新 $name';
  }

  @override
  String pluginEnabledMsg(Object name) {
    return '已启用 $name';
  }

  @override
  String pluginDisabledMsg(Object name) {
    return '已停用 $name';
  }

  @override
  String pluginUninstalledMsg(Object name) {
    return '已卸载 $name';
  }

  @override
  String get pluginKindBundledModule => '内置模块';

  @override
  String get pluginKindRuntimeBundle => '运行时包';

  @override
  String get pluginKindCompanionApp => '伴生应用';

  @override
  String get pluginDetailTitle => '插件详情';

  @override
  String get pluginSearchHint => '搜索插件名称、描述或能力';

  @override
  String get pluginSearchEmpty => '未找到匹配的插件';

  @override
  String get pluginAboutTitle => '关于';

  @override
  String get pluginCapabilitiesTitle => '能力';

  @override
  String get pluginNoCapabilities => '此插件未声明额外能力';

  @override
  String get pluginInformationTitle => '信息';

  @override
  String get pluginPublisherLabel => '开发者';

  @override
  String get pluginVersionLabel => '版本';

  @override
  String get pluginTypeLabel => '类型';

  @override
  String get pluginDownloadSizeLabel => '下载大小';

  @override
  String get pluginInterfaceVersionLabel => '接口版本';

  @override
  String get pluginStatusInstalled => '已安装';

  @override
  String get pluginStatusEnabled => '已启用';

  @override
  String get pluginStatusNotInstalled => '未安装';

  @override
  String get pluginEnableTitle => '启用插件';

  @override
  String get pluginEnableDescription => '允许 Agent 使用此插件提供的能力';

  @override
  String get pluginRetry => '重试';

  @override
  String get skillStoreTitle => '技能仓库';

  @override
  String get skillBuiltin => '内置';

  @override
  String get skillOfficial => '官方';

  @override
  String get skillUser => '用户';

  @override
  String get skillInstalled => '已安装';

  @override
  String get skillNotInstalled => '未安装';

  @override
  String get skillEnabled => '启用中';

  @override
  String get skillDisabled => '已禁用';

  @override
  String get skillInstall => '安装';

  @override
  String get skillDelete => '删除';

  @override
  String get skillEmpty => '暂无已接入的技能';

  @override
  String get skillNoDescription => '暂无描述';

  @override
  String get skillBuiltinRemovedDesc => '该内置技能已从工作区移除，可随时重新安装。';

  @override
  String get skillDeleteTitle => '删除技能';

  @override
  String skillDeleteConfirmMsg(Object name) {
    return '确认删除\"$name\"？';
  }

  @override
  String get skillDeleted => '已删除';

  @override
  String get skillDeleteFailed => '删除失败';

  @override
  String skillInstalledMsg(Object name) {
    return '已安装 $name';
  }

  @override
  String get skillInstallFailed => '安装失败';

  @override
  String skillEnabledMsg(Object name) {
    return '已启用 $name';
  }

  @override
  String skillDisabledMsg(Object name) {
    return '已禁用 $name';
  }

  @override
  String get skillToggleFailed => '切换失败';

  @override
  String get skillSyncOfficialTooltip => '安装/更新官方 Skills';

  @override
  String skillSyncOfficialSuccess(Object count) {
    return '官方 Skills 已同步（$count 个）';
  }

  @override
  String get skillSyncOfficialFailed => '同步官方 Skills 失败';

  @override
  String get skillLoadFailed => '加载技能仓库失败';

  @override
  String get modelProviderConfigTitle => 'Provider 配置';

  @override
  String get modelProviderConfigDesc => '新增、切换并维护模型服务提供商的名称、地址与密钥。';

  @override
  String get modelProviderName => 'Provider 名称';

  @override
  String get modelProviderNameHint => '例如：DeepSeek';

  @override
  String get modelProviderBaseUrlHint => '末尾加 # 可禁用自动补全请求路径';

  @override
  String get modelProviderApiKeyHint => '未填写 API Key 时，会以无鉴权方式请求 Provider。';

  @override
  String get modelListTitle => '模型列表';

  @override
  String get modelListDesc => '支持手动补充模型，也可从当前 Provider 拉取远端模型清单。';

  @override
  String modelListCount(Object count) {
    return '共 $count 个模型';
  }

  @override
  String get modelAddPrompt => '请添加模型！';

  @override
  String get modelBuiltinProvider => '内置 Provider';

  @override
  String get modelIdEmpty => '模型 ID 不能为空且不能以 scene. 开头';

  @override
  String get modelAlreadyExists => '模型已存在';

  @override
  String get modelAdded => '已添加模型';

  @override
  String get modelDeleted => '已删除模型';

  @override
  String get modelDeleteFailed => '删除模型失败';

  @override
  String get modelIdHint => '请输入模型 ID';

  @override
  String get modelAddProviderTitle => '新增 Provider';

  @override
  String get modelAddButton => '新增';

  @override
  String get modelProviderAdded => '已新增 Provider';

  @override
  String modelProviderAddFailed(Object error) {
    return '新增 Provider 失败：$error';
  }

  @override
  String get modelDeleteProviderTitle => '删除 Provider';

  @override
  String modelDeleteProviderMsg(Object name) {
    return '确定删除\"$name\"吗？场景绑定会保留，但需要重新选择可用 Provider。';
  }

  @override
  String get modelProviderDeleted => '已删除 Provider';

  @override
  String modelProviderDeleteFailed(Object error) {
    return '删除 Provider 失败：$error';
  }

  @override
  String get modelProviderLoadFailed => '加载模型提供商配置失败';

  @override
  String modelProviderSwitchFailed(Object error) {
    return '切换 Provider 失败：$error';
  }

  @override
  String get modelProviderBaseUrlRequired => '请先填写 Base URL';

  @override
  String get modelProviderInvalidBaseUrl => '请输入有效的 http(s) Base URL';

  @override
  String get modelProviderAdvancedSummary => '完整请求地址、自定义请求头、请求选项';

  @override
  String get modelProviderRequestOptions => '请求选项';

  @override
  String get modelProviderRequestOptionDefault => '留空则使用默认值';

  @override
  String get modelProviderRequestOptionsFixHint => '请展开“高级设置”修正后再保存。';

  @override
  String get modelProviderExtraBodyLabel => '额外请求字段（JSON）';

  @override
  String get modelProviderExtraBodyHelper => '会添加到发往该服务商的每个请求中，并加密存储。';

  @override
  String get modelProviderExtraBodyUnreadable => '无法读取已保存的字段，留空则保持不变。';

  @override
  String get modelProviderExtraBodyInvalid => '额外字段必须是有效的 JSON 对象';

  @override
  String modelProviderExtraBodyReserved(Object keys) {
    return '不能在此设置以下字段：$keys';
  }

  @override
  String get modelProviderTimeoutLabel => '超时时间（秒）';

  @override
  String get modelProviderTimeoutInvalid => '超时时间必须是 1 到 3600 之间的整数';

  @override
  String get modelProviderMaxRetriesLabel => '最大重试次数';

  @override
  String get modelProviderMaxRetriesInvalid => '最大重试次数必须是 0 到 5 之间的整数';

  @override
  String modelProviderFetchedModels(Object count) {
    return '已获取 $count 个模型';
  }

  @override
  String modelProviderFetchingElapsed(int seconds) {
    return '正在获取模型… $seconds 秒';
  }

  @override
  String get modelProviderFetchOutdated => '获取期间连接已更改';

  @override
  String get modelProviderFetchAgain => '重新获取';

  @override
  String get modelProviderListHelp => '显示该提供商为此密钥返回的模型。';

  @override
  String modelProviderEnableManyTitle(int count) {
    return '启用 $count 个模型？';
  }

  @override
  String get modelProviderEnableManyMessage => '这些模型将在场景和聊天中可用。';

  @override
  String get modelProviderEnableManyConfirm => '启用';

  @override
  String modelProviderFetchFailed(Object error) {
    return '拉取模型列表失败：$error';
  }

  @override
  String get sceneModelMapping => '场景映射';

  @override
  String get sceneModelMappingDesc => '按场景绑定 Provider 与模型，未绑定的场景会继续使用默认模型。';

  @override
  String get sceneModelRefreshList => '刷新模型列表';

  @override
  String get sceneModelSearchHint =>
      '点击右侧按钮后，可按 Provider 搜索、折叠并选择模型；顶部搜索框固定不随列表滚动。';

  @override
  String get sceneModelNoScenes => '暂无可配置场景';

  @override
  String get sceneModelLoadFailed => '加载场景模型配置失败';

  @override
  String sceneModelPartialUpdateFailed(Object profiles) {
    return '部分模型已更新，但这些 Provider 刷新失败：$profiles';
  }

  @override
  String sceneModelUpdatedModels(Object count) {
    return '已更新 $count 个模型';
  }

  @override
  String sceneModelRefreshFailed(Object error) {
    return '刷新模型列表失败：$error';
  }

  @override
  String get sceneModelInvalidModelId => '模型 ID 不能以 scene. 开头';

  @override
  String sceneModelBoundToast(Object scene, Object model) {
    return '已将 $scene 绑定到 $model';
  }

  @override
  String sceneModelSaveFailed(Object scene, Object error) {
    return '保存 $scene 配置失败：$error';
  }

  @override
  String sceneModelBindingCleared(Object scene) {
    return '已清除 $scene 的绑定';
  }

  @override
  String sceneModelDefaultRestored(Object scene) {
    return '$scene 已恢复为默认模型';
  }

  @override
  String sceneModelClearFailed(Object scene, Object error) {
    return '清除 $scene 配置失败：$error';
  }

  @override
  String get modelsNoAvailableModels => '暂无可用模型';

  @override
  String get alarmSaved => '闹钟设置已保存';

  @override
  String get alarmRingtoneSource => '铃声来源';

  @override
  String get alarmSystemDefault => '系统默认铃声';

  @override
  String get alarmSystemDefaultDesc => '无需额外配置，兼容性最好';

  @override
  String get alarmLocalMp3 => '本地 mp3';

  @override
  String get alarmLocalMp3Desc => '选择手机内 mp3 作为闹钟铃声';

  @override
  String get alarmMp3Url => 'mp3 直链';

  @override
  String get alarmMp3UrlDesc => '使用 http(s) 直链播放在线 mp3';

  @override
  String get alarmAudioPermissionDenied => '读取音频权限未授予';

  @override
  String get alarmInvalidFilePath => '文件路径无效，请重新选择';

  @override
  String get alarmSelectLocalFirst => '请先选择本地 mp3 文件';

  @override
  String get alarmEnterHttpsUrl => '请输入 http(s) 开头的 mp3 直链';

  @override
  String get alarmLocalFile => '本地文件';

  @override
  String get alarmSelectMp3 => '选择 mp3 文件';

  @override
  String get authorizePageTitle => '应用权限授权';

  @override
  String get authorizeReceiveNotifications => '接收消息通知';

  @override
  String get authorizeNotificationsDesc => '打开后可以及时了解任务进展';

  @override
  String get storageUsageTitle => '存储占用';

  @override
  String get storageUsageSubtitle => '查看空间占用明细，支持分项清理';

  @override
  String get storageAnalyzeFailed => '存储分析失败，请重试';

  @override
  String storageCategoryCleaned(Object name, Object size) {
    return '已清理$name，释放 $size';
  }

  @override
  String get storageCleanFailed => '清理失败，请稍后重试';

  @override
  String storageCleanCategory(Object name) {
    return '清理$name';
  }

  @override
  String get storageCleanConfirmMsg => '确认清理该分类数据吗？';

  @override
  String get storageCleanScope => '清理范围';

  @override
  String get storageCleanAll => '全部';

  @override
  String get storageClean7Days => '7天前';

  @override
  String get storageClean30Days => '30天前';

  @override
  String storageStrategyName(Object name) {
    return '执行策略：$name';
  }

  @override
  String storageStrategyDone(Object size) {
    return '策略执行完成，释放 $size';
  }

  @override
  String storageStrategyPartialDone(Object count, Object size) {
    return '策略完成，释放 $size，$count 项未完全成功';
  }

  @override
  String get storageStrategyFailed => '策略执行失败，请稍后重试';

  @override
  String get storageLoadFailed => '加载失败';

  @override
  String get storageReanalyze => '重新分析';

  @override
  String get storageTotalUsage => '总占用';

  @override
  String get storageAppSize => '应用大小';

  @override
  String get storageUserData => '用户数据';

  @override
  String get storageCleanable => '可清理';

  @override
  String storageStatsSource(Object source) {
    return '统计口径：$source';
  }

  @override
  String storagePackageName(Object name) {
    return '当前包名：$name';
  }

  @override
  String get storageTrendFirst => '这是首次分析，后续将展示占用变化趋势';

  @override
  String get storageSmartCleanup => '智能清理策略';

  @override
  String get storageExecute => '执行';

  @override
  String get storageUsageAnalysis => '占用分析';

  @override
  String get storageClean => '清理';

  @override
  String get storageRiskLow => '低风险';

  @override
  String get storageRiskCaution => '谨慎';

  @override
  String get storageRiskHigh => '高风险';

  @override
  String get storageReadOnly => '只读';

  @override
  String get storageSystemStats => '系统统计（与系统设置更接近）';

  @override
  String get storageDirectoryScan => '目录扫描估算';

  @override
  String get storageAdditionalInfo => '附加信息';

  @override
  String get storageCatAppBinary => '应用安装包';

  @override
  String get storageCatAppBinaryDesc => '应用安装文件占用（APK/AAB split）';

  @override
  String get storageCatCache => '缓存';

  @override
  String get storageCatCacheDesc => '临时文件与图片缓存，可安全清理';

  @override
  String get storageCatCacheHint => '清理后会在使用中自动重新生成';

  @override
  String get storageCatConversation => '会话历史';

  @override
  String get storageCatConversationDesc => '对话与工具执行历史（估算）';

  @override
  String get storageCatConversationHint => '会删除历史消息记录，且不可恢复';

  @override
  String get storageCatDatabaseOther => '数据库其他占用';

  @override
  String get storageCatDatabaseOtherDesc => '索引与系统表等数据库占用';

  @override
  String get storageCatWorkspaceBrowser => 'Workspace 浏览器产物';

  @override
  String get storageCatWorkspaceBrowserDesc => '浏览器截图、下载文件和中间产物';

  @override
  String get storageCatWorkspaceBrowserHint => '会删除浏览器工具相关的中间文件';

  @override
  String get storageCatWorkspaceOffloads => 'Workspace Offloads';

  @override
  String get storageCatWorkspaceOffloadsDesc => '工具离线输出与临时文件';

  @override
  String get storageCatWorkspaceOffloadsHint => '仅删除离线产物，不影响核心功能';

  @override
  String get storageCatWorkspaceAttachments => 'Workspace 附件';

  @override
  String get storageCatWorkspaceAttachmentsDesc => '历史任务使用的附件文件';

  @override
  String get storageCatWorkspaceAttachmentsHint => '可能影响历史任务对附件的回看';

  @override
  String get storageCatWorkspaceShared => 'Workspace 共享区';

  @override
  String get storageCatWorkspaceSharedDesc => '跨任务共享的工作区文件';

  @override
  String get storageCatWorkspaceSharedHint => '可能影响后续任务复用共享文件';

  @override
  String get storageCatWorkspaceMemory => 'Workspace 记忆数据';

  @override
  String get storageCatWorkspaceMemoryDesc => '长期/短期记忆与索引数据';

  @override
  String get storageCatWorkspaceUserFiles => 'Workspace 用户文件';

  @override
  String get storageCatWorkspaceUserFilesDesc => '用户主动保存到 workspace 的文件';

  @override
  String get storageCatTerminalLocal => '终端运行时（local）';

  @override
  String get storageCatTerminalLocalDesc => 'Alpine/Ubuntu 终端 local 运行目录';

  @override
  String get storageCatTerminalLocalHint => '会删除终端 local 目录，需重新初始化';

  @override
  String get storageCatTerminalBootstrap => '终端运行时（引导文件）';

  @override
  String get storageCatTerminalBootstrapDesc => 'proot/lib/rootfs 引导文件';

  @override
  String get storageCatTerminalBootstrapHint => '会删除终端引导文件，需重新初始化';

  @override
  String get storageCatSharedDrafts => '共享草稿';

  @override
  String get storageCatSharedDraftsDesc => '外部分享导入的草稿缓存';

  @override
  String get storageCatSharedDraftsHint => '会删除未发送的草稿附件';

  @override
  String get storageCatMcpInbox => 'MCP 收件箱';

  @override
  String get storageCatMcpInboxDesc => 'MCP 文件传输接收目录';

  @override
  String get storageCatMcpInboxHint => '会删除 MCP 收件箱中的文件';

  @override
  String get storageCatLegacyWorkspace => '旧版遗留数据';

  @override
  String get storageCatLegacyWorkspaceDesc => '升级后可能残留的旧 workspace 目录';

  @override
  String get storageCatLegacyWorkspaceHint => '建议确认无用后再清理';

  @override
  String get storageCatOtherUserData => '其他数据';

  @override
  String get storageCatOtherUserDataDesc => '未命中分类规则的数据';

  @override
  String get storageStrategySafeQuick => '安全快速清理';

  @override
  String get storageStrategySafeQuickDesc => '优先清理低风险缓存与临时产物';

  @override
  String get storageStrategyBalanceDeep => '平衡深度清理';

  @override
  String get storageStrategyBalanceDeepDesc => '释放更多空间，保留核心用户数据与文件';

  @override
  String get storageStrategyFree1gb => '目标释放 1GB';

  @override
  String get storageStrategyFree1gbDesc => '按高收益顺序清理，尽量达到 1GB 释放目标';

  @override
  String get storageHintConversation => '如历史未释放，请重新进入页面执行「重新分析」';

  @override
  String get storageHintTerminal => '终端运行时被清理后，可在终端环境页重新初始化';

  @override
  String get storageHintGeneral => '若清理失败，可稍后重试或重启应用后再次清理';

  @override
  String get storageHintNotCleanable => '该分类当前不可清理';

  @override
  String get storageHintSkipped => '该分类已跳过（可选项）';

  @override
  String storageCleanPartialFailed(Object hint) {
    return '部分清理失败：$hint';
  }

  @override
  String get storageCleanPartialFailedGeneric => '部分文件清理失败，请稍后重试';

  @override
  String storageTrendVsLast(Object cleanable, Object total) {
    return '对比上次分析：总计 $total，可清理 $cleanable';
  }

  @override
  String storageLastAnalyzed(Object time) {
    return '上次分析时间：$time';
  }

  @override
  String get aboutDescription =>
      '小万，是一款以智能对话为核心的手机AI助\n手，通过语义理解与持续学习能力，协助用户\n完成信息处理、决策辅助和日常管理。';

  @override
  String get aboutBetaProgramTitle => '加入 beta 测试';

  @override
  String get aboutBetaProgramDescription => '接收更快的四段版更新。';

  @override
  String get aboutBetaProgramToggleFailed => 'beta 测试设置更新失败';

  @override
  String get aboutPreferencesSectionTitle => '更新与测试';

  @override
  String get aboutApkSourceTitle => '安装包下载源';

  @override
  String get aboutApkSourceDescription => '用于下载应用更新和本机服务 WebUI。';

  @override
  String get aboutApkSourceDisclaimer =>
      '使用本软件即表示您同意我们的隐私政策，并同意我们通过开源的网站后端收集匿名使用信息，以持续改进软件。因使用本软件产生的任何损失或后果由您自行承担。';

  @override
  String get aboutApkSourceOptionCnb => '小万官网';

  @override
  String get aboutApkSourceOptionCnbDescription => '通过小万官网分发';

  @override
  String get aboutApkSourceOptionGithub => 'GitHub';

  @override
  String get aboutApkSourceOptionGithubDescription => '官方 Release';

  @override
  String get aboutApkSourceSwitchFailed => '安装包下载源切换失败';

  @override
  String get aboutUpdateHintDefault => '检查更新获取最新版本';

  @override
  String get workspaceMemoryLoadFailed => '加载 workspace 记忆配置失败';

  @override
  String get agentSoulSaved => 'Agent 灵魂设置已保存';

  @override
  String get agentSoulSaveFailed => 'Agent 灵魂设置保存失败';

  @override
  String get chatPromptSaved => '纯聊天系统提示词已保存';

  @override
  String get chatPromptSaveFailed => '纯聊天系统提示词保存失败';

  @override
  String get workspaceMemorySaved => 'MEMORY.md 已保存';

  @override
  String get workspaceMemorySaveFailed => 'MEMORY.md 保存失败';

  @override
  String get workspaceEmbeddingToggleFailed => '记忆嵌入开关更新失败';

  @override
  String get workspaceRollupToggleFailed => '夜间整理开关更新失败';

  @override
  String get workspaceRollupDone => '整理完成';

  @override
  String get workspaceRollupFailed => '立即整理失败';

  @override
  String get workspaceNone => '暂无';

  @override
  String get workspaceMemoryTitle => 'Workspace 记忆';

  @override
  String get workspaceMemoryCapability => '记忆能力';

  @override
  String get workspaceEmbeddingReady => '已配置，可使用向量检索';

  @override
  String get workspaceEmbeddingNotReady => '未配置，将自动降级为词法检索';

  @override
  String get workspaceGoToConfig => '去场景模型配置记忆嵌入模型';

  @override
  String get workspaceNightlyRollup => '夜间记忆整理（22:00）';

  @override
  String workspaceLastRun(Object time) {
    return '最近运行：$time';
  }

  @override
  String workspaceNextRun(Object time) {
    return '下次运行：$time';
  }

  @override
  String get workspaceRollupNow => '立即整理一次';

  @override
  String get workspaceSettingsAndMemory => 'Agent 设置与记忆';

  @override
  String get agentSoulSetting => 'Agent 灵魂';

  @override
  String get chatPromptSetting => '纯聊天系统提示词';

  @override
  String get workspaceMemoryMd => 'MEMORY.md（长期记忆）';

  @override
  String get personalizationTitle => '个性与指令';

  @override
  String get personalizationSubtitle => '设置 Agent 的回答方式';

  @override
  String get personalizationAppliesNote => '从你的下一条消息起生效，新会话和已有会话均适用。';

  @override
  String get personalizationLoadFailed => '加载个性设置失败';

  @override
  String get personalizationRetry => '重试';

  @override
  String get personalizationSave => '保存';

  @override
  String get personalizationSaved => '个性设置已保存';

  @override
  String get personalizationSaveFailed => '保存失败。你的更改仍在此处，请重试。';

  @override
  String get personalizationGlobalSection => '所有 Agent';

  @override
  String get personalizationPreset => '预设个性';

  @override
  String get personalizationPresetBalanced => '均衡';

  @override
  String get personalizationPresetConcise => '简洁';

  @override
  String get personalizationPresetFriendly => '友好';

  @override
  String get personalizationPresetCriticalReviewer => '严格评审';

  @override
  String get personalizationPresetTeacher => '老师';

  @override
  String get personalizationPersonality => '自定义个性';

  @override
  String get personalizationPersonalityHint => '例如：好奇、沉稳、带点冷幽默';

  @override
  String get personalizationTone => '语气';

  @override
  String get personalizationToneNeutral => '中性';

  @override
  String get personalizationToneWarm => '温暖';

  @override
  String get personalizationToneDirect => '直接';

  @override
  String get personalizationToneFormal => '正式';

  @override
  String get personalizationLength => '回答长度';

  @override
  String get personalizationLengthShort => '简短';

  @override
  String get personalizationLengthMedium => '适中';

  @override
  String get personalizationLengthDetailed => '详细';

  @override
  String get personalizationLanguage => '回答语言';

  @override
  String get personalizationLanguageHint => '例如：中文';

  @override
  String get personalizationInstructions => '自定义指令';

  @override
  String get personalizationInstructionsHint => 'Agent 应该了解什么，或始终怎么做？';

  @override
  String get personalizationNotSet => '未设置';

  @override
  String get personalizationUseGlobal => '与所有 Agent 相同';

  @override
  String get personalizationOverridesSection => '按 Agent 设置';

  @override
  String get personalizationOverridesNote => '留空的项使用所有 Agent 的设置。';

  @override
  String get personalizationOverrideActive => '已单独设置';

  @override
  String get personalizationOverrideClear => '清除单独设置';

  @override
  String personalizationOverrideLimit(Object count) {
    return '最多可为 $count 个 Agent 单独设置。';
  }

  @override
  String get personalizationAgentsLoadFailed => '无法加载 Agent 列表。';

  @override
  String get personalizationTooLong => '内容过长，请缩短后再保存。';

  @override
  String get personalizationUnsavedTitle => '放弃更改？';

  @override
  String get personalizationUnsavedBody => '你的更改尚未保存。';

  @override
  String get personalizationKeepEditing => '继续编辑';

  @override
  String get personalizationDiscard => '放弃';

  @override
  String get alpineNodeJs => 'Node.js 运行时';

  @override
  String get alpineNpm => 'Node.js 包管理器';

  @override
  String get alpineGit => 'Git 版本控制';

  @override
  String get alpinePython => 'Python 解释器';

  @override
  String get alpinePip => 'Python 项目与包工具';

  @override
  String get alpinePipInstall => 'Python 包安装器';

  @override
  String get alpineCodex => 'OpenAI Codex CLI（供 ACP Agent 使用）';

  @override
  String get alpineClaudeCode => 'Anthropic Claude Code CLI（供 ACP Agent 使用）';

  @override
  String get alpineOpenCode => 'OpenCode CLI（内置 ACP 支持）';

  @override
  String get alpineKimiCode => 'Kimi Code 官方 CLI 与本地 Web 界面';

  @override
  String get alpinePi => 'Pi Agent 与 MCP 工具支持';

  @override
  String get alpineSshClient => 'SSH 客户端';

  @override
  String get alpineSshpass => 'SSH 密码辅助工具';

  @override
  String get alpineOpenSshServer => 'OpenSSH 服务器';

  @override
  String get alpineDetectFailed => '检测终端环境失败';

  @override
  String get alpineBootTasksLoadFailed => '加载服务失败';

  @override
  String get alpineConfigOpenFailed => '打开终端环境配置失败';

  @override
  String get alpineBootTaskAdded => '服务已添加';

  @override
  String get alpineBootTaskUpdated => '服务已更新';

  @override
  String get alpineBootTaskSaveFailed => '保存服务失败';

  @override
  String get alpineBootEnabled => '已开启应用启动时自启动';

  @override
  String get alpineBootDisabled => '已关闭自动启动';

  @override
  String get alpineBootTaskUpdateFailed => '更新服务失败';

  @override
  String get alpineDeleteBootTask => '删除服务';

  @override
  String alpineDeleteBootTaskMsg(Object name) {
    return '确认删除\"$name\"吗？';
  }

  @override
  String get alpineBootTaskDeleted => '服务已删除';

  @override
  String get alpineBootTaskDeleteFailed => '删除服务失败';

  @override
  String get alpineCommandSent => '启动命令已发送';

  @override
  String get alpineStartFailed => '启动服务失败';

  @override
  String get alpineDetecting => '正在检测环境';

  @override
  String alpineStartConfig(Object count) {
    return '开始配置（$count 项）';
  }

  @override
  String get alpineAllReady => '全部已就绪';

  @override
  String get alpineDetectingDesc => '正在后台检测当前终端系统内常见开发环境的版本信息。';

  @override
  String alpineReadyCount(Object ready, Object total) {
    return '当前终端系统已就绪 $ready/$total 项，可直接勾选缺失项并进入 ReTerminal 自动配置。';
  }

  @override
  String get alpineBootTasks => '服务';

  @override
  String get alpineBootTasksDesc => '在终端中持续运行的命令。打开 Omnibot 时会启动已启用的服务。';

  @override
  String get alpineAddTask => '新增服务';

  @override
  String get alpineOpenTerminal => '打开终端';

  @override
  String get alpineNoTasksDesc =>
      '暂无服务。你可以添加需要持续运行的命令，例如 `python app.py` 或 `node server.js`。';

  @override
  String get alpineBootOnAppOpen => '随应用启动';

  @override
  String get alpineNotEnabled => '未启用';

  @override
  String get alpineRunning => '运行中';

  @override
  String get alpineStartNow => '启动';

  @override
  String get alpineEdit => '编辑';

  @override
  String get alpineVersionDetected => '已检测到可用版本';

  @override
  String get alpineVersionNotFound => '未检测到';

  @override
  String get alpineTaskNameHint => '请输入服务名称';

  @override
  String get alpineCommandHint => '请输入启动命令';

  @override
  String get alpineEditBootTask => '编辑服务';

  @override
  String get alpineAddBootTask => '新增服务';

  @override
  String get alpineTaskName => '服务名称';

  @override
  String get alpineTaskNameExample => '例如：本地 API 服务';

  @override
  String get alpineStartCommand => '启动命令';

  @override
  String get alpineCommandExample => '例如：python app.py 或 pnpm start';

  @override
  String get alpineWorkDir => '工作目录';

  @override
  String get alpineBootAutoStart => '打开小万时自动启动';

  @override
  String get alpineDevEnv => '开发环境';

  @override
  String get alpineAiAgent => 'AI Agent';

  @override
  String get alpineEnvConfig => '环境配置';

  @override
  String alpineWorkDirValue(Object dir) {
    return '工作目录：$dir';
  }

  @override
  String get workspaceEmbeddingRetrieval => '记忆嵌入检索';

  @override
  String get chatHistoryStartConversation => '开始对话';

  @override
  String get homeDrawerSearching => '正在搜索对话内容…';

  @override
  String get homeDrawerNoResults => '没有找到相关对话';

  @override
  String get homeDrawerSearchHint2 => '试试更短的关键词，或换一种说法';

  @override
  String get homeDrawerSearchResults => '搜索结果';

  @override
  String get homeDrawerResultCount => '条';

  @override
  String get homeDrawerScheduled => '定时';

  @override
  String get agentGroupChatYou => '你';

  @override
  String get agentGroupChatFormerMember => '已离开的成员';

  @override
  String get agentGroupChatEmpty => '还没有消息，发一条开始吧。';

  @override
  String get agentGroupChatInputHint => '给群聊发消息，用 @ 提及成员';

  @override
  String get agentGroupChatSend => '发送';

  @override
  String agentGroupChatAnswering(String name) {
    return '$name 正在回答';
  }

  @override
  String agentGroupChatTurns(int used, int max) {
    return '第 $used / $max 轮';
  }

  @override
  String get agentGroupChatStop => '停止';

  @override
  String get agentGroupChatResume => '继续';

  @override
  String agentGroupChatConsent(String name) {
    return '接下来由另一个智能体 $name 回复。它会收到可能包含个人数据的消息。点击“继续”即表示允许，直到你发送下一条消息。';
  }

  @override
  String agentGroupChatApproval(String name) {
    return '$name 正在等待你的审批';
  }

  @override
  String get agentGroupChatOpenConversation => '打开对话';

  @override
  String agentGroupChatPassed(String name) {
    return '$name 没有补充';
  }

  @override
  String get agentGroupChatMessageFailed => '这条消息失败了。';

  @override
  String get agentGroupChatMute => '静音';

  @override
  String get agentGroupChatUnmute => '取消静音';

  @override
  String get agentGroupChatRename => '重命名';

  @override
  String get agentGroupChatRemove => '移除';

  @override
  String agentGroupChatRemoveConfirm(String name) {
    return '将 $name 移出群聊？该成员的对话会被归档。';
  }

  @override
  String get agentGroupChatDelete => '删除群聊';

  @override
  String get agentGroupChatDeleteConfirm => '群聊及其消息会被删除，成员的对话会被归档。';

  @override
  String get agentGroupChatNobodyAnswers => '这条消息询问的智能体都已静音。请取消静音或提及其他智能体。';

  @override
  String get agentGroupChatActionFailed => '操作失败，请重试。';

  @override
  String get agentGroupsTitle => '群聊';

  @override
  String get agentGroupsEmpty => '还没有群聊。';

  @override
  String get agentGroupsUnavailable => '当前版本的应用不支持群聊。';

  @override
  String get agentGroupsLoadFailed => '无法加载群聊。';

  @override
  String get agentGroupsRetry => '重试';

  @override
  String get agentGroupsStateRunning => '进行中';

  @override
  String get agentGroupsStateApproval => '等待审批';

  @override
  String get agentGroupsStatePaused => '已暂停';

  @override
  String get agentGroupNew => '新建群聊';

  @override
  String get agentGroupEdit => '编辑群聊';

  @override
  String get agentGroupTitleLabel => '群聊名称';

  @override
  String get agentGroupTitleRequired => '请输入群聊名称。';

  @override
  String get agentGroupMembers => '成员';

  @override
  String get agentGroupMembersHint => '选择 2 到 6 个智能体，同一个智能体可以多次加入。';

  @override
  String get agentGroupMemberName => '名称';

  @override
  String get agentGroupMemberRole => '角色（可选）';

  @override
  String get agentGroupNameRequired => '请输入名称。';

  @override
  String get agentGroupNameDuplicate => '已有成员使用此名称。';

  @override
  String get agentGroupRemoveMember => '移除成员';

  @override
  String get agentGroupAddAgent => '添加智能体';

  @override
  String get agentGroupAgentUnavailable => '此智能体无法加入群聊。';

  @override
  String get agentGroupAgentsLoadFailed => '无法加载智能体。';

  @override
  String get agentGroupTurnPolicy => '由谁回复';

  @override
  String get agentGroupPolicyMention => '被提及时';

  @override
  String get agentGroupPolicyMentionHint =>
      '被 @ 提及的智能体会回复。未提及任何智能体时，所有未静音的智能体都会回复。';

  @override
  String get agentGroupPolicyRoundRobin => '轮流';

  @override
  String get agentGroupPolicyRoundRobinHint => '智能体依次回复。';

  @override
  String get agentGroupMaxTurns => '轮次上限';

  @override
  String get agentGroupMaxTurnsHint => '智能体停止前最多回复的次数。';

  @override
  String get agentGroupTokenBudget => 'Token 上限（可选）';

  @override
  String get agentGroupTokenBudgetNone => '不限制';

  @override
  String get agentGroupCreate => '创建群聊';

  @override
  String get agentGroupSave => '保存';

  @override
  String get agentGroupSaveFailed => '无法保存群聊。';

  @override
  String get homeDrawerScheduledTasks => '定时任务';

  @override
  String get scheduleTaskAskBeforePrivileged => '执行特权操作前询问';

  @override
  String get scheduleTaskCreate => '新建定时任务';

  @override
  String get scheduleTaskTitleLabel => '标题';

  @override
  String get scheduleTaskPromptLabel => '提示词';

  @override
  String get scheduleTaskPromptRequired => '必填：智能体要执行的内容';

  @override
  String get homeDrawerPinnedConversations => '置顶会话';

  @override
  String get homeDrawerAgentSection => 'Agent';

  @override
  String get homeDrawerOmniAiSection => '小万';

  @override
  String get homeDrawerChatOnlySection => '纯聊天';

  @override
  String get homeDrawerAgentNoProject => '其他';

  @override
  String get homeDrawerGreeting => '你好！';

  @override
  String get homeDrawerWelcome => '欢迎使用小万';

  @override
  String get homeDrawerDawnGreeting => '凌晨啦';

  @override
  String get homeDrawerDawnSub => '还没休息吗？';

  @override
  String get homeDrawerDawnGreeting2 => '天还没亮';

  @override
  String get homeDrawerDawnSub2 => '早起的你辛苦啦～';

  @override
  String get homeDrawerDawnGreeting3 => '深夜的时光很静';

  @override
  String get homeDrawerDawnSub3 => '但也要记得给身体留些休息呀～';

  @override
  String get homeDrawerMorningGreeting => '早安！';

  @override
  String get homeDrawerMorningSub => '开启元气一天';

  @override
  String get homeDrawerMorningGreeting2 => '早呀！';

  @override
  String get homeDrawerMorningSub2 => '新的一天开始啦';

  @override
  String get homeDrawerForenoonGreeting => '上午好！';

  @override
  String get homeDrawerForenoonSub => '再忙也别忘了活动下肩膀';

  @override
  String get homeDrawerForenoonGreeting2 => '上午的效率超棒！';

  @override
  String get homeDrawerForenoonSub2 => '继续加油';

  @override
  String get homeDrawerLunchGreeting => '午饭时间到！';

  @override
  String get homeDrawerLunchSub => '好好吃饭，别凑合';

  @override
  String get homeDrawerLunchGreeting2 => '午安～';

  @override
  String get homeDrawerLunchSub2 => '吃完记得歇会儿';

  @override
  String get homeDrawerLunchGreeting3 => '午餐不知道吃什么？';

  @override
  String get homeDrawerLunchSub3 => '让小万帮你推荐吧！';

  @override
  String get homeDrawerAfternoonGreeting => '喝杯茶提提神';

  @override
  String get homeDrawerAfternoonSub => '剩下的任务也能轻松搞定～';

  @override
  String get homeDrawerAfternoonGreeting2 => '工作间隙看看窗外';

  @override
  String get homeDrawerAfternoonSub2 => '让眼睛歇一歇～';

  @override
  String get homeDrawerEveningGreeting => '回家路上慢点';

  @override
  String get homeDrawerEveningSub => '今晚好好放松～';

  @override
  String get homeDrawerEveningGreeting2 => '傍晚了';

  @override
  String get homeDrawerEveningSub2 => '吹来的晚风很舒服呀！～';

  @override
  String get homeDrawerEveningGreeting3 => '忙了一天';

  @override
  String get homeDrawerEveningSub3 => '吃顿好的犒劳自己～';

  @override
  String get homeDrawerNightGreeting => '晚上好！';

  @override
  String get homeDrawerNightSub => '享受属于自己的时光吧～';

  @override
  String get homeDrawerNightGreeting2 => '夜色渐浓';

  @override
  String get homeDrawerNightSub2 => '准备下早点休息啦～';

  @override
  String get homeDrawerNightGreeting3 => '该休息了';

  @override
  String get homeDrawerNightSub3 => '让小万帮你定个闹钟吧！';

  @override
  String get homeDrawerLateNightGreeting => '放下手机早点睡';

  @override
  String get homeDrawerLateNightSub => '明天才能元气满满～';

  @override
  String get homeDrawerLateNightGreeting2 => '深夜了';

  @override
  String get homeDrawerLateNightSub2 => '好好和今天说晚安～';

  @override
  String get dialogCancel => '取消';

  @override
  String get dialogConfirm => '确认';

  @override
  String get dialogOk => '确定';

  @override
  String get dialogLoading => '加载中';

  @override
  String get dialogPleaseWait => '请稍候...';

  @override
  String get webviewDownloading => '正在下载中，请稍候...';

  @override
  String get webviewDownloadStarted => '开始下载...';

  @override
  String get webviewImageSaved => '图片已保存到相册';

  @override
  String get webviewFileSavedDownloads => '文件已保存到下载目录';

  @override
  String webviewFileSaved(Object fileName) {
    return '文件已下载：$fileName';
  }

  @override
  String get webviewDownloadFailed => '下载失败';

  @override
  String get webviewBrowse => '网页浏览';

  @override
  String get webviewRefresh => '刷新';

  @override
  String get webviewLoadFailed => '页面加载失败';

  @override
  String get webviewUnknownError => '未知错误';

  @override
  String get webviewReload => '重新加载';

  @override
  String get openclawBaseUrlEmpty => 'OpenClaw Base URL 为空，请先配置';

  @override
  String get openclawConnected => 'OpenClaw 连接成功，Gateway 协议正常';

  @override
  String get openclawConnectedNoChallenge =>
      'OpenClaw 已连接但未收到 challenge，请检查 Gateway 版本';

  @override
  String get openclawTimeout => 'OpenClaw 连接超时，请检查服务地址和网络';

  @override
  String openclawFailed(Object error) {
    return 'OpenClaw 连接失败：$error';
  }

  @override
  String get chatHistoryExpandAll => '展开全部日期';

  @override
  String get chatHistoryCollapseAll => '折叠全部日期';

  @override
  String chatHistoryMessageCount(Object count) {
    return '$count 条消息';
  }

  @override
  String get chatHistoryUntitled => '未命名对话';

  @override
  String authContinueTaskRequires(Object permissions) {
    return '继续任务仅要求：$permissions';
  }

  @override
  String get authSetPermissions => '设置权限';

  @override
  String get authPermissionsSafe => '请放心，这些权限你随时可以收回';

  @override
  String get authCheckingPermissions => '权限检查中...';

  @override
  String get authContinueTask => '继续任务';

  @override
  String get permissionAccessibility => '无障碍权限';

  @override
  String get permissionAccessibilityAndroidGui => 'Android GUI 无障碍权限';

  @override
  String get backupTitle => '导出与导入';

  @override
  String get backupSubtitle => '备份或恢复提供商、工具与设置';

  @override
  String get backupExportSection => '导出';

  @override
  String get backupImportSection => '导入';

  @override
  String get backupEverything => '全部';

  @override
  String get backupCategoryProviders => '模型提供商';

  @override
  String get backupCategoryMcp => 'MCP 服务器';

  @override
  String get backupCategoryModels => '模型设置';

  @override
  String get backupCategorySettings => '应用设置';

  @override
  String get backupCategoryVariables => '环境变量';

  @override
  String get backupIncludeSecrets => '包含密钥';

  @override
  String get backupSecretsHint =>
      '不包含密钥时，API Key、令牌和变量值不会写入文件。包含密钥时，文件会用你的密码加密。密码丢失后无法找回。';

  @override
  String get backupPassword => '密码';

  @override
  String get backupPasswordRepeat => '再次输入密码';

  @override
  String get backupPasswordTitle => '此备份已加密';

  @override
  String get backupPasswordTooShort => '密码至少需要 8 个字符';

  @override
  String get backupPasswordMismatch => '两次输入的密码不一致';

  @override
  String get backupExportAction => '导出到文件';

  @override
  String get backupExported => '备份已保存';

  @override
  String get backupChooseFile => '选择备份文件';

  @override
  String get backupImportHint => '导入前会先显示将要更改的内容。';

  @override
  String get backupPreviewTitle => '导入此备份？';

  @override
  String get backupNoOverwrites => '不会覆盖现有条目。';

  @override
  String get backupOverwrites => '以下条目将被覆盖：';

  @override
  String get backupWarnings => '请注意：';

  @override
  String get backupMcpWarning => 'MCP 服务器将发生更改，正在运行的 Agent 会断开连接。';

  @override
  String get backupImportAction => '导入';

  @override
  String get backupContinue => '继续';

  @override
  String get backupCancel => '取消';

  @override
  String get backupOk => '确定';

  @override
  String get backupImported => '备份已导入';

  @override
  String get backupImportFailed => '导入失败';

  @override
  String get backupRestartHint => '请重启应用，使所有更改生效。';

  @override
  String get backupWarningInvalid => '条目无效，已跳过';

  @override
  String get backupWarningAccount => '账号类提供商，请重新登录';

  @override
  String get backupWarningProviderMissing => '缺少对应的模型提供商';

  @override
  String get backupWarningCredential => '需要重新填写密钥';

  @override
  String get backupWarningVariable => '需要重新填写变量值';

  @override
  String get backupWarningBuiltin => '已改用内置服务';

  @override
  String get backupErrorNotABackup => '该文件不是 OmniBot 备份';

  @override
  String get backupErrorVersion => '此备份需要更新版本的应用';

  @override
  String get backupErrorCorrupt => '备份文件已损坏';

  @override
  String get backupErrorWrongPassword => '密码错误，或文件已被修改';

  @override
  String get backupErrorWrite => '导入失败，已恢复原有设置。';

  @override
  String get backupErrorRestore => '导入失败，且原有设置未能完全恢复，请检查设置。';

  @override
  String get backupErrorGeneric => '备份操作失败';

  @override
  String chatQueueCount(Object count) {
    return '$count 条待发送';
  }

  @override
  String get chatQueuePaused => '队列已暂停';

  @override
  String get chatQueueSendNow => '立即发送';

  @override
  String get chatQueueEdit => '编辑排队消息';

  @override
  String get chatQueueRemove => '移出队列';

  @override
  String get chatQueueAttachment => '附件';

  @override
  String get chatQueueAdded => '已加入队列';

  @override
  String get chatQueueAlreadySent => '该消息已发送';

  @override
  String get chatQueueSentToTask => '已发送，智能体将在下一步读取。';

  @override
  String get chatQueueUnavailable => '消息无法加入队列，请等待当前回复结束';

  @override
  String get chatQueueNext => '排队发送';

  @override
  String get chatQueueSteer => '引导';

  @override
  String get chatQueueHint => '继续输入任务或补充要求…';

  @override
  String get chatStopAndSend => '停止并立即发送';

  @override
  String get chatQueueNextDescription => '当前回复结束后发送消息';

  @override
  String get chatQueueSteerDescription => '把消息加入正在运行的任务；智能体不支持时改为排队';

  @override
  String get chatStopAndSendDescription => '停止当前任务，然后发送消息';

  @override
  String get chatBusySendSetDefault => '设为默认';

  @override
  String get settingsDefaultAgentTitle => '默认智能体';

  @override
  String get settingsDefaultAgentSubtitle => '新对话和首页默认使用';

  @override
  String get settingsDefaultAgentBuiltIn => '小万';

  @override
  String get settingsDefaultAgentPureChat => '纯聊天';

  @override
  String get settingsBusySendTitle => '智能体工作时';

  @override
  String get settingsBusySendFollowDefault => '使用默认设置';

  @override
  String get chatSteerQueuedInstead => '当前任务暂时无法补充，消息已加入队列';

  @override
  String get chatStopFailedQueued => '无法停止当前任务，消息已加入队列';

  @override
  String get chatSteeringWaiting => '等待加入当前任务';

  @override
  String get chatSteeringUnconfirmed => '补充状态待确认';

  @override
  String get chatSteeringReviewed => '已查看';

  @override
  String get chatSteeringCheck => '请先查看对话记录，再决定是否重发';

  @override
  String get vscreenTitle => '虚拟屏幕';

  @override
  String get vscreenSubtitle => '让 Agent 在私有屏幕上使用应用';

  @override
  String get vscreenSwitchDesc => 'Agent 在私有屏幕上使用应用，不影响你的屏幕。';

  @override
  String get vscreenUnavailable => '虚拟屏幕需要 Shizuku 或 root 权限。';

  @override
  String get vscreenOpenPermissions => '打开权限设置';

  @override
  String get vscreenLoadFailed => '无法加载虚拟屏幕。';

  @override
  String get vscreenRetry => '重试';

  @override
  String get vscreenActionFailed => '操作失败，请重试。';

  @override
  String get vscreenNoApp => '未打开应用';

  @override
  String vscreenOwner(String name) {
    return '使用者：$name';
  }

  @override
  String vscreenLastAction(String action) {
    return '上次操作：$action';
  }

  @override
  String get vscreenYouControl => '你正在控制，Agent 正在等待。';

  @override
  String get vscreenTakeControl => '接管控制';

  @override
  String get vscreenHandBack => '交还控制';

  @override
  String get vscreenStop => '停止';

  @override
  String vscreenPictureLabel(String app) {
    return '虚拟屏幕实时画面：$app';
  }

  @override
  String get vscreenNoPicture => '没有画面';

  @override
  String get vscreenBlockedTitle => '此应用已被屏蔽';

  @override
  String get vscreenBlockedDesc => '不会显示其画面，Agent 也无法使用。';

  @override
  String get vscreenTextHint => '要输入的文字';

  @override
  String get vscreenSendText => '发送文字';

  @override
  String get vscreenKeyBack => '返回';

  @override
  String get vscreenKeyRecents => '最近任务';

  @override
  String get vscreenKeyDelete => '删除';

  @override
  String get vscreenKeyEnter => '回车';

  @override
  String get vscreenBlockedApps => '已屏蔽的应用';

  @override
  String get vscreenBlockedAppsDesc => 'Agent 无法打开或查看这些应用。';

  @override
  String get vscreenBlockApp => '屏蔽应用';

  @override
  String get vscreenSearchApps => '搜索应用';

  @override
  String get vscreenNoApps => '未找到应用';

  @override
  String get vscreenAppsLoadFailed => '无法加载应用列表。';

  @override
  String get vscreenAlwaysBlocked => '始终屏蔽';

  @override
  String vscreenUnblockApp(String name) {
    return '取消屏蔽 $name';
  }

  @override
  String vscreenUnblockTitle(String name) {
    return '取消屏蔽 $name？';
  }

  @override
  String get vscreenUnblockDesc => '之后 Agent 可以打开此应用并查看其内容。';

  @override
  String get vscreenUnblock => '取消屏蔽';

  @override
  String get agentFeedbackTitle => '反馈';

  @override
  String get agentFeedbackDescription => '来自你对回答的评价。已启用且有文字的备注会随提示词发送给 Agent。';

  @override
  String get agentFeedbackEmpty => '在对话中评价回答后，备注会显示在这里。';

  @override
  String get chatReplyMore => '更多操作';

  @override
  String get chatReplyCopy => '复制';

  @override
  String get chatReplyRegenerate => '重新生成';

  @override
  String get chatReplyShorter => '更简短';

  @override
  String get chatReplyEasier => '更易懂';

  @override
  String get chatReplyChangeStyle => '更改风格';

  @override
  String get chatReplyDetailed => '更详细';

  @override
  String get chatReplyBullets => '要点列表';

  @override
  String get chatReplySteps => '分步说明';

  @override
  String get chatReplyFriendly => '亲切';

  @override
  String get chatReplyFormal => '正式';

  @override
  String get chatReplyBranch => '从此处创建分支';

  @override
  String get chatMessageDelete => '删除';

  @override
  String get chatDeleteTurnTitle => '删除消息和回复？';

  @override
  String get chatDeleteReplyTitle => '删除回复？';

  @override
  String get chatDeleteTurnBody => '将删除你的消息及其回复，且无法撤销。Agent 会根据剩余消息开始新会话。';

  @override
  String get chatDeleteReplyBody => '仅删除回复，你的消息会保留。此操作无法撤销。Agent 会根据剩余消息开始新会话。';

  @override
  String chatDeleteFailed(Object reason) {
    return '删除失败：$reason';
  }

  @override
  String get chatDeleteHistoryUnavailable => '无法加载更早的消息';

  @override
  String get chatBranchOpened => '已打开分支';

  @override
  String chatBranchFailed(Object reason) {
    return '创建分支失败：$reason';
  }

  @override
  String chatStylePromptLast(Object style) {
    return '请改写你的上一条回复：$style。不要运行任何工具，也不要重复之前的工作。请使用与原回复相同的语言作答。';
  }

  @override
  String chatStylePromptEarlier(Object style) {
    return '请改写你之前以下方引文开头的回复：$style。不要运行任何工具，也不要重复之前的工作。请使用与原回复相同的语言作答。';
  }

  @override
  String get chatStyleShorter => '更简短，只保留要点';

  @override
  String get chatStyleEasier => '更易懂，用词简单，避免术语';

  @override
  String get chatStyleDetailed => '更详细，附上解释和示例';

  @override
  String get chatStyleBullets => '以要点列表的形式';

  @override
  String get chatStyleSteps => '以分步说明的形式';

  @override
  String get chatStyleFriendly => '使用亲切、轻松的语气';

  @override
  String get chatStyleFormal => '使用正式、专业的语气';

  @override
  String get agentFeedbackGood => '回答不错';

  @override
  String get agentFeedbackBad => '回答不好';

  @override
  String get agentFeedbackNoteHint => '希望 Agent 记住什么？（可选）';

  @override
  String get agentFeedbackNoNote => '没有备注，不会发送给 Agent';

  @override
  String get agentFeedbackOnlyThisAgent => '仅用于此 Agent';

  @override
  String get agentFeedbackSave => '保存';

  @override
  String get agentFeedbackDelete => '删除';

  @override
  String get agentFeedbackSaveFailed => '保存反馈失败';

  @override
  String get agentFeedbackLoadFailed => '加载反馈失败';

  @override
  String get advancedTitle => '高级';

  @override
  String get advancedWarning =>
      '这些数值会改变智能体在此设备上的运行方式。设置不当可能导致变慢或不稳定；出现问题时请恢复默认值。';

  @override
  String get advancedSearchHint => '搜索设置';

  @override
  String get advancedNoMatch => '没有匹配的设置';

  @override
  String get advancedLoadFailed => '加载失败，点击重试。';

  @override
  String advancedDefault(String value) {
    return '默认 $value';
  }

  @override
  String advancedRange(String min, String max) {
    return '范围 $min–$max';
  }

  @override
  String get advancedAppliesLive => '立即生效';

  @override
  String get advancedAppliesNextTurn => '下一条消息起生效';

  @override
  String get advancedAppliesAgentRestart => '智能体重启后生效';

  @override
  String advancedAdjusted(String value, String min, String max) {
    return '已设为 $value，允许范围 $min–$max。';
  }

  @override
  String get advancedOn => '开';

  @override
  String get advancedOff => '关';

  @override
  String get advancedSave => '保存';

  @override
  String get advancedReset => '恢复默认';

  @override
  String get advancedResetAll => '全部恢复默认';

  @override
  String get advancedResetAllConfirm => '将此页的所有数值恢复为默认值？';

  @override
  String get agentQuestionAnswer => '回答';

  @override
  String get agentQuestionAnswered => '已回答';

  @override
  String get agentQuestionDismiss => '忽略';

  @override
  String get agentQuestionNext => '下一个';

  @override
  String get agentQuestionRecommended => '推荐';

  @override
  String get agentQuestionSelectMany => '可多选';

  @override
  String get agentQuestionSendFailed => '回复未送达，可以重试';

  @override
  String get agentQuestionSubmit => '提交';

  @override
  String get agentQuestionTypeAnswer => '输入你的回答';

  @override
  String get diagnosticsCopy => '复制诊断信息';

  @override
  String get diagnosticsCopied => '已复制诊断信息';

  @override
  String get diagnosticsOverlay => '性能浮层';

  @override
  String get diagnosticsOverlayHint => '显示帧耗时图表，应用重启后恢复关闭。';

  @override
  String get serviceStateStopped => '已停止';

  @override
  String get serviceStateUnhealthy => '异常';

  @override
  String get serviceStateRestarting => '正在重启';

  @override
  String get serviceStateGaveUp => '已放弃重启';

  @override
  String serviceRestartCount(int count) {
    return '重启次数：$count';
  }

  @override
  String get serviceStop => '停止';

  @override
  String get serviceRestart => '重启';

  @override
  String get serviceStopFailed => '停止服务失败';

  @override
  String get serviceRestartFailed => '重启服务失败';

  @override
  String get serviceGaveUpDesc => '重启次数过多，守护已停止。';

  @override
  String serviceExitCode(int code) {
    return '退出码 $code。';
  }

  @override
  String get serviceStartAfterReboot => '重启设备后启动';

  @override
  String get serviceStartAfterRebootDesc => '适用于已启用且开启守护的服务。';

  @override
  String get serviceStartAfterRebootFailed => '更改重启设置失败';

  @override
  String get serviceWatchdog => '守护';

  @override
  String get serviceWatchdogDesc => '服务崩溃或健康检查失败时自动重启。正常结束的服务保持停止。';

  @override
  String get serviceRestartDelay => '重启延迟（秒）';

  @override
  String get serviceRestartDelayHelp => '首次重启前的等待时间，之后会逐渐延长。';

  @override
  String get serviceMaxRestarts => '最大重启次数';

  @override
  String get serviceWindowMinutes => '时间窗口（分钟）';

  @override
  String get serviceMaxRestartsHelp => '在该时间内超过此次数后，守护将放弃重启。';

  @override
  String get serviceHealthCheck => '健康检查';

  @override
  String get serviceHealthNone => '无';

  @override
  String get serviceHealthTcp => '端口';

  @override
  String get serviceHealthHttp => 'URL';

  @override
  String get serviceHealthCommand => '命令';

  @override
  String get serviceHealthTcpHelp => '设备上的该端口可连接即为正常。';

  @override
  String get serviceHealthHttpHelp => '该地址正常响应即为正常。';

  @override
  String get serviceHealthCheckCommand => '检查命令';

  @override
  String get serviceHealthCommandHelp => '命令以退出码 0 结束即为正常。';

  @override
  String get serviceHealthInterval => '检查间隔（秒）';

  @override
  String get serviceHealthFailures => '重启前的失败次数';

  @override
  String get serviceHealthFailuresHelp => '连续失败达到此次数后重启。';

  @override
  String serviceRangeError(int min, int max) {
    return '请输入 $min 到 $max 之间的数字';
  }

  @override
  String get serviceUrlError => '请输入有效的 http 或 https 地址';

  @override
  String get serviceHealthCommandError => '请输入检查命令';

  @override
  String get serviceRestartNowTitle => '现在重启？';

  @override
  String serviceRestartNowDesc(String name) {
    return '“$name”重启后才会使用新的命令或目录。';
  }

  @override
  String get serviceRestartLater => '稍后';

  @override
  String get speechTitle => '语音';

  @override
  String get speechSubtitle => '听写与朗读回复';

  @override
  String get speechDictation => '语音输入';

  @override
  String get speechDictationHint => '点击听写或长按说话';

  @override
  String speechDictationPrivacy(String name) {
    return '结束听写后，录音会发送给 $name 转写。';
  }

  @override
  String get speechProvider => '服务商';

  @override
  String get speechModel => '模型';

  @override
  String get speechLanguage => '语言';

  @override
  String get speechLanguageAuto => '自动';

  @override
  String get speechLanguageChinese => '中文';

  @override
  String get speechLanguageJapanese => '日语';

  @override
  String get speechReadAloud => '朗读';

  @override
  String get speechSceneModel => '场景模型';

  @override
  String get speechCustomCurl => '自定义 cURL';

  @override
  String get speechVoice => '音色';

  @override
  String get speechVoiceOther => '其他音色名称';

  @override
  String get speechSpeed => '语速';

  @override
  String get speechSpeedReset => '重置语速';

  @override
  String get speechStyle => '说话风格';

  @override
  String get speechStyleHint => '例如：平静、亲切';

  @override
  String get speechSaveText => '保存';

  @override
  String get speechAutoPlay => '自动朗读回复';

  @override
  String get speechAutoPlayUnavailable => '需先配置可用的语音合成服务';

  @override
  String speechReadAloudPrivacy(String name) {
    return '播放回复或开启自动朗读时，回复文本会发送给 $name。';
  }

  @override
  String get speechPlaybackReady => '助手回复支持手动播放和自动朗读。';

  @override
  String get speechPlaybackUnbound => '选择服务商或绑定场景模型后即可播放。';

  @override
  String get speechSceneLink => '选择场景模型';

  @override
  String get speechApiKey => '配置模型提供商 API Key';

  @override
  String get speechApiKeyDesc => '语音能力复用已配置的模型提供商 API Key';

  @override
  String get speechProviderDeleted => '已保存的服务商已不存在，请重新选择。';

  @override
  String speechProviderNotReady(String name) {
    return '$name 需要 API Key。';
  }

  @override
  String get speechNotSet => '未设置';

  @override
  String get speechSaved => '语音设置已保存';

  @override
  String speechSaveFailed(String error) {
    return '语音设置保存失败：$error';
  }

  @override
  String get speechLoadFailed => '语音设置加载失败。';

  @override
  String get speechRetry => '重试';

  @override
  String get speechModelSearch => '搜索或输入模型 ID';

  @override
  String speechModelUseId(String id) {
    return '使用“$id”';
  }

  @override
  String get speechModelFetch => '获取模型';

  @override
  String get speechModelNone => '此服务商没有已保存的模型';

  @override
  String get speechModelNoMatch => '未找到模型';

  @override
  String get speechModelLikely => '语音模型';

  @override
  String get speechTestReadAloud => '测试朗读';

  @override
  String get speechTestDictation => '测试听写';

  @override
  String get speechTestStop => '停止';

  @override
  String get speechTestSample => '这就是朗读回复时的声音。';

  @override
  String speechTestListening(int seconds) {
    return '正在聆听… $seconds 秒';
  }

  @override
  String get speechTestTranscribing => '正在转写…';

  @override
  String get speechTestNothingHeard => '没有听到声音';

  @override
  String get speechTestPermission => '请允许使用麦克风以测试听写。';

  @override
  String get speechTestFailed => '测试失败，请重试。';

  @override
  String get chatAttachPhotoLibrary => '图库';

  @override
  String get chatAttachTakePhoto => '拍照';

  @override
  String get chatAttachFilesAndApps => '文件和应用';

  @override
  String get chatAttachFolder => '文件夹';

  @override
  String get chatAttachCopying => '正在复制附件';

  @override
  String chatAttachCopyProgress(int files, String megabytes) {
    return '文件：$files，$megabytes MB';
  }

  @override
  String get chatAttachFailed => '无法添加附件，请重试。';

  @override
  String chatAttachUnreadable(String name) {
    return '无法读取 $name。请检查来源应用的连接。';
  }

  @override
  String get chatAttachNoPicker => '此手机没有文件选择器。';

  @override
  String get chatPhotoPermissionDenied => '请在应用设置中允许使用相机后再拍照。';

  @override
  String get chatPhotoNoCamera => '未找到相机应用。';

  @override
  String chatFolderFileCount(int count) {
    return '$count 个文件';
  }

  @override
  String chatFolderSkipped(int count) {
    return '无法读取的文件或文件夹：$count';
  }

  @override
  String get chatFolderLimitFiles => '文件夹超过 500 个文件，未添加任何内容。';

  @override
  String get chatFolderLimitSize => '文件夹超过 200 MB，未添加任何内容。';

  @override
  String get chatFolderLimitDepth => '文件夹超过 12 层，未添加任何内容。';

  @override
  String get chatFolderLocalOnly => '此智能体无法读取手机上的文件夹。请移除文件夹或添加单个文件。';
}
