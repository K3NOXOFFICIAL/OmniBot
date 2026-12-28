package cn.com.omnimind.bot.agent.runtime

/** Launch configuration of additional processes of one Agent. Sessions stay in the primary home. */
private const val ADDITIONAL_PROCESSES_ROOT = "/root/.omnibot/agent-processes"
private val ADDITIONAL_PROCESS_ID = Regex("[A-Za-z0-9-]+")

/**
 * Where an additional process of an Agent keeps its launch configuration, so that it never overwrites
 * the files of the primary process, while both see the same sessions.
 *
 * [home] goes into [AgentProviderMappingInput.home]. [environment] is applied after the environment of
 * the mapping, and points what must be shared back to the primary home.
 */
internal class AdditionalAgentProcessHome(
    val home: String,
    val environment: Map<String, String>,
    private val primaryConfigDir: String,
    private val configDir: String,
    /** Exist in the primary before the first link, so that new sessions are written there. */
    private val sharedDirectories: List<String>,
    /** A file that the Harness keeps outside its default home, but inside a relocated one. */
    private val outsideFile: String? = null,
    /** Entries that each process must have for itself. */
    private val ownEntries: List<String> = emptyList(),
) {
    /**
     * Run before each launch and before the config is read. Links every entry of the primary config
     * directory except [managedPaths], the files that this process writes itself. [baseConfigPath] starts
     * as a copy of the primary one, because the launch config keeps what the user added to it.
     */
    fun prepareScript(managedPaths: Collection<String>, baseConfigPath: String?): String {
        val managed = (managedPaths + listOfNotNull(baseConfigPath)).distinct()
        require(managed.all { it.startsWith("$configDir/") }) {
            "An additional Agent process must not write a primary config path."
        }
        val own = (managed.map { it.removePrefix("$configDir/").substringBefore("/") } + ownEntries).distinct()
        return buildString {
            appendLine("set -e")
            appendLine("mkdir -p \"$configDir\" \"$primaryConfigDir\"")
            appendLine("chmod 700 \"$home\"")
            sharedDirectories.forEach { appendLine("mkdir -p \"$it\"") }
            // An earlier launch can have linked a file that this one writes, and a write follows the link.
            own.forEach { appendLine("if [ -L \"$configDir/$it\" ]; then rm -f \"$configDir/$it\"; fi") }
            appendLine("for entry in \"$primaryConfigDir\"/* \"$primaryConfigDir\"/.[!.]*; do")
            appendLine("  [ -e \"\$entry\" ] || continue")
            appendLine("  name=\"\${entry##*/}\"")
            appendLine("  case \"\$name\" in")
            // SQLite finds these next to the real database, not next to the link.
            appendLine("    *-wal|*-shm) continue ;;")
            own.forEach { appendLine("    \"$it\") continue ;;") }
            appendLine("  esac")
            appendLine(LINK_WHEN_ABSENT)
            appendLine("done")
            outsideFile?.let {
                appendLine("entry=\"$it\"; name=\"\${entry##*/}\"")
                appendLine("if [ -e \"\$entry\" ]; then")
                appendLine(LINK_WHEN_ABSENT)
                appendLine("fi")
            }
            baseConfigPath?.let {
                val primary = primaryConfigDir + it.removePrefix(configDir)
                appendLine("if [ -f \"$primary\" ]; then cp \"$primary\" \"$it\"; fi")
            }
        }.replace("@DIR@", configDir)
    }

    private companion object {
        /** A real file stays: a Harness that replaces a link by renaming wrote newer data there. */
        const val LINK_WHEN_ABSENT =
            "  if [ ! -e \"@DIR@/\$name\" ]; then ln -sfn \"\$entry\" \"@DIR@/\$name\"; fi"
    }
}

/**
 * Null for an Agent that cannot have an additional process.
 */
internal fun additionalAgentProcessHome(
    profile: AcpAgentProfile,
    processId: String,
): AdditionalAgentProcessHome? {
    require(ADDITIONAL_PROCESS_ID.matches(processId)) { "Invalid Agent process id: $processId" }
    val home = "$ADDITIONAL_PROCESSES_ROOT/$processId"
    val setupHome = profile.setupHome
    return when (AcpHarnessAdapters.forProfile(profile).configAdapterId) {
        "codex" -> (setupHome ?: AgentRuntimeDefaults.CODEX_HOME).let { primary ->
            AdditionalAgentProcessHome(
                home, emptyMap(), primary, home, listOf("$primary/sessions", "$primary/archived_sessions"),
                // Codex keeps the writer lock of a closed session until it exits. The app closes a session
                // in one process before another one loads it.
                ownEntries = listOf("thread-writer-locks"),
            )
        }
        "claude-code" -> (setupHome ?: CLAUDE_HOME).let { primary ->
            AdditionalAgentProcessHome(
                home, emptyMap(), primary, home, listOf("$primary/projects"),
                outsideFile = "$CLAUDE_HOME.json".takeIf { setupHome == null },
            )
        }
        "open-code" -> (setupHome ?: "/root").let { primary ->
            AdditionalAgentProcessHome(
                home,
                mapOf(
                    "XDG_DATA_HOME" to "$primary/.local/share",
                    "XDG_STATE_HOME" to "$primary/.local/state",
                ),
                "$primary/.config/opencode", "$home/.config/opencode", emptyList(),
            )
        }
        // Kimi Code can replace the linked session index with a copy. It finds the sessions without it.
        "kimi-code" -> (setupHome ?: KIMI_CODE_HOME).let { primary ->
            AdditionalAgentProcessHome(
                home, emptyMap(), primary, home, listOf("$primary/sessions", "$primary/database", "$primary/locks"),
            )
        }
        // The adapter reads the models file from its own variable and everything else from the Agent dir.
        "pi" -> (setupHome ?: PI_AGENT_HOME).let { primary ->
            AdditionalAgentProcessHome(
                home, mapOf("PI_CODING_AGENT_DIR" to primary), primary, home, listOf("$primary/sessions"),
            )
        }
        else -> null
    }
}
