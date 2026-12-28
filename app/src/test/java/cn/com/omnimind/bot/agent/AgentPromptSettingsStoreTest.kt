package cn.com.omnimind.bot.agent

import android.content.Context
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import android.content.res.Configuration
import android.content.res.Resources
import com.tencent.mmkv.MMKV
import org.junit.Assert.*
import org.junit.Assume.assumeFalse
import org.junit.Test
import org.mockito.ArgumentMatchers.anyBoolean
import org.mockito.ArgumentMatchers.anyInt
import org.mockito.ArgumentMatchers.anyString
import org.mockito.ArgumentMatchers.isNull
import org.mockito.Mockito.*
import java.io.File
import java.nio.file.Files

class AgentPromptSettingsStoreTest {
    private var language = "zhHans"

    private fun context(): Context {
        val root = Files.createTempDirectory("prompt-settings").toFile()
        val prefs = mock(SharedPreferences::class.java)
        `when`(prefs.getString(anyString(), isNull())).thenAnswer { language }
        val context = mock(Context::class.java)
        `when`(context.applicationContext).thenReturn(context)
        `when`(context.getSharedPreferences(anyString(), anyInt())).thenReturn(prefs)
        `when`(context.applicationInfo).thenReturn(ApplicationInfo().apply { dataDir = root.path })
        `when`(context.filesDir).thenReturn(root)
        val resources = mock(Resources::class.java)
        `when`(resources.configuration).thenReturn(mock(Configuration::class.java, RETURNS_DEEP_STUBS))
        `when`(context.resources).thenReturn(resources)
        return context
    }

    private fun withStore(stored: MutableMap<String, String>, block: () -> Unit) {
        val mmkv = mock(MMKV::class.java)
        `when`(mmkv.containsKey(anyString())).thenAnswer { stored.containsKey(it.getArgument(0)) }
        `when`(mmkv.decodeString(anyString())).thenAnswer { stored[it.getArgument(0)] }
        `when`(mmkv.encode(anyString(), anyString())).thenAnswer { stored[it.getArgument(0)] = it.getArgument(1); true }
        `when`(mmkv.encode(anyString(), anyBoolean())).thenAnswer {
            stored[it.getArgument(0)] = it.getArgument<Boolean>(1).toString(); true
        }
        mockStatic(MMKV::class.java).use { store ->
            store.`when`<MMKV> { MMKV.defaultMMKV() }.thenReturn(mmkv)
            block()
        }
    }

    @Test fun `the default prompts follow the current language and are not stored`() {
        val stored = mutableMapOf<String, String>()
        withStore(stored) {
            val context = context()
            language = "zhHans"
            assertTrue(AgentPromptSettingsStore.readSoul(context).contains("你是小万"))
            assertEquals("你是一个 AI 助手。\n", AgentPromptSettingsStore.readChatPrompt(context))
            assertFalse(stored.toString(), stored.containsKey("agent_soul_setting_v1"))
            assertFalse(stored.toString(), stored.containsKey("agent_chat_prompt_setting_v1"))

            language = "en"
            assertTrue(AgentPromptSettingsStore.readSoul(context).contains("You are Omnibot"))
            assertEquals("You are an AI assistant.\n", AgentPromptSettingsStore.readChatPrompt(context))
        }
    }

    @Test fun `a stored default of the first-run language reads in the current language`() {
        val stored = mutableMapOf<String, String>()
        withStore(stored) {
            val context = context()
            language = "zhHans"
            val zhSoul = AgentPromptSettingsStore.readSoul(context)
            stored["agent_soul_setting_v1"] = zhSoul
            stored["agent_chat_prompt_setting_v1"] = "你是一个 AI 助手。\n"

            language = "en"
            assertTrue(AgentPromptSettingsStore.readSoul(context).contains("You are Omnibot"))
            assertEquals("You are an AI assistant.\n", AgentPromptSettingsStore.readChatPrompt(context))
            assertEquals(zhSoul, stored["agent_soul_setting_v1"])

            stored["agent_chat_prompt_setting_v1"] = "你是我的写作助手。\n"
            assertEquals("你是我的写作助手。\n", AgentPromptSettingsStore.readChatPrompt(context))
        }
    }

    @Test fun `legacy prompt files are imported on the first run only`() {
        val stored = mutableMapOf<String, String>()
        withStore(stored) {
            val context = context()
            language = "en"
            val agentDir = File(context.filesDir, "workspace/.omnibot/agent").apply { mkdirs() }
            File(agentDir, "CHAT.md").writeText("Imported chat prompt")
            assertEquals("Imported chat prompt\n", AgentPromptSettingsStore.readChatPrompt(context))
            assertFalse(File(agentDir, "CHAT.md").exists())

            val soul = File(agentDir.apply { mkdirs() }, "SOUL.md").apply { writeText("# SOUL\n- 旧的灵魂") }
            assertTrue(AgentPromptSettingsStore.readSoul(context).contains("You are Omnibot"))
            assertFalse(stored.containsKey("agent_soul_setting_v1"))
            assertFalse(soul.exists())
        }
    }

    @Test fun `a legacy prompt file that cannot be read yet is imported once it can`() {
        val stored = mutableMapOf<String, String>()
        withStore(stored) {
            val context = context()
            language = "en"
            val agentDir = File(context.filesDir, "workspace/.omnibot/agent").apply { mkdirs() }
            val soul = File(agentDir, "SOUL.md").apply { writeText("# SOUL\n- Old soul") }
            assertTrue(soul.setReadable(false, false))
            assumeFalse("root reads any file", soul.canRead())
            assertTrue(AgentPromptSettingsStore.readSoul(context).contains("You are Omnibot"))
            assertTrue(soul.exists())

            assertTrue(soul.setReadable(true, false))
            assertEquals("# SOUL\n- Old soul\n", AgentPromptSettingsStore.readSoul(context))
            assertFalse(soul.exists())
        }
    }

    @Test fun `an edit never overwrites a stored value that it cannot read`() {
        var stored = "{\"global\": broken"
        val mmkv = mock(MMKV::class.java)
        `when`(mmkv.decodeString(anyString())).thenAnswer { stored }
        `when`(mmkv.encode(anyString(), anyString())).thenAnswer { call -> stored = call.getArgument(1); true }
        mockStatic(MMKV::class.java).use { store ->
            store.`when`<MMKV> { MMKV.defaultMMKV() }.thenReturn(mmkv)
            val edit = { AgentPromptSettingsStore.editPersonalization(
                mock(Context::class.java), """{"global":{"tone":"warm"}}""", null) }

            assertThrows(IllegalStateException::class.java) { edit() }
            assertEquals("{\"global\": broken", stored)
            assertEquals(AgentPersonalization(), AgentPromptSettingsStore.readPersonalization())

            stored = """{"global":{"tone":"formal"}}"""
            assertEquals("warm", edit().global.tone)
            assertTrue(stored.contains("warm"))
        }
    }
}
