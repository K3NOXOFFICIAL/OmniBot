package cn.com.omnimind.bot.agent

import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.Locale

internal data class FolderEntry(
    val id: String,
    val name: String,
    val isDirectory: Boolean,
    val size: Long? = null,
    val isVirtual: Boolean = false,
)

/** Read-only view of a picked folder. */
internal interface FolderSource {
    fun children(folderId: String): List<FolderEntry>
    fun open(fileId: String): InputStream?
}

internal data class FolderLimits(
    val maxFiles: Int = 500,
    val maxBytes: Long = 200L * 1024 * 1024,
    val maxDepth: Int = 12,
)

internal enum class FolderLimit { FILES, BYTES, DEPTH }

internal class FolderLimitException(val limit: FolderLimit) : IOException("Folder limit: $limit")

internal class AttachmentCopyCancelledException : IOException("Cancelled")

internal data class FolderCopyResult(
    val files: List<String>,
    val bytes: Long,
    val skipped: Int,
)

internal class FolderAttachmentCopier(
    private val source: FolderSource,
    private val limits: FolderLimits = FolderLimits(),
    private val isCancelled: () -> Boolean = { false },
    private val onProgress: (files: Int, bytes: Long) -> Unit = { _, _ -> },
) {
    private val files = mutableListOf<String>()
    private val visited = mutableSetOf<String>()
    private var bytes = 0L
    private var skipped = 0

    /** Copies into [target], which must not exist yet. A failure leaves nothing behind. */
    fun copy(rootId: String, target: File): FolderCopyResult {
        if (!target.mkdirs()) throw IOException("Cannot create ${target.name}")
        try {
            visited += rootId
            copyChildren(source.children(rootId), target, "", 0)
            return FolderCopyResult(files.toList(), bytes, skipped)
        } catch (error: Throwable) {
            target.deleteRecursively()
            throw error
        }
    }

    private fun copyChildren(entries: List<FolderEntry>, folder: File, prefix: String, depth: Int) {
        val usedNames = mutableSetOf<String>()
        for (entry in entries) {
            throwIfCancelled()
            val name = uniqueAttachmentName(cleanAttachmentName(entry.name), usedNames)
            val target = File(folder, name)
            check(target.canonicalFile.parentFile == folder.canonicalFile) { "Unsafe name" }
            when {
                entry.isDirectory -> copyFolder(entry, target, "$prefix$name/", depth + 1)
                entry.isVirtual -> skipped++
                else -> copyFile(entry, target, prefix + name)
            }
        }
    }

    private fun copyFolder(entry: FolderEntry, target: File, prefix: String, depth: Int) {
        if (depth > limits.maxDepth) throw FolderLimitException(FolderLimit.DEPTH)
        // A provider can list a folder inside itself.
        if (!visited.add(entry.id)) return
        val entries = try {
            source.children(entry.id)
        } catch (_: Exception) {
            throwIfCancelled()
            skipped++
            return
        }
        if (!target.mkdir()) throw IOException("Cannot create ${target.name}")
        copyChildren(entries, target, prefix, depth)
    }

    private fun copyFile(entry: FolderEntry, target: File, relativePath: String) {
        if (files.size >= limits.maxFiles) throw FolderLimitException(FolderLimit.FILES)
        if (bytes + (entry.size ?: 0L) > limits.maxBytes) throw FolderLimitException(FolderLimit.BYTES)
        val input = try {
            source.open(entry.id)
        } catch (_: Exception) {
            null
        }
        throwIfCancelled()
        if (input == null) {
            skipped++
            return
        }
        val copied = input.use { stream ->
            target.outputStream().use { output ->
                copyAttachmentBytes(stream, output, isCancelled) { count ->
                    if (bytes + count > limits.maxBytes) throw FolderLimitException(FolderLimit.BYTES)
                    onProgress(files.size, bytes + count)
                }
            }
        }
        if (copied == null) {
            target.delete()
            skipped++
            return
        }
        bytes += copied
        files += relativePath
        onProgress(files.size, bytes)
    }

    private fun throwIfCancelled() {
        if (isCancelled()) throw AttachmentCopyCancelledException()
    }
}

/** Returns null when the source stops being readable. Write errors are thrown. */
internal fun copyAttachmentBytes(
    input: InputStream,
    output: OutputStream,
    isCancelled: () -> Boolean,
    onBytes: (Long) -> Unit,
): Long? {
    val buffer = ByteArray(64 * 1024)
    var total = 0L
    while (true) {
        if (isCancelled()) throw AttachmentCopyCancelledException()
        val count = try {
            input.read(buffer)
        } catch (_: IOException) {
            if (isCancelled()) throw AttachmentCopyCancelledException()
            return null
        }
        if (count < 0) return total
        total += count
        onBytes(total)
        output.write(buffer, 0, count)
    }
}

private const val MAX_NAME_BYTES = 200
private const val UNSAFE_NAME_CHARACTERS = "/\\:*?\"<>|"

/** Names come from other apps: no separators, control or direction characters. */
internal fun cleanAttachmentName(raw: String): String {
    val cleaned = raw.map { char ->
        val unsafe = char in UNSAFE_NAME_CHARACTERS || char.isISOControl() ||
            char.category == CharCategory.FORMAT ||
            char.category == CharCategory.LINE_SEPARATOR ||
            char.category == CharCategory.PARAGRAPH_SEPARATOR
        if (unsafe) '_' else char
    }.joinToString("").trim()
    if (cleaned.all { it == '.' }) return "unnamed"
    if (cleaned.toByteArray().size <= MAX_NAME_BYTES) return cleaned
    val extension = cleaned.substringAfterLast('.', "")
        .takeIf { it.isNotEmpty() && it.length <= 12 }?.let { ".$it" }.orEmpty()
    var end = cleaned.length - extension.length
    while (cleaned.substring(0, end).toByteArray().size + extension.toByteArray().size > MAX_NAME_BYTES) {
        end = cleaned.offsetByCodePoints(end, -1)
    }
    return cleaned.substring(0, end) + extension
}

private fun uniqueAttachmentName(name: String, used: MutableSet<String>): String {
    var candidate = name
    var number = 2
    while (!used.add(candidate.lowercase(Locale.ROOT))) {
        val dot = name.lastIndexOf('.').takeIf { it > 0 } ?: name.length
        candidate = "${name.substring(0, dot)} (${number++})${name.substring(dot)}"
    }
    return candidate
}
