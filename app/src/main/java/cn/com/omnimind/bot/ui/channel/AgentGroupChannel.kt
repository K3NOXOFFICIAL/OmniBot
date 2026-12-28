package cn.com.omnimind.bot.ui.channel

import android.content.Context
import cn.com.omnimind.bot.agent.group.AgentGroupRepository.NewMember
import cn.com.omnimind.bot.agent.group.AgentGroupRouter
import cn.com.omnimind.bot.webchat.ConversationDomainService
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Group chats between Agents. Flutter reads a group again after each groupChanged. */
class AgentGroupChannel {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var context: Context? = null
    private var channel: MethodChannel? = null
    private var changes: Job? = null

    fun onCreate(context: Context) {
        this.context = context.applicationContext
        // Creating the router pauses the groups that the last process left running.
        val router = AgentGroupRouter.getInstance(context)
        changes?.cancel()
        changes = scope.launch {
            router.changes.collect { channel?.invokeMethod("groupChanged", mapOf("groupId" to it)) }
        }
    }

    fun setChannel(flutterEngine: FlutterEngine) {
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler(::handleMethodCall)
    }

    fun clear() {
        channel?.setMethodCallHandler(null)
        channel = null
        changes?.cancel()
        changes = null
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val safeContext = context
        if (safeContext == null) {
            result.error("AGENT_GROUP_CONTEXT_ERROR", "Agent groups are not initialized", null)
            return
        }
        scope.launch {
            runCatching {
                withContext(Dispatchers.IO) { handle(safeContext, AgentGroupRouter.getInstance(safeContext), call) }
            }.onSuccess(result::success).onFailure { error ->
                val code = when (error) {
                    is NotImplementedError -> return@onFailure result.notImplemented()
                    is AgentGroupRouter.NobodyAnswersException -> "NOBODY_ANSWERS"
                    is IllegalArgumentException -> "INVALID_ARGUMENT"
                    is IllegalStateException -> "NOT_ALLOWED"
                    else -> "AGENT_GROUP_CALL_FAILED"
                }
                result.error(code, error.message ?: error.javaClass.simpleName, null)
            }
        }
    }

    private suspend fun handle(context: Context, router: AgentGroupRouter, call: MethodCall): Any? {
        val groups = router.repository
        suspend fun edited(group: Map<String, Any?>) = group.also { router.changed(it["id"] as Long) }
        router.awaitReady()
        return when (call.method) {
            "listGroups" -> groups.listGroups()
            "getGroup" -> groups.getGroup(call.id("groupId"))
            "listEligibleAgents" -> ConversationDomainService(context).listWebAgentProfiles().map { profile ->
                val agentId = profile["id"].toString()
                val reason = groups.ineligibleReason(agentId)
                    ?: "This Agent is turned off.".takeIf { profile["enabled"] == false }
                mapOf("agentId" to agentId, "name" to profile["name"], "eligible" to (reason == null), "reason" to reason)
            }
            "createGroup" -> edited(
                groups.createGroup(
                    title = call.text("title"),
                    turnPolicy = call.text("turnPolicy"),
                    maxTurns = call.number("maxTurns")?.toInt() ?: DEFAULT_MAX_TURNS,
                    tokenBudget = call.tokenBudget(),
                    members = call.argument<List<Map<String, Any?>>>("members").orEmpty().map(::newMember),
                )
            )
            "updateGroup" -> edited(
                groups.updateGroup(call.id("groupId")) {
                    it.copy(
                        title = call.argument<String>("title") ?: it.title,
                        turnPolicy = call.argument<String>("turnPolicy") ?: it.turnPolicy,
                        maxTurns = call.number("maxTurns")?.toInt() ?: it.maxTurns,
                        tokenBudget = if (call.number("tokenBudget") == null) it.tokenBudget else call.tokenBudget(),
                    )
                }
            )
            "addMember" -> edited(
                groups.addMember(call.id("groupId"), newMember(call.arguments<Map<String, Any?>>().orEmpty()))
            )
            "updateMember" -> edited(
                groups.updateMember(
                    memberId = call.id("memberId"),
                    displayName = call.argument("displayName"),
                    role = call.argument("role"),
                    muted = call.argument("muted"),
                    position = call.number("position")?.toInt(),
                )
            )
            "removeMember" -> router.removeMember(call.id("memberId"))
            "listMessages" -> groups.listMessages(
                call.id("groupId"),
                call.number("beforeSeq")?.toLong(),
                call.number("limit")?.toInt() ?: DEFAULT_PAGE,
            )
            "sendMessage" -> groups.toPayload(router.sendMessage(call.id("groupId"), call.text("text")))
            "stop" -> router.stop(call.id("groupId")).let { null }
            "resume" -> router.resume(call.id("groupId")).let { null }
            "deleteGroup" -> router.deleteGroup(call.id("groupId")).let { null }
            else -> throw NotImplementedError(call.method)
        }
    }

    private fun newMember(values: Map<String, Any?>) = NewMember(
        agentId = requireNotNull(values["agentId"]?.toString()) { "agentId is required" },
        displayName = values["displayName"]?.toString().orEmpty(),
        role = values["role"]?.toString().orEmpty(),
    )

    private fun MethodCall.number(name: String): Number? = argument<Number>(name)

    private fun MethodCall.id(name: String): Long = requireNotNull(number(name)) { "$name is required" }.toLong()

    private fun MethodCall.text(name: String): String =
        requireNotNull(argument<String>(name)) { "$name is required" }

    /** 0 means no limit, so that Flutter can also remove one. */
    private fun MethodCall.tokenBudget(): Long? = number("tokenBudget")?.toLong()?.takeIf { it != 0L }

    private companion object {
        const val CHANNEL_NAME = "cn.com.omnimind.bot/agent_groups"
        const val DEFAULT_MAX_TURNS = 6
        const val DEFAULT_PAGE = 50
    }
}
