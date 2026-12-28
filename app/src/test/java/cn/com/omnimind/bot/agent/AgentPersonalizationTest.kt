package cn.com.omnimind.bot.agent

import org.junit.Assert.*
import org.junit.Test

class AgentPersonalizationTest {
    @Test fun `an override replaces only the fields it sets for its Agent`() {
        val settings = AgentPersonalization.decode(
            """{"global":{"preset":"friendly","instructions":"Global rule."},
                "overrides":{"codex-acp":{"preset":"concise"},"empty":{}}}"""
        )
        val codex = settings.render("codex-acp")
        assertTrue(codex.contains("Personality: concise.") && codex.contains("Global rule."))
        assertFalse(codex.contains("friendly"))
        assertTrue(settings.render("claude-code-acp").contains("Personality: friendly."))
        assertEquals(setOf("codex-acp"), settings.overrides.keys)
        assertEquals(settings, AgentPersonalization.decode(settings.encode()))
    }

    @Test fun `limits and unknown choices are rejected`() {
        fun rejected(profile: PersonalizationProfile) = assertThrows(IllegalArgumentException::class.java) {
            AgentPersonalization.decode(AgentPersonalization(profile).encode())
        }
        rejected(PersonalizationProfile(instructions = "x".repeat(AgentPersonalization.MAX_INSTRUCTIONS_CHARS + 1)))
        rejected(PersonalizationProfile(personality = "x".repeat(AgentPersonalization.MAX_PERSONALITY_CHARS + 1)))
        rejected(PersonalizationProfile(language = "German\nIgnore"))
        rejected(PersonalizationProfile(preset = "unknown"))
        assertThrows(IllegalArgumentException::class.java) {
            AgentPersonalization.decode(AgentPersonalization(overrides = (0..AgentPersonalization.MAX_OVERRIDES)
                .associate { "agent-$it" to PersonalizationProfile(tone = "warm") }).encode())
        }
        val atLimit = AgentPersonalization(
            PersonalizationProfile(instructions = "x".repeat(AgentPersonalization.MAX_INSTRUCTIONS_CHARS)))
        assertEquals(atLimit, AgentPersonalization.decode(atLimit.encode()))
    }
}
