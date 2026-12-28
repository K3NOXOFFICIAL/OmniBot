package cn.com.omnimind.bot.backup

import java.io.File
import kotlinx.serialization.json.JsonObject

/** The export and import steps behind the settings page. Results never contain credentials. */
internal class BackupTransfer(
    private val exportDir: File,
    private val read: () -> BackupState,
    private val write: suspend (BackupState) -> List<BackupWarning>,
) {
    /** Import failure. [restored] is false if the old state could not be put back completely. */
    class WriteFailure(val restored: Boolean) : Exception("Backup import failed")

    /** Returns a temporary file; the caller deletes it. A file left by a killed app is removed here. */
    fun export(categories: Set<BackupCategory>, includeSecrets: Boolean, password: CharArray?, fileName: String): File {
        require(categories.isNotEmpty()) { "No category" }
        val bytes = BackupArchive.encode(read().export(categories, includeSecrets), password.takeIf { includeSecrets })
        exportDir.deleteRecursively()
        check(exportDir.mkdirs()) { "No export directory" }
        return File(exportDir, fileName).apply { writeBytes(bytes) }
    }

    fun preview(file: ByteArray, password: CharArray?): Map<String, Any?> {
        val sections = BackupArchive.decode(file, password)
        val current = read()
        val merged = BackupState.merge(current, sections)
        return mapOf(
            "overwrites" to merged.overwrites.map(::itemMap),
            "warnings" to merged.warnings.map(::warningMap),
            "mcpChanges" to (merged.state.mcpServers != current.mcpServers),
        )
    }

    /** Merges into the state of this moment, which can differ from the previewed one. */
    suspend fun import(file: ByteArray, password: CharArray?): List<Map<String, Any?>> {
        val sections: JsonObject = BackupArchive.decode(file, password)
        val merged = BackupState.merge(read(), sections)
        val stored = try {
            write(merged.state)
        } catch (failure: Exception) {
            throw WriteFailure(restored = generateSequence<Throwable>(failure) { it.cause }.none { it.suppressed.isNotEmpty() })
        }
        return (merged.warnings + stored).distinct().map(::warningMap)
    }

    private fun itemMap(item: BackupItem) = mapOf("category" to item.category.key, "name" to item.name)

    private fun warningMap(warning: BackupWarning) = itemMap(warning.item) + ("kind" to warning.kind.name)
}
