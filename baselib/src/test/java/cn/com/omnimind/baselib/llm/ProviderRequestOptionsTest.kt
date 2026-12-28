package cn.com.omnimind.baselib.llm

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import okhttp3.OkHttpClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class ProviderRequestOptionsTest {
    private val base = """{"model":"m","temperature":0.5,"options":{"a":1}}"""

    @Test
    fun unsetOptionsLeaveBodyAndClientUntouched() {
        val spaced = """{ "model": "m",  "n": 1.0 }"""
        val payload = Json.parseToJsonElement(spaced).jsonObject
        val client = OkHttpClient()
        val unset = ProviderRequestOptions(extraBody = " {} ").validated()
        assertTrue(unset.isEmpty())
        assertSame(spaced, unset.mergeInto(spaced, anthropic = true))
        assertSame(payload, unset.mergeInto(payload))
        assertSame(client, unset.applyTimeout(client))
    }

    @Test
    fun extraBodyIsMergedShallowly() {
        val options = ProviderRequestOptions(
            extraBody = """{"options":{"b":2},"temperature":null,"seed":12345678901234567890}"""
        ).validated()
        assertEquals(
            """{"model":"m","temperature":null,"options":{"b":2},"seed":12345678901234567890}""",
            options.mergeInto(base)
        )
    }

    @Test
    fun anthropicDropsSamplingOnlyWhileThinkingIsOn() {
        val on = ProviderRequestOptions(
            extraBody = """{"thinking":{"type":"enabled","budget_tokens":1024},"top_p":0.9,"top_k":5}"""
        )
        assertEquals(
            """{"model":"m","options":{"a":1},"thinking":{"type":"enabled","budget_tokens":1024}}""",
            on.mergeInto(base, anthropic = true)
        )
        assertTrue(on.mergeInto(base).contains("top_k"))
        val off = ProviderRequestOptions(extraBody = """{"thinking":{"type":"disabled"},"top_k":5}""")
        assertTrue(off.mergeInto(base, anthropic = true).contains("\"temperature\":0.5"))
    }

    @Test
    fun reservedKeysAndLooseJsonAreRejectedWithoutQuotingTheInput() {
        val reserved = listOf("model", "messages", "stream", "tools", "input", "instructions", "system")
            .map { """{"$it":"sentinel"}""" }
        val malformed = listOf(
            "[]", "1", "sentinel", "{'a':1}", "{a:1}", """{"a":1,}""", """{"a":sentinel}""",
            """{"a":[NaN]}""", """{"a":01}""", """{"a":1} x""", """{"a":1""",
        )
        (reserved + malformed).forEach { text ->
            val error = assertThrows(text, IllegalArgumentException::class.java) {
                ProviderRequestOptions(extraBody = text).validated()
            }
            assertFalse(error.message.orEmpty().contains("sentinel"))
        }
    }

    @Test
    fun rangesAndChannelTypesAreChecked() {
        listOf(1, 3600).forEach { ProviderRequestOptions(timeoutSeconds = it).validated() }
        listOf(0, 5).forEach { ProviderRequestOptions(maxRetries = it).validated() }
        listOf(
            mapOf("timeoutSeconds" to 0), mapOf("timeoutSeconds" to 3601),
            mapOf("maxRetries" to -1), mapOf("maxRetries" to 6),
            mapOf("maxRetries" to 1.5), mapOf("timeoutSeconds" to 4294967297L),
            mapOf("extraBody" to mapOf("a" to 1)),
        ).forEach { raw ->
            assertThrows("$raw", IllegalArgumentException::class.java) {
                ProviderRequestOptions.fromMap(raw)
            }
        }
        assertEquals(
            ProviderRequestOptions("""{"a":1}""", 30, 0),
            ProviderRequestOptions.fromMap(
                mapOf("extraBody" to """{ "a": 1 }""", "timeoutSeconds" to 30L, "maxRetries" to 0)
            )
        )
    }

    @Test
    fun timeoutAppliesToConnectWriteAndReadOnASharedPool() {
        val client = OkHttpClient()
        val tuned = ProviderRequestOptions(timeoutSeconds = 7).applyTimeout(client)
        assertEquals(
            listOf(7000, 7000, 7000),
            listOf(tuned.connectTimeoutMillis, tuned.writeTimeoutMillis, tuned.readTimeoutMillis)
        )
        assertSame(client.connectionPool, tuned.connectionPool)
    }

    @Test
    fun profileStorageRoundTripsOptionsAndOmitsUnsetOnes() {
        val options = ProviderRequestOptions("""{"seed":1}""", 90, 4)
        val profile = ModelProviderProfile(
            id = "p", name = "P", baseUrl = "https://example.com/v1", requestOptions = options
        )
        val raw = ModelProviderConfigStore.encodeProfilesMetadataJson(listOf(profile))
        val stored = ModelProviderConfigStore.decodeProfilesJson(raw).single()
        assertEquals(options.copy(extraBody = null), stored.requestOptions)
        assertEquals(
            options,
            ModelProviderConfigStore.mergeProfileSecrets(
                stored, ModelProviderSecrets(extraBody = options.extraBody)
            ).requestOptions
        )
        val unset = ModelProviderConfigStore.encodeProfilesJson(
            listOf(profile.copy(requestOptions = ProviderRequestOptions()))
        )
        assertFalse(unset.contains("requestOptions"))
        assertTrue(ModelProviderConfigStore.decodeProfilesJson(unset).single().requestOptions.isEmpty())
    }

    @Test
    fun metadataJsonNeverContainsExtraBodyValues() {
        val profile = ModelProviderProfile(
            id = "p", name = "P", baseUrl = "https://example.com/v1",
            requestOptions = ProviderRequestOptions("""{"auth":"sentinel"}""", 90, 4)
        )
        val plaintext = ModelProviderConfigStore.encodeProfilesJson(listOf(profile))
        assertTrue(ModelProviderConfigStore.rawProfilesHasSecretFields(
            """[{"id":"p","requestOptions":{"extraBody":"{}"}}]"""
        ))
        listOf(
            ModelProviderConfigStore.encodeProfilesMetadataJson(listOf(profile)),
            ModelProviderConfigStore.sanitizeProfilesMetadataJson(plaintext)!!,
        ).forEach { metadata ->
            assertFalse(metadata.contains("sentinel"))
            assertFalse(metadata.contains("extraBody"))
            assertFalse(ModelProviderConfigStore.rawProfilesHasSecretFields(
                metadata.replace("\"apiKey\":\"\",", "").replace("\"customHeaders\":{},", "")
            ))
            assertTrue(metadata.contains("\"timeoutSeconds\":90"))
        }
    }

    @Test
    fun extraBodyIsDroppedWithTheOtherCredentials() {
        val secrets = ModelProviderSecrets(extraBody = """{"auth":"sentinel"}""")
        val unsafe = ModelProviderProfile(id = "p", name = "P", baseUrl = "file:///tmp/x")
        val oauth = ModelProviderProfile(
            id = "o", name = "O", sourceType = ChatGptOAuthProvider.SOURCE_TYPE
        )
        listOf(unsafe, oauth).forEach {
            assertEquals(
                null,
                ModelProviderConfigStore.mergeProfileSecrets(it, secrets).requestOptions.extraBody
            )
        }
    }

    @Test
    fun channelMapKeepsAbsentKeysAndHidesTheExtraBodyByDefault() {
        val existing = ProviderRequestOptions("""{"a":1}""", 30, 2)
        assertEquals(
            existing.copy(timeoutSeconds = null, maxRetries = 0),
            ProviderRequestOptions.fromMap(mapOf("timeoutSeconds" to null, "maxRetries" to 0), existing)
        )
        assertEquals(null, existing.toMap(includeExtraBody = false)["extraBody"])
        assertEquals(true, existing.toMap(includeExtraBody = false)["hasExtraBody"])
    }

    @Test
    fun invalidStoredFieldsAreDroppedWithoutLosingTheProfile() {
        val raw = """[{"id":"p","name":"P","requestOptions":
            {"extraBody":"{\"model\":\"x\"}","timeoutSeconds":9999,"maxRetries":3}}]"""
        assertEquals(
            ProviderRequestOptions(maxRetries = 3),
            ModelProviderConfigStore.decodeProfilesJson(raw).single().requestOptions
        )
    }
}
