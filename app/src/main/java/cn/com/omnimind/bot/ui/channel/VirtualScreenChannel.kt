package cn.com.omnimind.bot.ui.channel

import android.content.Context
import android.content.Intent
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.baselib.vscreen.VirtualScreenException
import cn.com.omnimind.bot.App
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.vscreen.VirtualScreenBlockedApps
import cn.com.omnimind.bot.vscreen.VirtualScreenController
import cn.com.omnimind.bot.vscreen.VirtualScreenState
import cn.com.omnimind.bot.vscreen.VirtualScreenTools
import cn.com.omnimind.bot.vscreen.VirtualScreens
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The user's side of the virtual screen. The contract is docs/VSCREEN.md. */
class VirtualScreenChannel {
    private val channelName = "cn.com.omnimind.bot/VirtualScreen"
    private val scope = CoroutineScope(Dispatchers.IO)
    private var channel: MethodChannel? = null
    private var updates: Job? = null

    fun setChannel(flutterEngine: FlutterEngine) {
        clear()
        val current = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel = current
        val context = App.instance.applicationContext
        current.setMethodCallHandler { call, result ->
            scope.launch {
                try {
                    val value = handle(context, VirtualScreens.controller(context), call)
                    withContext(Dispatchers.Main) {
                        if (value === NOT_IMPLEMENTED) result.notImplemented() else result.success(value)
                    }
                } catch (error: VirtualScreenException) {
                    withContext(Dispatchers.Main) { result.error(error.code, error.message, null) }
                } catch (error: Exception) {
                    // The message may hold what the user typed.
                    OmniLog.e("[VirtualScreenChannel]", "${call.method} failed: ${error.javaClass.simpleName}")
                    withContext(Dispatchers.Main) {
                        result.error(VirtualScreenException.FAILED, "The virtual screen action failed", null)
                    }
                }
            }
        }
        updates = scope.launch {
            VirtualScreens.controller(context).state.collect { state ->
                val payload = mapOf("state" to stateMap(context, state))
                withContext(Dispatchers.Main) { current.invokeMethod("onStateChanged", payload) }
            }
        }
    }

    fun clear() {
        updates?.cancel()
        updates = null
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private suspend fun handle(context: Context, controller: VirtualScreenController, call: MethodCall): Any? {
        fun int(key: String) = call.argument<Number>(key)?.toInt() ?: throw invalid("$key is required")
        return when (call.method) {
            "getState" -> stateMap(context, controller.refresh())
            "setEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") ?: throw invalid("enabled is required")
                val changed = controller.state.value.enabled != enabled
                val state = controller.setEnabled(enabled)
                // Agents read their MCP tool list once per session.
                if (changed) AgentRuntimeManager.getInstance(context).reloadMcpConfigurationWhenIdle()
                stateMap(context, state)
            }
            "takeControl" -> stateMap(context, controller.takeControl())
            "handBack" -> stateMap(context, controller.handBack())
            "stop" -> stateMap(context, controller.stop())
            "setBlocked" -> stateMap(context, controller.setBlocked(
                call.argument<List<String>>("packageNames") ?: throw invalid("packageNames is required"),
            ))
            "capture" -> controller.captureForUser(int("maxSide").coerceIn(64, 4096)).let {
                mapOf("jpeg" to it.jpeg, "width" to it.width, "height" to it.height)
            }
            "userTap" -> controller.userTap(int("x"), int("y"), call.argument<Boolean>("long") == true).let { null }
            "userSwipe" -> controller.userSwipe(
                int("fromX"), int("fromY"), int("toX"), int("toY"), int("durationMs").toLong(),
            ).let { null }
            "userText" -> controller.userText(call.argument<String>("text") ?: throw invalid("text is required")).let { null }
            "userKey" -> controller.userKey(VirtualScreenTools.parseKey(call.argument<String>("key"))).let { null }
            "listApps" -> listApps(context)
            else -> NOT_IMPLEMENTED
        }
    }

    private fun stateMap(context: Context, state: VirtualScreenState): Map<String, Any?> =
        stateMap(state, VirtualScreens.controller(context).locked) { label(context, it) }

    internal fun stateMap(
        state: VirtualScreenState,
        locked: Set<String>,
        label: (String) -> String,
    ): Map<String, Any?> = mapOf(
        "enabled" to state.enabled,
        "available" to state.availability.available,
        "availabilityCode" to state.availability.code,
        "availabilityMessage" to VirtualScreenTools.availabilityMessage(state.availability),
        "open" to state.open,
        "width" to state.info?.width,
        "height" to state.info?.height,
        "foregroundPackage" to state.foregroundPackage,
        "foregroundLabel" to state.foregroundPackage?.let(label),
        "owner" to state.owner?.name,
        "userControl" to state.userControl,
        "lastAction" to state.lastAction?.let(VirtualScreenTools::actionLabel),
        "lastActionAt" to state.lastActionAt,
        "blocked" to state.blocked.map {
            mapOf("packageName" to it, "label" to label(it), "locked" to (it in locked))
        }.sortedBy { it["label"].toString().lowercase() },
    )

    private fun label(context: Context, packageName: String): String = try {
        val manager = context.packageManager
        manager.getApplicationLabel(manager.getApplicationInfo(packageName, 0)).toString()
    } catch (_: android.content.pm.PackageManager.NameNotFoundException) {
        VirtualScreenBlockedApps.defaults[packageName] ?: packageName
    }

    private fun listApps(context: Context): List<Map<String, String>> {
        val manager = context.packageManager
        val launchable = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return manager.queryIntentActivities(launchable, 0)
            .map { it.activityInfo.packageName }
            .distinct()
            .map { mapOf("packageName" to it, "label" to label(context, it)) }
            .sortedBy { it.getValue("label").lowercase() }
    }

    private fun invalid(message: String) = VirtualScreenException(VirtualScreenException.INVALID, message)

    private companion object {
        val NOT_IMPLEMENTED = Any()
    }
}
