package cn.com.omnimind.bot.agent.runtime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ConversationModelSelectionTest {
    @Test
    fun `each conversation reads only its own provider and model`() {
        val json = """{"7":{"conversationId":7,"providerProfileId":"one","modelId":"a"},
            "8":{"conversationId":8,"providerProfileId":"two","modelId":"b/c"},"9":{"modelId":"a"}}"""
        assertEquals(AgentModelSelection("one", "a"), ConversationModelSelections.parse(json, 7))
        assertEquals(AgentModelSelection("two", "b/c"), ConversationModelSelections.parse(json, 8))
        for (id in listOf(9L, 10L)) assertNull(ConversationModelSelections.parse(json, id))
        for (broken in listOf(null, "", "[]", "{")) assertNull(ConversationModelSelections.parse(broken, 7))
    }

    @Test
    fun `a process is replaced only for a provider that it was not launched with`() {
        val wanted = AgentModelSelection("two", "m")
        assertTrue(needsProviderRelaunch(setOf("one"), wanted))
        assertFalse(needsProviderRelaunch(setOf("one", "two"), wanted))
        assertFalse(needsProviderRelaunch(setOf("two"), wanted))
        assertFalse(needsProviderRelaunch(null, wanted))
        assertFalse(needsProviderRelaunch(setOf("one"), null))
    }
}
