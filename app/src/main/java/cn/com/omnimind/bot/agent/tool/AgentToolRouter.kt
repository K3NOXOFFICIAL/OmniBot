package cn.com.omnimind.bot.agent

import cn.com.omnimind.bot.agent.tool.handlers.FileToolHandler
import android.content.Context
import cn.com.omnimind.bot.agent.tool.AgentCapabilityModule
import cn.com.omnimind.bot.agent.tool.BuiltInAgentCapabilityModule
import cn.com.omnimind.bot.agent.tool.handlers.SharedHelper
import cn.com.omnimind.bot.agent.tool.handlers.ToolHandler
import com.rk.terminal.runtime.TerminalDistribution
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import java.util.concurrent.atomic.AtomicBoolean

class AgentToolRouter(
    private val context: Context,
    // Null when the run has no stored conversation; web access then asks.
    conversationId: Long?,
    private val scope: CoroutineScope,
    private val scheduleToolBridge: AgentScheduleToolBridge,
    private val workspaceManager: AgentWorkspaceManager,
    private val subagentDispatcher: SubagentDispatcher,
    private val toolCatalog: AgentToolCatalog? = null,
    terminalDistribution: TerminalDistribution.Spec = TerminalDistribution.alpine,
    capabilityModules: List<AgentCapabilityModule> = emptyList(),
    // The handler is a gated entry point: it returns manual-enable guidance
    // while the operation module is disabled and executes only when enabled.
    includeVlmTool: Boolean = true,
    // Subagents share this router, so their tool calls ask as well.
    private val requireToolApproval: Boolean = false,
) : AgentToolExecutor {

    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        encodeDefaults = true
        prettyPrint = true
    }

    private val helper = SharedHelper(context, json, terminalDistribution)

    private val builtInCapabilities = BuiltInAgentCapabilityModule(
        context = context,
        scope = scope,
        scheduleToolBridge = scheduleToolBridge,
        workspaceManager = workspaceManager,
        subagentDispatcher = subagentDispatcher,
        helper = helper,
        includeVlmTool = includeVlmTool,
    )

    private val allHandlers: List<ToolHandler> =
        builtInCapabilities.handlers + capabilityModules.flatMap { it.handlers }
    private val disposed = AtomicBoolean(false)
    // Subagents share this router, so their reads count for the conversation too.
    private val personalDataRead = PersonalDataFlag(context, conversationId)

    init {
        // The shell's /workspace is this folder in the app's private storage.
        if (context.applicationInfo?.dataDir != null) {
            AgentShellPath.workspaceDirectory = AgentWorkspaceManager.rootDirectory(context)
        }
    }

    private val handlerMap: Map<String, ToolHandler> = buildMap {
        for (handler in allHandlers) {
            for (name in handler.toolNames) {
                require(name !in this) { "Duplicate tool handler: $name" }
                put(name, handler)
            }
        }
    }

    override fun writeTarget(toolName: String, args: JsonObject, env: AgentExecutionEnvironment): String? =
        (handlerMap[toolName] as? FileToolHandler)?.writeTarget(args, env.workspaceDescriptor)

    override suspend fun execute(
        toolCall: cn.com.omnimind.baselib.llm.AssistantToolCall,
        args: JsonObject,
        runtimeDescriptor: AgentToolRegistry.RuntimeToolDescriptor,
        env: AgentExecutionEnvironment,
        callback: AgentCallback,
        toolHandle: AgentToolExecutionHandle
    ): ToolExecutionResult {
        helper.ensureRunActive()
        val toolName = toolCall.function.name
        if (AgentConversationModePolicy.isChatOnlyMode(env.conversationMode)) {
            return ToolExecutionResult.Error(
                toolName,
                "Tool execution is disabled in chat-only ACP sessions."
            )
        }
        val toolCallback = callback.scopedToToolCall(toolCall.id, toolName)
        val handler = handlerMap[toolName]
        return if (handler != null) {
            if (requireToolApproval &&
                AgentToolApprovalPolicy.requiresApproval(runtimeDescriptor, toolName, args, personalDataRead.get())
            ) {
                // Without a permission channel nobody can approve: do not run.
                val approved = env.permissionRequester?.requestPermission(
                    toolCall.id,
                    if (runtimeDescriptor.displayName == toolName) toolName
                    else "${runtimeDescriptor.displayName} ($toolName)",
                    JsonObject(args - "tool_title").toString(),
                ) == true
                if (!approved) {
                    return ToolExecutionResult.Error(
                        toolName,
                        if (helper.isEnglishLocale) "The user did not approve this operation. It has not run."
                        else "用户未批准此操作，工具未执行。"
                    )
                }
                toolHandle.throwIfStopRequested()
                helper.ensureRunActive()
            }
            // Set before the read, so a parallel subagent cannot use the web in between.
            if (AgentToolApprovalPolicy.readsPersonalData(runtimeDescriptor, toolName, args)) {
                personalDataRead.set()
            }
            val result = if (runtimeDescriptor.supportsParallel ||
                AgentToolExecutionPolicy.supportsParallelWrite(runtimeDescriptor)
            ) {
                // File access must yield the prompt dispatcher while the shared
                // loop runs another independent call. ACP callbacks serialize
                // their own projection; request history remains loop-owned.
                withContext(Dispatchers.IO) {
                    handler.execute(toolCall, args, runtimeDescriptor, env, toolCallback, toolHandle)
                }
            } else {
                handler.execute(toolCall, args, runtimeDescriptor, env, toolCallback, toolHandle)
            }
            if (AgentToolApprovalPolicy.containsPersonalPath(toolName, result)) personalDataRead.set()
            result
        } else {
            ToolExecutionResult.Error(
                toolName,
                "Unknown capability: $toolName. All installed capabilities are already available in this turn."
            )
        }
    }

    override suspend fun dispose() {
        if (!disposed.compareAndSet(false, true)) return
        for (handler in allHandlers) {
            runCatching { handler.dispose() }
        }
    }
}

private fun AgentCallback.scopedToToolCall(
    toolCallId: String,
    scopeToolName: String,
): AgentCallback = object : AgentCallback by this {
    override suspend fun onToolCallProgress(
        toolName: String,
        progress: String,
        extras: Map<String, Any?>,
    ) {
        this@scopedToToolCall.onToolCallProgress(
            toolCallId,
            scopeToolName.ifBlank { toolName },
            progress,
            extras,
        )
    }
}
