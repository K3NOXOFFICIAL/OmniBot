package cn.com.omnimind.bot.mcp

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class RemoteMcpDiscoveryWaitTest {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    @After fun tearDown() = scope.cancel()

    @Test fun `a slow server finishes after the screen stopped waiting`(): Unit = runBlocking {
        val answer = CompletableDeferred<String>()
        val finished = CompletableDeferred<String>()
        assertNull(awaitDetached(scope, 20) { answer.await().also(finished::complete) })
        answer.complete("tools")
        assertEquals("tools", withTimeout(5_000) { finished.await() })
    }

    @Test fun `an answer in time is returned and a failure is thrown`(): Unit = runBlocking {
        assertEquals("tools", awaitDetached(scope, 5_000) { "tools" })
        assertThrows(IllegalStateException::class.java) {
            runBlocking { awaitDetached<String>(scope, 5_000) { error("refused") } }
        }
        assertEquals("next", awaitDetached(scope, 5_000) { "next" })
    }
}
