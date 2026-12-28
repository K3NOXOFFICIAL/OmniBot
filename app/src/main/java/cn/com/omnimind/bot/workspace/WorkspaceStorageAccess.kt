package cn.com.omnimind.bot.workspace

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings

object WorkspaceStorageAccess {
    val REQUIRED_PERMISSION_NAME: String
        get() = t("内置 workspace", "Built-in workspace")

    fun isGranted(context: Context): Boolean {
        return true
    }

    fun requiredPermissionNames(): List<String> = listOf(REQUIRED_PERMISSION_NAME)

    fun buildSettingsIntent(context: Context): Intent {
        return Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${context.packageName}")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
    }

    fun buildFallbackSettingsIntent(): Intent {
        return Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
    }

    fun looksLikePermissionError(throwable: Throwable): Boolean {
        return false
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
