package cn.com.omnimind.bot.ui.channel

import android.content.Context
import cn.com.omnimind.bot.App
import io.flutter.embedding.engine.FlutterEngine

/**
 * 用来管理flutter通道
 */
class ChannelManager {

    private var specialPermissionChannel: SpecialPermissionChannel = SpecialPermissionChannel()
    private var assistsCoreChannel: AssistsCoreChannel = AssistsCoreChannel()
    private var httpChannel: HttpChannel = HttpChannel()
    private var cacheChannel: CacheChannel = CacheChannel()
    private var deviceInfoChannel: DeviceInfoChannel = DeviceInfoChannel()
    private var appStateChannel: AppStateChannel = AppStateChannel()
    private var fileSaveChannel: FileSaveChannel = FileSaveChannel()
    private val attachmentSourceChannel = AttachmentSourceChannel()
    private var pdfPreviewChannel: PdfPreviewChannel = PdfPreviewChannel()
    private var hideFromRecentsChannel: HideFromRecentsChannel = HideFromRecentsChannel()
    private var appUpdateChannel: AppUpdateChannel = AppUpdateChannel()
    private var screenDialogChannel: ScreenDialogChannel = ScreenDialogChannel()

    private var uiRouterChannel: UIRouterChannel = UIRouterChannel()

    private var mcpServerChannel: McpServerChannel = McpServerChannel()
    private var remoteMcpConfigChannel: RemoteMcpConfigChannel = RemoteMcpConfigChannel()
    private var virtualScreenChannel: VirtualScreenChannel = VirtualScreenChannel()
    private var overlayChannel: OverlayChannel = OverlayChannel()
    private var browserSessionChannel: BrowserSessionChannel = BrowserSessionChannel()
    private var storageUsageChannel: StorageUsageChannel = StorageUsageChannel()
    private var runtimeTunablesChannel: RuntimeTunablesChannel = RuntimeTunablesChannel()
    private var backupChannel: BackupChannel = BackupChannel()
    private var agentRuntimeChannel: AgentRuntimeChannel = AgentRuntimeChannel()
    private var agentGroupChannel: AgentGroupChannel = AgentGroupChannel()
    private var pluginPlatformChannel: PluginPlatformChannel = PluginPlatformChannel()
    private var omniLinkPluginChannel: OmniLinkPluginChannel = OmniLinkPluginChannel()
    private var accountChannel: AccountChannel = AccountChannel()
    private var voicePlaybackChannel: VoicePlaybackChannel = VoicePlaybackChannel()
    fun getUIRouterChannel(): UIRouterChannel {
        return uiRouterChannel
    }
    fun getAssistsCoreChannel(): AssistsCoreChannel {
        return assistsCoreChannel
    }

    fun configureFlutterEngine(flutterEngine: FlutterEngine
    ) {
        specialPermissionChannel.setChannel(flutterEngine)
        assistsCoreChannel.setChannel( flutterEngine)
        httpChannel.setChannel(flutterEngine)
        cacheChannel.setChannel(flutterEngine);
        deviceInfoChannel.setChannel(flutterEngine)
        appStateChannel.setChannel(flutterEngine)
        fileSaveChannel.setChannel(flutterEngine)
        attachmentSourceChannel.setChannel(flutterEngine)
        pdfPreviewChannel.setChannel(flutterEngine)
        hideFromRecentsChannel.setChannel(flutterEngine)
        appUpdateChannel.setChannel(flutterEngine)
        screenDialogChannel.setChannel(flutterEngine)
        uiRouterChannel.setChannel(flutterEngine)
        mcpServerChannel.setChannel(flutterEngine)
        remoteMcpConfigChannel.setChannel(flutterEngine)
        virtualScreenChannel.setChannel(flutterEngine)
        overlayChannel.setChannel(flutterEngine)
        browserSessionChannel.setChannel(flutterEngine)
        storageUsageChannel.setChannel(flutterEngine)
        runtimeTunablesChannel.setChannel(flutterEngine)
        backupChannel.setChannel(flutterEngine)
        agentRuntimeChannel.setChannel(flutterEngine)
        agentGroupChannel.setChannel(flutterEngine)
        pluginPlatformChannel.setChannel(flutterEngine)
        omniLinkPluginChannel.setChannel(flutterEngine)
        accountChannel.setChannel(flutterEngine)
        // Flutter may configure the engine before Activity.onCreate reaches
        // ChannelManager.onCreate.  Ensure the voice manager exists in either
        // lifecycle order so the event channel is never silently unbound.
        voicePlaybackChannel.onCreate(App.instance)
        voicePlaybackChannel.setChannel(flutterEngine)
    }

    fun onCreate(context: Context) {
        specialPermissionChannel.onCreate(context)
        assistsCoreChannel.onCreate(context)
        deviceInfoChannel.onCreate(context)
        appStateChannel.onCreate(context)
        fileSaveChannel.onCreate(context)
        attachmentSourceChannel.onCreate(context)
        pdfPreviewChannel.onCreate(context)
        hideFromRecentsChannel.onCreate(context)
        appUpdateChannel.onCreate(context)
        mcpServerChannel.onCreate(context)
        remoteMcpConfigChannel.onCreate(context)
        overlayChannel.onCreate(context)
        storageUsageChannel.onCreate(context)
        backupChannel.onCreate(context)
        agentRuntimeChannel.onCreate(context)
        agentGroupChannel.onCreate(context)
        pluginPlatformChannel.onCreate(context)
        omniLinkPluginChannel.onCreate(context)
        voicePlaybackChannel.onCreate(context)
    }

    fun clearChannel() {
        specialPermissionChannel.clear()
        assistsCoreChannel.clear()
        deviceInfoChannel.clear()
        appStateChannel.clear()
        fileSaveChannel.clear()
        attachmentSourceChannel.clear()
        pdfPreviewChannel.clear()
        hideFromRecentsChannel.clear()
        appUpdateChannel.clear()
        screenDialogChannel.clear()
        uiRouterChannel.clear()
        cacheChannel.clear()
        httpChannel.clear()
        mcpServerChannel.clear()
        remoteMcpConfigChannel.clear()
        virtualScreenChannel.clear()
        overlayChannel.clear()
        browserSessionChannel.clear()
        storageUsageChannel.clear()
        runtimeTunablesChannel.clear()
        backupChannel.clear()
        agentRuntimeChannel.clear()
        agentGroupChannel.clear()
        pluginPlatformChannel.clear()
        omniLinkPluginChannel.clear()
        accountChannel.clear()
        voicePlaybackChannel.clear()
    }


}
