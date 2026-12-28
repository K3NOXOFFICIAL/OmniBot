package cn.com.omnimind.bot.webchat

import android.Manifest
import android.app.Application
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.NaConversationAccess
import cn.com.omnimind.bot.agent.runtime.REQUIRE_APPROVAL_ARG
import cn.com.omnimind.bot.agent.runtime.acpProfileStoreTestContext
import cn.com.omnimind.bot.assistant.startAssistantRun
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockConstruction
import org.mockito.Mockito.withSettings
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class AssistantRunApprovalTest {
    @get:Rule
    val temporaryFolder = TemporaryFolder()

    @Test
    fun `assistant runs and their clarifications ask for approval`() {
        fun prompt(start: suspend (AgentRunService) -> Unit) =
            capturePromptArguments(temporaryFolder.root) { start(service(it)) }

        assertEquals(true, prompt { startAssistantRun(it, 42L, "hi") }[REQUIRE_APPROVAL_ARG])
        assertEquals(null, prompt { it.startConversationRun(42L, mapOf("userMessage" to "hi")) }[REQUIRE_APPROVAL_ARG])
        assertEquals(true, prompt { runs ->
            val contexts = AgentRunService::class.java.getDeclaredField("runContexts").apply { isAccessible = true }
            val context = Class.forName("cn.com.omnimind.bot.webchat.WebAgentRunContext").declaredConstructors
                .first { it.parameterCount == 3 }.apply { isAccessible = true }
                .newInstance(42L, "agent", WebAgentRunApproval.ASK)
            @Suppress("UNCHECKED_CAST")
            (contexts.get(runs) as MutableMap<String, Any>)["earlier"] = context
            runs.clarifyTask("earlier", "yes")
        }[REQUIRE_APPROVAL_ARG])
    }

    @Test
    fun `a permission request of a run is published`() {
        val application = RuntimeEnvironment.getApplication()
        shadowOf(application).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        var listener: ((Map<String, Any?>) -> Unit)? = null
        val manager = mock(AgentRuntimeManager::class.java) { call ->
            if (call.method.name.startsWith("setSupplementalEventListener")) listener = call.getArgument(1)
            if (call.method.name == "handleMethod") emptyMap<String, Any?>() else null
        }
        val visible = withSettings().defaultAnswer { if (it.method.name == "canRead") true else null }
        mockConstruction(ConversationDomainService::class.java).use {
            mockConstruction(NaConversationAccess::class.java, visible).use {
                runBlocking {
                    val bridge = WebAgentRunBridge(application, manager)
                    suspend fun requestPermission(conversationId: Long, title: String?) {
                        bridge.startRun(
                            "task-$conversationId", conversationId, userMessage = "hi",
                            attachments = emptyList(), cwd = null, approvalNotificationTitle = title,
                        )
                        val event = async(start = CoroutineStart.UNDISPATCHED) {
                            RealtimeHub.stream().first { it.data["conversationId"] == conversationId }
                        }
                        listener!!(mapOf("method" to "session/request_permission", "conversationId" to conversationId))
                        assertEquals("approval_required", withTimeout(5_000) { event.await() }.data["kind"])
                    }
                    requestPermission(42L, title = null)
                    requestPermission(43L, title = "Morning report")
                }
            }
        }
        // Only the run with a title, which is a scheduled one, is notified.
        val notification = shadowOf(application.getSystemService(NotificationManager::class.java))
            .allNotifications.single()
        assertEquals("Morning report", notification.extras.getCharSequence(Notification.EXTRA_TITLE).toString())
        assertEquals(
            "/home/chat?conversationId=43&mode=agent",
            shadowOf(notification.contentIntent).savedIntent.getStringExtra("route"),
        )
    }

    private fun service(bridge: WebAgentRunBridge): AgentRunService {
        val service = AgentRunService::class.java.getDeclaredConstructor(Context::class.java)
            .apply { isAccessible = true }.newInstance(mock(Context::class.java))
        val conversations = mock(ConversationDomainService::class.java) { call ->
            if (call.method.name == "getConversationPayload") mapOf(
                "mode" to "agent", "agentId" to AcpAgentProfileStore.XIAOWAN_AGENT_ID,
            ) else null
        }
        mapOf("agentRunBridge" to bridge, "conversationService" to conversations).forEach { (name, value) ->
            AgentRunService::class.java.getDeclaredField("$name\$delegate")
                .apply { isAccessible = true }.set(service, lazyOf(value))
        }
        return service
    }
}
