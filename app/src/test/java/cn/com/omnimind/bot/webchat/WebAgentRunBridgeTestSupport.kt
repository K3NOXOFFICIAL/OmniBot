package cn.com.omnimind.bot.webchat

import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.acpProfileStoreTestContext
import kotlinx.coroutines.runBlocking
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockConstruction
import java.io.File

/** Starts a run on a real bridge and returns what it sent as session/prompt. */
internal fun capturePromptArguments(
    directory: File,
    start: suspend (WebAgentRunBridge) -> Unit,
): Map<String, Any?> {
    val prompts = mutableListOf<Map<String, Any?>>()
    val manager = mock(AgentRuntimeManager::class.java) { call ->
        if (call.method.name == "handleMethod" && call.getArgument<String>(0) == "session/prompt") {
            prompts += call.getArgument<Map<String, Any?>>(1)
            emptyMap<String, Any?>()
        } else {
            null
        }
    }
    // Only the message database is replaced.
    mockConstruction(ConversationDomainService::class.java).use {
        runBlocking { start(WebAgentRunBridge(acpProfileStoreTestContext(directory), manager)) }
    }
    return prompts.single()
}
