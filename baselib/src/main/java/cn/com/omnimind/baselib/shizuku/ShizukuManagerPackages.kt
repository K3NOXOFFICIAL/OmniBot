package cn.com.omnimind.baselib.shizuku

/** Manager apps that serve the Shizuku API, in lookup order. */
internal object ShizukuManagerPackages {
    const val SHIZUKU = "moe.shizuku.privileged.api"

    /** Shizuku fork with its own package id: https://github.com/HmnDev-Tech/shevery */
    const val SHEVERY = "com.hamondev.shevery"

    private val candidates = listOf(SHIZUKU, SHEVERY)

    fun isAnyInstalled(isInstalled: (String) -> Boolean): Boolean = candidates.any(isInstalled)

    /**
     * Resolves by launch intent, not by install state: Shevery can install a
     * launcher-less compatibility stub under the original Shizuku package id.
     */
    fun <T : Any> firstLaunchable(launchIntent: (String) -> T?): T? =
        candidates.firstNotNullOfOrNull(launchIntent)
}
