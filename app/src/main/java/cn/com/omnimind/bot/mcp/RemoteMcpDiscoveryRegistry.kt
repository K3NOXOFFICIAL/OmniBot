package cn.com.omnimind.bot.mcp

import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.RuntimeTunables
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.ConcurrentHashMap

object RemoteMcpDiscoveryRegistry {
    private const val TAG = "[RemoteMcpDiscoveryRegistry]"

    private data class CacheEntry(
        val discoveredAt: Long,
        val server: RemoteMcpDiscoveredServer
    )

    private val cache = ConcurrentHashMap<String, CacheEntry>()
    private val serverLocks = ConcurrentHashMap<String, Mutex>()

    /** Outlives a screen that stops waiting, so a slow server still fills the cache. */
    private val refreshScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private const val FIRST_WAIT_MS = 30_000L
    private const val REFRESH_WAIT_MS = 2_000L

    /**
     * Return descriptors already known by this process without touching the
     * network. This is intentionally used on the ordinary prompt path.
     * Stale entries are still useful for model routing; an explicit discovery
     * refresh will reconcile them before the next model request.
     */
    fun cachedEnabledServers(): List<RemoteMcpDiscoveredServer> {
        return RemoteMcpConfigStore.listEnabledServers().mapNotNull { config ->
            cache[config.id]?.server
        }
    }

    suspend fun discoverEnabledServers(forceRefresh: Boolean = false): List<RemoteMcpDiscoveredServer> {
        return coroutineScope {
            RemoteMcpConfigStore.listEnabledServers()
                .map { config ->
                    async {
                        runCatching {
                            discoverServer(config, forceRefresh)
                        }.onFailure {
                            OmniLog.w(TAG, "discover ${config.name} failed: ${it.message}")
                        }.getOrNull()
                    }
                }
                .awaitAll()
                .filterNotNull()
        }
    }

    /**
     * Tools for a screen. A known list is shown soon, even when it is stale.
     * Large gateways need more than ten seconds for the first one.
     */
    suspend fun discoverServerForDisplay(config: RemoteMcpServerConfig): RemoteMcpDiscoveredServer? {
        val known = cache[config.id]?.server
        val waitMs = if (known == null) FIRST_WAIT_MS else REFRESH_WAIT_MS
        return awaitDetached(refreshScope, waitMs) { discoverServer(config) } ?: known
    }

    suspend fun discoverServer(
        config: RemoteMcpServerConfig,
        forceRefresh: Boolean = false
    ): RemoteMcpDiscoveredServer {
        val lock = serverLocks.getOrPut(config.id) { Mutex() }
        return lock.withLock {
            val now = System.currentTimeMillis()
            val cached = cache[config.id]
            if (!forceRefresh && cached != null && now - cached.discoveredAt < RuntimeTunables.MCP_DISCOVERY_CACHE_S.secondsAsMillis()) {
                return@withLock cached.server
            }
            try {
                val tools = RemoteMcpClient.listTools(config)
                val updatedConfig = RemoteMcpConfigStore.updateDiscoveryStatus(
                    serverId = config.id,
                    health = RemoteMcpHealth.HEALTHY,
                    toolCount = tools.size,
                    lastError = null,
                    lastSyncedAt = now
                ) ?: config.copy(
                    lastHealth = RemoteMcpHealth.HEALTHY,
                    toolCount = tools.size,
                    lastError = null,
                    lastSyncedAt = now
                )
                val discovered = RemoteMcpDiscoveredServer(updatedConfig, tools)
                cache[config.id] = CacheEntry(now, discovered)
                discovered
            } catch (cancelled: CancellationException) {
                // The caller stopped waiting; that says nothing about the server.
                throw cancelled
            } catch (t: Throwable) {
                RemoteMcpConfigStore.updateDiscoveryStatus(
                    serverId = config.id,
                    health = RemoteMcpHealth.ERROR,
                    toolCount = 0,
                    lastError = t.message ?: "Unknown error",
                    lastSyncedAt = now
                )
                cache.remove(config.id)
                throw t
            }
        }
    }

    fun invalidate(serverId: String? = null) {
        if (serverId == null) {
            cache.clear()
            RemoteMcpClient.invalidateSession()
            return
        }
        cache.remove(serverId)
        RemoteMcpClient.invalidateSession(serverId)
    }
}

/** Waits for [block] in [scope]. After [timeoutMs] only the wait ends, not the work. */
internal suspend fun <T : Any> awaitDetached(
    scope: CoroutineScope,
    timeoutMs: Long,
    block: suspend () -> T,
): T? {
    val work = scope.async { block() }
    return withTimeoutOrNull(timeoutMs) { work.await() }
}
