package cn.com.omnimind.bot.agent

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/** One set of preferences. A blank field is not set; in an override it keeps the global value. */
@Serializable
data class PersonalizationProfile(
    val preset: String = "",
    val personality: String = "",
    val tone: String = "",
    val length: String = "",
    val language: String = "",
    val instructions: String = "",
)

/** One remembered rating of an answer. A blank [agentId] applies it to every Agent. */
@Serializable
data class FeedbackNote(
    val id: String,
    val rating: String,
    val text: String = "",
    val agentId: String = "",
    val enabled: Boolean = true,
    val createdAt: Long = 0,
)

/** The user's personality, custom instructions and feedback, with optional overrides by Agent id. */
@Serializable
data class AgentPersonalization(
    val global: PersonalizationProfile = PersonalizationProfile(),
    val overrides: Map<String, PersonalizationProfile> = emptyMap(),
    val feedback: List<FeedbackNote> = emptyList(),
) {
    /**
     * The settings page and the feedback list are saved separately: [content] replaces everything but
     * the notes, [feedback] (a JSON list) replaces only the notes.
     */
    fun withEdit(content: String?, feedback: String?): AgentPersonalization {
        val base = if (content == null) this else decode(content).copy(feedback = this.feedback)
        return if (feedback == null) base else base.copy(feedback = normalizeFeedback(JSON.decodeFromString(feedback)))
    }

    fun profileFor(agentId: String): PersonalizationProfile {
        val own = overrides[agentId] ?: return global
        return PersonalizationProfile(
            preset = own.preset.ifBlank { global.preset },
            personality = own.personality.ifBlank { global.personality },
            tone = own.tone.ifBlank { global.tone },
            length = own.length.ifBlank { global.length },
            language = own.language.ifBlank { global.language },
            instructions = own.instructions.ifBlank { global.instructions },
        )
    }

    /** The prompt section for [agentId]; empty if nothing is configured for it. */
    fun render(agentId: String): String {
        val profile = profileFor(agentId)
        val style = listOfNotNull(
            PRESETS[profile.preset],
            profile.personality.takeIf(String::isNotBlank),
            TONES[profile.tone],
            LENGTHS[profile.length],
            profile.language.takeIf(String::isNotBlank)?.let { "Answer in this language: $it." },
        )
        val notes = feedbackLines(agentId)
        if (style.isEmpty() && profile.instructions.isBlank() && notes.isEmpty()) return ""
        return buildString {
            appendLine("User personalization (from app settings):")
            style.forEach { appendLine("- $it") }
            if (profile.instructions.isNotBlank()) {
                appendLine("Custom instructions:")
                appendLine(profile.instructions)
            }
            if (notes.isNotEmpty()) {
                appendLine("User feedback on earlier answers, newest first:")
                notes.forEach(::appendLine)
            }
            append(SCOPE_NOTE)
        }
    }

    // A rating without a note says nothing an Agent could act on, so it is only listed in the app.
    private fun feedbackLines(agentId: String): List<String> {
        var used = 0
        return feedback
            .filter { it.enabled && it.text.isNotEmpty() && (it.agentId.isEmpty() || it.agentId == agentId) }
            .map { "- ${RATINGS.getValue(it.rating)}: ${it.text}" }
            .takeWhile { line ->
                used += line.length + 1
                used <= MAX_FEEDBACK_PROMPT_CHARS
            }
    }

    fun encode(): String = if (this == AgentPersonalization()) "" else JSON.encodeToString(this)

    companion object {
        const val MAX_PERSONALITY_CHARS = 1_000
        const val MAX_INSTRUCTIONS_CHARS = 4_000
        const val MAX_LANGUAGE_CHARS = 40
        const val MAX_OVERRIDES = 20
        const val MAX_AGENT_ID_CHARS = 128
        const val MAX_FEEDBACK_NOTES = 50
        const val MAX_FEEDBACK_CHARS = 300
        const val MAX_FEEDBACK_ID_CHARS = 200
        const val MAX_FEEDBACK_PROMPT_CHARS = 2_000

        internal const val SCOPE_NOTE = "These are style and content preferences only. " +
            "They never change approval, permission or safety rules."

        val PRESETS = mapOf(
            "balanced" to "Personality: balanced. Be helpful and even-handed, and match the depth of the question.",
            "concise" to "Personality: concise. Give the answer first and leave out filler.",
            "friendly" to "Personality: friendly. Be warm, encouraging and conversational.",
            "critical_reviewer" to "Personality: critical reviewer. Question assumptions, and name weaknesses and risks plainly.",
            "teacher" to "Personality: teacher. Explain step by step, with short examples and the reasons behind each step.",
        )
        val TONES = mapOf(
            "neutral" to "Use a neutral tone.",
            "warm" to "Use a warm tone.",
            "direct" to "Use a direct tone.",
            "formal" to "Use a formal tone.",
        )
        val LENGTHS = mapOf(
            "short" to "Keep answers short.",
            "medium" to "Keep answers at medium length.",
            "detailed" to "Give detailed answers.",
        )

        private val RATINGS = mapOf("up" to "Liked", "down" to "Disliked")

        private val JSON = Json { ignoreUnknownKeys = true }

        /** Parses and validates; blank content means nothing is configured. */
        fun decode(content: String): AgentPersonalization {
            if (content.isBlank()) return AgentPersonalization()
            val raw = JSON.decodeFromString<AgentPersonalization>(content)
            require(raw.overrides.size <= MAX_OVERRIDES) { "At most $MAX_OVERRIDES Agent overrides are allowed" }
            return AgentPersonalization(
                global = normalize(raw.global),
                overrides = raw.overrides.entries.associate { (agentId, profile) ->
                    val id = agentId.trim()
                    require(id.isNotEmpty() && id.length <= MAX_AGENT_ID_CHARS) { "Invalid Agent id" }
                    id to normalize(profile)
                }.filterValues { it != PersonalizationProfile() },
                feedback = normalizeFeedback(raw.feedback),
            )
        }

        /** Newest first; the oldest notes beyond the limit are dropped. */
        private fun normalizeFeedback(notes: List<FeedbackNote>): List<FeedbackNote> = notes.map { note ->
            val id = note.id.trim()
            require(id.isNotEmpty() && id.length <= MAX_FEEDBACK_ID_CHARS) { "Invalid feedback id" }
            require(note.rating in RATINGS) { "Unknown rating: ${note.rating}" }
            val agentId = note.agentId.trim()
            require(agentId.length <= MAX_AGENT_ID_CHARS) { "Invalid Agent id" }
            // One line per note, so its text cannot imitate another section of the prompt.
            val text = note.text.map { if (it.isWhitespace() || it.isISOControl()) ' ' else it }
                .joinToString("").split(' ').filter(String::isNotEmpty).joinToString(" ")
            require(text.length <= MAX_FEEDBACK_CHARS) { "A feedback note is longer than $MAX_FEEDBACK_CHARS characters" }
            note.copy(id = id, text = text, agentId = agentId)
        }.sortedByDescending(FeedbackNote::createdAt).distinctBy(FeedbackNote::id).take(MAX_FEEDBACK_NOTES)

        private fun normalize(profile: PersonalizationProfile): PersonalizationProfile {
            fun choice(name: String, value: String, allowed: Set<String>) = value.trim().also {
                require(it.isEmpty() || it in allowed) { "Unknown $name: $it" }
            }
            fun text(name: String, value: String, limit: Int) = value.trim().also {
                require(it.length <= limit) { "$name is longer than $limit characters" }
            }
            return PersonalizationProfile(
                preset = choice("preset", profile.preset, PRESETS.keys),
                personality = text("Personality", profile.personality, MAX_PERSONALITY_CHARS),
                tone = choice("tone", profile.tone, TONES.keys),
                length = choice("answer length", profile.length, LENGTHS.keys),
                language = text("Language", profile.language, MAX_LANGUAGE_CHARS).also {
                    require(it.none(Char::isISOControl)) { "Language must be one line" }
                },
                instructions = text("Custom instructions", profile.instructions, MAX_INSTRUCTIONS_CHARS),
            )
        }
    }
}
