package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.privileged.PrivilegedActionPolicy
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import java.util.Locale

/**
 * Decides which tool calls wait for the user in a run that requires approval.
 * Only listed reads are free: a new, plugin or MCP tool asks until it is added here.
 * Web access is free only until the conversation has read personal data.
 */
internal object AgentToolApprovalPolicy {
    private val readOnlyTools = setOf(
        "tools_search", "skills_list", "skills_read",
        "context_time_now", "context_apps_query", "context_capabilities",
        "context_notifications_query", "context_app_usage_query", "context_location_get",
        "context_media_query", "context_documents_query", "context_sms_query",
        "context_call_log_query", "context_environment_get", "contacts_query",
        "calendar_list", "calendar_event_list", "schedule_task_list", "alarm_reminder_list",
        "file_read", "file_list", "file_search", "file_stat", "read", "glob", "grep",
        "memory_search", "memory_load",
        "terminal_session_read", "android_privileged_session_read",
        // Its subagents run their tools through the same router and ask there.
        "subagent_dispatch",
    )

    // Each sends text that the model chose to the network.
    private val webTools = setOf("web_search", "web_fetch", "sticker_search")
    private val webBrowserActions = setOf("navigate", "new_tab")

    private val oneShotTerminalTools = setOf("terminal_execute", "bash")
    private val pathTools = oneShotTerminalTools + setOf(
        "terminal_session_start", "terminal_session_exec", "terminal_session_read", "terminal_session_stop",
        "file_read", "file_list", "file_search", "file_stat", "file_write", "file_edit", "file_move",
        "read", "glob", "grep", "write", "edit",
    )

    // Every other tool counts as a personal data read, also a new, plugin or MCP tool.
    private val nonPersonalTools = webTools + setOf(
        "tools_search", "skills_list", "skills_read",
        "context_time_now", "context_apps_query", "context_capabilities", "context_environment_get",
        "schedule_task_list", "schedule_task_create", "schedule_task_update", "schedule_task_delete",
        "alarm_reminder_list", "alarm_reminder_create", "alarm_reminder_delete",
        "browser_use", "webfetch", "music_playback_control", "image_generate", "subagent_dispatch",
    )

    private val nonPersonalPrivilegedActions = setOf(
        PrivilegedActionPolicy.ACTION_SETTINGS_GET, PrivilegedActionPolicy.ACTION_SETTINGS_PUT,
        PrivilegedActionPolicy.ACTION_DEVICE_GET_STATE, PrivilegedActionPolicy.ACTION_DEVICE_SET_STATE,
        PrivilegedActionPolicy.ACTION_DEVICE_GET_DISPLAY, PrivilegedActionPolicy.ACTION_DEVICE_GET_SOUND,
        PrivilegedActionPolicy.ACTION_DEVICE_SET_BRIGHTNESS, PrivilegedActionPolicy.ACTION_DEVICE_SET_VOLUME,
        PrivilegedActionPolicy.ACTION_DIAGNOSTICS_GETPROP, PrivilegedActionPolicy.ACTION_DIAGNOSTICS_LIST_PACKAGES,
    )

    // Text for or from a file, never a place.
    private val textArgument = Regex("tool_title|content|query|(old|new)_?(text|string|content)", RegexOption.IGNORE_CASE)

    // Agent memory files and shared storage (photos, videos, documents).
    private val personalResultPath =
        Regex("""\.omnibot/memory|omnibot://memory|/sdcard/|/storage/(?!emulated/0/workspace)""")

    private val readOnlyBrowserActions = setOf(
        "close_tab", "list_tabs", "go_back", "go_forward",
        "screenshot", "get_text", "get_readable", "get_page_info", "get_backbone",
        "find_elements", "wait_for_selector", "scroll", "scroll_and_collect",
    )

    private val readOnlyPrivilegedActions = setOf(
        PrivilegedActionPolicy.ACTION_SETTINGS_GET,
        PrivilegedActionPolicy.ACTION_DEVICE_GET_STATE,
        PrivilegedActionPolicy.ACTION_DEVICE_GET_DISPLAY,
        PrivilegedActionPolicy.ACTION_DEVICE_GET_SOUND,
        PrivilegedActionPolicy.ACTION_DIAGNOSTICS_GETPROP,
        PrivilegedActionPolicy.ACTION_DIAGNOSTICS_DUMPSYS,
        PrivilegedActionPolicy.ACTION_DIAGNOSTICS_LIST_PACKAGES,
        PrivilegedActionPolicy.ACTION_DIAGNOSTICS_LOGCAT_TAIL,
    )

    fun requiresApproval(
        descriptor: AgentToolRegistry.RuntimeToolDescriptor,
        toolName: String,
        args: JsonObject,
        personalDataRead: Boolean = false,
    ): Boolean {
        if (isExternal(descriptor)) return true
        val action = action(args)
        return when (toolName) {
            in webTools -> personalDataRead
            "browser_use", "webfetch" ->
                if (action in webBrowserActions) personalDataRead else action !in readOnlyBrowserActions
            // A terminal session keeps aliases and running programs, so only one-shot commands are classified.
            in oneShotTerminalTools ->
                when (TerminalCommandRisk.classify(text(args, "command"), text(args, "workingDirectory"))) {
                    TerminalCommandRisk.READ_ONLY -> false
                    TerminalCommandRisk.NETWORK_READ -> personalDataRead
                    TerminalCommandRisk.ASK -> true
                }
            "music_playback_control" -> action != "status"
            // PrivilegedToolHandler asks for these itself in every run; do not ask twice.
            "android_privileged_session_start", "android_privileged_session_exec" -> false
            "android_privileged_action" -> action !in readOnlyPrivilegedActions &&
                !PrivilegedActionPolicy.requiresConfirmation(action)
            else -> toolName !in readOnlyTools
        }
    }

    /** True when this call can put personal data into the run. Checked before the call runs. */
    fun readsPersonalData(
        descriptor: AgentToolRegistry.RuntimeToolDescriptor,
        toolName: String,
        args: JsonObject,
    ): Boolean = when {
        isExternal(descriptor) -> true
        toolName == "android_privileged_action" -> action(args) !in nonPersonalPrivilegedActions
        // Earlier commands of the session chose its directory, so its paths cannot be resolved.
        toolName == "terminal_session_exec" -> true
        toolName in pathTools -> {
            val directory = AgentShellPath.workingDirectory(text(args, "workingDirectory"))
            directory.isPersonal || namesPersonalPath(JsonObject(args - "command" - "workingDirectory"), directory) ||
                args["command"]?.let {
                    it !is JsonPrimitive || TerminalCommandRisk.readsPersonalData(it.contentOrNull.orEmpty(), text(args, "workingDirectory"))
                } == true
        }
        else -> toolName !in nonPersonalTools
    }

    /** Finds personal files that a link or a search reached although the arguments did not name them. */
    fun containsPersonalPath(toolName: String, result: ToolExecutionResult): Boolean =
        toolName in pathTools && personalResultPath.containsMatchIn(result.toString())

    private fun namesPersonalPath(value: JsonElement, directory: AgentShellPath): Boolean = when (value) {
        is JsonObject -> value.any { (key, item) -> !textArgument.matches(key) && namesPersonalPath(item, directory) }
        is JsonArray -> value.any { namesPersonalPath(it, directory) }
        is JsonPrimitive -> value.contentOrNull?.let { directory.resolve(it.trim()).isPersonal } == true
    }

    private fun isExternal(descriptor: AgentToolRegistry.RuntimeToolDescriptor) =
        descriptor.serverName != null || descriptor.toolType in setOf("plugin", "mcp")

    private fun action(args: JsonObject) = text(args, "action").lowercase(Locale.ROOT)

    private fun text(args: JsonObject, key: String) =
        (args[key] as? JsonPrimitive)?.contentOrNull?.trim().orEmpty()
}
