package cn.com.omnimind.bot.agent.runtime

import com.agentclientprotocol.model.CreateElicitationRequest
import com.agentclientprotocol.rpc.ACPJson
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Test

/** The question sheet reads the choices, their order and the option descriptions from the forwarded request. */
class AcpElicitationFormTest {
    @Test
    fun `a question form reaches the UI with choices order and meta`() {
        val sent = Json.parseToJsonElement(
            """{"sessionId":"s","mode":"form","message":"2 questions","requestedSchema":{"type":"object","properties":{
            "q1":{"type":"string","title":"Database","description":"Which db?","oneOf":[{"const":"Postgres","title":"Postgres"},{"const":"SQLite","title":"SQLite"}]},
            "q1_custom":{"type":"string","title":"Other"},
            "q2":{"type":"array","title":"Extras","description":"Which extras?","items":{"anyOf":[{"const":"Auth","title":"Auth"},{"const":"Cache","title":"Cache"}]}},
            "q2_custom":{"type":"string","title":"Other"}},"required":[]},
            "_meta":{"omnibot/questions":[{"qid":"q1","descriptions":["use Postgres","use SQLite"]}]}}"""
        ).jsonObject
        val request = ACPJson.decodeFromJsonElement(CreateElicitationRequest.serializer(), sent)

        val forwarded = Json.encodeToJsonElement(CreateElicitationRequest.serializer(), request).jsonObject

        val before = sent.getValue("requestedSchema").jsonObject.getValue("properties").jsonObject
        val after = forwarded.getValue("requestedSchema").jsonObject.getValue("properties").jsonObject
        assertEquals(before.keys.toList(), after.keys.toList())
        assertEquals(before.getValue("q1").jsonObject["oneOf"], after.getValue("q1").jsonObject["oneOf"])
        assertEquals(before.getValue("q2").jsonObject["items"], after.getValue("q2").jsonObject["items"])
        assertEquals(sent["_meta"], forwarded["_meta"])
    }
}
