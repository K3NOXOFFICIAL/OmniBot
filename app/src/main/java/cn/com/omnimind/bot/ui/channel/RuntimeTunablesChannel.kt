package cn.com.omnimind.bot.ui.channel

import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.RuntimeTunables
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Reads and changes the owner's runtime tunables; [RuntimeTunables] owns the rules and the state. */
class RuntimeTunablesChannel {
    companion object {
        private const val TAG = "RuntimeTunablesChannel"
        private const val CHANNEL_NAME = "cn.com.omnimind.bot/RuntimeTunables"
    }

    private var methodChannel: MethodChannel? = null

    fun setChannel(flutterEngine: FlutterEngine) {
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel?.setMethodCallHandler(::handleMethodCall)
    }

    fun clear() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
    }

    internal fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val action: () -> Any = when (call.method) {
            "getTunables" -> ({ RuntimeTunables.rows() })
            "setTunable" -> ({
                RuntimeTunables.write(call.argument<String>("key").orEmpty(), call.argument<Any>("value"))
            })
            "resetTunables" -> ({ RuntimeTunables.reset(call.argument<String>("key")) })
            else -> return result.notImplemented()
        }
        runCatching(action).onSuccess(result::success).onFailure { error ->
            OmniLog.e(TAG, "${call.method} failed", error)
            val code = if (error is IllegalArgumentException) "INVALID_TUNABLE" else "TUNABLE_STORE_FAILED"
            result.error(code, error.message, null)
        }
    }
}
