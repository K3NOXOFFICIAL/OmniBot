package cn.com.omnimind.baselib.shizuku

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ShizukuManagerPackagesTest {
    private val shizuku = "moe.shizuku.privileged.api"
    private val shevery = "com.hamondev.shevery"

    @Test
    fun detectsEitherManagerOnItsOwn() {
        assertTrue(ShizukuManagerPackages.isAnyInstalled { it == shizuku })
        assertTrue(ShizukuManagerPackages.isAnyInstalled { it == shevery })
        assertFalse(ShizukuManagerPackages.isAnyInstalled { false })
    }

    @Test
    fun opensTheOriginalFirstWhenBothAreLaunchable() {
        assertEquals(shizuku, ShizukuManagerPackages.firstLaunchable { it })
    }

    @Test
    fun opensSheveryWhenTheOriginalIdIsOnlyALauncherlessStub() {
        assertEquals(shevery, ShizukuManagerPackages.firstLaunchable { id -> id.takeIf { it == shevery } })
        assertNull(ShizukuManagerPackages.firstLaunchable<String> { null })
    }
}
