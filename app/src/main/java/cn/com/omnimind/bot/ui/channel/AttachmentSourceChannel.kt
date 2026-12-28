package cn.com.omnimind.bot.ui.channel

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.CancellationSignal
import android.os.SystemClock
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.AgentWorkspaceAttachmentSupport
import cn.com.omnimind.bot.agent.AgentWorkspaceManager
import cn.com.omnimind.bot.agent.AttachmentCopyCancelledException
import cn.com.omnimind.bot.agent.FolderAttachmentCopier
import cn.com.omnimind.bot.agent.FolderEntry
import cn.com.omnimind.bot.agent.FolderLimitException
import cn.com.omnimind.bot.agent.FolderSource
import cn.com.omnimind.bot.agent.cleanAttachmentName
import cn.com.omnimind.bot.agent.copyAttachmentBytes
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Copies folders and cloud files, picked through Android's document picker, for the chat composer. */
class AttachmentSourceChannel {
    companion object {
        private const val TAG = "AttachmentSourceChannel"
        private const val CHANNEL = "cn.com.omnimind.bot/attachment_source"
        private const val REQUEST_CODE_OPEN_TREE = 39122
        private const val LISTED_FILES = 20
        private const val PROGRESS_INTERVAL_MS = 200L

        private var onTreePicked: ((Uri?) -> Unit)? = null

        fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
            if (requestCode != REQUEST_CODE_OPEN_TREE) return false
            val callback = onTreePicked
            onTreePicked = null
            callback?.invoke(data?.data?.takeIf { resultCode == Activity.RESULT_OK })
            return true
        }
    }

    private class Operation(private val result: MethodChannel.Result) {
        val signal = CancellationSignal()
        private var answered = false

        /** Runs on the main thread. False means that the user cancelled first. */
        fun answer(send: MethodChannel.Result.() -> Unit): Boolean {
            if (answered) return false
            answered = true
            result.send()
            return true
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var context: Context? = null
    private var channel: MethodChannel? = null
    private var operation: Operation? = null

    fun onCreate(context: Context) {
        this.context = context
    }

    fun setChannel(flutterEngine: FlutterEngine) {
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFolder" -> pickFolder(result)
                "importFiles" -> importFiles(call, result)
                "cancel" -> {
                    cancelOperation()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun clear() {
        cancelOperation()
        channel?.setMethodCallHandler(null)
        channel = null
    }

    /** Answers at once. The copy removes its own files when the blocked read returns. */
    private fun cancelOperation() {
        val current = operation ?: return
        operation = null
        current.answer { error("CANCELLED", null, null) }
        // A provider can handle the cancel call slowly.
        scope.launch(Dispatchers.IO) { current.signal.cancel() }
    }

    private fun begin(result: MethodChannel.Result): Operation? {
        if (operation != null) {
            result.error("BUSY", null, null)
            return null
        }
        return Operation(result).also { operation = it }
    }

    private fun pickFolder(result: MethodChannel.Result) {
        val activity = context as? Activity ?: return result.error("NO_APP", null, null)
        val current = begin(result) ?: return
        onTreePicked = { uri ->
            if (uri == null) {
                finish(current) { success(null) }
            } else {
                copyFolder(activity.applicationContext, uri, current)
            }
        }
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                REQUEST_CODE_OPEN_TREE,
            )
        } catch (_: ActivityNotFoundException) {
            onTreePicked = null
            finish(current) { error("NO_APP", null, null) }
        }
    }

    private fun finish(current: Operation, send: MethodChannel.Result.() -> Unit): Boolean {
        if (operation === current) operation = null
        return current.answer(send)
    }

    private fun copyFolder(appContext: Context, treeUri: Uri, current: Operation) =
        run(current) { batches ->
            val source = DocumentTreeSource(appContext.contentResolver, treeUri, current.signal)
            val rootId = DocumentsContract.getTreeDocumentId(treeUri)
            val name = cleanAttachmentName(source.displayName(rootId))
            val workspace = AgentWorkspaceManager(appContext)
            workspace.ensureRuntimeDirectories()
            val batch = AgentWorkspaceAttachmentSupport.createAttachmentBatchDirectory(workspace, "folders")
                ?: throw IOException("Cannot create the attachment workspace")
            batches += batch
            val target = File(batch, name)
            val copied = FolderAttachmentCopier(
                source = source,
                isCancelled = current.signal::isCanceled,
                onProgress = progressReporter(current),
            ).copy(rootId, target)
            mapOf(
                "name" to name,
                "path" to target.absolutePath,
                "promptPath" to (workspace.shellPathForAndroid(target) ?: target.absolutePath),
                "size" to copied.bytes,
                "fileCount" to copied.files.size,
                "skipped" to copied.skipped,
                "files" to copied.files.take(LISTED_FILES),
            )
        }

    private fun importFiles(call: MethodCall, result: MethodChannel.Result) {
        val resolver = context?.contentResolver ?: return result.error("NO_APP", null, null)
        val cacheRoot = File(context!!.cacheDir, "picked_attachments")
        val files = call.argument<List<Map<String, String>>>("files").orEmpty()
        val current = begin(result) ?: return
        val report = progressReporter(current)
        run(current) { batches ->
            var done = 0L
            files.mapIndexed { index, file ->
                val uri = Uri.parse(file.getValue("uri"))
                val name = file.getValue("name")
                val batch = File(cacheRoot, UUID.randomUUID().toString())
                if (!batch.mkdirs()) throw IOException("Cannot create the attachment cache")
                batches += batch
                val target = File(batch, cleanAttachmentName(name))
                val input = try {
                    resolver.openAssetFileDescriptor(uri, "r", current.signal)?.createInputStream()
                } catch (error: Exception) {
                    OmniLog.w(TAG, "Cannot open a picked file: ${error.javaClass.simpleName}")
                    null
                }
                val size = input?.use { stream ->
                    target.outputStream().use { output ->
                        copyAttachmentBytes(stream, output, current.signal::isCanceled) {
                            report(index, done + it)
                        }
                    }
                } ?: throw UnreadableFileException(name)
                done += size
                mapOf(
                    "uri" to uri.toString(),
                    "path" to target.absolutePath,
                    "size" to size,
                    "mimeType" to resolver.getType(uri),
                )
            }
        }
    }

    private class UnreadableFileException(val fileName: String) : IOException("Unreadable file")

    private fun run(current: Operation, work: (batches: MutableList<File>) -> Any) {
        progress(current, 0, 0L)
        scope.launch {
            val batches = mutableListOf<File>()
            val outcome = withContext(Dispatchers.IO) { runCatching { work(batches) } }
            val kept = outcome.fold(
                onSuccess = { value -> finish(current) { success(value) } },
                onFailure = { error ->
                    finish(current) {
                        when (error) {
                            is FolderLimitException -> error("LIMIT_${error.limit}", null, null)
                            is AttachmentCopyCancelledException -> error("CANCELLED", null, null)
                            is UnreadableFileException -> error("UNREADABLE", error.fileName, null)
                            else -> {
                                OmniLog.e(TAG, "Attachment copy failed", error)
                                error("FAILED", null, null)
                            }
                        }
                    }
                    false
                },
            )
            if (!kept) withContext(Dispatchers.IO) { batches.forEach { it.deleteRecursively() } }
        }
    }

    private fun progressReporter(current: Operation): (Int, Long) -> Unit {
        var last = 0L
        return { files, bytes ->
            val now = SystemClock.elapsedRealtime()
            if (now - last >= PROGRESS_INTERVAL_MS) {
                last = now
                scope.launch { progress(current, files, bytes) }
            }
        }
    }

    private fun progress(current: Operation, files: Int, bytes: Long) {
        if (operation === current) {
            channel?.invokeMethod("progress", mapOf("files" to files, "bytes" to bytes))
        }
    }
}

private class DocumentTreeSource(
    private val resolver: ContentResolver,
    private val treeUri: Uri,
    private val signal: CancellationSignal,
) : FolderSource {
    fun displayName(documentId: String): String =
        resolver.query(
            DocumentsContract.buildDocumentUriUsingTree(treeUri, documentId),
            arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null, signal,
        )?.use { if (it.moveToFirst()) it.getString(0) else null }.orEmpty()

    override fun children(folderId: String): List<FolderEntry> {
        val uri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, folderId)
        val deadline = SystemClock.elapsedRealtime() + LOADING_TIMEOUT_MS
        while (true) {
            query(uri)?.let { return it }
            if (signal.isCanceled) throw AttachmentCopyCancelledException()
            if (SystemClock.elapsedRealtime() > deadline) throw IOException("The folder is still loading")
            Thread.sleep(LOADING_RETRY_MS)
        }
    }

    /** Null while a cloud app still loads the list; a partial list would lose files. */
    private fun query(uri: Uri): List<FolderEntry>? {
        val cursor = resolver.query(uri, COLUMNS, null, null, null, signal)
            ?: throw IOException("The folder cannot be read")
        return cursor.use {
            if (it.extras?.getBoolean(DocumentsContract.EXTRA_LOADING) == true) return null
            it.extras?.getString(DocumentsContract.EXTRA_ERROR)?.let { error -> throw IOException(error) }
            // A provider may return the columns in another order.
            val (id, name, type, size) = COLUMNS.map(it::getColumnIndex)
            val flags = it.getColumnIndex(Document.COLUMN_FLAGS)
            buildList {
                while (it.moveToNext()) {
                    add(
                        FolderEntry(
                            id = it.getString(id),
                            name = if (name < 0) "" else it.getString(name).orEmpty(),
                            isDirectory = it.getString(type) == Document.MIME_TYPE_DIR,
                            size = if (size < 0 || it.isNull(size)) null else it.getLong(size).coerceAtLeast(0),
                            isVirtual = flags >= 0 &&
                                it.getInt(flags) and Document.FLAG_VIRTUAL_DOCUMENT != 0,
                        )
                    )
                }
            }
        }
    }

    override fun open(fileId: String): InputStream? = resolver.openAssetFileDescriptor(
        DocumentsContract.buildDocumentUriUsingTree(treeUri, fileId), "r", signal,
    )?.createInputStream()

    private companion object {
        const val LOADING_TIMEOUT_MS = 20_000L
        const val LOADING_RETRY_MS = 500L
        val COLUMNS = arrayOf(
            Document.COLUMN_DOCUMENT_ID,
            Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_MIME_TYPE,
            Document.COLUMN_SIZE,
            Document.COLUMN_FLAGS,
        )
    }
}
