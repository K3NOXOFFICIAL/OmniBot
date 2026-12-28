package cn.com.omnimind.bot.agent

import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit

/** How one call may overlap with the calls next to it. */
internal sealed interface ToolLane {
    /** Runs alone, in the declared order. */
    data object Exclusive : ToolLane
    data object Read : ToolLane
    /** Not next to an MCP call: that call may read personal data, and then web access asks first. */
    data object Web : ToolLane
    data class Mcp(val server: String) : ToolLane
    /** [target] is the resolved file; two writes to one file never overlap. */
    data class Write(val target: String) : ToolLane
}

/** Execution metadata for the shared prompt loop, never inferred from a tool's title. */
internal object AgentToolExecutionPolicy {
    // Only handlers whose operations are independent reads are admitted here.
    // Shells, browser/device state, approvals, and unknown capabilities
    // retain exclusive execution, even when their names sound read-only.
    private val parallelReads = setOf(
        "file_read", "file_list", "file_search", "file_stat", "read", "glob", "grep",
        "skills_list", "skills_read", "tools_search", "memory_load", "context_time_now",
    )
    private val webReads = setOf("web_search", "web_fetch")
    private val parallelWrites = setOf("file_write", "file_edit", "write", "edit")

    fun supportsParallelRead(name: String): Boolean = name in parallelReads || name in webReads

    fun supportsParallelWrite(descriptor: AgentToolRegistry.RuntimeToolDescriptor): Boolean =
        descriptor.serverName == null && descriptor.toolType !in setOf("plugin", "mcp") &&
            descriptor.name in parallelWrites

    /** [writeTarget] resolves the file of a write; null keeps the call exclusive. */
    fun laneOf(
        descriptor: AgentToolRegistry.RuntimeToolDescriptor,
        writeTarget: () -> String?,
    ): ToolLane = when {
        descriptor.supportsParallel ->
            if (descriptor.name in webReads) ToolLane.Web else ToolLane.Read
        descriptor.toolType == "mcp" && descriptor.serverName != null &&
            (descriptor.readOnly || RuntimeTunables.MCP_PARALLEL_ALL.get() == 1) ->
            ToolLane.Mcp(descriptor.serverName)
        supportsParallelWrite(descriptor) && RuntimeTunables.PARALLEL_WRITES.get() > 1 ->
            writeTarget()?.let(ToolLane::Write) ?: ToolLane.Exclusive
        else -> ToolLane.Exclusive
    }

    /**
     * Groups neighbours that may overlap. Reads share a batch with MCP calls or web reads. Writes
     * never share one with reads, and a second write to one file starts a new batch.
     */
    fun <T> batches(calls: List<T>, laneOf: (T) -> ToolLane): List<List<Pair<T, ToolLane>>> {
        val batches = mutableListOf<List<Pair<T, ToolLane>>>()
        var open = listOf<Pair<T, ToolLane>>()
        for (call in calls) {
            val lane = laneOf(call)
            if (open.any { (_, other) -> !mayOverlap(other, lane) }) {
                batches += open
                open = emptyList()
            }
            open = open + (call to lane)
        }
        if (open.isNotEmpty()) batches += open
        return batches
    }

    private fun mayOverlap(first: ToolLane, second: ToolLane): Boolean = when {
        first is ToolLane.Exclusive || second is ToolLane.Exclusive -> false
        first is ToolLane.Write && second is ToolLane.Write -> first.target != second.target
        first is ToolLane.Mcp && second is ToolLane.Web || first is ToolLane.Web && second is ToolLane.Mcp -> false
        else -> first !is ToolLane.Write && second !is ToolLane.Write
    }
}

/** The owner's limits for one batch. Permits are always taken from the narrowest to the widest. */
internal class ToolBatchLimits {
    private val total = Semaphore(RuntimeTunables.PARALLEL_TOOLS.get())
    private val reads = Semaphore(RuntimeTunables.PARALLEL_READS.get())
    private val writes = Semaphore(RuntimeTunables.PARALLEL_WRITES.get())
    private val mcp = Semaphore(RuntimeTunables.PARALLEL_MCP_CALLS.get())
    private val perServer = RuntimeTunables.PARALLEL_MCP_PER_SERVER.get()
    private val servers = java.util.concurrent.ConcurrentHashMap<String, Semaphore>()

    suspend fun <T> run(lane: ToolLane, block: suspend () -> T): T = when (lane) {
        ToolLane.Exclusive -> block()
        ToolLane.Read, ToolLane.Web -> reads.withPermit { total.withPermit { block() } }
        is ToolLane.Write -> writes.withPermit { total.withPermit { block() } }
        is ToolLane.Mcp -> servers.computeIfAbsent(lane.server) { Semaphore(perServer) }
            .withPermit { mcp.withPermit { total.withPermit { block() } } }
    }
}
