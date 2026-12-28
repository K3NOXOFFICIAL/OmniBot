package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.i18n.LocalizedText
import cn.com.omnimind.baselib.util.OmniLog
import com.tencent.mmkv.MMKV

internal enum class TunableType(val wire: String) { INT("int"), CHOICE("choice"), BOOL("bool") }

internal enum class TunableApplies(val wire: String) {
    /** Read again by the next request or operation, including one inside a running turn. */
    LIVE("live"),
    NEXT_TURN("next_turn"),
    AGENT_RESTART("agent_restart"),
}

internal enum class TunableGroup(val wire: String, val title: LocalizedText) {
    MODEL("model", LocalizedText(zhCN = "模型请求", enUS = "Model requests")),
    CONTEXT("context", LocalizedText(zhCN = "上下文压缩", enUS = "Context compaction")),
    TOOLS("tools", LocalizedText(zhCN = "工具", enUS = "Tools")),
    MCP("mcp", LocalizedText(zhCN = "MCP", enUS = "MCP")),
    AGENTS("agents", LocalizedText(zhCN = "智能体进程", enUS = "Agent processes")),
    BROWSER("browser", LocalizedText(zhCN = "浏览器", enUS = "Browser")),
}

/** One runtime value the owner may change. Every value is an Int; BOOL uses 0 and 1. */
internal data class Tunable(
    val key: String,
    val group: TunableGroup,
    val default: Int,
    val title: LocalizedText,
    val description: LocalizedText,
    val type: TunableType = TunableType.INT,
    val min: Int = 0,
    val max: Int = 1,
    val choices: List<Int> = emptyList(),
    val unit: String = "",
    val applies: TunableApplies = TunableApplies.LIVE,
) {
    init {
        require(normalize(default) == default) { "$key: default is outside its own range" }
    }

    /** The nearest allowed value, or null when a choice is not offered. */
    fun normalize(value: Int): Int? =
        if (type == TunableType.CHOICE) value.takeIf { it in choices } else value.coerceIn(min, max)

    fun get(): Int = RuntimeTunables.read(this)
    fun secondsAsMillis(): Long = get() * 1_000L
}

internal interface TunableStorage {
    fun get(key: String): String?
    fun put(key: String, value: String): Boolean
    fun remove(key: String)
}

private object MmkvTunableStorage : TunableStorage {
    private val mmkv by lazy { MMKV.mmkvWithID("runtime_tunables") }
    override fun get(key: String): String? = mmkv.decodeString(key)
    override fun put(key: String, value: String): Boolean = mmkv.encode(key, value)
    override fun remove(key: String) = mmkv.removeValueForKey(key)
}

/**
 * The only list of owner-tunable runtime values and the only owner of their stored state.
 *
 * Approval policy, permission checks, command risk, personal-data gates, network exposure and
 * secret redaction must never be added here.
 */
internal object RuntimeTunables {
    private const val TAG = "RuntimeTunables"

    @Volatile
    internal var storage: TunableStorage = MmkvTunableStorage

    val MODEL_MAX_RETRIES = Tunable(
        "model.max_retries", TunableGroup.MODEL, default = 2, min = 0, max = 5,
        title = LocalizedText(zhCN = "连接重试次数", enUS = "Connection retries"),
        description = LocalizedText(
            zhCN = "仅在尚无可见输出时重试；服务商自己的设置优先。",
            enUS = "Only before any visible output. A provider's own setting wins.",
        ),
    )
    val MODEL_RETRY_DELAY_MS = Tunable(
        "model.retry_delay_ms", TunableGroup.MODEL, default = 1_000, min = 0, max = 30_000, unit = "ms",
        title = LocalizedText(zhCN = "首次重试等待", enUS = "First retry delay"),
        description = LocalizedText(zhCN = "之后每次重试等待时间翻倍。", enUS = "Doubles with each further retry."),
    )
    val MODEL_MAX_RETRY_WAIT_MS = Tunable(
        "model.max_retry_wait_ms", TunableGroup.MODEL, default = 30_000, min = 1_000, max = 120_000, unit = "ms",
        title = LocalizedText(zhCN = "最长重试等待", enUS = "Longest retry wait"),
        description = LocalizedText(
            zhCN = "服务商要求等待更久时，直接报告错误。",
            enUS = "If the provider asks for a longer wait, the error is shown instead.",
        ),
    )
    val MODEL_STREAM_IDLE_TIMEOUT_S = Tunable(
        "model.stream_idle_timeout_s", TunableGroup.MODEL, default = 0, min = 0, max = 900, unit = "s",
        title = LocalizedText(zhCN = "响应静默超时", enUS = "Silent stream timeout"),
        description = LocalizedText(
            zhCN = "模型连接静默超过此时间即断开。0 表示关闭。",
            enUS = "Drops a model connection that stays silent this long. 0 turns it off.",
        ),
    )
    val COMPACTION_RESERVE_DIVISOR = Tunable(
        "context.reserve_divisor", TunableGroup.CONTEXT, default = 8, min = 2, max = 32,
        title = LocalizedText(zhCN = "预留比例（1/N）", enUS = "Reserved share (1/N)"),
        description = LocalizedText(
            zhCN = "为回复预留上下文的 1/N；N 越小，自动压缩越早。",
            enUS = "Keeps 1/N of the context free. A smaller N compacts earlier.",
        ),
    )
    val COMPACTION_MAX_RESERVE_TOKENS = Tunable(
        "context.max_reserve_tokens", TunableGroup.CONTEXT, default = 16_384, min = 2_048, max = 131_072, unit = "tokens",
        title = LocalizedText(zhCN = "预留上限", enUS = "Largest reserve"),
        description = LocalizedText(
            zhCN = "自动压缩前最多预留的 token 数。",
            enUS = "Upper limit for the tokens kept free before auto-compaction.",
        ),
    )
    val PARALLEL_TOOLS = Tunable(
        "tools.parallel_tools", TunableGroup.TOOLS, default = 16, min = 1, max = 64,
        title = LocalizedText(zhCN = "并行工具总数", enUS = "Parallel tools in total"),
        description = LocalizedText(
            zhCN = "读取、写入和 MCP 调用同时运行的总数上限。",
            enUS = "Upper limit for reads, writes and MCP calls that run at once.",
        ),
    )
    val PARALLEL_READS = Tunable(
        "tools.parallel_reads", TunableGroup.TOOLS, default = 8, min = 1, max = 32,
        title = LocalizedText(zhCN = "并行读取数", enUS = "Parallel reads"),
        description = LocalizedText(
            zhCN = "同时运行的只读工具数量。",
            enUS = "Read-only tools that run at once.",
        ),
    )
    val PARALLEL_WRITES = Tunable(
        "tools.parallel_writes", TunableGroup.TOOLS, default = 4, min = 1, max = 16,
        title = LocalizedText(zhCN = "并行写入数", enUS = "Parallel writes"),
        description = LocalizedText(
            zhCN = "同时写入的不同文件数量。同一文件的写入始终按顺序执行。1 表示逐个执行。",
            enUS = "Different files written at once. Writes to one file always keep their order. 1 means one by one.",
        ),
    )
    val MAX_PARALLEL_SUBAGENTS = Tunable(
        "tools.max_parallel_subagents", TunableGroup.TOOLS, default = 0, min = 0, max = 32,
        title = LocalizedText(zhCN = "并行子智能体上限", enUS = "Parallel subagent limit"),
        description = LocalizedText(
            zhCN = "其余子任务排队等待。0 表示不限制。",
            enUS = "Further subtasks wait in line. 0 means no limit.",
        ),
    )
    val TERMINAL_TIMEOUT_S = Tunable(
        "tools.terminal_timeout_s", TunableGroup.TOOLS, default = 0, min = 0, max = 7_200, unit = "s",
        title = LocalizedText(zhCN = "终端命令默认超时", enUS = "Default terminal timeout"),
        description = LocalizedText(
            zhCN = "用于未指定超时的命令。0 表示不限制。",
            enUS = "For commands that set no timeout themselves. 0 means no limit.",
        ),
    )
    val FILE_READ_CHARS = Tunable(
        "tools.file_read_chars", TunableGroup.TOOLS, default = 65_536, type = TunableType.CHOICE,
        choices = listOf(8_192, 16_384, 32_768, 65_536), unit = "chars",
        title = LocalizedText(zhCN = "文件读取分页大小", enUS = "File read page size"),
        description = LocalizedText(
            zhCN = "未指定大小时，一次读取返回的字符数。",
            enUS = "Characters one read returns when the agent sets no size.",
        ),
    )
    val WEB_SEARCH_RESULTS = Tunable(
        "tools.web_search_results", TunableGroup.TOOLS, default = 5, min = 1, max = 10,
        title = LocalizedText(zhCN = "网页搜索结果数", enUS = "Web search results"),
        description = LocalizedText(
            zhCN = "未指定数量时返回的结果数。",
            enUS = "Results returned when the agent asks for no specific number.",
        ),
    )
    val PARALLEL_MCP_CALLS = Tunable(
        "mcp.parallel_calls", TunableGroup.MCP, default = 8, min = 1, max = 32,
        title = LocalizedText(zhCN = "并行 MCP 调用数", enUS = "Parallel MCP calls"),
        description = LocalizedText(
            zhCN = "所有 MCP 服务器同时运行的调用总数。",
            enUS = "Calls that run at once across all MCP servers.",
        ),
    )
    val PARALLEL_MCP_PER_SERVER = Tunable(
        "mcp.parallel_per_server", TunableGroup.MCP, default = 4, min = 1, max = 32,
        title = LocalizedText(zhCN = "每个 MCP 服务器的并行数", enUS = "Parallel calls per MCP server"),
        description = LocalizedText(
            zhCN = "服务器过载或报错时可调低。",
            enUS = "Lower it when a server gets overloaded or returns errors.",
        ),
    )
    val MCP_PARALLEL_ALL = Tunable(
        "mcp.parallel_all", TunableGroup.MCP, default = 0, type = TunableType.BOOL,
        title = LocalizedText(zhCN = "并行运行所有 MCP 工具", enUS = "Run all MCP tools in parallel"),
        description = LocalizedText(
            zhCN = "关闭时仅并行运行标记为只读的工具。开启后更快，但会更改数据的调用可能不按顺序完成。",
            enUS = "Off: only tools marked read-only overlap. On is faster, but calls that change data can finish out of order.",
        ),
    )
    val MCP_CONNECT_TIMEOUT_S = Tunable(
        "mcp.connect_timeout_s", TunableGroup.MCP, default = 20, min = 1, max = 120, unit = "s",
        title = LocalizedText(zhCN = "远程连接超时", enUS = "Remote connect timeout"),
        description = LocalizedText(zhCN = "连接远程 MCP 服务器的最长时间。", enUS = "Longest wait to reach a remote MCP server."),
    )
    val MCP_READ_TIMEOUT_S = Tunable(
        "mcp.read_timeout_s", TunableGroup.MCP, default = 40, min = 5, max = 900, unit = "s",
        title = LocalizedText(zhCN = "远程响应超时", enUS = "Remote response timeout"),
        description = LocalizedText(zhCN = "远程工具耗时较长时可调高。", enUS = "Raise it for remote tools that take long to answer."),
    )
    val MCP_WRITE_TIMEOUT_S = Tunable(
        "mcp.write_timeout_s", TunableGroup.MCP, default = 40, min = 5, max = 900, unit = "s",
        title = LocalizedText(zhCN = "远程发送超时", enUS = "Remote send timeout"),
        description = LocalizedText(zhCN = "向远程工具发送大量数据时可调高。", enUS = "Raise it when large inputs go to remote tools."),
    )
    val MCP_SESSION_TIMEOUT_S = Tunable(
        "mcp.session_timeout_s", TunableGroup.MCP, default = 40, min = 5, max = 900, unit = "s",
        title = LocalizedText(zhCN = "会话工具超时", enUS = "Session tool timeout"),
        description = LocalizedText(
            zhCN = "会话内 MCP 服务器单次请求的最长时间。",
            enUS = "Longest single request to an MCP server attached to a chat session.",
        ),
    )
    val MCP_DISCOVERY_CACHE_S = Tunable(
        "mcp.discovery_cache_s", TunableGroup.MCP, default = 300, min = 0, max = 86_400, unit = "s",
        title = LocalizedText(zhCN = "工具列表缓存", enUS = "Tool list cache"),
        description = LocalizedText(
            zhCN = "重新向远程服务器查询工具列表前的时间。",
            enUS = "How long a remote server's tool list is reused.",
        ),
    )
    val AGENT_START_TIMEOUT_S = Tunable(
        "agents.start_timeout_s", TunableGroup.AGENTS, default = 90, min = 15, max = 600, unit = "s",
        applies = TunableApplies.AGENT_RESTART,
        title = LocalizedText(zhCN = "智能体启动超时", enUS = "Agent start timeout"),
        description = LocalizedText(zhCN = "设备较慢时可调高。", enUS = "Raise it when agents start slowly on this device."),
    )
    val AGENT_COMMAND_CHECK_TIMEOUT_S = Tunable(
        "agents.command_check_timeout_s", TunableGroup.AGENTS, default = 20, min = 5, max = 120, unit = "s",
        applies = TunableApplies.AGENT_RESTART,
        title = LocalizedText(zhCN = "启动命令检查超时", enUS = "Start command check timeout"),
        description = LocalizedText(
            zhCN = "启动前检查智能体命令是否存在的最长时间。",
            enUS = "Longest check that the agent's command exists before it starts.",
        ),
    )
    /**
     * A foreground Agent switch must not leave the chat processing forever when the device is offline
     * or the npm registry stalls: this bounds one preparation attempt so the UI can show its error.
     */
    val AGENT_INSTALL_TIMEOUT_S = Tunable(
        "agents.install_timeout_s", TunableGroup.AGENTS, default = 480, min = 60, max = 3_600, unit = "s",
        title = LocalizedText(zhCN = "智能体安装超时", enUS = "Agent install timeout"),
        description = LocalizedText(zhCN = "网络较慢时可调高。", enUS = "Raise it on a slow network."),
    )
    val AGENT_STATUS_CACHE_S = Tunable(
        "agents.status_cache_s", TunableGroup.AGENTS, default = 15, min = 0, max = 600, unit = "s",
        title = LocalizedText(zhCN = "智能体状态缓存", enUS = "Agent status cache"),
        description = LocalizedText(
            zhCN = "重新检查本地智能体是否可用前的时间。",
            enUS = "How long a local agent's availability check is reused.",
        ),
    )
    val BROWSER_NAVIGATION_TIMEOUT_S = Tunable(
        "browser.navigation_timeout_s", TunableGroup.BROWSER, default = 30, min = 5, max = 300, unit = "s",
        title = LocalizedText(zhCN = "页面加载超时", enUS = "Page load timeout"),
        description = LocalizedText(zhCN = "智能体浏览器等待页面的最长时间。", enUS = "Longest wait for a page in the agent browser."),
    )
    val BROWSER_LOAD_SETTLE_MS = Tunable(
        "browser.load_settle_ms", TunableGroup.BROWSER, default = 600, min = 0, max = 10_000, unit = "ms",
        title = LocalizedText(zhCN = "加载后等待", enUS = "Wait after load"),
        description = LocalizedText(
            zhCN = "页面加载后继续等待动态内容的时间。",
            enUS = "Extra time for dynamic content after a page has loaded.",
        ),
    )

    val all: List<Tunable> = listOf(
        MODEL_MAX_RETRIES, MODEL_RETRY_DELAY_MS, MODEL_MAX_RETRY_WAIT_MS, MODEL_STREAM_IDLE_TIMEOUT_S,
        COMPACTION_RESERVE_DIVISOR, COMPACTION_MAX_RESERVE_TOKENS,
        PARALLEL_TOOLS, PARALLEL_READS, PARALLEL_WRITES, MAX_PARALLEL_SUBAGENTS, TERMINAL_TIMEOUT_S, FILE_READ_CHARS, WEB_SEARCH_RESULTS,
        PARALLEL_MCP_CALLS, PARALLEL_MCP_PER_SERVER, MCP_PARALLEL_ALL,
        MCP_CONNECT_TIMEOUT_S, MCP_READ_TIMEOUT_S, MCP_WRITE_TIMEOUT_S, MCP_SESSION_TIMEOUT_S, MCP_DISCOVERY_CACHE_S,
        AGENT_START_TIMEOUT_S, AGENT_COMMAND_CHECK_TIMEOUT_S, AGENT_INSTALL_TIMEOUT_S, AGENT_STATUS_CACHE_S,
        BROWSER_NAVIGATION_TIMEOUT_S, BROWSER_LOAD_SETTLE_MS,
    )

    /** Never throws: an unreadable or invalid stored value must not stop an Agent turn. */
    fun read(tunable: Tunable): Int {
        val raw = runCatching { storage.get(tunable.key) }
            .onFailure { OmniLog.w(TAG, "read ${tunable.key} failed, using default: ${it.javaClass.simpleName}") }
            .getOrNull() ?: return tunable.default
        return raw.toIntOrNull()?.let(tunable::normalize) ?: tunable.default
    }

    /** Stores the clamped value and returns the resulting row. */
    fun write(key: String, value: Any?): Map<String, Any?> {
        val tunable = find(key)
        val requested = when (value) {
            is Boolean -> if (tunable.type == TunableType.BOOL) (if (value) 1 else 0) else null
            is Int -> value
            is Long -> value.coerceIn(Int.MIN_VALUE.toLong(), Int.MAX_VALUE.toLong()).toInt()
            else -> null
        }
        val accepted = requireNotNull(requested?.let(tunable::normalize)) { "Invalid value for $key" }
        if (accepted == tunable.default) {
            storage.remove(key)
        } else {
            check(storage.put(key, accepted.toString())) { "Could not store $key" }
        }
        return row(tunable)
    }

    /** Resets one key, or every key when [key] is null. */
    fun reset(key: String?): List<Map<String, Any?>> {
        val targets = if (key == null) all else listOf(find(key))
        targets.forEach { storage.remove(it.key) }
        return rows()
    }

    fun rows(): List<Map<String, Any?>> = all.map(::row)

    private fun find(key: String): Tunable =
        requireNotNull(all.firstOrNull { it.key == key }) { "Unknown setting: $key" }

    private fun row(tunable: Tunable): Map<String, Any?> {
        val value = read(tunable)
        return linkedMapOf(
            "key" to tunable.key,
            "type" to tunable.type.wire,
            "group" to tunable.group.wire,
            "groupTitle" to tunable.group.title.toWire(),
            "title" to tunable.title.toWire(),
            "description" to tunable.description.toWire(),
            "value" to value,
            "default" to tunable.default,
            "changed" to (value != tunable.default),
            "min" to tunable.min,
            "max" to tunable.max,
            "choices" to tunable.choices,
            "unit" to tunable.unit,
            "applies" to tunable.applies.wire,
        )
    }

    private fun LocalizedText.toWire() = mapOf("zh" to zhCN, "en" to enUS)
}
