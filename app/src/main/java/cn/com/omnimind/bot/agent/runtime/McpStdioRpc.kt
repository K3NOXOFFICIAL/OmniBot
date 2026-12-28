package cn.com.omnimind.bot.agent.runtime

import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeoutException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.put

/** JSON-RPC over one pipe. Requests overlap; each answer is matched by its id. */
internal class McpStdioRpc(private val writeLine: (String) -> Unit) {
    private val writeMutex = Mutex()
    private val pending = ConcurrentHashMap<String, CompletableDeferred<JsonElement>>()
    @Volatile
    private var closedReason: String? = null
    @Volatile
    private var lastAnswerAt = System.nanoTime()

    /**
     * [timeoutMillis] counts from the last answer to any request: a server that works
     * on one request at a time keeps the others waiting although it is healthy.
     */
    suspend fun request(method: String, params: JsonObject, timeoutMillis: Long): JsonElement {
        val id = UUID.randomUUID().toString()
        val answer = CompletableDeferred<JsonElement>()
        pending[id] = answer
        try {
            // Checked after the registration: close() fails everything registered before it.
            closedReason?.let { error("$it before responding to $method") }
            val sentAt = System.nanoTime()
            withMcpRequestTimeout(timeoutMillis, method) { send(method, params, id) }
            while (true) {
                val now = System.nanoTime()
                val waited = minOf(now - sentAt, now - lastAnswerAt) / 1_000_000
                if (waited >= timeoutMillis) {
                    throw TimeoutException("MCP request $method timed out after $timeoutMillis ms")
                }
                withTimeoutOrNull(timeoutMillis - waited) { answer.await() }?.let { return it }
            }
        } finally {
            pending.remove(id)
        }
    }

    suspend fun notify(method: String, params: JsonObject) = send(method, params, id = null)

    fun onLine(line: String) {
        val message = runCatching { JSON.parseToJsonElement(line) as? JsonObject }.getOrNull() ?: return
        val answer = (message["id"] as? JsonPrimitive)?.contentOrNull?.let(pending::get) ?: return
        lastAnswerAt = System.nanoTime()
        val error = message["error"] as? JsonObject
        if (error == null) {
            answer.complete(message["result"] ?: JsonNull)
        } else {
            val text = (error["message"] as? JsonPrimitive)?.contentOrNull ?: "Unknown MCP stdio error"
            answer.completeExceptionally(IllegalStateException(text))
        }
    }

    fun close(reason: String) {
        if (closedReason == null) closedReason = reason
        pending.values.forEach { it.completeExceptionally(IllegalStateException(reason)) }
    }

    private suspend fun send(method: String, params: JsonObject, id: String?) {
        val payload = buildJsonObject {
            put("jsonrpc", "2.0")
            id?.let { put("id", it) }
            put("method", method)
            put("params", params)
        }.toString()
        writeMutex.withLock { withContext(Dispatchers.IO) { writeLine(payload) } }
    }

    private companion object {
        val JSON = Json { ignoreUnknownKeys = true }
    }
}
