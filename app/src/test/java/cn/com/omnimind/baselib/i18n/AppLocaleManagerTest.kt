package cn.com.omnimind.baselib.i18n

import android.content.Context
import android.content.SharedPreferences
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.ArgumentMatchers.anyInt
import org.mockito.ArgumentMatchers.anyString
import org.mockito.ArgumentMatchers.isNull
import org.mockito.Mockito.`when`
import org.mockito.Mockito.mock
import java.util.Locale

class AppLocaleManagerTest {
    private val originalLocale = Locale.getDefault()

    @After
    fun restore() {
        Locale.setDefault(originalLocale)
        AppLocaleManager::class.java.getDeclaredField("appliedLanguageMode").apply {
            isAccessible = true
            set(null, null)
        }
    }

    private fun contextWithStoredMode(stored: String?): Context {
        val prefs = mock(SharedPreferences::class.java)
        `when`(prefs.getString(anyString(), isNull())).thenReturn(stored)
        val context = mock(Context::class.java)
        `when`(context.applicationContext).thenReturn(context)
        `when`(context.getSharedPreferences(anyString(), anyInt())).thenReturn(prefs)
        return context
    }

    @Test
    fun aSystemLocaleResetDoesNotReplaceTheChosenEnglish() {
        AppLocaleManager.refreshLanguageMode(contextWithStoredMode("en"))
        // A rotation or dark-mode switch puts the zh-CN system locale back.
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        assertTrue(AppLocaleManager.isEnglish())
        assertEquals("Omnibot", AppLocaleManager.brandName())
    }

    @Test
    fun theChosenChineseSurvivesAnEnglishSystemLocale() {
        AppLocaleManager.refreshLanguageMode(contextWithStoredMode("zhHans"))
        Locale.setDefault(Locale.US)
        assertFalse(AppLocaleManager.isEnglish())
        assertEquals(PromptLocale.ZH_CN, AppLocaleManager.currentPromptLocale())
    }

    @Test
    fun resolvePromptLocaleRespectsExplicitModeAndSystemFallback() {
        assertEquals(
            PromptLocale.EN_US,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.EN, Locale.SIMPLIFIED_CHINESE)
        )
        assertEquals(
            PromptLocale.ZH_CN,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.ZH_HANS, Locale.US)
        )
        assertEquals(
            PromptLocale.EN_US,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.SYSTEM, Locale.US)
        )
        assertEquals(
            PromptLocale.ZH_CN,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.SYSTEM, Locale.SIMPLIFIED_CHINESE)
        )
        assertEquals(
            PromptLocale.EN_US,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.AR, Locale.SIMPLIFIED_CHINESE)
        )
        assertEquals(
            PromptLocale.EN_US,
            AppLocaleManager.resolvePromptLocale(AppLanguageMode.SYSTEM, Locale.forLanguageTag("ar"))
        )
    }
}
