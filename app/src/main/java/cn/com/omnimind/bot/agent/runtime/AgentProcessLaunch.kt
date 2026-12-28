package cn.com.omnimind.bot.agent.runtime

import kotlinx.coroutines.delay

/** An additional process stops when no chat needed it for this long. */
internal const val ADDITIONAL_PROCESS_IDLE_MS = 10 * 60_000L

/** What a process was launched with, or what a chat needs from the launch of its process. */
internal data class AgentProcessLaunch(
    val selection: AgentModelSelection?,
    /** As requested: null means the default of the Agent. */
    val contextLimit: Int?,
    /** Every Provider that the process serves; null when that is not known, which excludes nothing. */
    val providerIds: Set<String>?,
    val needsProvider: Boolean = false,
    val needsLimit: Boolean = false,
    val needsModel: Boolean = false,
) {
    fun serves(needs: AgentProcessLaunch): Boolean =
        (!needs.needsProvider || providerIds == null || needs.selection == null ||
            needs.selection.providerProfileId in providerIds) &&
            (!needs.needsLimit || needs.contextLimit == contextLimit) &&
            (!needs.needsModel || needs.selection == selection)
}

/** The primary process has the id of its Agent as key, an additional one a number after it. */
internal fun isProcessOf(agentId: String, key: String): Boolean = key == agentId || key.startsWith("$agentId#")

internal fun nextProcessKey(agentId: String, isTaken: (String) -> Boolean): String =
    generateSequence(2) { it + 1 }.map { "$agentId#$it" }.first { !isTaken(it) }

/** The name of the process in the file system; the number keeps it unique. */
internal fun additionalProcessId(key: String): String = key.replace('#', '-')

/** Returns after [stop] succeeded, which is tried when nothing used the process for [idleMs]. */
internal suspend fun stopAfterIdle(
    isBusy: () -> Boolean,
    uses: () -> Int,
    stop: suspend () -> Boolean,
    idleMs: Long = ADDITIONAL_PROCESS_IDLE_MS,
    pollMs: Long = 30_000L,
) {
    var idle = 0L
    var seen = uses()
    while (true) {
        delay(pollMs)
        val now = uses()
        idle = if (isBusy() || now != seen) 0L else idle + pollMs
        seen = now
        if (idle >= idleMs && stop()) return
    }
}
