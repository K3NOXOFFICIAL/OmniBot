package cn.com.omnimind.bot.ui.channel

import android.content.Context
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.App
import cn.com.omnimind.bot.backup.BackupCategory
import cn.com.omnimind.bot.backup.BackupException
import cn.com.omnimind.bot.backup.BackupStore
import cn.com.omnimind.bot.backup.BackupTransfer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

class BackupChannel {
    private val scope = CoroutineScope(Dispatchers.IO)
    private var channel: MethodChannel? = null
    private var appContext: Context? = null

    fun onCreate(context: Context) {
        appContext = context.applicationContext
    }

    fun setChannel(flutterEngine: FlutterEngine) {
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cn.com.omnimind.bot/Backup")
        channel?.setMethodCallHandler { call, result ->
            scope.launch {
                val password = call.argument<String>("password")?.toCharArray()
                try {
                    val value = handle(call, password)
                    withContext(Dispatchers.Main) {
                        if (value == null) result.notImplemented() else result.success(value)
                    }
                } catch (error: Exception) {
                    val code = when (error) {
                        is BackupException -> error.reason.name
                        is BackupTransfer.WriteFailure -> if (error.restored) "WRITE_FAILED" else "RESTORE_FAILED"
                        else -> "BACKUP_FAILED"
                    }
                    // Messages and causes can quote stored values, so only names are logged.
                    OmniLog.e("BackupChannel", "${call.method} failed: $code (${error.javaClass.simpleName})")
                    withContext(Dispatchers.Main) { result.error(code, null, null) }
                } finally {
                    password?.fill('\u0000')
                }
            }
        }
    }

    private suspend fun handle(call: MethodCall, password: CharArray?): Any? {
        val context = appContext ?: App.instance
        val store = BackupStore(context)
        val transfer = BackupTransfer(File(context.cacheDir, "backup_export"), store::read, store::write)
        return when (call.method) {
            "export" -> {
                val keys = call.argument<List<String>>("categories").orEmpty()
                transfer.export(
                    BackupCategory.entries.filterTo(HashSet()) { it.key in keys },
                    call.argument<Boolean>("includeSecrets") == true,
                    password,
                    "omnibot-backup",
                ).absolutePath
            }
            "preview" -> transfer.preview(file(call), password)
            "import" -> transfer.import(file(call), password)
            else -> null
        }
    }

    private fun file(call: MethodCall): ByteArray = requireNotNull(call.argument<ByteArray>("file")) { "No file" }

    fun clear() {
        channel?.setMethodCallHandler(null)
        channel = null
    }
}
