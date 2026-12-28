package cn.com.omnimind.bot.agent.runtime

/**
 * One process of an Agent, as seen by the chat that asks for one. [fits] is false for a process that
 * must be launched again before it can serve the chat, also when it does not run.
 */
internal data class AgentProcessCandidate(
    val key: String,
    val holdsTurn: Boolean,
    val holdsSession: Boolean,
    val fits: Boolean,
    val usedByOthers: Boolean,
)

/**
 * The process for one request of a chat. A chat with an active turn stays where it is, and a process that
 * others use is chosen only when it [AgentProcessCandidate.fits]. [candidates] has the running and the
 * reserved processes; the Agent always has a primary one, even when it is not in the list.
 */
internal fun chooseAgentProcess(
    primaryKey: String,
    candidates: List<AgentProcessCandidate>,
    newKey: () -> String,
): String {
    fun AgentProcessCandidate.canServe() = fits || !usedByOthers
    candidates.firstOrNull { it.holdsTurn }?.let { return it.key }
    candidates.firstOrNull { it.holdsSession && it.canServe() }?.let { return it.key }
    val primary = candidates.firstOrNull { it.key == primaryKey }
    if (primary == null || primary.canServe()) return primaryKey
    val additional = candidates.filter { it.key != primaryKey }
    return (additional.firstOrNull { it.fits } ?: additional.firstOrNull { !it.usedByOthers })?.key ?: newKey()
}

/** What the manager knows about a process before it asks for a reservation. */
internal class AgentProcessView<N>(
    val key: String,
    /** What the process runs with; null while it is not connected. */
    val launchedWith: N?,
    val hasActiveTurns: Boolean,
    val holdsTurn: Boolean,
    val holdsSession: Boolean,
)

/**
 * Chooses and reserves in one step, so two chats never take the same process for different launches. It
 * only reads and writes memory: a chat never waits here for the launch of another one. [N] is what a chat
 * needs from a launch, and [fits] tells whether a process launched with the first can serve the second.
 */
internal class AgentProcessReservations<N : Any>(private val fits: (launchedWith: N, needs: N) -> Boolean) {
    private val users = HashMap<String, Int>()
    /** The launch that a reservation decided on, until [launched] or the last [release]. */
    private val planned = HashMap<String, N>()
    private val stopping = HashSet<String>()
    private val uses = HashMap<String, Int>()

    /**
     * [views] is read under the lock. [held] is the process that this request has reserved already: its own
     * use does not count, and the reservation moves to the result.
     */
    @Synchronized
    fun reserve(
        primaryKey: String,
        needs: N,
        held: String? = null,
        newKey: () -> String,
        views: () -> List<AgentProcessView<N>>,
    ): String {
        val running = views()
        val candidates = running.filter { it.key !in stopping }.map { view ->
            val others = usersOf(view.key) - (if (view.key == held) 1 else 0)
            val launch = planned[view.key] ?: view.launchedWith
            AgentProcessCandidate(
                key = view.key,
                holdsTurn = view.holdsTurn,
                holdsSession = view.holdsSession,
                fits = launch != null && fits(launch, needs),
                usedByOthers = view.hasActiveTurns || others > 0,
            )
        }
        // Reserved by another chat, but its runtime does not exist yet.
        val pending = (users.keys - running.map { it.key }.toSet()).map { key ->
            AgentProcessCandidate(
                key, holdsTurn = false, holdsSession = false,
                fits = planned[key]?.let { fits(it, needs) } == true,
                usedByOthers = usersOf(key) - (if (key == held) 1 else 0) > 0,
            )
        }
        val all = candidates + pending
        val chosen = chooseAgentProcess(primaryKey, all, newKey)
        val candidate = all.firstOrNull { it.key == chosen }
        if (candidate?.holdsTurn != true && candidate?.fits != true) planned[chosen] = needs
        hold(chosen)
        held?.let(::release)
        return chosen
    }

    /** For an Agent that has only its primary process. */
    @Synchronized
    fun hold(key: String) {
        users.merge(key, 1, Int::plus)
        uses.merge(key, 1, Int::plus)
    }

    /** The launch that the process still needs before it can serve its reservations. */
    @Synchronized
    fun planned(key: String): N? = planned[key]

    /** Grows with every reservation. */
    @Synchronized
    fun usesOf(key: String): Int = uses[key] ?: 0

    /** The process now runs with the planned launch, and the manager reports it as launchedWith. */
    @Synchronized
    fun launched(key: String) {
        planned.remove(key)
    }

    @Synchronized
    fun release(key: String) {
        val left = usersOf(key) - 1
        if (left > 0) users[key] = left
        else {
            users.remove(key)
            planned.remove(key)
        }
    }

    @Synchronized
    fun usersOf(key: String): Int = users[key] ?: 0

    /**
     * For additional processes. Runs [stop] when no request and no turn needs the process. No chat can
     * take the process while it stops. False when it is in use or already stopping.
     */
    suspend fun stopIfUnused(key: String, hasActiveTurns: () -> Boolean, stop: suspend () -> Unit): Boolean {
        synchronized(this) {
            if (usersOf(key) > 0 || hasActiveTurns() || !stopping.add(key)) return false
        }
        try {
            stop()
        } finally {
            synchronized(this) { stopping.remove(key) }
        }
        return true
    }
}
