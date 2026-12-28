package cn.com.omnimind.bot.agent.runtime

import java.util.concurrent.Callable
import java.util.concurrent.CyclicBarrier
import java.util.concurrent.Executors
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AgentProcessReservationsTest {
    private val primary = "agent"
    private val reservations = AgentProcessReservations<String> { launched, needs -> launched == needs }

    private fun process(
        key: String, turn: Boolean = false, session: Boolean = false, fits: Boolean = false, used: Boolean = false,
    ) = AgentProcessCandidate(key, holdsTurn = turn, holdsSession = session, fits = fits, usedByOthers = used)

    private fun view(
        key: String, launched: String?, active: Boolean = false, turn: Boolean = false, session: Boolean = false,
    ) = AgentProcessView(key, launched, hasActiveTurns = active, holdsTurn = turn, holdsSession = session)

    private fun choose(vararg processes: AgentProcessCandidate) =
        chooseAgentProcess(primary, processes.toList()) { "new" }

    private fun reserve(needs: String, vararg views: AgentProcessView<String>, held: String? = null) =
        reservations.reserve(primary, needs, held, newKey = { "new" }) { views.toList() }

    @Test fun aChatWithAnActiveTurnIsNeverMoved() {
        assertEquals("extra", choose(process(primary, fits = true), process("extra", turn = true, used = true)))
    }

    @Test fun aChatStaysWithItsSessionWhileThatProcessCanServeIt() {
        val free = process(primary, fits = true)
        assertEquals("extra", choose(free, process("extra", session = true, fits = true, used = true)))
        assertEquals("extra", choose(free, process("extra", session = true)))
        assertEquals(primary, choose(free, process("extra", session = true, used = true)))
    }

    @Test fun anAdditionalProcessIsOnlyForAPrimaryThatOthersUse() {
        val busy = process(primary, used = true)
        assertEquals(primary, choose())
        assertEquals(primary, choose(process(primary), process("extra", fits = true)))
        assertEquals("fits", choose(busy, process("unused"), process("fits", fits = true, used = true)))
        assertEquals("unused", choose(busy, process("busy", used = true), process("unused")))
        assertEquals("new", choose(busy, process("busy", used = true)))
    }

    @Test fun aReplyOnOneProviderSendsAnotherProviderToANewProcess() {
        assertEquals("new", reserve("two", view(primary, "one", active = true)))
        assertEquals(primary, reserve("one", view(primary, "one", active = true)))
    }

    @Test fun chatsThatNeedTheSameLaunchShareTheOneThatIsStillStarting() {
        assertEquals(primary, reserve("one"))
        assertEquals(primary, reserve("one"))
        assertEquals("new", reserve("two"))
        assertEquals("new", reserve("two", view(primary, null)))
    }

    @Test fun aRequestThatMustRelaunchMovesOnlyWhenOthersUseItsProcess() {
        assertEquals(primary, reserve("one", view(primary, "one")))
        assertEquals(primary, reserve("two", view(primary, "one"), held = primary))
        assertEquals(1, reservations.usersOf(primary))
        reservations.launched(primary)
        assertEquals(primary, reserve("two", view(primary, "two")))
        assertEquals("new", reserve("three", view(primary, "two"), held = primary))
        assertEquals(1, reservations.usersOf(primary))
        assertEquals(1, reservations.usersOf("new"))
    }

    @Test fun aFailedLaunchLeavesNoPlanBehind() {
        reserve("two", view(primary, "one"))
        reservations.release(primary)
        assertEquals(0, reservations.usersOf(primary))
        assertEquals("new", reserve("two", view(primary, "one", active = true)))
    }

    @Test fun twoChatsAtTheSameMomentNeverTakeOneProcessForDifferentLaunches() {
        val pool = Executors.newFixedThreadPool(2)
        try {
            repeat(500) {
                val shared = AgentProcessReservations<String> { launched, needs -> launched == needs }
                val barrier = CyclicBarrier(2)
                val (first, second) = listOf("two", "three").map { needs ->
                    pool.submit(Callable {
                        barrier.await()
                        shared.reserve(primary, needs, newKey = { "new" }) { listOf(view(primary, "one")) }
                    })
                }.map { it.get() }
                assertNotEquals(first, second)
            }
        } finally {
            pool.shutdownNow()
        }
    }

    @Test fun anIdleStopNeverTakesAProcessThatAChatReservedOrAnswersIn() = runBlocking {
        var stops = 0
        val extra = view("extra", "two")
        reserve("two", view(primary, "one", active = true), extra)
        assertFalse(reservations.stopIfUnused("extra", { false }) { stops++ })
        reservations.release("extra")
        assertFalse(reservations.stopIfUnused("extra", { true }) { stops++ })
        assertEquals(0, stops)
        assertTrue(reservations.stopIfUnused("extra", { false }) {
            stops++
            // A chat that asks during the stop does not get the process that goes away.
            assertEquals("new", reserve("two", view(primary, "one", active = true), extra))
        })
        assertEquals(1, stops)
    }
}
