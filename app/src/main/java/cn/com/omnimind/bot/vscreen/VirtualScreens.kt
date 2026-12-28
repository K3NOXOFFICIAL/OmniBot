package cn.com.omnimind.bot.vscreen

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import cn.com.omnimind.baselib.database.DatabaseHelper
import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.baselib.vscreen.VirtualScreenEngines
import cn.com.omnimind.bot.R
import cn.com.omnimind.bot.agent.runtime.AcpLegacyCompatibilityAdapter
import com.tencent.mmkv.MMKV
import java.util.concurrent.ConcurrentHashMap
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

/** Process-wide wiring of the virtual screen. */
object VirtualScreens {
    /** Names the agent session on the app's MCP server. The value is a random key. */
    const val MCP_SESSION_HEADER = "X-OmniBot-Agent-Session"
    private const val TAG = "[VirtualScreen]"

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    @Volatile private var instance: VirtualScreenController? = null
    internal val mcpSessions = VirtualScreenMcpSessions()
    internal val pictures = VirtualScreenPictures()

    /** For the app's own UI and the notification only. Agent paths use [agentAccess]. */
    fun controller(context: Context): VirtualScreenController = instance ?: synchronized(this) {
        instance ?: create(context.applicationContext).also { instance = it }
    }

    fun agentAccess(context: Context): VirtualScreenAgentAccess = controller(context)

    /** Tools for one built-in agent session, or null while they are not offered. */
    internal suspend fun capabilityModule(context: Context, sessionId: String?): VirtualScreenCapabilityModule? {
        if (sessionId == null) return null
        val access = agentAccess(context)
        return if (access.isOffered()) VirtualScreenCapabilityModule(access, VirtualScreenOwner(sessionId, "Omnibot")) else null
    }

    /** Every way an agent session ends must call this. */
    fun onSessionClosed(sessionId: String) {
        mcpSessions.close(sessionId)
        val controller = instance ?: return
        scope.launch { controller.closeOwner(sessionId) }
    }

    /**
     * For the app's own chat channel only. A prompt from web chat, a scheduled task or
     * an agent group is not the user asking for the display again.
     */
    suspend fun onAppChatCall(context: Context, method: String, arguments: Map<String, Any?>) {
        val sessionId = promptedSession(method, arguments) { conversationId ->
            DatabaseHelper.getAgentSessionBindingByConversationId(conversationId)?.threadId
        } ?: return
        controller(context).onUserPrompt(sessionId)
    }

    /** The session a chat call prompts, or null when the call is not a prompt. */
    internal suspend fun promptedSession(
        method: String,
        arguments: Map<String, Any?>,
        boundSession: suspend (Long) -> String?,
    ): String? {
        if (AcpLegacyCompatibilityAdapter.adapt(method, arguments).method != "session/prompt") return null
        return listOf("sessionId", "threadId").firstNotNullOfOrNull { key ->
            arguments[key]?.toString()?.trim()?.takeIf(String::isNotEmpty)
        } ?: (arguments["conversationId"] as? Number)?.let { boundSession(it.toLong()) }
    }

    private fun create(context: Context): VirtualScreenController {
        val controller = VirtualScreenController(
            engine = VirtualScreenEngines.get(context),
            settings = StoredSettings,
            scope = scope,
            locked = VirtualScreenBlockedApps.locked + context.packageName + systemHandlers(context.packageManager),
            log = { OmniLog.i(TAG, it) },
        )
        scope.launch {
            controller.state.map { it.open }.distinctUntilChanged().collect {
                VirtualScreenNotification.update(context, it)
            }
        }
        return controller
    }

    /** The apps this phone uses for settings, installs and permission requests, whatever their vendor calls them. */
    private fun systemHandlers(packages: PackageManager): Set<String> =
        VirtualScreenBlockedApps.systemActions.flatMap { action ->
            val intent = Intent(action)
            if (action == Intent.ACTION_INSTALL_PACKAGE) {
                intent.setDataAndType(Uri.parse("content://packages/app.apk"), "application/vnd.android.package-archive")
            }
            try {
                packages.queryIntentActivities(intent, PackageManager.MATCH_SYSTEM_ONLY).map { it.activityInfo.packageName }
            } catch (error: RuntimeException) {
                OmniLog.w(TAG, "Could not resolve $action: ${error.javaClass.simpleName}")
                emptyList()
            }
        }.toSet()

    private object StoredSettings : VirtualScreenSettings {
        private const val KEY_ENABLED = "virtual_screen_enabled"
        private const val KEY_BLOCKED = "virtual_screen_blocked"
        private const val KEY_STOPPED = "virtual_screen_stopped"
        private val mmkv by lazy { MMKV.defaultMMKV() }

        override var enabled: Boolean
            get() = mmkv.decodeBool(KEY_ENABLED, false)
            set(value) { check(mmkv.encode(KEY_ENABLED, value)) { "Could not save the setting" } }
        override var blocked: Set<String>
            get() = mmkv.decodeStringSet(KEY_BLOCKED, null) ?: VirtualScreenBlockedApps.defaults.keys
            set(value) { check(mmkv.encode(KEY_BLOCKED, value)) { "Could not save the blocked apps" } }
        override var stopped: Set<String>
            get() = mmkv.decodeStringSet(KEY_STOPPED, null).orEmpty()
            set(value) {
                // The display must close even when this fails. The controller keeps its own copy.
                if (!mmkv.encode(KEY_STOPPED, value)) OmniLog.w(TAG, "Could not save the stopped sessions")
            }
    }
}

/**
 * Keys that tie an MCP client to the agent session the app declared the server to.
 * The bearer token alone does not reach the virtual screen, because PCs and
 * browsers on the local network can hold it too.
 *
 * An agent connects before its session has an id, and a connection can outlive the
 * session. So callers keep the key only and ask for the [owner] on every call.
 */
internal class VirtualScreenMcpSessions {
    private class Entry(val name: String, @Volatile var sessionId: String? = null)
    private val entries = ConcurrentHashMap<String, Entry>()

    fun issue(name: String): String = UUID.randomUUID().toString().also { entries[it] = Entry(name) }

    fun bind(key: String, sessionId: String) {
        entries[key]?.sessionId = sessionId
    }

    /** Whether the tools may be listed for [key]. They work once it has an [owner]. */
    fun isIssued(key: String?): Boolean = key != null && entries.containsKey(key)

    /** The agent session of [key], or null before [bind] and after [close]. */
    fun owner(key: String?): VirtualScreenOwner? =
        key?.let(entries::get)?.let { entry -> entry.sessionId?.let { VirtualScreenOwner(it, entry.name) } }

    /** Ends the keys of [sessionId]. */
    fun close(sessionId: String) {
        entries.values.removeAll { it.sessionId == sessionId }
    }
}

internal object VirtualScreenBlockedApps {
    /** Always blocked, with the app itself. */
    val locked: Set<String> = setOf(
        "moe.shizuku.privileged.api", "com.hamondev.shevery",
        "com.android.settings",
        "com.android.packageinstaller", "com.google.android.packageinstaller",
        "com.miui.packageinstaller", "com.samsung.android.packageinstaller",
        "com.android.permissioncontroller", "com.google.android.permissioncontroller",
        "com.lbe.security.miui",
    )

    /** The system apps that answer these are locked too. The last one is hidden in the SDK. */
    @Suppress("DEPRECATION")
    val systemActions = listOf(
        Settings.ACTION_SETTINGS, Intent.ACTION_INSTALL_PACKAGE, "android.content.pm.action.REQUEST_PERMISSIONS",
    )

    /** Blocked until the user edits the list. Names are for apps that are not installed. */
    val defaults: Map<String, String> = mapOf(
        "com.google.android.apps.walletnfcrel" to "Google Wallet",
        "com.google.android.apps.nbu.paisa.user" to "Google Pay",
        "com.samsung.android.spay" to "Samsung Wallet",
        "com.paypal.android.p2pmobile" to "PayPal",
        "com.eg.android.AlipayGphone" to "Alipay",
        "com.revolut.revolut" to "Revolut",
        "de.number26.android" to "N26",
        "com.transferwise.android" to "Wise",
        "com.squareup.cash" to "Cash App",
        "com.venmo" to "Venmo",
        "com.chase.sig.android" to "Chase",
        "com.infonow.bofa" to "Bank of America",
        "com.starfinanz.smob.android.sfinanzstatus" to "Sparkasse",
        "com.starfinanz.mobile.android.pushtan" to "S-pushTAN",
        "de.fiducia.smartphone.android.banking.vr" to "VR Banking",
        "de.commerzbanking.mobil" to "Commerzbank",
        "com.db.pwcc.dbmobile" to "Deutsche Bank",
        "de.ingdiba.bankingapp" to "ING",
        "de.dkb.portalapp" to "DKB",
        "de.traderepublic.app" to "Trade Republic",
        "com.klarna.checkout" to "Klarna",
        "com.coinbase.android" to "Coinbase",
        "org.toshi" to "Coinbase Wallet",
        "com.binance.dev" to "Binance",
        "io.metamask" to "MetaMask",
        "com.wallet.crypto.trustapp" to "Trust Wallet",
        "com.ledger.live" to "Ledger",
        "com.x8bit.bitwarden" to "Bitwarden",
        "com.onepassword.android" to "1Password",
        "com.agilebits.onepassword" to "1Password 7",
        "com.lastpass.lpandroid" to "LastPass",
        "com.dashlane" to "Dashlane",
        "proton.android.pass" to "Proton Pass",
        "keepass2android.keepass2android" to "Keepass2Android",
        "com.kunzisoft.keepass.libre" to "KeePassDX",
        "com.google.android.apps.authenticator2" to "Google Authenticator",
        "com.azure.authenticator" to "Microsoft Authenticator",
        "com.authy.authy" to "Authy",
        "com.beemdevelopment.aegis" to "Aegis",
        "com.duosecurity.duomobile" to "Duo Mobile",
    )
}

private object VirtualScreenNotification {
    private const val CHANNEL_ID = "virtual_screen"
    private const val NOTIFICATION_ID = 48_211

    fun update(context: Context, open: Boolean) {
        val manager = NotificationManagerCompat.from(context)
        if (!open) {
            manager.cancel(NOTIFICATION_ID)
            return
        }
        manager.createNotificationChannel(NotificationChannel(
            CHANNEL_ID, t("虚拟屏幕", "Virtual screen"), NotificationManager.IMPORTANCE_LOW,
        ))
        val stop = PendingIntent.getBroadcast(
            context, 0, Intent(context, VirtualScreenStopReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val openApp = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(t("虚拟屏幕使用中", "Virtual screen in use"))
            .setContentText(t("智能体正在私有屏幕上使用应用", "An agent is using apps on a private screen"))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openApp)
            .addAction(R.drawable.ic_notification, t("停止", "Stop"), stop)
            .build()
        try {
            manager.notify(NOTIFICATION_ID, notification)
        } catch (error: SecurityException) {
            OmniLog.w("[VirtualScreen]", "Notification permission unavailable")
        }
    }

    private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
}

/** The Stop button of the notification. Not exported. */
class VirtualScreenStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                VirtualScreens.controller(context).stop()
            } finally {
                pending.finish()
            }
        }
    }
}
