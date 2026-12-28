package cn.com.omnimind.bot.agent

import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.InvalidPathException
import java.nio.file.LinkOption
import java.nio.file.NoSuchFileException
import java.nio.file.attribute.BasicFileAttributes

/**
 * A path as the workspace shell sees it, with `.`, `..` and links resolved.
 * The app can look at links only below the workspace, so every other place is not [known].
 */
internal class AgentShellPath private constructor(private val parts: List<String>, private val known: Boolean) {
    val isRoot: Boolean get() = parts.isEmpty()

    /** Process environments and open files, including those of other processes. */
    val isKernelFile: Boolean get() = parts.firstOrNull() in setOf("proc", "dev")

    val containsMemory: Boolean get() = isRoot || parts == workspace

    /** Only what is surely in the workspace and outside its agent folder is not personal. */
    val isPersonal: Boolean
        get() = !known || parts.firstOrNull() != workspace.single() || parts.getOrNull(1)?.let(::isAgentFolder) == true

    /** Resolves [path] in this directory, one part at a time as the kernel does. */
    fun resolve(path: String): AgentShellPath {
        if (path.startsWith("~") || otherScheme.matches(path)) return anywhere
        val pending = ArrayDeque(split(path))
        var current = if (path.startsWith("/")) emptyList() else parts
        var certain = if (path.startsWith("/")) true else known
        var links = 0
        while (pending.isNotEmpty()) {
            val part = pending.removeFirst()
            if (part == "..") {
                current = current.dropLast(1)
                continue
            }
            val parent = current
            current = parent + part
            val hostRoot = split(workspaceDirectory.path)
            if (current == hostRoot) current = workspace
            if (current.first() != workspace.single()) {
                if (current != hostRoot.take(current.size)) certain = false
                continue
            }
            val target = try {
                linkTarget(current.drop(1))
            } catch (_: IOException) {
                certain = false
                null
            } catch (_: InvalidPathException) {
                certain = false
                null
            } ?: continue
            if (++links > MAX_LINKS) return anywhere
            current = if (target.startsWith("/")) emptyList() else parent
            pending.addAll(0, split(target))
        }
        return AgentShellPath(current, certain)
    }

    companion object {
        private const val MAX_LINKS = 40
        private const val AGENT_FOLDER = ".omnibot"
        private val workspace = split(AgentWorkspaceManager.SHELL_ROOT_PATH)
        private val otherScheme = Regex("(?!https?:)[a-z][a-z0-9+.-]*:/.*", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL))

        /** The workspace as the app sees it. While it is not visible, every path is personal. */
        @Volatile
        internal var workspaceDirectory = File("/storage/emulated/0/workspace")

        /** Stands for a path that can lead to every place. */
        val anywhere = AgentShellPath(emptyList(), known = false)

        fun workingDirectory(path: String): AgentShellPath =
            AgentShellPath(emptyList(), known = true).resolve(AgentWorkspaceManager.SHELL_ROOT_PATH).resolve(path)

        private fun split(path: String) = path.split('/').filter { it.isNotEmpty() && it != "." }

        /** Null when the place is not a link. A missing file has nothing to read; a missing workspace is an error. */
        private fun linkTarget(parts: List<String>): String? {
            val file = parts.fold(workspaceDirectory, ::File).toPath()
            if (parts.isEmpty()) {
                Files.readAttributes(file, BasicFileAttributes::class.java)
                return null
            }
            return try {
                val attributes = Files.readAttributes(file, BasicFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
                if (attributes.isSymbolicLink) Files.readSymbolicLink(file).toString() else null
            } catch (_: NoSuchFileException) {
                null
            }
        }

        // Shared storage ignores case, so other spellings can open the same folder.
        private fun isAgentFolder(name: String): Boolean = name.equals(AGENT_FOLDER, ignoreCase = true) || try {
            Files.isSameFile(File(workspaceDirectory, name).toPath(), File(workspaceDirectory, AGENT_FOLDER).toPath())
        } catch (_: NoSuchFileException) {
            false
        } catch (_: IOException) {
            true
        } catch (_: InvalidPathException) {
            true
        }
    }
}
