// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get memoryShortRetention =>
      'Short-term memories stay on this device without automatic expiry. Long-press an entry to delete it or select several to delete.';

  @override
  String get memoryShortDeleteConfirm => 'Delete short-term memories?';

  @override
  String get memoryShortDeleteScope =>
      'Permanently deletes only the selected short-term entries and their search index. Chat history, original quick notes, extracted long-term memories, and the current conversation context are preserved.';

  @override
  String get memoryShortDeleteFailed =>
      'Deletion was not completed. The list has been refreshed; select the entries again and retry.';

  @override
  String get memoryShortDeleted => 'Short-term memories deleted';

  @override
  String get appName => 'Omnibot';

  @override
  String get brandName => 'Omnibot';

  @override
  String get brandNameEnglish => 'Omnibot';

  @override
  String get commonLoading => 'Loading';

  @override
  String get homeDrawerSearchHint => 'Search';

  @override
  String get homeDrawerClearSearch => 'Clear search';

  @override
  String get themeModeTitle => 'Theme Mode';

  @override
  String get themeModeSubtitle =>
      'Switch between light, dark, or system appearance';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get themeModeSystem => 'System';

  @override
  String get themePresetTitle => 'Theme preset';

  @override
  String get themePresetSubtitle => 'A complete look for light and dark';

  @override
  String get themePresetOriginal => 'Original';

  @override
  String get themePresetTrueBlack => 'True black';

  @override
  String get themePresetPink => 'Pink';

  @override
  String get themePresetOcean => 'Ocean';

  @override
  String get themePresetForest => 'Forest';

  @override
  String get themePresetSunset => 'Sunset';

  @override
  String get themeAccentTitle => 'Accent color';

  @override
  String get themeAccentSubtitle => 'Lightness adapts so text stays readable';

  @override
  String get themeAccentHexLabel => 'Hex color';

  @override
  String get themeAccentHexError => 'Enter 6 hex digits, for example #2C7FEB';

  @override
  String get themeResetTitle => 'Reset theme to default';

  @override
  String get lookTextScaleTitle => 'Interface text size';

  @override
  String get lookTextScaleSubtitle =>
      'Scales all app text on top of the Android font size';

  @override
  String get lookSpacingTitle => 'Message spacing';

  @override
  String get lookSpacingSubtitle => 'Space between chat messages';

  @override
  String get lookSpacingComfortable => 'Comfortable';

  @override
  String get lookSpacingCompact => 'Compact';

  @override
  String get lookBubbleRadiusTitle => 'Bubble corners';

  @override
  String get lookBubbleRadiusSubtitle => 'Corner radius of your messages';

  @override
  String get lookCodeSizeTitle => 'Code block text size';

  @override
  String get lookCodeSizeSubtitle => 'Relative to the chat text size';

  @override
  String get lookShowTokensTitle => 'Show token usage';

  @override
  String get lookShowTokensSubtitle =>
      'Input, output and cache counts below answers';

  @override
  String get lookShowTimesTitle => 'Show answer times';

  @override
  String get lookShowTimesSubtitle => 'Duration and finish time below answers';

  @override
  String get lookResetTitle => 'Reset text and chat look';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSubtitle =>
      'Choose the display language for the app UI, agent prompts, and tool text';

  @override
  String get languageFollowSystem => 'System';

  @override
  String get languageZhHans => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortugueseBr => 'Português (Brasil)';

  @override
  String get languageArabic => 'العربية';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionModelMemory => 'Models & Memory';

  @override
  String get settingsSectionServiceEnvironment => 'Services & Environment';

  @override
  String get settingsSectionExperienceAppearance => 'Experience & Appearance';

  @override
  String get settingsSectionPermissionInfo => 'Permissions & Info';

  @override
  String get settingsModelProviderTitle => 'Model Providers';

  @override
  String get settingsModelProviderSubtitle =>
      'Configure model endpoints, API keys, and model lists';

  @override
  String get settingsSceneModelTitle => 'Scene Model Config';

  @override
  String get settingsSceneModelSubtitle =>
      'Bind models by scene and use the default model for unbound scenes';

  @override
  String get settingsWorkspaceMemoryTitle => 'Workspace Memory';

  @override
  String get settingsWorkspaceMemoryLoading => 'Loading...';

  @override
  String get settingsWorkspaceMemoryEnabled =>
      'Workspace memory enabled (embedding retrieval available)';

  @override
  String get settingsWorkspaceMemoryLexical =>
      'Use workspace memory (currently lexical retrieval)';

  @override
  String get settingsMcpToolsTitle => 'MCP Tools';

  @override
  String get settingsMcpToolsSubtitle =>
      'Add, enable, and manage remote MCP services';

  @override
  String get settingsLocalServiceTitle => 'Local Service';

  @override
  String get settingsLocalServiceSubtitle =>
      'Access Omnibot MCP and webchat over your local network';

  @override
  String get settingsAlpineTitle => 'Terminal Environment';

  @override
  String get settingsAlpineSubtitle =>
      'Choose and manage the built-in Alpine or Ubuntu terminal system';

  @override
  String get settingsHideRecentsTitle => 'Hide from Recents';

  @override
  String get settingsHideRecentsSubtitle =>
      'Hide the app from the recent tasks list when enabled';

  @override
  String get settingsAssistantTitle => 'Default digital assistant';

  @override
  String get settingsAssistantSubtitle =>
      'Start the voice assistant with the system gesture or button';

  @override
  String get settingsAssistantSelected => 'Selected';

  @override
  String get settingsAssistantNotSelected => 'Not selected';

  @override
  String get settingsAssistantNote =>
      'Android gives the default digital assistant SMS and call log permissions. There is no wake word.';

  @override
  String get settingsAssistantOpenFailed =>
      'Could not open the system assistant settings';

  @override
  String get settingsRecentConversationsOnlyTitle =>
      'Show Only Recent 7-Day Conversations';

  @override
  String get settingsRecentConversationsOnlySubtitle =>
      'Automatically archive conversations not updated for over 7 days to speed up the sidebar';

  @override
  String get settingsAlarmTitle => 'Alarm Settings';

  @override
  String get settingsAlarmSubtitle =>
      'Configure the default ringtone, a local mp3, or an mp3 URL';

  @override
  String get settingsAppearanceTitle => 'Appearance';

  @override
  String get settingsAppearanceSubtitle =>
      'Configure theme mode, language, shared background, chat font size, and text color';

  @override
  String get settingsVibrationTitle => 'Vibration Feedback';

  @override
  String get settingsVibrationSubtitle =>
      'Use vibration to signal task progress while executing';

  @override
  String get settingsIndependentSendButtonTitle => 'Independent Send Button';

  @override
  String get settingsIndependentSendButtonSubtitle =>
      'When enabled, Enter creates a new line; when disabled, Enter sends the message directly';

  @override
  String get settingsHabitualHandTitle => 'Dominant Hand';

  @override
  String get settingsHabitualHandSubtitle =>
      'Changes the swipe direction for chat history menus';

  @override
  String get settingsHabitualHandLeft => 'Left';

  @override
  String get settingsHabitualHandRight => 'Right';

  @override
  String get settingsAboutTitle => 'About Omnibot';

  @override
  String get settingsHideRecentsFailed => 'Failed to update hide-from-recents';

  @override
  String get settingsSaveFailed => 'Failed to save settings';

  @override
  String settingsMcpEnabledToast(Object endpoint) {
    return 'MCP enabled: $endpoint';
  }

  @override
  String get settingsMcpDisabledToast => 'MCP disabled';

  @override
  String get settingsMcpToggleFailed => 'Failed to toggle MCP';

  @override
  String get settingsCopiedAddress => 'Address copied';

  @override
  String get settingsCopiedToken => 'Token copied';

  @override
  String get settingsTokenRefreshed => 'Token refreshed';

  @override
  String get settingsTokenRefreshFailed => 'Failed to refresh token';

  @override
  String get settingsMcpLocalService => 'Local Service';

  @override
  String get settingsWebUiFirstUse =>
      'The phone downloads the WebUI once. You can then open it on the local network without internet access.';

  @override
  String get settingsWebUiPreparing => 'Preparing WebUI';

  @override
  String get settingsWebUiDownloading => 'Downloading WebUI';

  @override
  String get settingsWebUiVerifying => 'Verifying WebUI';

  @override
  String get settingsWebUiReady => 'WebUI is ready';

  @override
  String get settingsWebUiOffline =>
      'Available on your local network without internet access.';

  @override
  String get settingsWebUiFailed => 'WebUI download or verification failed';

  @override
  String get settingsWebUiRetryHint =>
      'Check your connection and storage, or change the APK download source.';

  @override
  String get settingsWebUiPrevious => 'The saved version is still available.';

  @override
  String get settingsMcpAddress => 'Address';

  @override
  String get settingsMcpToken => 'Token';

  @override
  String get settingsNotGenerated => 'Not generated';

  @override
  String get settingsCopyAddress => 'Copy Address';

  @override
  String get settingsCopyToken => 'Copy Token';

  @override
  String get settingsRefreshToken => 'Refresh Token';

  @override
  String get settingsSetToken => 'Set Token';

  @override
  String get settingsTokenHint => 'Enter a new token';

  @override
  String get settingsTokenNotice =>
      'Use a long random string. Clients will need to reconnect with the new token.';

  @override
  String get settingsTokenInvalid =>
      'Use letters A–Z, a–z, digits or - . _ ~ + /. Use = only at the end.';

  @override
  String get settingsTokenSaved => 'Token saved';

  @override
  String get dialogSave => 'Save';

  @override
  String get settingsShowToken => 'Show token';

  @override
  String get settingsHideToken => 'Hide token';

  @override
  String get settingsMcpSecurityNotice =>
      'Use the local MCP service on the same LAN with Authorization: Bearer <Token>, and avoid exposing the address or token to the public internet.';

  @override
  String get settingsInstalledAppsPermissionFailed =>
      'Failed to request installed apps permission';

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get appearanceAppIconTitle => 'App Icon';

  @override
  String get appearanceAppIconSubtitle =>
      'Change the launcher icon, splash animation, and in-app icon together.';

  @override
  String get appearanceAppIconSparkle => 'AI Sparkle';

  @override
  String get appearanceAppIconDot => 'Live Dot';

  @override
  String get appearanceAppIconCursor => 'Terminal Cursor';

  @override
  String get appearanceAppIconWave => 'Listening Wave';

  @override
  String get appearanceAppIconOpen => 'Open Ring';

  @override
  String get appearanceAppIconClassic => 'Classic Ear';

  @override
  String get appearanceAppIconDefault => 'Default';

  @override
  String get appearanceAppIconUpdateFailed =>
      'Couldn’t change the app icon. Try again.';

  @override
  String get appearanceAutoSaving => 'Saving changes…';

  @override
  String get appearanceAutosaveHint => 'Changes are saved automatically';

  @override
  String get appearanceBackgroundSource => 'Background Source';

  @override
  String get appearancePreview => 'Preview';

  @override
  String get appearanceAdjustments => 'Adjustments';

  @override
  String get appearancePreviewChat => 'Chat';

  @override
  String get appearancePreviewWorkspace => 'Workspace';

  @override
  String get appearanceEnableBackground => 'Enable background image';

  @override
  String get appearanceEnableBackgroundSubtitle =>
      'Apply it to both Chat and Workspace pages and save automatically';

  @override
  String get appearanceSourceLocal => 'Local Image';

  @override
  String get appearanceSourceRemote => 'Image URL';

  @override
  String get appearanceNoLocalImage => 'No local image selected yet';

  @override
  String get appearancePickImage => 'Choose Image';

  @override
  String get appearanceRepickImage => 'Choose Again';

  @override
  String get appearanceRemoteImageUrl => 'Image URL';

  @override
  String get appearanceRemoteImageUrlHint =>
      'https://example.com/background.jpg';

  @override
  String get appearanceBackgroundBlur => 'Background Blur';

  @override
  String get appearanceBackgroundBlurSubtitle =>
      'Adjust the blur of the overlay above the image';

  @override
  String get appearanceOverlayIntensity => 'Overlay Strength';

  @override
  String get appearanceOverlayIntensitySubtitle =>
      'Increase the unified overlay to make the UI cleaner';

  @override
  String get appearanceOverlayBrightness => 'Overlay Brightness';

  @override
  String get appearanceOverlayBrightnessSubtitle =>
      'Brighten or darken the overlay without modifying the image itself';

  @override
  String get appearanceChatTextSize => 'Chat Text Size';

  @override
  String get appearanceChatTextSizeSubtitle =>
      'Only affects user messages, AI replies, and the thinking panel';

  @override
  String get appearanceTextColorTitle => 'Chat Text Color';

  @override
  String get appearanceTextColorSubtitle =>
      'By default it adapts to the background, or you can pin a custom color';

  @override
  String get appearanceTextColorAuto => 'Auto';

  @override
  String get appearanceCustomColorLabel => 'Custom Color';

  @override
  String get appearanceCustomColorHint => '#FFFFFF or #FF112233';

  @override
  String get appearancePreviewTip =>
      'You can drag the image and pinch to zoom in the preview above. The preview stays close to the actual effect.';

  @override
  String get appearanceColorWhite => 'White';

  @override
  String get appearanceColorDarkGray => 'Dark Gray';

  @override
  String get appearanceColorLightBlue => 'Light Blue';

  @override
  String get appearanceColorNavy => 'Navy';

  @override
  String get appearanceColorTeal => 'Teal';

  @override
  String get appearanceColorWarmYellow => 'Warm Yellow';

  @override
  String get appearanceInvalidHttpUrl => 'Enter a valid http(s) image URL';

  @override
  String get appearanceInvalidHexColor => 'Enter #RRGGBB or #AARRGGBB';

  @override
  String get appearanceInvalidHexColorFormat => 'Invalid color code';

  @override
  String appearancePickImageFailed(Object error) {
    return 'Failed to pick image: $error';
  }

  @override
  String get appearancePickLocalImageFirst => 'Select a local image first';

  @override
  String get appearanceLocalImageMissing =>
      'The local image no longer exists. Please choose it again';

  @override
  String appearanceAutosaveFailed(Object error) {
    return 'Auto-save failed: $error';
  }

  @override
  String get chatToolCalling => 'Calling tool';

  @override
  String get chatFallbackReply =>
      'I can\'t generate a reply right now. Please try again.';

  @override
  String get chatPermissionRequired =>
      'Permissions must be enabled before running tasks';

  @override
  String chatPermissionRequiredWithNames(Object names) {
    return 'Enable these permissions before running tasks: $names';
  }

  @override
  String get chatRecentTerminalOutputNotice =>
      '[Only the most recent terminal output is shown]\n';

  @override
  String chatUserPrefix(Object text) {
    return 'User: $text\n';
  }

  @override
  String get permissionOverlay => 'Overlay';

  @override
  String get permissionInstalledApps => 'Installed Apps Access';

  @override
  String get permissionPublicStorage => 'Public Storage Access';

  @override
  String get browserOverlayTitle => 'Agent Browser';

  @override
  String get browserOverlayClose => 'Close browser window';

  @override
  String get browserOverlayUnsupported =>
      'Browser tool view is not supported on this platform yet';

  @override
  String get networkErrorMessage =>
      'Sorry, the network stumbled just now. Please try sending it again.';

  @override
  String get rateLimitErrorMessage =>
      'Omnibot is busy right now. Please try again in a moment.';

  @override
  String get chatHistoryArchivedTitle => 'Archived Conversations';

  @override
  String get chatHistoryTitle => 'Chat History';

  @override
  String get chatHistoryNoArchived => 'No archived conversations';

  @override
  String get chatHistoryEmpty => 'No conversations yet';

  @override
  String get chatHistoryArchivedToast => 'Archived';

  @override
  String get chatHistoryUnarchivedToast => 'Moved out of archive';

  @override
  String get chatHistoryArchiveFailed => 'Couldn\'t archive the conversation';

  @override
  String get chatHistoryUnarchiveFailed => 'Couldn\'t restore the conversation';

  @override
  String get chatHistoryArchiveHint =>
      'Swipe left on a conversation to archive it';

  @override
  String get homeDrawerArchive => 'Archive';

  @override
  String get homeDrawerNewChat => 'New conversation';

  @override
  String get webchatNoChats => 'Start a new conversation';

  @override
  String get memoryCenterTitle => 'Memory Center';

  @override
  String get memoryShortTermTitle => 'Short-term Memory';

  @override
  String get memoryLongTermTitle => 'Long-term Memory';

  @override
  String get memoryNoShortTerm => 'No short-term memory yet';

  @override
  String get memoryNoShortTermDesc =>
      'Process information from conversations settles into short-term memory and later gets organized into long-term memory.';

  @override
  String get memoryFilteredNoShortTerm =>
      'No short-term memory under current filter';

  @override
  String get memoryFilteredNoShortTermDesc =>
      'Check back later, new short-term memories will appear gradually.';

  @override
  String get memoryNoLongTerm => 'Long-term memory not yet initialized';

  @override
  String get memoryNoLongTermDesc =>
      'Once memory capability is enabled, your cross-session long-term memories will accumulate here.';

  @override
  String get memoryDeleteConfirmTitle => 'Are you sure you want to delete?';

  @override
  String get memoryDeleteWarning => 'This action cannot be undone';

  @override
  String get memoryEditDisabled => 'Editing short-term memory is not supported';

  @override
  String get memoryDeleteDisabled =>
      'Deleting short-term memory is not supported';

  @override
  String get memoryGreeting =>
      'Hi there,\nWe\'ll keep your memories together here.';

  @override
  String memorySelectedCount(Object n) {
    return '$n selected';
  }

  @override
  String get memoryDeselectAll => 'Deselect all';

  @override
  String get memoryEditTitle => 'Edit Memory';

  @override
  String get memoryIdLabel => 'Memory ID';

  @override
  String get memoryMatchScore => 'Match Score';

  @override
  String get memoryAdditionalInfo => 'Additional Info';

  @override
  String get memoryAddLongTerm => 'Add Long-term Memory';

  @override
  String get memorySaveToLongTerm => 'Save to Long-term Memory';

  @override
  String get memoryLongTermAdded => 'Long-term memory added';

  @override
  String get memoryEditLongTerm => 'Edit Long-term Memory';

  @override
  String get memorySaveChanges => 'Save changes';

  @override
  String get memoryDeleteLongTermConfirm => 'Delete this long-term memory?';

  @override
  String get memoryLongTermDeleted => 'Long-term memory deleted';

  @override
  String memoryLongTermFailed(Object error) {
    return 'Long-term memory operation failed: $error';
  }

  @override
  String get memoryNoMemories => 'No memories';

  @override
  String get memoryNoMemoriesDesc => 'Start exploring and add content you like';

  @override
  String get pluginMarketTitle => 'Plugin Market';

  @override
  String get pluginMarketEmpty => 'No plugins available';

  @override
  String get pluginMarketEmptyDesc =>
      'Official plugins will appear here once connected';

  @override
  String get pluginInstall => 'Install';

  @override
  String get pluginUpdate => 'Update';

  @override
  String get pluginUninstall => 'Uninstall';

  @override
  String get pluginCancel => 'Cancel';

  @override
  String get pluginNoDescription => 'No description';

  @override
  String get pluginIncompatible =>
      'This plugin is incompatible with the current version';

  @override
  String get pluginLoadFailed => 'Failed to load plugin market';

  @override
  String get pluginInstallFailed => 'Failed to install plugin';

  @override
  String get pluginUpdateFailed => 'Failed to update plugin';

  @override
  String get pluginToggleFailed => 'Failed to toggle plugin';

  @override
  String get pluginUninstallFailed => 'Failed to uninstall plugin';

  @override
  String get pluginUninstallTitle => 'Uninstall Plugin';

  @override
  String pluginUninstallConfirmMsg(Object name) {
    return 'Uninstall \"$name\"?';
  }

  @override
  String pluginInstalledMsg(Object name) {
    return 'Installed $name';
  }

  @override
  String pluginUpdatedMsg(Object name) {
    return 'Updated $name';
  }

  @override
  String pluginEnabledMsg(Object name) {
    return 'Enabled $name';
  }

  @override
  String pluginDisabledMsg(Object name) {
    return 'Disabled $name';
  }

  @override
  String pluginUninstalledMsg(Object name) {
    return 'Uninstalled $name';
  }

  @override
  String get pluginKindBundledModule => 'Bundled module';

  @override
  String get pluginKindRuntimeBundle => 'Runtime bundle';

  @override
  String get pluginKindCompanionApp => 'Companion app';

  @override
  String get pluginDetailTitle => 'Plugin Details';

  @override
  String get pluginSearchHint =>
      'Search plugins, descriptions, or capabilities';

  @override
  String get pluginSearchEmpty => 'No matching plugins';

  @override
  String get pluginAboutTitle => 'About';

  @override
  String get pluginCapabilitiesTitle => 'Capabilities';

  @override
  String get pluginNoCapabilities =>
      'This plugin declares no additional capabilities';

  @override
  String get pluginInformationTitle => 'Information';

  @override
  String get pluginPublisherLabel => 'Developer';

  @override
  String get pluginVersionLabel => 'Version';

  @override
  String get pluginTypeLabel => 'Type';

  @override
  String get pluginDownloadSizeLabel => 'Download size';

  @override
  String get pluginInterfaceVersionLabel => 'Interface version';

  @override
  String get pluginStatusInstalled => 'Installed';

  @override
  String get pluginStatusEnabled => 'Enabled';

  @override
  String get pluginStatusNotInstalled => 'Not installed';

  @override
  String get pluginEnableTitle => 'Enable plugin';

  @override
  String get pluginEnableDescription =>
      'Allow the Agent to use capabilities from this plugin';

  @override
  String get pluginRetry => 'Retry';

  @override
  String get skillStoreTitle => 'Skill Store';

  @override
  String get skillBuiltin => 'Built-in';

  @override
  String get skillOfficial => 'Official';

  @override
  String get skillUser => 'User';

  @override
  String get skillInstalled => 'Installed';

  @override
  String get skillNotInstalled => 'Not installed';

  @override
  String get skillEnabled => 'Enabled';

  @override
  String get skillDisabled => 'Disabled';

  @override
  String get skillInstall => 'Install';

  @override
  String get skillDelete => 'Delete';

  @override
  String get skillEmpty => 'No skills available';

  @override
  String get skillNoDescription => 'No description';

  @override
  String get skillBuiltinRemovedDesc =>
      'This built-in skill has been removed from the workspace. You can reinstall it anytime.';

  @override
  String get skillDeleteTitle => 'Delete Skill';

  @override
  String skillDeleteConfirmMsg(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get skillDeleted => 'Deleted';

  @override
  String get skillDeleteFailed => 'Failed to delete';

  @override
  String skillInstalledMsg(Object name) {
    return 'Installed $name';
  }

  @override
  String get skillInstallFailed => 'Failed to install';

  @override
  String skillEnabledMsg(Object name) {
    return 'Enabled $name';
  }

  @override
  String skillDisabledMsg(Object name) {
    return 'Disabled $name';
  }

  @override
  String get skillToggleFailed => 'Failed to toggle';

  @override
  String get skillSyncOfficialTooltip => 'Install/update official skills';

  @override
  String skillSyncOfficialSuccess(Object count) {
    return 'Official skills synced ($count)';
  }

  @override
  String get skillSyncOfficialFailed => 'Failed to sync official skills';

  @override
  String get skillLoadFailed => 'Failed to load skills';

  @override
  String get modelProviderConfigTitle => 'Provider Configuration';

  @override
  String get modelProviderConfigDesc =>
      'Add, switch, and maintain model service provider names, addresses, and keys.';

  @override
  String get modelProviderName => 'Provider Name';

  @override
  String get modelProviderNameHint => 'e.g., DeepSeek';

  @override
  String get modelProviderBaseUrlHint =>
      'Append # to disable auto-complete request path';

  @override
  String get modelProviderApiKeyHint =>
      'Requests will be made without authentication when API Key is not filled in.';

  @override
  String get modelListTitle => 'Model List';

  @override
  String get modelListDesc =>
      'Supports manually adding models or fetching the remote model list from the current Provider.';

  @override
  String modelListCount(Object count) {
    return '$count models in total';
  }

  @override
  String get modelAddPrompt => 'Please add a model!';

  @override
  String get modelBuiltinProvider => 'Built-in Provider';

  @override
  String get modelIdEmpty =>
      'Model ID cannot be empty and cannot start with \'scene.\'';

  @override
  String get modelAlreadyExists => 'Model already exists';

  @override
  String get modelAdded => 'Model added';

  @override
  String get modelDeleted => 'Model deleted';

  @override
  String get modelDeleteFailed => 'Failed to delete model';

  @override
  String get modelIdHint => 'Enter model ID';

  @override
  String get modelAddProviderTitle => 'Add Provider';

  @override
  String get modelAddButton => 'Add';

  @override
  String get modelProviderAdded => 'Provider added';

  @override
  String modelProviderAddFailed(Object error) {
    return 'Failed to add Provider: $error';
  }

  @override
  String get modelDeleteProviderTitle => 'Delete Provider';

  @override
  String modelDeleteProviderMsg(Object name) {
    return 'Delete \"$name\"? Scene bindings will be preserved, but you need to reselect an available Provider.';
  }

  @override
  String get modelProviderDeleted => 'Provider deleted';

  @override
  String modelProviderDeleteFailed(Object error) {
    return 'Failed to delete Provider: $error';
  }

  @override
  String get modelProviderLoadFailed =>
      'Failed to load model provider settings';

  @override
  String modelProviderSwitchFailed(Object error) {
    return 'Failed to switch providers: $error';
  }

  @override
  String get modelProviderBaseUrlRequired => 'Enter a Base URL first';

  @override
  String get modelProviderInvalidBaseUrl => 'Enter a valid http(s) Base URL';

  @override
  String get modelProviderAdvancedSummary =>
      'Request endpoint, custom headers & request options';

  @override
  String get modelProviderRequestOptions => 'Request options';

  @override
  String get modelProviderRequestOptionDefault => 'Leave blank for the default';

  @override
  String get modelProviderRequestOptionsFixHint =>
      'Open Advanced Settings, correct the value, then save.';

  @override
  String get modelProviderExtraBodyLabel => 'Extra request fields (JSON)';

  @override
  String get modelProviderExtraBodyHelper =>
      'Added to every request to this provider. Stored encrypted.';

  @override
  String get modelProviderExtraBodyUnreadable =>
      'Could not load the saved fields. Leave blank to keep them.';

  @override
  String get modelProviderExtraBodyInvalid =>
      'Extra fields must be a valid JSON object';

  @override
  String modelProviderExtraBodyReserved(Object keys) {
    return 'These fields cannot be set here: $keys';
  }

  @override
  String get modelProviderTimeoutLabel => 'Timeout (seconds)';

  @override
  String get modelProviderTimeoutInvalid =>
      'Timeout must be a whole number from 1 to 3600';

  @override
  String get modelProviderMaxRetriesLabel => 'Maximum retries';

  @override
  String get modelProviderMaxRetriesInvalid =>
      'Maximum retries must be a whole number from 0 to 5';

  @override
  String modelProviderFetchedModels(Object count) {
    return 'Fetched $count models';
  }

  @override
  String modelProviderFetchingElapsed(int seconds) {
    return 'Fetching models… $seconds s';
  }

  @override
  String get modelProviderFetchOutdated =>
      'The connection changed while fetching';

  @override
  String get modelProviderFetchAgain => 'Fetch again';

  @override
  String get modelProviderListHelp =>
      'Shows what the provider sends for this key.';

  @override
  String modelProviderEnableManyTitle(int count) {
    return 'Enable $count models?';
  }

  @override
  String get modelProviderEnableManyMessage =>
      'They will be available in scenes and chat.';

  @override
  String get modelProviderEnableManyConfirm => 'Enable';

  @override
  String modelProviderFetchFailed(Object error) {
    return 'Failed to fetch the model list: $error';
  }

  @override
  String get sceneModelMapping => 'Scene Mapping';

  @override
  String get sceneModelMappingDesc =>
      'Bind Providers and models by scene. Unbound scenes will continue using the default model.';

  @override
  String get sceneModelRefreshList => 'Refresh model list';

  @override
  String get sceneModelSearchHint =>
      'Click the button on the right to search, collapse, and select models by Provider; the top search bar stays fixed.';

  @override
  String get sceneModelNoScenes => 'No configurable scenes';

  @override
  String get sceneModelLoadFailed => 'Failed to load scene model settings';

  @override
  String sceneModelPartialUpdateFailed(Object profiles) {
    return 'Updated some models, but these providers failed: $profiles';
  }

  @override
  String sceneModelUpdatedModels(Object count) {
    return 'Updated $count models';
  }

  @override
  String sceneModelRefreshFailed(Object error) {
    return 'Failed to refresh the model list: $error';
  }

  @override
  String get sceneModelInvalidModelId => 'Model ID can\'t start with scene.';

  @override
  String sceneModelBoundToast(Object scene, Object model) {
    return '$scene is now using $model';
  }

  @override
  String sceneModelSaveFailed(Object scene, Object error) {
    return 'Failed to save $scene: $error';
  }

  @override
  String sceneModelBindingCleared(Object scene) {
    return 'Cleared the binding for $scene';
  }

  @override
  String sceneModelDefaultRestored(Object scene) {
    return '$scene is back to the default model';
  }

  @override
  String sceneModelClearFailed(Object scene, Object error) {
    return 'Failed to clear $scene: $error';
  }

  @override
  String get modelsNoAvailableModels => 'No models available';

  @override
  String get alarmSaved => 'Alarm settings saved';

  @override
  String get alarmRingtoneSource => 'Ringtone Source';

  @override
  String get alarmSystemDefault => 'System Default';

  @override
  String get alarmSystemDefaultDesc =>
      'No extra configuration needed, best compatibility';

  @override
  String get alarmLocalMp3 => 'Local MP3';

  @override
  String get alarmLocalMp3Desc =>
      'Select an MP3 file on your phone as the alarm ringtone';

  @override
  String get alarmMp3Url => 'MP3 URL';

  @override
  String get alarmMp3UrlDesc => 'Use an HTTP(S) URL to play an online MP3';

  @override
  String get alarmAudioPermissionDenied => 'Audio read permission not granted';

  @override
  String get alarmInvalidFilePath => 'Invalid file path, please select again';

  @override
  String get alarmSelectLocalFirst => 'Please select a local MP3 file first';

  @override
  String get alarmEnterHttpsUrl => 'Please enter an HTTP(S) MP3 URL';

  @override
  String get alarmLocalFile => 'Local File';

  @override
  String get alarmSelectMp3 => 'Select MP3 File';

  @override
  String get authorizePageTitle => 'App Permission Authorization';

  @override
  String get authorizeReceiveNotifications => 'Receive message notifications';

  @override
  String get authorizeNotificationsDesc =>
      'Enable this to get task progress updates in time';

  @override
  String get storageUsageTitle => 'Storage Usage';

  @override
  String get storageUsageSubtitle =>
      'View storage usage details and clean up by category';

  @override
  String get storageAnalyzeFailed =>
      'Storage analysis failed, please try again';

  @override
  String storageCategoryCleaned(Object name, Object size) {
    return 'Cleaned $name, freed $size';
  }

  @override
  String get storageCleanFailed => 'Cleanup failed, please try again later';

  @override
  String storageCleanCategory(Object name) {
    return 'Clean $name';
  }

  @override
  String get storageCleanConfirmMsg => 'Confirm cleanup of this category?';

  @override
  String get storageCleanScope => 'Cleanup Scope';

  @override
  String get storageCleanAll => 'All';

  @override
  String get storageClean7Days => '7 days ago';

  @override
  String get storageClean30Days => '30 days ago';

  @override
  String storageStrategyName(Object name) {
    return 'Strategy: $name';
  }

  @override
  String storageStrategyDone(Object size) {
    return 'Strategy completed, freed $size';
  }

  @override
  String storageStrategyPartialDone(Object count, Object size) {
    return 'Strategy completed, freed $size, $count items not fully successful';
  }

  @override
  String get storageStrategyFailed => 'Strategy failed, please try again later';

  @override
  String get storageLoadFailed => 'Failed to load';

  @override
  String get storageReanalyze => 'Reanalyze';

  @override
  String get storageTotalUsage => 'Total Usage';

  @override
  String get storageAppSize => 'App Size';

  @override
  String get storageUserData => 'User Data';

  @override
  String get storageCleanable => 'Cleanable';

  @override
  String storageStatsSource(Object source) {
    return 'Statistics source: $source';
  }

  @override
  String storagePackageName(Object name) {
    return 'Current package: $name';
  }

  @override
  String get storageTrendFirst =>
      'This is the first analysis. Usage trends will be shown in future analyses.';

  @override
  String get storageSmartCleanup => 'Smart Cleanup';

  @override
  String get storageExecute => 'Execute';

  @override
  String get storageUsageAnalysis => 'Usage Analysis';

  @override
  String get storageClean => 'Clean';

  @override
  String get storageRiskLow => 'Low Risk';

  @override
  String get storageRiskCaution => 'Caution';

  @override
  String get storageRiskHigh => 'High Risk';

  @override
  String get storageReadOnly => 'Read Only';

  @override
  String get storageSystemStats =>
      'System statistics (closer to system settings)';

  @override
  String get storageDirectoryScan => 'Directory scan estimate';

  @override
  String get storageAdditionalInfo => 'Additional Info';

  @override
  String get storageCatAppBinary => 'App Binary';

  @override
  String get storageCatAppBinaryDesc => 'Installed app files (APK/AAB split)';

  @override
  String get storageCatCache => 'Cache';

  @override
  String get storageCatCacheDesc =>
      'Temporary files and image cache, safe to clean';

  @override
  String get storageCatCacheHint =>
      'Will regenerate automatically during use after cleanup';

  @override
  String get storageCatConversation => 'Conversation History';

  @override
  String get storageCatConversationDesc =>
      'Chat and tool execution history (estimated)';

  @override
  String get storageCatConversationHint =>
      'Will delete historical message records and cannot be recovered';

  @override
  String get storageCatDatabaseOther => 'Other Database';

  @override
  String get storageCatDatabaseOtherDesc => 'Indexes and system tables';

  @override
  String get storageCatWorkspaceBrowser => 'Workspace Browser Artifacts';

  @override
  String get storageCatWorkspaceBrowserDesc =>
      'Browser screenshots, downloads, and intermediate files';

  @override
  String get storageCatWorkspaceBrowserHint =>
      'Will delete browser tool intermediate files';

  @override
  String get storageCatWorkspaceOffloads => 'Workspace Offloads';

  @override
  String get storageCatWorkspaceOffloadsDesc =>
      'Tool offline outputs and temporary files';

  @override
  String get storageCatWorkspaceOffloadsHint =>
      'Only deletes offline artifacts, does not affect core functionality';

  @override
  String get storageCatWorkspaceAttachments => 'Workspace Attachments';

  @override
  String get storageCatWorkspaceAttachmentsDesc =>
      'Attachment files used by historical tasks';

  @override
  String get storageCatWorkspaceAttachmentsHint =>
      'May affect viewing attachments in historical tasks';

  @override
  String get storageCatWorkspaceShared => 'Workspace Shared';

  @override
  String get storageCatWorkspaceSharedDesc =>
      'Shared workspace files across tasks';

  @override
  String get storageCatWorkspaceSharedHint =>
      'May affect subsequent tasks reusing shared files';

  @override
  String get storageCatWorkspaceMemory => 'Workspace Memory Data';

  @override
  String get storageCatWorkspaceMemoryDesc =>
      'Long/short-term memory and index data';

  @override
  String get storageCatWorkspaceUserFiles => 'Workspace User Files';

  @override
  String get storageCatWorkspaceUserFilesDesc =>
      'Files manually saved to workspace by user';

  @override
  String get storageCatTerminalLocal => 'Terminal Runtime (local)';

  @override
  String get storageCatTerminalLocalDesc =>
      'Alpine/Ubuntu terminal local runtime directory';

  @override
  String get storageCatTerminalLocalHint =>
      'Will delete terminal local directory, needs re-initialization';

  @override
  String get storageCatTerminalBootstrap => 'Terminal Runtime (bootstrap)';

  @override
  String get storageCatTerminalBootstrapDesc =>
      'proot/lib/rootfs bootstrap files';

  @override
  String get storageCatTerminalBootstrapHint =>
      'Will delete terminal bootstrap files, needs re-initialization';

  @override
  String get storageCatSharedDrafts => 'Shared Drafts';

  @override
  String get storageCatSharedDraftsDesc =>
      'Draft cache from external sharing imports';

  @override
  String get storageCatSharedDraftsHint =>
      'Will delete unsent draft attachments';

  @override
  String get storageCatMcpInbox => 'MCP Inbox';

  @override
  String get storageCatMcpInboxDesc => 'MCP file transfer receive directory';

  @override
  String get storageCatMcpInboxHint => 'Will delete files in MCP inbox';

  @override
  String get storageCatLegacyWorkspace => 'Legacy Data';

  @override
  String get storageCatLegacyWorkspaceDesc =>
      'Old workspace directories possibly left after upgrade';

  @override
  String get storageCatLegacyWorkspaceHint =>
      'Confirm it is no longer needed before cleanup';

  @override
  String get storageCatOtherUserData => 'Other Data';

  @override
  String get storageCatOtherUserDataDesc =>
      'Data not matched to any category rule';

  @override
  String get storageStrategySafeQuick => 'Safe Quick Cleanup';

  @override
  String get storageStrategySafeQuickDesc =>
      'Prioritize cleaning low-risk cache and temporary artifacts';

  @override
  String get storageStrategyBalanceDeep => 'Balanced Deep Cleanup';

  @override
  String get storageStrategyBalanceDeepDesc =>
      'Free more space while keeping core user data and files';

  @override
  String get storageStrategyFree1gb => 'Target Free 1GB';

  @override
  String get storageStrategyFree1gbDesc =>
      'Clean in high-value order, aiming for 1GB release target';

  @override
  String get storageHintConversation =>
      'If history is not released, re-enter the page and run \"Reanalyze\"';

  @override
  String get storageHintTerminal =>
      'After terminal runtime is cleaned, you can re-initialize it from the Terminal Environment page';

  @override
  String get storageHintGeneral =>
      'If cleanup fails, try again later or restart the app';

  @override
  String get storageHintNotCleanable =>
      'This category is currently not cleanable';

  @override
  String get storageHintSkipped => 'This category was skipped (optional)';

  @override
  String storageCleanPartialFailed(Object hint) {
    return 'Some cleanup failed: $hint';
  }

  @override
  String get storageCleanPartialFailedGeneric =>
      'Some files failed to clean up, please try again later';

  @override
  String storageTrendVsLast(Object cleanable, Object total) {
    return 'Vs last analysis: total $total, cleanable $cleanable';
  }

  @override
  String storageLastAnalyzed(Object time) {
    return 'Last analyzed: $time';
  }

  @override
  String get aboutDescription =>
      'Omnibot is an AI assistant app centered on\nintelligent conversation, using semantic understanding\nand continuous learning to help with information\nprocessing, decision support, and daily management.';

  @override
  String get aboutBetaProgramTitle => 'Join beta testing';

  @override
  String get aboutBetaProgramDescription =>
      'Get faster four-part beta updates.';

  @override
  String get aboutBetaProgramToggleFailed =>
      'Failed to update beta testing preference';

  @override
  String get aboutPreferencesSectionTitle => 'Update & Testing';

  @override
  String get aboutApkSourceTitle => 'APK Download Source';

  @override
  String get aboutApkSourceDescription =>
      'Download app updates and the local service WebUI from this source.';

  @override
  String get aboutApkSourceDisclaimer =>
      'By using this app, you agree to our Privacy Policy and consent to the collection of anonymous usage information through the open-source website backend to help improve the software. You are solely responsible for any loss or consequence arising from your use of the app.';

  @override
  String get aboutApkSourceOptionCnb => 'Omnibot website';

  @override
  String get aboutApkSourceOptionCnbDescription =>
      'Served by the Omnibot website';

  @override
  String get aboutApkSourceOptionGithub => 'GitHub';

  @override
  String get aboutApkSourceOptionGithubDescription => 'Official release source';

  @override
  String get aboutApkSourceSwitchFailed =>
      'Failed to switch APK download source';

  @override
  String get aboutUpdateHintDefault =>
      'Check for updates to get the latest version';

  @override
  String get workspaceMemoryLoadFailed =>
      'Failed to load workspace memory config';

  @override
  String get agentSoulSaved => 'Agent soul setting saved';

  @override
  String get agentSoulSaveFailed => 'Failed to save Agent soul setting';

  @override
  String get chatPromptSaved => 'Chat-only system prompt saved';

  @override
  String get chatPromptSaveFailed => 'Failed to save chat-only system prompt';

  @override
  String get workspaceMemorySaved => 'MEMORY.md saved';

  @override
  String get workspaceMemorySaveFailed => 'Failed to save MEMORY.md';

  @override
  String get workspaceEmbeddingToggleFailed =>
      'Failed to update memory embedding toggle';

  @override
  String get workspaceRollupToggleFailed =>
      'Failed to update nightly rollup toggle';

  @override
  String get workspaceRollupDone => 'Rollup completed';

  @override
  String get workspaceRollupFailed => 'Rollup failed';

  @override
  String get workspaceNone => 'None';

  @override
  String get workspaceMemoryTitle => 'Workspace Memory';

  @override
  String get workspaceMemoryCapability => 'Memory Capability';

  @override
  String get workspaceEmbeddingReady =>
      'Configured, vector retrieval available';

  @override
  String get workspaceEmbeddingNotReady =>
      'Not configured, will fall back to lexical retrieval';

  @override
  String get workspaceGoToConfig =>
      'Go to scene model config to set up embedding model';

  @override
  String get workspaceNightlyRollup => 'Nightly Memory Rollup (22:00)';

  @override
  String workspaceLastRun(Object time) {
    return 'Last run: $time';
  }

  @override
  String workspaceNextRun(Object time) {
    return 'Next run: $time';
  }

  @override
  String get workspaceRollupNow => 'Rollup now';

  @override
  String get workspaceSettingsAndMemory => 'Agent Settings and Memory';

  @override
  String get agentSoulSetting => 'Agent Soul';

  @override
  String get chatPromptSetting => 'Chat-only system prompt';

  @override
  String get workspaceMemoryMd => 'MEMORY.md (Long-term Memory)';

  @override
  String get personalizationTitle => 'Personality & instructions';

  @override
  String get personalizationSubtitle => 'Choose how agents answer you';

  @override
  String get personalizationAppliesNote =>
      'Applies from your next message, in new and existing sessions.';

  @override
  String get personalizationLoadFailed => 'Failed to load personality settings';

  @override
  String get personalizationRetry => 'Retry';

  @override
  String get personalizationSave => 'Save';

  @override
  String get personalizationSaved => 'Personality settings saved';

  @override
  String get personalizationSaveFailed =>
      'Not saved. Your changes are still here; try again.';

  @override
  String get personalizationGlobalSection => 'All agents';

  @override
  String get personalizationPreset => 'Personality preset';

  @override
  String get personalizationPresetBalanced => 'Balanced';

  @override
  String get personalizationPresetConcise => 'Concise';

  @override
  String get personalizationPresetFriendly => 'Friendly';

  @override
  String get personalizationPresetCriticalReviewer => 'Critical reviewer';

  @override
  String get personalizationPresetTeacher => 'Teacher';

  @override
  String get personalizationPersonality => 'Your own description';

  @override
  String get personalizationPersonalityHint =>
      'For example: curious, calm, with dry humor';

  @override
  String get personalizationTone => 'Tone';

  @override
  String get personalizationToneNeutral => 'Neutral';

  @override
  String get personalizationToneWarm => 'Warm';

  @override
  String get personalizationToneDirect => 'Direct';

  @override
  String get personalizationToneFormal => 'Formal';

  @override
  String get personalizationLength => 'Answer length';

  @override
  String get personalizationLengthShort => 'Short';

  @override
  String get personalizationLengthMedium => 'Medium';

  @override
  String get personalizationLengthDetailed => 'Detailed';

  @override
  String get personalizationLanguage => 'Answer language';

  @override
  String get personalizationLanguageHint => 'For example: English';

  @override
  String get personalizationInstructions => 'Custom instructions';

  @override
  String get personalizationInstructionsHint =>
      'What should agents know or always do?';

  @override
  String get personalizationNotSet => 'Not set';

  @override
  String get personalizationUseGlobal => 'Same as all agents';

  @override
  String get personalizationOverridesSection => 'Per agent';

  @override
  String get personalizationOverridesNote =>
      'Empty fields use the settings for all agents.';

  @override
  String get personalizationOverrideActive => 'Has its own settings';

  @override
  String get personalizationOverrideClear => 'Clear own settings';

  @override
  String personalizationOverrideLimit(Object count) {
    return 'At most $count agents can have their own settings.';
  }

  @override
  String get personalizationAgentsLoadFailed =>
      'The agent list could not be loaded.';

  @override
  String get personalizationTooLong => 'Too long. Shorten the text to save.';

  @override
  String get personalizationUnsavedTitle => 'Discard changes?';

  @override
  String get personalizationUnsavedBody => 'Your changes are not saved.';

  @override
  String get personalizationKeepEditing => 'Keep editing';

  @override
  String get personalizationDiscard => 'Discard';

  @override
  String get alpineNodeJs => 'Node.js Runtime';

  @override
  String get alpineNpm => 'Node.js Package Manager';

  @override
  String get alpineGit => 'Git Version Control';

  @override
  String get alpinePython => 'Python Interpreter';

  @override
  String get alpinePip => 'Python Projects & Packages';

  @override
  String get alpinePipInstall => 'Python Package Installer';

  @override
  String get alpineCodex => 'OpenAI Codex CLI for ACP Agents';

  @override
  String get alpineClaudeCode => 'Anthropic Claude Code CLI for ACP Agents';

  @override
  String get alpineOpenCode => 'OpenCode CLI with built-in ACP support';

  @override
  String get alpineKimiCode => 'Kimi Code official CLI and local Web UI';

  @override
  String get alpinePi => 'Pi Agent with MCP tool support';

  @override
  String get alpineSshClient => 'SSH Client';

  @override
  String get alpineSshpass => 'SSH Password Helper';

  @override
  String get alpineOpenSshServer => 'OpenSSH Server';

  @override
  String get alpineDetectFailed => 'Failed to detect terminal environment';

  @override
  String get alpineBootTasksLoadFailed => 'Failed to load services';

  @override
  String get alpineConfigOpenFailed =>
      'Failed to open terminal environment config';

  @override
  String get alpineBootTaskAdded => 'Service added';

  @override
  String get alpineBootTaskUpdated => 'Service updated';

  @override
  String get alpineBootTaskSaveFailed => 'Failed to save the service';

  @override
  String get alpineBootEnabled => 'Enabled auto-start on app launch';

  @override
  String get alpineBootDisabled => 'Disabled auto-start';

  @override
  String get alpineBootTaskUpdateFailed => 'Failed to update the service';

  @override
  String get alpineDeleteBootTask => 'Delete service';

  @override
  String alpineDeleteBootTaskMsg(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get alpineBootTaskDeleted => 'Service deleted';

  @override
  String get alpineBootTaskDeleteFailed => 'Failed to delete the service';

  @override
  String get alpineCommandSent => 'Start command sent';

  @override
  String get alpineStartFailed => 'Failed to start the service';

  @override
  String get alpineDetecting => 'Detecting environment';

  @override
  String alpineStartConfig(Object count) {
    return 'Start configuration ($count items)';
  }

  @override
  String get alpineAllReady => 'All ready';

  @override
  String get alpineDetectingDesc =>
      'Detecting version info of common development tools in the selected terminal system.';

  @override
  String alpineReadyCount(Object ready, Object total) {
    return '$ready/$total items ready in the selected terminal system. Check missing items and auto-configure in ReTerminal.';
  }

  @override
  String get alpineBootTasks => 'Services';

  @override
  String get alpineBootTasksDesc =>
      'Commands that keep running in the terminal. Enabled services start when Omnibot opens.';

  @override
  String get alpineAddTask => 'Add service';

  @override
  String get alpineOpenTerminal => 'Open Terminal';

  @override
  String get alpineNoTasksDesc =>
      'No services yet. Add a command that should keep running, such as `python app.py` or `node server.js`.';

  @override
  String get alpineBootOnAppOpen => 'Starts with the app';

  @override
  String get alpineNotEnabled => 'Not enabled';

  @override
  String get alpineRunning => 'Running';

  @override
  String get alpineStartNow => 'Start';

  @override
  String get alpineEdit => 'Edit';

  @override
  String get alpineVersionDetected => 'Version detected';

  @override
  String get alpineVersionNotFound => 'Not detected';

  @override
  String get alpineTaskNameHint => 'Enter a service name';

  @override
  String get alpineCommandHint => 'Enter start command';

  @override
  String get alpineEditBootTask => 'Edit service';

  @override
  String get alpineAddBootTask => 'Add service';

  @override
  String get alpineTaskName => 'Service name';

  @override
  String get alpineTaskNameExample => 'e.g., Local API service';

  @override
  String get alpineStartCommand => 'Start Command';

  @override
  String get alpineCommandExample => 'e.g., python app.py or pnpm start';

  @override
  String get alpineWorkDir => 'Working Directory';

  @override
  String get alpineBootAutoStart => 'Auto-start when Omnibot opens';

  @override
  String get alpineDevEnv => 'Dev Environment';

  @override
  String get alpineAiAgent => 'AI Agent';

  @override
  String get alpineEnvConfig => 'Environment Config';

  @override
  String alpineWorkDirValue(Object dir) {
    return 'Working directory: $dir';
  }

  @override
  String get workspaceEmbeddingRetrieval => 'Memory Embedding Retrieval';

  @override
  String get chatHistoryStartConversation => 'Start a conversation';

  @override
  String get homeDrawerSearching => 'Searching conversations...';

  @override
  String get homeDrawerNoResults => 'No matching conversations found';

  @override
  String get homeDrawerSearchHint2 =>
      'Try shorter keywords or rephrase your search';

  @override
  String get homeDrawerSearchResults => 'Search results';

  @override
  String get homeDrawerResultCount => 'results';

  @override
  String get homeDrawerScheduled => 'Scheduled';

  @override
  String get agentGroupChatYou => 'You';

  @override
  String get agentGroupChatFormerMember => 'Former member';

  @override
  String get agentGroupChatEmpty =>
      'No messages yet. Write something to start.';

  @override
  String get agentGroupChatInputHint => 'Message the group, @ to mention';

  @override
  String get agentGroupChatSend => 'Send';

  @override
  String agentGroupChatAnswering(String name) {
    return '$name is answering';
  }

  @override
  String agentGroupChatTurns(int used, int max) {
    return '$used of $max turns';
  }

  @override
  String get agentGroupChatStop => 'Stop';

  @override
  String get agentGroupChatResume => 'Resume';

  @override
  String agentGroupChatConsent(String name) {
    return 'The next reply is from $name, a different agent. It would receive messages that may contain personal data. Resume allows this until your next message.';
  }

  @override
  String agentGroupChatApproval(String name) {
    return '$name waits for your approval';
  }

  @override
  String get agentGroupChatOpenConversation => 'Open conversation';

  @override
  String agentGroupChatPassed(String name) {
    return '$name had nothing to add';
  }

  @override
  String get agentGroupChatMessageFailed => 'This message failed.';

  @override
  String get agentGroupChatMute => 'Mute';

  @override
  String get agentGroupChatUnmute => 'Unmute';

  @override
  String get agentGroupChatRename => 'Rename';

  @override
  String get agentGroupChatRemove => 'Remove';

  @override
  String agentGroupChatRemoveConfirm(String name) {
    return 'Remove $name from the group? The member conversation is archived.';
  }

  @override
  String get agentGroupChatDelete => 'Delete group';

  @override
  String get agentGroupChatDeleteConfirm =>
      'The group and its messages are deleted. The member conversations are archived.';

  @override
  String get agentGroupChatNobodyAnswers =>
      'Every agent this message asks is muted. Unmute one or mention another agent.';

  @override
  String get agentGroupChatActionFailed =>
      'That did not work. Please try again.';

  @override
  String get agentGroupsTitle => 'Group chats';

  @override
  String get agentGroupsEmpty => 'No group chats yet.';

  @override
  String get agentGroupsUnavailable =>
      'Group chats are not available in this version of the app.';

  @override
  String get agentGroupsLoadFailed => 'Could not load group chats.';

  @override
  String get agentGroupsRetry => 'Retry';

  @override
  String get agentGroupsStateRunning => 'Running';

  @override
  String get agentGroupsStateApproval => 'Needs approval';

  @override
  String get agentGroupsStatePaused => 'Paused';

  @override
  String get agentGroupNew => 'New group';

  @override
  String get agentGroupEdit => 'Edit group';

  @override
  String get agentGroupTitleLabel => 'Group name';

  @override
  String get agentGroupTitleRequired => 'Enter a group name.';

  @override
  String get agentGroupMembers => 'Members';

  @override
  String get agentGroupMembersHint =>
      'Pick 2 to 6 agents. The same agent can join more than once.';

  @override
  String get agentGroupMemberName => 'Name';

  @override
  String get agentGroupMemberRole => 'Role (optional)';

  @override
  String get agentGroupNameRequired => 'Enter a name.';

  @override
  String get agentGroupNameDuplicate => 'Another member already has this name.';

  @override
  String get agentGroupRemoveMember => 'Remove member';

  @override
  String get agentGroupAddAgent => 'Add an agent';

  @override
  String get agentGroupAgentUnavailable => 'This agent cannot join a group.';

  @override
  String get agentGroupAgentsLoadFailed => 'Could not load the agents.';

  @override
  String get agentGroupTurnPolicy => 'Who replies';

  @override
  String get agentGroupPolicyMention => 'When mentioned';

  @override
  String get agentGroupPolicyMentionHint =>
      'Agents that you @mention reply. Without a mention, every unmuted agent replies.';

  @override
  String get agentGroupPolicyRoundRobin => 'In turn';

  @override
  String get agentGroupPolicyRoundRobinHint =>
      'The agents reply one after another.';

  @override
  String get agentGroupMaxTurns => 'Turn limit';

  @override
  String get agentGroupMaxTurnsHint =>
      'The most replies the agents write before they stop.';

  @override
  String get agentGroupTokenBudget => 'Token limit (optional)';

  @override
  String get agentGroupTokenBudgetNone => 'No limit';

  @override
  String get agentGroupCreate => 'Create group';

  @override
  String get agentGroupSave => 'Save';

  @override
  String get agentGroupSaveFailed => 'Could not save the group chat.';

  @override
  String get homeDrawerScheduledTasks => 'Scheduled tasks';

  @override
  String get scheduleTaskAskBeforePrivileged => 'Ask before privileged actions';

  @override
  String get scheduleTaskCreate => 'New scheduled task';

  @override
  String get scheduleTaskTitleLabel => 'Title';

  @override
  String get scheduleTaskPromptLabel => 'Prompt';

  @override
  String get scheduleTaskPromptRequired => 'Required: what the agent should do';

  @override
  String get homeDrawerPinnedConversations => 'Pinned conversations';

  @override
  String get homeDrawerAgentSection => 'Agent';

  @override
  String get homeDrawerOmniAiSection => 'OmniAi';

  @override
  String get homeDrawerChatOnlySection => 'Pure chat';

  @override
  String get homeDrawerAgentNoProject => 'Other';

  @override
  String get homeDrawerGreeting => 'Hello!';

  @override
  String get homeDrawerWelcome => 'Welcome to Omnibot';

  @override
  String get homeDrawerDawnGreeting => 'Late night';

  @override
  String get homeDrawerDawnSub => 'Still awake?';

  @override
  String get homeDrawerDawnGreeting2 => 'Before dawn';

  @override
  String get homeDrawerDawnSub2 => 'Early bird, take care!';

  @override
  String get homeDrawerDawnGreeting3 => 'Quiet midnight';

  @override
  String get homeDrawerDawnSub3 => 'Remember to get some rest.';

  @override
  String get homeDrawerMorningGreeting => 'Good morning!';

  @override
  String get homeDrawerMorningSub => 'Start your day with energy';

  @override
  String get homeDrawerMorningGreeting2 => 'Morning!';

  @override
  String get homeDrawerMorningSub2 => 'A new day has begun';

  @override
  String get homeDrawerForenoonGreeting => 'Good forenoon!';

  @override
  String get homeDrawerForenoonSub => 'Take a quick shoulder stretch';

  @override
  String get homeDrawerForenoonGreeting2 => 'Great momentum!';

  @override
  String get homeDrawerForenoonSub2 => 'Keep it going';

  @override
  String get homeDrawerLunchGreeting => 'Lunch time!';

  @override
  String get homeDrawerLunchSub => 'Have a proper meal';

  @override
  String get homeDrawerLunchGreeting2 => 'Good noon~';

  @override
  String get homeDrawerLunchSub2 => 'Take a short break after lunch';

  @override
  String get homeDrawerLunchGreeting3 => 'Not sure what to eat?';

  @override
  String get homeDrawerLunchSub3 => 'Let Omnibot recommend for you';

  @override
  String get homeDrawerAfternoonGreeting => 'Time for a tea break';

  @override
  String get homeDrawerAfternoonSub => 'You\'ve got this!';

  @override
  String get homeDrawerAfternoonGreeting2 => 'Look away for a bit';

  @override
  String get homeDrawerAfternoonSub2 => 'Refresh your eyes for a moment';

  @override
  String get homeDrawerEveningGreeting => 'Take it easy on the way home';

  @override
  String get homeDrawerEveningSub => 'Relax tonight';

  @override
  String get homeDrawerEveningGreeting2 => 'Evening breeze';

  @override
  String get homeDrawerEveningSub2 => 'Feels nice, doesn\'t it?';

  @override
  String get homeDrawerEveningGreeting3 => 'Long day today';

  @override
  String get homeDrawerEveningSub3 => 'Treat yourself to a good meal';

  @override
  String get homeDrawerNightGreeting => 'Good evening!';

  @override
  String get homeDrawerNightSub => 'Enjoy your own time';

  @override
  String get homeDrawerNightGreeting2 => 'Night is settling in';

  @override
  String get homeDrawerNightSub2 => 'Get ready to rest earlier';

  @override
  String get homeDrawerNightGreeting3 => 'Time to rest';

  @override
  String get homeDrawerNightSub3 => 'Let Omnibot set an alarm for you';

  @override
  String get homeDrawerLateNightGreeting =>
      'Put the phone down and sleep earlier';

  @override
  String get homeDrawerLateNightSub => 'Recharge for tomorrow';

  @override
  String get homeDrawerLateNightGreeting2 => 'It is late';

  @override
  String get homeDrawerLateNightSub2 => 'Say good night to today';

  @override
  String get dialogCancel => 'Cancel';

  @override
  String get dialogConfirm => 'Confirm';

  @override
  String get dialogOk => 'OK';

  @override
  String get dialogLoading => 'Loading';

  @override
  String get dialogPleaseWait => 'Please wait...';

  @override
  String get webviewDownloading => 'Downloading, please wait...';

  @override
  String get webviewDownloadStarted => 'Download started...';

  @override
  String get webviewImageSaved => 'Image saved to gallery';

  @override
  String get webviewFileSavedDownloads => 'File saved to Downloads';

  @override
  String webviewFileSaved(Object fileName) {
    return 'File downloaded: $fileName';
  }

  @override
  String get webviewDownloadFailed => 'Download failed';

  @override
  String get webviewBrowse => 'Web Browser';

  @override
  String get webviewRefresh => 'Refresh';

  @override
  String get webviewLoadFailed => 'Page load failed';

  @override
  String get webviewUnknownError => 'Unknown error';

  @override
  String get webviewReload => 'Reload';

  @override
  String get openclawBaseUrlEmpty =>
      'OpenClaw Base URL is empty, please configure first';

  @override
  String get openclawConnected =>
      'OpenClaw connected successfully, Gateway protocol OK';

  @override
  String get openclawConnectedNoChallenge =>
      'OpenClaw connected but no challenge received, check Gateway version';

  @override
  String get openclawTimeout =>
      'OpenClaw connection timeout, check service address and network';

  @override
  String openclawFailed(Object error) {
    return 'OpenClaw connection failed: $error';
  }

  @override
  String get chatHistoryExpandAll => 'Expand all dates';

  @override
  String get chatHistoryCollapseAll => 'Collapse all dates';

  @override
  String chatHistoryMessageCount(Object count) {
    return '$count messages';
  }

  @override
  String get chatHistoryUntitled => 'Untitled conversation';

  @override
  String authContinueTaskRequires(Object permissions) {
    return 'Continue task only requires: $permissions';
  }

  @override
  String get authSetPermissions => 'Set Permissions';

  @override
  String get authPermissionsSafe =>
      'Don\'t worry, you can revoke these permissions anytime';

  @override
  String get authCheckingPermissions => 'Checking permissions...';

  @override
  String get authContinueTask => 'Continue Task';

  @override
  String get permissionAccessibility => 'Accessibility permission';

  @override
  String get permissionAccessibilityAndroidGui =>
      'Android GUI Accessibility permission';

  @override
  String get backupTitle => 'Export & Import';

  @override
  String get backupSubtitle =>
      'Back up or restore providers, tools and settings';

  @override
  String get backupExportSection => 'Export';

  @override
  String get backupImportSection => 'Import';

  @override
  String get backupEverything => 'Everything';

  @override
  String get backupCategoryProviders => 'Model providers';

  @override
  String get backupCategoryMcp => 'MCP servers';

  @override
  String get backupCategoryModels => 'Model settings';

  @override
  String get backupCategorySettings => 'App settings';

  @override
  String get backupCategoryVariables => 'Environment variables';

  @override
  String get backupIncludeSecrets => 'Include secrets';

  @override
  String get backupSecretsHint =>
      'Without secrets, API keys, tokens and variable values are left out. With secrets, the file is encrypted with your password. A lost password cannot be recovered.';

  @override
  String get backupPassword => 'Password';

  @override
  String get backupPasswordRepeat => 'Repeat password';

  @override
  String get backupPasswordTitle => 'This backup is encrypted';

  @override
  String get backupPasswordTooShort =>
      'The password needs at least 8 characters';

  @override
  String get backupPasswordMismatch => 'The passwords do not match';

  @override
  String get backupExportAction => 'Export to file';

  @override
  String get backupExported => 'Backup saved';

  @override
  String get backupChooseFile => 'Choose backup file';

  @override
  String get backupImportHint =>
      'You see what changes before anything is imported.';

  @override
  String get backupPreviewTitle => 'Import this backup?';

  @override
  String get backupNoOverwrites => 'No existing entries are overwritten.';

  @override
  String get backupOverwrites => 'These entries are overwritten:';

  @override
  String get backupWarnings => 'Please note:';

  @override
  String get backupMcpWarning =>
      'MCP servers change. Running agents are disconnected.';

  @override
  String get backupImportAction => 'Import';

  @override
  String get backupContinue => 'Continue';

  @override
  String get backupCancel => 'Cancel';

  @override
  String get backupOk => 'OK';

  @override
  String get backupImported => 'Backup imported';

  @override
  String get backupImportFailed => 'Import failed';

  @override
  String get backupRestartHint =>
      'Restart the app so that every change takes effect.';

  @override
  String get backupWarningInvalid => 'invalid entry, skipped';

  @override
  String get backupWarningAccount => 'account provider, sign in again instead';

  @override
  String get backupWarningProviderMissing => 'its model provider is missing';

  @override
  String get backupWarningCredential => 'enter the key again';

  @override
  String get backupWarningVariable => 'enter the value again';

  @override
  String get backupWarningBuiltin => 'uses the built-in service instead';

  @override
  String get backupErrorNotABackup => 'This file is not an OmniBot backup';

  @override
  String get backupErrorVersion => 'This backup needs a newer app version';

  @override
  String get backupErrorCorrupt => 'The backup file is damaged';

  @override
  String get backupErrorWrongPassword =>
      'Wrong password, or the file was changed';

  @override
  String get backupErrorWrite =>
      'The import failed. Your old settings were restored.';

  @override
  String get backupErrorRestore =>
      'The import failed and your old settings could not be restored completely. Check your settings.';

  @override
  String get backupErrorGeneric => 'The backup operation failed';

  @override
  String chatQueueCount(Object count) {
    return '$count queued';
  }

  @override
  String get chatQueuePaused => 'Queue paused';

  @override
  String get chatQueueSendNow => 'Send now';

  @override
  String get chatQueueEdit => 'Edit queued message';

  @override
  String get chatQueueRemove => 'Remove from queue';

  @override
  String get chatQueueAttachment => 'Attachment';

  @override
  String get chatQueueAdded => 'Follow-up queued.';

  @override
  String get chatQueueAlreadySent => 'This message was already sent.';

  @override
  String get chatQueueSentToTask =>
      'Sent. The agent reads it at its next step.';

  @override
  String get chatQueueUnavailable =>
      'The message could not be queued. Wait for the current response to finish.';

  @override
  String get chatQueueNext => 'Queue next';

  @override
  String get chatQueueSteer => 'Steer';

  @override
  String get chatQueueHint => 'Add a follow-up…';

  @override
  String get chatStopAndSend => 'Stop and send now';

  @override
  String get chatQueueNextDescription =>
      'Sends your message after the current reply ends';

  @override
  String get chatQueueSteerDescription =>
      'Adds your message to the running task, or queues it if the agent cannot take it';

  @override
  String get chatStopAndSendDescription =>
      'Stops the current task, then sends your message';

  @override
  String get chatBusySendSetDefault => 'Set as default';

  @override
  String get settingsDefaultAgentTitle => 'Default agent';

  @override
  String get settingsDefaultAgentSubtitle =>
      'New chats and the home screen start with it';

  @override
  String get settingsDefaultAgentBuiltIn => 'Omnibot';

  @override
  String get settingsDefaultAgentPureChat => 'Pure chat';

  @override
  String get settingsBusySendTitle => 'While the agent is working';

  @override
  String get settingsBusySendFollowDefault => 'Use default';

  @override
  String get chatSteerQueuedInstead =>
      'This task can\'t take additions right now. Message queued.';

  @override
  String get chatStopFailedQueued =>
      'The current task could not be stopped. Message queued.';

  @override
  String get chatSteeringWaiting => 'Waiting to be added';

  @override
  String get chatSteeringUnconfirmed => 'Follow-up awaiting confirmation';

  @override
  String get chatSteeringReviewed => 'Reviewed';

  @override
  String get chatSteeringCheck =>
      'Check the conversation before sending it again.';

  @override
  String get vscreenTitle => 'Virtual screen';

  @override
  String get vscreenSubtitle => 'Let agents use apps on a private screen';

  @override
  String get vscreenSwitchDesc =>
      'Agents use apps on a private screen while you keep yours.';

  @override
  String get vscreenUnavailable =>
      'The virtual screen needs Shizuku or root access.';

  @override
  String get vscreenOpenPermissions => 'Open permissions';

  @override
  String get vscreenLoadFailed => 'The virtual screen could not be loaded.';

  @override
  String get vscreenRetry => 'Try again';

  @override
  String get vscreenActionFailed => 'That did not work. Try again.';

  @override
  String get vscreenNoApp => 'No app open';

  @override
  String vscreenOwner(String name) {
    return 'Used by $name';
  }

  @override
  String vscreenLastAction(String action) {
    return 'Last action: $action';
  }

  @override
  String get vscreenYouControl => 'You are in control. The agent waits.';

  @override
  String get vscreenTakeControl => 'Take control';

  @override
  String get vscreenHandBack => 'Hand back';

  @override
  String get vscreenStop => 'Stop';

  @override
  String vscreenPictureLabel(String app) {
    return 'Live picture of the virtual screen: $app';
  }

  @override
  String get vscreenNoPicture => 'No picture';

  @override
  String get vscreenBlockedTitle => 'This app is blocked';

  @override
  String get vscreenBlockedDesc =>
      'Its picture is not shown, and agents cannot use it.';

  @override
  String get vscreenTextHint => 'Text to type';

  @override
  String get vscreenSendText => 'Send text';

  @override
  String get vscreenKeyBack => 'Back';

  @override
  String get vscreenKeyRecents => 'Recents';

  @override
  String get vscreenKeyDelete => 'Delete';

  @override
  String get vscreenKeyEnter => 'Enter';

  @override
  String get vscreenBlockedApps => 'Blocked apps';

  @override
  String get vscreenBlockedAppsDesc => 'Agents cannot open or see these apps.';

  @override
  String get vscreenBlockApp => 'Block an app';

  @override
  String get vscreenSearchApps => 'Search apps';

  @override
  String get vscreenNoApps => 'No apps found';

  @override
  String get vscreenAppsLoadFailed => 'The apps could not be loaded.';

  @override
  String get vscreenAlwaysBlocked => 'Always blocked';

  @override
  String vscreenUnblockApp(String name) {
    return 'Unblock $name';
  }

  @override
  String vscreenUnblockTitle(String name) {
    return 'Unblock $name?';
  }

  @override
  String get vscreenUnblockDesc =>
      'Agents can then open this app and see its content.';

  @override
  String get vscreenUnblock => 'Unblock';

  @override
  String get agentFeedbackTitle => 'Feedback';

  @override
  String get agentFeedbackDescription =>
      'Notes from your ratings. Notes that are on and have text are sent to your agents with the prompt.';

  @override
  String get agentFeedbackEmpty =>
      'Rate an answer in a chat to add a note here.';

  @override
  String get chatReplyMore => 'More actions';

  @override
  String get chatReplyCopy => 'Copy';

  @override
  String get chatReplyRegenerate => 'Regenerate';

  @override
  String get chatReplyShorter => 'Shorter';

  @override
  String get chatReplyEasier => 'Easier to understand';

  @override
  String get chatReplyChangeStyle => 'Change style';

  @override
  String get chatReplyDetailed => 'More detailed';

  @override
  String get chatReplyBullets => 'Bullet points';

  @override
  String get chatReplySteps => 'Step by step';

  @override
  String get chatReplyFriendly => 'Friendly';

  @override
  String get chatReplyFormal => 'Formal';

  @override
  String get chatReplyBranch => 'Branch from here';

  @override
  String get chatMessageDelete => 'Delete';

  @override
  String get chatDeleteTurnTitle => 'Delete message and reply?';

  @override
  String get chatDeleteReplyTitle => 'Delete reply?';

  @override
  String get chatDeleteTurnBody =>
      'This deletes your message and its reply. It cannot be undone. The Agent starts a new session from the remaining messages.';

  @override
  String get chatDeleteReplyBody =>
      'This deletes only the reply. Your message stays. It cannot be undone. The Agent starts a new session from the remaining messages.';

  @override
  String chatDeleteFailed(Object reason) {
    return 'Could not delete: $reason';
  }

  @override
  String get chatDeleteHistoryUnavailable =>
      'older messages could not be loaded';

  @override
  String get chatBranchOpened => 'Branch opened';

  @override
  String chatBranchFailed(Object reason) {
    return 'Could not create the branch: $reason';
  }

  @override
  String chatStylePromptLast(Object style) {
    return 'Rewrite your last reply: $style. Do not run any tools or repeat the work. Answer in the same language as the original reply.';
  }

  @override
  String chatStylePromptEarlier(Object style) {
    return 'Rewrite your earlier reply that begins with the quote below: $style. Do not run any tools or repeat the work. Answer in the same language as the original reply.';
  }

  @override
  String get chatStyleShorter => 'shorter, only the key points';

  @override
  String get chatStyleEasier =>
      'easier to understand, with simple words and no jargon';

  @override
  String get chatStyleDetailed =>
      'more detailed, with explanations and examples';

  @override
  String get chatStyleBullets => 'as a list of bullet points';

  @override
  String get chatStyleSteps => 'as step-by-step instructions';

  @override
  String get chatStyleFriendly => 'in a friendly, casual tone';

  @override
  String get chatStyleFormal => 'in a formal, professional tone';

  @override
  String get agentFeedbackGood => 'Good answer';

  @override
  String get agentFeedbackBad => 'Bad answer';

  @override
  String get agentFeedbackNoteHint => 'What should agents remember? (optional)';

  @override
  String get agentFeedbackNoNote => 'No note, so not sent to agents';

  @override
  String get agentFeedbackOnlyThisAgent => 'Only for this agent';

  @override
  String get agentFeedbackSave => 'Save';

  @override
  String get agentFeedbackDelete => 'Delete';

  @override
  String get agentFeedbackSaveFailed => 'Could not save the feedback';

  @override
  String get agentFeedbackLoadFailed => 'Could not load the feedback';

  @override
  String get advancedTitle => 'Advanced';

  @override
  String get advancedWarning =>
      'These values change how agents run on this device. Poor values can make them slow or unreliable. Reset a value if something stops working.';

  @override
  String get advancedSearchHint => 'Search settings';

  @override
  String get advancedNoMatch => 'No matching settings';

  @override
  String get advancedLoadFailed => 'Could not load. Tap to retry.';

  @override
  String advancedDefault(String value) {
    return 'Default $value';
  }

  @override
  String advancedRange(String min, String max) {
    return 'Range $min–$max';
  }

  @override
  String get advancedAppliesLive => 'Applies immediately';

  @override
  String get advancedAppliesNextTurn => 'Applies from the next message';

  @override
  String get advancedAppliesAgentRestart => 'Applies after the agent restarts';

  @override
  String advancedAdjusted(String value, String min, String max) {
    return 'Set to $value. Allowed: $min–$max.';
  }

  @override
  String get advancedOn => 'On';

  @override
  String get advancedOff => 'Off';

  @override
  String get advancedSave => 'Save';

  @override
  String get advancedReset => 'Reset to default';

  @override
  String get advancedResetAll => 'Reset all';

  @override
  String get advancedResetAllConfirm =>
      'Set every value on this page back to its default?';

  @override
  String get agentQuestionAnswer => 'Answer';

  @override
  String get agentQuestionAnswered => 'Answered';

  @override
  String get agentQuestionDismiss => 'Dismiss';

  @override
  String get agentQuestionNext => 'Next';

  @override
  String get agentQuestionRecommended => 'Recommended';

  @override
  String get agentQuestionSelectMany => 'Select all that apply';

  @override
  String get agentQuestionSendFailed => 'Reply was not sent. Try again.';

  @override
  String get agentQuestionSubmit => 'Submit';

  @override
  String get agentQuestionTypeAnswer => 'Type your own answer';

  @override
  String get diagnosticsCopy => 'Copy diagnostics';

  @override
  String get diagnosticsCopied => 'Diagnostics copied';

  @override
  String get diagnosticsOverlay => 'Performance overlay';

  @override
  String get diagnosticsOverlayHint =>
      'Shows frame timing graphs until the app restarts.';

  @override
  String get serviceStateStopped => 'Stopped';

  @override
  String get serviceStateUnhealthy => 'Unhealthy';

  @override
  String get serviceStateRestarting => 'Restarting';

  @override
  String get serviceStateGaveUp => 'Gave up';

  @override
  String serviceRestartCount(int count) {
    return 'Restarts: $count';
  }

  @override
  String get serviceStop => 'Stop';

  @override
  String get serviceRestart => 'Restart';

  @override
  String get serviceStopFailed => 'Failed to stop the service';

  @override
  String get serviceRestartFailed => 'Failed to restart the service';

  @override
  String get serviceGaveUpDesc =>
      'The watchdog stopped after too many restarts.';

  @override
  String serviceExitCode(int code) {
    return 'Exit code $code.';
  }

  @override
  String get serviceStartAfterReboot => 'Start after reboot';

  @override
  String get serviceStartAfterRebootDesc =>
      'Covers enabled services with the watchdog on.';

  @override
  String get serviceStartAfterRebootFailed =>
      'Failed to change the reboot setting';

  @override
  String get serviceWatchdog => 'Watchdog';

  @override
  String get serviceWatchdogDesc =>
      'Restarts the service when it crashes or fails its health check. A service that ends normally stays stopped.';

  @override
  String get serviceRestartDelay => 'Restart delay (seconds)';

  @override
  String get serviceRestartDelayHelp =>
      'Wait before the first restart. Later waits get longer.';

  @override
  String get serviceMaxRestarts => 'Max restarts';

  @override
  String get serviceWindowMinutes => 'Within (minutes)';

  @override
  String get serviceMaxRestartsHelp =>
      'After more restarts than this in that time, the watchdog gives up.';

  @override
  String get serviceHealthCheck => 'Health check';

  @override
  String get serviceHealthNone => 'None';

  @override
  String get serviceHealthTcp => 'Port';

  @override
  String get serviceHealthHttp => 'URL';

  @override
  String get serviceHealthCommand => 'Command';

  @override
  String get serviceHealthTcpHelp =>
      'Healthy when this port on the device accepts a connection.';

  @override
  String get serviceHealthHttpHelp =>
      'Healthy when the URL answers without an error.';

  @override
  String get serviceHealthCheckCommand => 'Check command';

  @override
  String get serviceHealthCommandHelp =>
      'Healthy when the command ends with exit code 0.';

  @override
  String get serviceHealthInterval => 'Check every (seconds)';

  @override
  String get serviceHealthFailures => 'Failures before restart';

  @override
  String get serviceHealthFailuresHelp =>
      'Failed checks in a row that trigger a restart.';

  @override
  String serviceRangeError(int min, int max) {
    return 'Enter a number from $min to $max';
  }

  @override
  String get serviceUrlError => 'Enter a valid http or https URL';

  @override
  String get serviceHealthCommandError => 'Enter a check command';

  @override
  String get serviceRestartNowTitle => 'Restart now?';

  @override
  String serviceRestartNowDesc(String name) {
    return '\"$name\" uses the new command or folder after a restart.';
  }

  @override
  String get serviceRestartLater => 'Later';

  @override
  String get speechTitle => 'Speech';

  @override
  String get speechSubtitle => 'Dictation and reading replies aloud';

  @override
  String get speechDictation => 'Dictation';

  @override
  String get speechDictationHint => 'Tap to dictate or hold to talk';

  @override
  String speechDictationPrivacy(String name) {
    return 'Your recording is sent to $name when you finish dictating.';
  }

  @override
  String get speechProvider => 'Provider';

  @override
  String get speechModel => 'Model';

  @override
  String get speechLanguage => 'Language';

  @override
  String get speechLanguageAuto => 'Automatic';

  @override
  String get speechLanguageChinese => 'Chinese';

  @override
  String get speechLanguageJapanese => 'Japanese';

  @override
  String get speechReadAloud => 'Read aloud';

  @override
  String get speechSceneModel => 'Scene model';

  @override
  String get speechCustomCurl => 'Custom cURL';

  @override
  String get speechVoice => 'Voice';

  @override
  String get speechVoiceOther => 'Other voice name';

  @override
  String get speechSpeed => 'Speed';

  @override
  String get speechSpeedReset => 'Reset speed';

  @override
  String get speechStyle => 'Speaking style';

  @override
  String get speechStyleHint => 'For example: calm and friendly';

  @override
  String get speechSaveText => 'Save';

  @override
  String get speechAutoPlay => 'Read replies aloud automatically';

  @override
  String get speechAutoPlayUnavailable => 'Set up read aloud first';

  @override
  String speechReadAloudPrivacy(String name) {
    return 'Text is sent to $name when you play a reply or turn on automatic reading.';
  }

  @override
  String get speechPlaybackReady =>
      'You can play replies or have them read automatically.';

  @override
  String get speechPlaybackUnbound =>
      'Choose a provider here or a scene model to play replies.';

  @override
  String get speechSceneLink => 'Choose the scene model';

  @override
  String get speechApiKey => 'Set up a model provider API key';

  @override
  String get speechApiKeyDesc => 'Speech uses the keys of your model providers';

  @override
  String get speechProviderDeleted =>
      'The saved provider no longer exists. Choose another one.';

  @override
  String speechProviderNotReady(String name) {
    return '$name needs an API key.';
  }

  @override
  String get speechNotSet => 'Not set';

  @override
  String get speechSaved => 'Speech settings saved';

  @override
  String speechSaveFailed(String error) {
    return 'Speech settings could not be saved: $error';
  }

  @override
  String get speechLoadFailed => 'Speech settings could not be loaded.';

  @override
  String get speechRetry => 'Try again';

  @override
  String get speechModelSearch => 'Search or enter a model ID';

  @override
  String speechModelUseId(String id) {
    return 'Use \"$id\"';
  }

  @override
  String get speechModelFetch => 'Fetch models';

  @override
  String get speechModelNone => 'No models saved for this provider';

  @override
  String get speechModelNoMatch => 'No models found';

  @override
  String get speechModelLikely => 'Speech model';

  @override
  String get speechTestReadAloud => 'Test read aloud';

  @override
  String get speechTestDictation => 'Test dictation';

  @override
  String get speechTestStop => 'Stop';

  @override
  String get speechTestSample => 'This is how your replies will sound.';

  @override
  String speechTestListening(int seconds) {
    return 'Listening… $seconds s';
  }

  @override
  String get speechTestTranscribing => 'Transcribing…';

  @override
  String get speechTestNothingHeard => 'Nothing heard';

  @override
  String get speechTestPermission => 'Allow the microphone to test dictation.';

  @override
  String get speechTestFailed => 'The test failed. Try again.';

  @override
  String get chatAttachPhotoLibrary => 'Photo library';

  @override
  String get chatAttachTakePhoto => 'Take photo';

  @override
  String get chatAttachFilesAndApps => 'Files and apps';

  @override
  String get chatAttachFolder => 'Folder';

  @override
  String get chatAttachCopying => 'Copying attachment';

  @override
  String chatAttachCopyProgress(int files, String megabytes) {
    return 'Files: $files, $megabytes MB';
  }

  @override
  String get chatAttachFailed => 'Could not add the attachment. Try again.';

  @override
  String chatAttachUnreadable(String name) {
    return 'Could not read $name. Check the connection of the app it comes from.';
  }

  @override
  String get chatAttachNoPicker => 'This phone has no file picker.';

  @override
  String get chatPhotoPermissionDenied =>
      'Allow the camera in the app settings to take a photo.';

  @override
  String get chatPhotoNoCamera => 'No camera app found.';

  @override
  String chatFolderFileCount(int count) {
    return 'Files: $count';
  }

  @override
  String chatFolderSkipped(int count) {
    return 'Files or folders that could not be read: $count';
  }

  @override
  String get chatFolderLimitFiles =>
      'The folder has more than 500 files. Nothing was attached.';

  @override
  String get chatFolderLimitSize =>
      'The folder is larger than 200 MB. Nothing was attached.';

  @override
  String get chatFolderLimitDepth =>
      'The folder has more than 12 levels. Nothing was attached.';

  @override
  String get chatFolderLocalOnly =>
      'This agent cannot read folders on the phone. Remove the folder or attach single files.';
}
