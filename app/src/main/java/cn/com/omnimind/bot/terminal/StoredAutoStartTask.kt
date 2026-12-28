package cn.com.omnimind.bot.terminal

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.net.URI

/** New fields need defaults that keep the behaviour of tasks stored before they existed. */
@Serializable
internal data class StoredAutoStartTask(
    val id: String,
    val name: String,
    val command: String,
    val workingDirectory: String? = null,
    val enabled: Boolean = true,
    val watchdog: Boolean = false,
    val restartDelaySeconds: Int = 5,
    val maxRestarts: Int = 5,
    val windowMinutes: Int = 10,
    val healthType: String = HEALTH_NONE,
    /** The TCP port, HTTP URL or command, depending on [healthType]. */
    val healthTarget: String = "",
    val healthIntervalSeconds: Int = 60,
    val healthFailureThreshold: Int = 3
) {
    val sessionId: String
        get() = "autostart_" + id.lowercase()
            .replace(Regex("[^a-z0-9]+"), "")
            .take(24)
            .ifEmpty { "task" }

    fun watchdogConfig() = WatchdogConfig(
        enabled = watchdog,
        restartDelayMs = restartDelaySeconds * 1_000L,
        maxRestarts = maxRestarts,
        windowMs = windowMinutes * 60_000L,
        hasHealthCheck = healthType != HEALTH_NONE,
        healthIntervalMs = healthIntervalSeconds * 1_000L,
        healthFailureThreshold = healthFailureThreshold
    )

    /** Trims the text fields and rejects values the watchdog cannot work with. */
    fun validated(): StoredAutoStartTask {
        val task = copy(
            name = name.trim(),
            command = command.trim(),
            workingDirectory = workingDirectory?.trim()?.takeIf { it.isNotEmpty() },
            healthTarget = healthTarget.trim()
        )
        require(task.name.isNotEmpty()) { t("名称不能为空", "The name cannot be empty") }
        require(task.command.isNotEmpty()) { t("命令不能为空", "The command cannot be empty") }
        requireRange(restartDelaySeconds, 1..300, "重启延迟（秒）", "The restart delay in seconds")
        requireRange(maxRestarts, 1..100, "最大重启次数", "The maximum number of restarts")
        requireRange(windowMinutes, 1..1440, "时间窗口（分钟）", "The time window in minutes")
        requireRange(healthIntervalSeconds, 30..86_400, "检查间隔（秒）", "The check interval in seconds")
        requireRange(healthFailureThreshold, 1..20, "失败阈值", "The failure threshold")
        when (healthType) {
            HEALTH_NONE -> Unit
            HEALTH_TCP -> require(task.healthTarget.toIntOrNull() in 1..65_535) {
                t("端口必须在 1 到 65535 之间", "The port must be between 1 and 65535")
            }
            HEALTH_HTTP -> require(isHttpUrl(task.healthTarget)) {
                t("请输入有效的 http 或 https 地址", "Enter a valid http or https URL")
            }
            HEALTH_COMMAND -> require(task.healthTarget.isNotEmpty()) {
                t("检查命令不能为空", "The check command cannot be empty")
            }
            else -> throw IllegalArgumentException(
                t("未知的健康检查类型：$healthType", "Unknown health check type: $healthType")
            )
        }
        return task
    }

    companion object {
        const val HEALTH_NONE = "none"
        const val HEALTH_TCP = "tcp"
        const val HEALTH_HTTP = "http"
        const val HEALTH_COMMAND = "command"

        private val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
        }

        fun decodeList(raw: String): List<StoredAutoStartTask> = json.decodeFromString(raw)

        fun encodeList(tasks: List<StoredAutoStartTask>): String = json.encodeToString(tasks)

        private fun isHttpUrl(value: String): Boolean = runCatching { URI(value) }.getOrNull()
            ?.let { it.scheme?.lowercase() in setOf("http", "https") && !it.host.isNullOrEmpty() } == true

        private fun requireRange(value: Int, range: IntRange, zh: String, en: String) =
            require(value in range) {
                t(
                    "${zh}必须在 ${range.first} 到 ${range.last} 之间",
                    "$en must be between ${range.first} and ${range.last}"
                )
            }
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
