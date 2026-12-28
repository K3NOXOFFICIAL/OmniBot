package cn.com.omnimind.bot.agent.runtime

import kotlinx.coroutines.delay

/**
 * Disconnects each runtime as soon as it has no active turn. [disconnect] returns
 * false when a turn started in the meantime, and the runtime keeps waiting.
 */
internal suspend fun disconnectWhenIdle(
    ids: List<String>,
    isBusy: (String) -> Boolean,
    disconnect: suspend (String) -> Boolean,
    pollMs: Long = 2_000,
) {
    var waiting = ids
    while (true) {
        val (busy, idle) = waiting.partition(isBusy)
        waiting = busy + idle.filterNot { disconnect(it) }
        if (waiting.isEmpty()) return
        delay(pollMs)
    }
}
