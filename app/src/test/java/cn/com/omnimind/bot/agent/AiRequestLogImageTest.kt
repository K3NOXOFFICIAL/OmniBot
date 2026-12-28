package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.llm.AiRequestLogEntry
import cn.com.omnimind.baselib.llm.AiRequestLogStore
import com.google.gson.JsonParser
import com.tencent.mmkv.MMKV
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.anyString
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = android.app.Application::class, manifest = Config.NONE)
class AiRequestLogImageTest {
    @Test
    fun picturesOfEveryProviderFormatStayOutOfTheSavedRequestLog() {
        val picture = "/9j/" + "Ab+/9".repeat(40_000) + "=="
        val store = Mockito.mock(MMKV::class.java)
        var saved = ""
        Mockito.`when`(store.encode(anyString(), anyString())).thenAnswer { saved = it.getArgument(1); true }
        val nested = JSONObject().put("url", "data:image/jpeg;base64,$picture").toString()
        val request = JSONObject()
            .put("openai", "data:image/jpeg;base64,$picture")
            .put("anthropic", JSONObject().put("type", "base64").put("data", picture))
            .put("nested", nested)
            .put("text", "keep me")
        Mockito.mockStatic(MMKV::class.java).use { mmkv ->
            mmkv.`when`<MMKV> { MMKV.defaultMMKV() }.thenReturn(store)
            AiRequestLogStore.append(AiRequestLogEntry(
                label = "chat", model = "m", protocolType = "p", url = "u", method = "POST", stream = true, success = true,
                requestJson = AiRequestLogStore.prettyJsonOrRaw(request.toString()), responseJson = "",
            ))
        }
        assertFalse(saved.contains("Ab+"))
        val logged = JSONObject(JsonParser.parseString(saved).asJsonArray[0].asJsonObject["requestJson"].asString)
        assertEquals("keep me", logged.getString("text"))
        assertEquals("[image data not saved]", logged.getJSONObject("anthropic").getString("data"))
        assertEquals("data:image/jpeg;base64,[image data not saved]", JSONObject(logged.getString("nested")).getString("url"))
    }
}
