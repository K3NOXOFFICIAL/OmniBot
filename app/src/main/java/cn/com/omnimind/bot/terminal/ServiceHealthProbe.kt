package cn.com.omnimind.bot.terminal

import android.content.Context
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URL

/** Runs one health check and returns the error text, or null when the service is healthy. */
internal object ServiceHealthProbe {
    private const val NETWORK_TIMEOUT_MS = 5_000
    private const val COMMAND_TIMEOUT_SECONDS = 20
    private const val MAX_ERROR_LENGTH = 300

    suspend fun check(context: Context, task: StoredAutoStartTask): String? = withContext(Dispatchers.IO) {
        try {
            when (task.healthType) {
                StoredAutoStartTask.HEALTH_TCP -> checkTcp(task.healthTarget.toInt())
                StoredAutoStartTask.HEALTH_HTTP -> checkHttp(task.healthTarget)
                StoredAutoStartTask.HEALTH_COMMAND -> checkCommand(context, task)
                else -> null
            }
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            error.message?.takeIf { it.isNotBlank() } ?: error.javaClass.simpleName
        }?.take(MAX_ERROR_LENGTH)
    }

    private fun checkTcp(port: Int): String? {
        Socket().use { it.connect(InetSocketAddress("127.0.0.1", port), NETWORK_TIMEOUT_MS) }
        return null
    }

    private fun checkHttp(url: String): String? {
        val connection = URL(url).openConnection() as HttpURLConnection
        return try {
            connection.connectTimeout = NETWORK_TIMEOUT_MS
            connection.readTimeout = NETWORK_TIMEOUT_MS
            connection.responseCode.takeIf { it !in 200..399 }?.let { "HTTP $it" }
        } finally {
            connection.disconnect()
        }
    }

    private suspend fun checkCommand(context: Context, task: StoredAutoStartTask): String? {
        val result = EmbeddedTerminalRuntime.executeCommand(
            context = context,
            command = task.healthTarget,
            workingDirectory = task.workingDirectory,
            timeoutSeconds = COMMAND_TIMEOUT_SECONDS
        )
        return if (result.success) null else "exit ${result.exitCode ?: "?"}: ${result.output.trim()}"
    }
}
