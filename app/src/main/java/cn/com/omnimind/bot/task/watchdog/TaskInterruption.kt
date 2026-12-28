package cn.com.omnimind.bot.task.watchdog

import cn.com.omnimind.bot.agent.AgentRuntimeErrorSupport
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.TimeoutCancellationException

/** Tells an end that the task did not choose from a finished, refused or stopped one. */
internal object TaskInterruption {
    private val interruptedKinds = setOf(
        AgentRuntimeErrorSupport.AGENT_PROCESS_EXITED,
        AgentRuntimeErrorSupport.HARNESS_PREPARATION_IN_PROGRESS,
        AgentRuntimeErrorSupport.PROVIDER_RATE_LIMITED,
        AgentRuntimeErrorSupport.PROVIDER_REQUEST_LIMITED,
        AgentRuntimeErrorSupport.PROVIDER_REQUEST_TIMEOUT,
        AgentRuntimeErrorSupport.PROVIDER_SERVICE_UNAVAILABLE,
        AgentRuntimeErrorSupport.PROVIDER_STREAM_IDLE_TIMEOUT,
        AgentRuntimeErrorSupport.PROVIDER_STREAM_INTERRUPTED,
        AgentRuntimeErrorSupport.PROVIDER_TOOL_CALL_INCOMPLETE,
    )

    /** Set by the runtime when the app itself closed the Agent, for example for a changed setting. */
    const val BY_HOST = "interruptedByHost"

    // These win: they often come with a status that alone looks temporary.
    private val permanentText = Regex(
        "insufficient[_ ](?:quota|balance|credit)|quota[_ ](?:exceeded|exhausted)|billing|credit balance|" +
            "invalid[_ ]api[_ ]key|authentication[_ ](?:error|failed)|unauthorized",
        RegexOption.IGNORE_CASE,
    )

    // The start of an Agent that already worked on the task.
    private val failedRestart = Regex("ACP process exited", RegexOption.IGNORE_CASE)

    /** The Agent stopped at a limit of one prompt, not at the end of its work. */
    private val limitReasons = setOf("max_tokens", "max_turn_requests")

    // External Agents report their provider errors as plain text.
    private val interruptedText = Regex(
        listOf(
            "connection (?:error|reset|refused|closed|abort|lost)", "software caused connection abort",
            "unable to resolve host", "network is unreachable", "failed to connect", "fetch failed",
            "socket (?:closed|hang up)", "broken pipe", "unexpected end of stream", "stream ?(?:stalled|was reset)",
            "closed before completion", "bridge disconnected", "timed? ?out", "overloaded", "too many requests",
            "service unavailable", "bad gateway", "usage limit", "hit your limit", "econnreset", "etimedout", "enotfound", "eai_again",
            "(?:error|status|http|code)[ :(=]*(?:429|5\\d\\d)\\b",
        ).joinToString("|"),
        RegexOption.IGNORE_CASE,
    )

    fun isInterrupted(result: Map<*, *>): Boolean {
        val status = (result["stopReason"] ?: result["status"])?.toString()?.lowercase()
        if (status in limitReasons || result[BY_HOST] == true) return true
        val error = result["error"]?.toString() ?: return false
        return isInterrupted(result["failureKind"]?.toString(), error)
    }

    /** A continuation also waits for a busy Agent and for one that dies while it starts. */
    fun isInterrupted(error: Throwable, isResume: Boolean = false): Boolean {
        if (error is TimeoutCancellationException) return true
        if (error is CancellationException) return false
        val text = generateSequence(error) { it.cause }.take(16).joinToString("; ") { it.message.orEmpty() }
        if (isResume && (AgentRuntimeErrorSupport.isAcpSessionBusy(error) || failedRestart.containsMatchIn(text))) return true
        return isInterrupted(AgentRuntimeErrorSupport.failureKind(error), text)
    }

    private fun isInterrupted(kind: String?, text: String): Boolean = when {
        kind != null -> kind in interruptedKinds
        permanentText.containsMatchIn(text) -> false
        else -> interruptedText.containsMatchIn(text)
    }
}
