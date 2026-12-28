package cn.com.omnimind.bot.plugin.official

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.bot.plugin.OmniPluginToolDefinition
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

/** The small, user-facing toolbox exposed by the OmniLink runtime bundle. */
object OmniLinkAgentTools {
    const val DEVICES = "omnilink_devices"
    const val CONTROL = "omnilink_control"
    const val EVENTS = "omnilink_events"

    val TOOL_NAMES = linkedSetOf(
        DEVICES,
        CONTROL,
        EVENTS,
    )

    fun definitions(): List<OmniPluginToolDefinition> = listOf(
        definition(
            name = DEVICES,
            displayName = t("查看协作设备", "View collaboration devices"),
            description = t("列出当前 OmniLink 连接中的设备、连接状态、在线可达性和 readiness。readiness.device 可用于查询电量、充电、网络、交互和锁定状态；只返回安全的设备摘要。", "List the devices in the current OmniLink connection with their connection state, online reachability and readiness. Use readiness.device to query battery, charging, network, interactive and lock state. Only a safe device summary is returned."),
        ),
        definition(
            name = CONTROL,
            displayName = t("控制协作设备", "Control collaboration device"),
            description = t("在明确设备上执行一个 typed OmniLink action。连接、状态、消息和未来能力都通过 action 与 input 表达，不为场景增加新工具。", "Run one typed OmniLink action on a specific device. Connection, status, messages and future capabilities are all expressed through action and input. No new tool is added per scenario."),
            required = listOf("device_id", "action"),
            properties = mapOf(
                "device_id" to stringProperty(t("来自 omnilink_devices 的稳定设备 ID。", "The stable device ID from omnilink_devices.")),
                "action" to stringProperty(t("typed action，例如 connect、status 或 send_message。", "The typed action, for example connect, status or send_message.")),
                "input" to objectProperty(t("action 的结构化输入；没有输入时省略。", "The structured input of the action. Omit it when there is no input.")),
            ),
        ),
        definition(
            name = EVENTS,
            displayName = t("读取或订阅协作事件", "Read or subscribe to collaboration events"),
            description = t("从明确设备读取或订阅 Agent-safe 事件；mode=read 做一次读取，mode=subscribe 开启回流，mode=stop 停止回流。cursor 支持断线恢复。", "Read or subscribe to agent-safe events from a specific device. mode=read reads once, mode=subscribe starts the event stream, mode=stop stops it. cursor supports recovery after a disconnect."),
            required = listOf("device_id"),
            properties = mapOf(
                "device_id" to stringProperty(t("来自 omnilink_devices 的稳定设备 ID。", "The stable device ID from omnilink_devices.")),
                "event_types" to arrayProperty(
                    description = t("要读取的 OmniLink 事件类型，例如 AGENT_MESSAGE_RECEIVED、NOTIFICATION_UPSERTED、NOTIFICATION_REMOVED。只能使用 Agent-safe 类型。", "The OmniLink event types to read, for example AGENT_MESSAGE_RECEIVED, NOTIFICATION_UPSERTED, NOTIFICATION_REMOVED. Only agent-safe types are allowed."),
                ),
                "wait_ms" to integerProperty(t("最长等待毫秒数，范围 0 到 30000。", "The maximum wait in milliseconds, from 0 to 30000.")),
                "cursor" to stringProperty(t("上一次返回的 opaque cursor；不要自行修改。", "The opaque cursor from the previous result. Do not change it.")),
                "mode" to enumProperty(
                    description = t("read 一次读取；subscribe 开启持续回流；stop 停止回流。", "read reads once; subscribe starts a continuous event stream; stop stops it."),
                    values = listOf("read", "subscribe", "stop"),
                ),
            ),
        ),
    )

    private fun definition(
        name: String,
        displayName: String,
        description: String,
        required: List<String> = emptyList(),
        properties: Map<String, kotlinx.serialization.json.JsonObject> = emptyMap(),
    ) = OmniPluginToolDefinition(
        name = name,
        displayName = displayName,
        description = description,
        parameters = buildJsonObject {
            put("type", "object")
            if (required.isNotEmpty()) {
                put("required", buildJsonArray {
                    required.forEach { add(JsonPrimitive(it)) }
                })
            }
            put("properties", buildJsonObject {
                properties.forEach { (key, value) -> put(key, value) }
            })
            put("additionalProperties", false)
        },
    )

    private fun stringProperty(description: String) = buildJsonObject {
        put("type", "string")
        put("description", description)
    }

    private fun objectProperty(description: String) = buildJsonObject {
        put("type", "object")
        put("description", description)
    }

    private fun integerProperty(description: String) = buildJsonObject {
        put("type", "integer")
        put("description", description)
    }

    private fun arrayProperty(description: String) = buildJsonObject {
        put("type", "array")
        put("description", description)
        put("items", buildJsonObject {
            put("type", "string")
        })
        put("minItems", 1)
        put("maxItems", 8)
    }

    private fun enumProperty(description: String, values: List<String>) = buildJsonObject {
        put("type", "string")
        put("description", description)
        put("enum", buildJsonArray { values.forEach { add(JsonPrimitive(it)) } })
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
