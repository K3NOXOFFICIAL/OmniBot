package cn.com.omnimind.bot.agent

import java.io.File
import java.io.IOException
import java.io.InputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class FolderAttachmentCopierTest {
    @get:Rule
    val temp = TemporaryFolder()

    private class FakeSource(
        val folders: Map<String, List<FolderEntry>>,
        val contents: Map<String, () -> InputStream?> = emptyMap(),
    ) : FolderSource {
        override fun children(folderId: String) = folders[folderId] ?: throw IOException("no list")
        override fun open(fileId: String): InputStream? =
            (contents[fileId] ?: { fileId.byteInputStream() })()
    }

    private fun file(id: String, name: String = id, size: Long? = null, virtual: Boolean = false) =
        FolderEntry(id, name, false, size, virtual)

    private fun folder(id: String, name: String = id) = FolderEntry(id, name, true)

    private val target get() = File(temp.root, "batch/picked")

    private fun assertLimit(limit: FolderLimit, source: FolderSource, limits: FolderLimits) {
        val neighbour = File(temp.root, "batch/neighbour").apply { parentFile!!.mkdirs(); writeText("keep") }
        val error = assertThrows(FolderLimitException::class.java) {
            FolderAttachmentCopier(source, limits).copy("root", target)
        }
        assertEquals(limit, error.limit)
        assertFalse(target.exists())
        assertEquals("keep", neighbour.readText())
    }

    @Test
    fun copiesTreeAndReportsFiles() {
        val source = FakeSource(mapOf("root" to listOf(file("a"), folder("d")), "d" to listOf(file("bb"))))
        val result = FolderAttachmentCopier(source).copy("root", target)
        assertEquals(FolderCopyResult(listOf("a", "d/bb"), 3, 0), result)
        assertEquals("bb", File(target, "d/bb").readText())
    }

    @Test
    fun traversalNamesStayInsideTheFolder() {
        val source = FakeSource(
            mapOf(
                "root" to listOf(file("1", "../../evil"), file("2", ".."), folder("d", "../up")),
                "d" to listOf(file("3", "/etc/x\\y")),
            )
        )
        val result = FolderAttachmentCopier(source).copy("root", target)
        assertEquals(listOf(".._.._evil", "unnamed", ".._up/_etc_x_y"), result.files)
        assertEquals(listOf("batch"), temp.root.list()!!.toList())
        assertTrue(result.files.all { File(target, it).isFile })
    }

    @Test
    fun cleansEmptyControlAndLongNames() {
        assertEquals("unnamed", cleanAttachmentName("  "))
        assertEquals("a_b_c", cleanAttachmentName("a\nb‮c"))
        assertEquals(".gitignore", cleanAttachmentName(".gitignore"))
        val long = cleanAttachmentName("😀".repeat(100) + ".txt")
        assertTrue(long.endsWith("😀.txt"))
        assertTrue(long.toByteArray().size <= 200)
    }

    @Test
    fun duplicateNamesAreAllKept() {
        val source = FakeSource(mapOf("root" to listOf(file("1", "a.txt"), file("2", "A.txt"), file("3", "a.txt"))))
        val result = FolderAttachmentCopier(source).copy("root", target)
        assertEquals(listOf("a.txt", "A (2).txt", "a (3).txt"), result.files)
        assertEquals("3", File(target, "a (3).txt").readText())
    }

    @Test
    fun fileLimitRemovesOnlyThePartialCopy() =
        assertLimit(FolderLimit.FILES, FakeSource(mapOf("root" to List(3) { file("f$it") })), FolderLimits(maxFiles = 2))

    @Test
    fun byteLimitCountsRealBytesAndReportedSize() {
        assertLimit(FolderLimit.BYTES, FakeSource(mapOf("root" to listOf(file("1234"), file("5678")))), FolderLimits(maxBytes = 7))
        val neverOpened = FakeSource(mapOf("root" to listOf(file("big", size = 8))), mapOf("big" to { error("opened") }))
        assertLimit(FolderLimit.BYTES, neverOpened, FolderLimits(maxBytes = 7))
    }

    @Test
    fun depthLimitStopsNestedFolders() {
        val source = FakeSource(mapOf("root" to listOf(folder("1")), "1" to listOf(folder("2")), "2" to emptyList()))
        assertLimit(FolderLimit.DEPTH, source, FolderLimits(maxDepth = 1))
        FolderAttachmentCopier(source, FolderLimits(maxDepth = 2)).copy("root", target)
    }

    @Test
    fun cancelRemovesThePartialCopy() {
        var cancelled = false
        val source = FakeSource(mapOf("root" to listOf(file("1"), file("2"))))
        assertThrows(AttachmentCopyCancelledException::class.java) {
            FolderAttachmentCopier(source, isCancelled = { cancelled }, onProgress = { files, _ -> cancelled = files == 1 })
                .copy("root", target)
        }
        assertFalse(target.exists())
    }

    @Test
    fun unreadableAndVirtualEntriesAreSkippedAndCounted() {
        val broken = object : InputStream() {
            private var first = true
            override fun read(): Int = if (first) 1.also { first = false } else throw IOException("gone")
            override fun read(b: ByteArray, off: Int, len: Int): Int = read().let { 1 }
        }
        val source = FakeSource(
            mapOf("root" to listOf(file("denied"), file("broken"), file("doc", virtual = true), folder("locked"), folder("root"), file("ok"))),
            mapOf("denied" to { throw SecurityException() }, "broken" to { broken }),
        )
        val result = FolderAttachmentCopier(source).copy("root", target)
        assertEquals(FolderCopyResult(listOf("ok"), 2, 4), result)
        assertEquals(listOf("ok"), target.list()!!.toList())
    }

    @Test
    fun promptListsTheFolderFiles() {
        val text = AgentAttachmentPromptSupport.buildUserMessageText(
            "Look",
            listOf(mapOf("name" to "docs", "promptPath" to "/w/docs", "fileCount" to 3, "files" to listOf("a.txt", "d/b.txt"))),
        )
        assertTrue(text, text.contains("- docs: /w/docs\n  - a.txt\n  - d/b.txt\n  - … (3)"))
    }
}
