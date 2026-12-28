package cn.com.omnimind.bot.agent.runtime

/** Config homes of duplicated setups. Official Agents keep their existing paths. */
private const val AGENT_SETUPS_ROOT = "/root/.omnibot/agent-setups"
private val AGENT_SETUP_ID = Regex("[A-Za-z0-9-]+")

/** Harnesses whose configuration and login can be relocated by [AgentProviderMappingInput.home]. */
private val SETUP_CONFIG_ADAPTER_IDS =
    setOf("codex", "claude-code", "kimi-code", "pi", "open-code")

internal val AcpAgentProfile.supportsSetups: Boolean
    get() = officialRuntime?.harnessAdapter?.configAdapterId in SETUP_CONFIG_ADAPTER_IDS

/** Only Claude Code signs in through its own unmodified CLI in the terminal. */
internal val AcpAgentProfile.supportsOwnLogin: Boolean
    get() = officialRuntime?.harnessAdapter?.configAdapterId == "claude-code"

/**
 * Terminal script for the official Claude sign-in. The CLI alone handles and
 * stores the credentials; the app only chooses this setup's config directory.
 */
internal fun claudeLoginScript(profile: AcpAgentProfile): String {
    require(profile.supportsOwnLogin) { "${profile.name} does not support its own sign-in." }
    return buildString {
        appendLine("#!/bin/sh")
        appendLine("PATH=\"/root/.npm-global/bin:\$PATH\"; export PATH")
        // An API key or gateway from the terminal environment would override the sign-in.
        appendLine("unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN ANTHROPIC_BASE_URL")
        profile.setupHome?.let {
            appendLine("mkdir -p '$it'")
            appendLine("export CLAUDE_CONFIG_DIR='$it'")
        }
        appendLine("exec claude auth login")
    }
}

/** Null means the Harness default location. */
internal val AcpAgentProfile.setupHome: String?
    get() = baseHarnessId?.let {
        require(AGENT_SETUP_ID.matches(id)) { "Invalid Agent setup id: $id" }
        "$AGENT_SETUPS_ROOT/$id"
    }

/** Move a default Harness path below this setup's home. */
internal fun AgentProviderMappingInput.setupPath(defaultPath: String, defaultHome: String): String =
    home?.let { it + defaultPath.removePrefix(defaultHome) } ?: defaultPath
