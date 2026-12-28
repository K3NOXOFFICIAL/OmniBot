package cn.com.omnimind.bot.ui.channel

import android.app.Application
import android.content.ContentProvider
import android.content.ContentValues
import android.net.Uri
import android.os.ParcelFileDescriptor
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.io.File

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class FileSaveChannelOverwriteTest {
    @get:Rule
    val folder = TemporaryFolder()

    @Test
    fun `saving over a longer file leaves nothing of the old content`() {
        target = folder.newFile("target").apply { writeText("old and much longer content") }
        val source = folder.newFile("source").apply { writeText("new") }
        Robolectric.setupContentProvider(LiteralModeProvider::class.java, "backup.test")

        FileSaveChannel.copyFileToUri(RuntimeEnvironment.getApplication(), source, Uri.parse("content://backup.test/file"))

        assertEquals("new", target.readText())
    }

    /** Truncates only when asked to, as document providers may. */
    class LiteralModeProvider : ContentProvider() {
        override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
            if ('t' in mode) target.writeText("")
            return ParcelFileDescriptor.open(target, ParcelFileDescriptor.MODE_WRITE_ONLY)
        }

        override fun onCreate() = true
        override fun getType(uri: Uri): String? = null
        override fun query(uri: Uri, projection: Array<String>?, selection: String?, args: Array<String>?, sort: String?) = null
        override fun insert(uri: Uri, values: ContentValues?): Uri? = null
        override fun delete(uri: Uri, selection: String?, args: Array<String>?) = 0
        override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<String>?) = 0
    }

    private companion object {
        lateinit var target: File
    }
}
