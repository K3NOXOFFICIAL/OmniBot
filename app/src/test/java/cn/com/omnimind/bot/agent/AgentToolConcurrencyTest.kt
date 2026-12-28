package cn.com.omnimind.bot.agent

import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

class AgentToolConcurrencyTest {
    private val original = RuntimeTunables.storage
    private val stored = mutableMapOf<String, String>()

    @Before
    fun useMemoryStorage() {
        RuntimeTunables.storage = object : TunableStorage {
            override fun get(key: String) = stored[key]
            override fun put(key: String, value: String): Boolean { stored[key] = value; return true }
            override fun remove(key: String) { stored.remove(key) }
        }
    }

    @After
    fun restoreStorage() { RuntimeTunables.storage = original }

    private fun lane(name: String, type: String = "builtin", server: String? = null, readOnly: Boolean = false, target: String? = null) =
        AgentToolExecutionPolicy.laneOf(
            AgentToolRegistry.RuntimeToolDescriptor(
                name, name, type, server,
                supportsParallel = server == null && AgentToolExecutionPolicy.supportsParallelRead(name),
                readOnly = readOnly,
            )
        ) { target }

    @Test
    fun `only read-only MCP tools overlap until the owner allows all`() {
        assertEquals(ToolLane.Mcp("s"), lane("a", "mcp", "s", readOnly = true))
        assertEquals(ToolLane.Exclusive, lane("a", "mcp", "s"))
        RuntimeTunables.write("mcp.parallel_all", true)
        assertEquals(ToolLane.Mcp("s"), lane("a", "mcp", "s"))
        assertEquals(ToolLane.Exclusive, lane("a", "plugin", "s", readOnly = true))
    }

    @Test
    fun `writes need a known target and a limit above one`() {
        assertEquals(ToolLane.Write("/w/a"), lane("file_write", target = "/w/a"))
        assertEquals(ToolLane.Exclusive, lane("file_write"))
        assertEquals(ToolLane.Exclusive, lane("file_move", target = "/w/a"))
        assertEquals(ToolLane.Exclusive, lane("terminal_execute", target = "/w/a"))
        assertEquals(ToolLane.Exclusive, lane("file_write", "plugin", "p", target = "/w/a"))
        RuntimeTunables.write("tools.parallel_writes", 1)
        assertEquals(ToolLane.Exclusive, lane("file_write", target = "/w/a"))
    }

    @Test
    fun `batches keep the order of dependent calls`() {
        val lanes = listOf(
            "r1" to ToolLane.Read, "m1" to ToolLane.Mcp("s"), "w1" to ToolLane.Write("a"), "w2" to ToolLane.Write("b"),
            "w3" to ToolLane.Write("a"), "r2" to ToolLane.Read, "x1" to ToolLane.Exclusive, "x2" to ToolLane.Exclusive,
        )
        val batches = AgentToolExecutionPolicy.batches(lanes) { it.second }.map { batch -> batch.map { it.first.first } }
        assertEquals(
            listOf(listOf("r1", "m1"), listOf("w1", "w2"), listOf("w3"), listOf("r2"), listOf("x1"), listOf("x2")),
            batches,
        )
    }

    @Test
    fun `web access waits for an MCP call that may read personal data`() {
        assertEquals(ToolLane.Web, lane("web_search"))
        val mcp = ToolLane.Mcp("s")
        assertEquals(2, AgentToolExecutionPolicy.batches(listOf(mcp, ToolLane.Web)) { it }.size)
        assertEquals(2, AgentToolExecutionPolicy.batches(listOf(mcp, ToolLane.Read, ToolLane.Web)) { it }.size)
        assertEquals(1, AgentToolExecutionPolicy.batches(listOf(ToolLane.Read, ToolLane.Web)) { it }.size)
    }

    @Test
    fun `limits cap each kind, each server and the total`(): Unit = runBlocking {
        suspend fun peak(lanes: List<ToolLane>): Int = coroutineScope {
            val limits = ToolBatchLimits()
            val running = AtomicInteger()
            val peak = AtomicInteger()
            lanes.map { lane ->
                async {
                    limits.run(lane) {
                        peak.accumulateAndGet(running.incrementAndGet(), ::maxOf)
                        delay(10)
                        running.decrementAndGet()
                    }
                }
            }.awaitAll()
            peak.get()
        }
        assertEquals(8, peak(List(20) { ToolLane.Read }))
        assertEquals(4, peak(List(20) { ToolLane.Write("$it") }))
        assertEquals(4, peak(List(20) { ToolLane.Mcp("one") }))
        assertEquals(8, peak(List(20) { ToolLane.Mcp("${it % 4}") }))
        RuntimeTunables.write("tools.parallel_tools", 3)
        assertEquals(3, peak(List(10) { ToolLane.Read } + List(10) { ToolLane.Mcp("$it") }))
    }
}
