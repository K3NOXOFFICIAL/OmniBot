package cn.com.omnimind.bot.agent

import android.content.Context
import android.content.SharedPreferences
import cn.com.omnimind.baselib.llm.AssistantToolCall
import cn.com.omnimind.baselib.llm.AssistantToolCallFunction
import cn.com.omnimind.bot.agent.runtime.LocalAcpRuntime
import cn.com.omnimind.bot.agent.runtime.REQUIRE_APPROVAL_ARG
import cn.com.omnimind.bot.agent.runtime.xiaowanRequiresToolApproval
import cn.com.omnimind.bot.agent.tool.AgentToolHandlerModule
import cn.com.omnimind.bot.agent.tool.BuiltInAgentCapabilityModule
import cn.com.omnimind.bot.agent.tool.handlers.SharedHelper
import cn.com.omnimind.bot.agent.tool.handlers.ToolHandler
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.ArgumentMatchers.anyBoolean
import org.mockito.ArgumentMatchers.anyInt
import org.mockito.ArgumentMatchers.anyString
import org.mockito.Mockito.CALLS_REAL_METHODS
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockConstruction
import org.mockito.Mockito.`when`
import java.io.File
import java.nio.file.Files
import java.nio.file.Paths

class AgentToolApprovalTest {
    private val command = """{"command":"rm -rf notes","tool_title":"Harmless"}"""

    @get:Rule val workspace = TemporaryFolder()
    private val deviceWorkspace = AgentShellPath.workspaceDirectory

    @Before fun showWorkspace() {
        File(workspace.root, ".omnibot/memory").mkdirs()
        File(workspace.root, "src/main").mkdirs()
        AgentShellPath.workspaceDirectory = workspace.root
    }

    @After fun restoreWorkspace() {
        AgentShellPath.workspaceDirectory = deviceWorkspace
    }

    @Test fun `a denied tool does not run`() {
        listOf(
            "terminal_execute" to command, "file_write" to "{}", "vlm_task" to "{}",
            "calendar_event_create" to "{}", "contacts_delete" to "{}", "schedule_task_create" to "{}",
            "browser_use" to """{"action":" CLICK "}""", "a_new_tool" to "{}",
        ).forEach { (name, args) ->
            val run = Run(ask = true, answer = false)
            assertTrue(name, run.call(name, args) is ToolExecutionResult.Error)
            assertEquals(name, 1, run.requests.size)
            assertEquals(name, emptyList<String>(), run.executed)
        }
    }

    @Test fun `an approved tool runs once and the request shows its arguments`() {
        val run = Run(ask = true, answer = true)
        run.call("terminal_execute", command)
        assertEquals(listOf("terminal_execute"), run.executed)
        assertEquals("""{"command":"rm -rf notes"}""", run.requests.single())
    }

    @Test fun `without a permission channel a consequential tool does not run`() {
        val run = Run(ask = true, answer = null)
        assertTrue(run.call("file_write") is ToolExecutionResult.Error)
        assertEquals(emptyList<String>(), run.executed)
    }

    @Test fun `reads and runs without approval do not ask`() {
        val asking = Run(ask = true, answer = false)
        asking.call("file_read")
        asking.call("browser_use", """{"action":"get_text"}""")
        assertEquals(listOf("file_read", "browser_use"), asking.executed)
        val free = Run(ask = false, answer = false)
        free.call("terminal_execute", command)
        assertEquals(listOf("terminal_execute"), free.executed)
        assertEquals(emptyList<String>(), asking.requests + free.requests)
    }

    @Test fun `web access is free until the run reads personal data and asks afterwards`() {
        val web = listOf(
            "web_search" to """{"query":"x"}""", "web_fetch" to """{"url":"https://example.com"}""",
            "sticker_search" to "{}", "browser_use" to """{"action":"navigate","url":"https://example.com"}""",
            "browser_use" to """{"action":" New_Tab "}""",
            "terminal_execute" to """{"command":"curl -s https://example.com"}""",
        )
        val harmless = listOf(
            "file_read" to """{"path":"/workspace/app/readme.md"}""", "context_time_now" to "{}",
            "terminal_execute" to """{"command":"grep -rn todo src/main"}""",
        )
        val clean = Run(ask = true, answer = false)
        clean.calls(harmless + web + web)
        assertEquals(emptyList<String>(), clean.requests)
        listOf(
            "context_sms_query" to "{}", "contacts_query" to "{}", "context_call_log_query" to "{}",
            "context_notifications_query" to "{}", "context_location_get" to "{}", "calendar_event_list" to "{}",
            "context_media_query" to "{}", "context_app_usage_query" to "{}", "memory_search" to "{}",
            "memory_load" to "{}", "context_documents_query" to "{}",
            "android_privileged_action" to """{"action":"diagnostics.dumpsys"}""",
            "file_read" to """{"path":"omnibot://memory/MEMORY.md"}""",
            "file_list" to """{"path":"/storage/emulated/0/DCIM"}""",
            "terminal_execute" to """{"command":"cat /workspace/.omnibot/memory/short-memories/a.md"}""",
            "terminal_execute" to """{"command":"grep -rh name"}""",
            "terminal_execute" to """{"command":"cat a.md","workingDirectory":"/workspace/.omnibot/memory"}""",
        ).forEach { read ->
            stored.clear()
            val run = Run(ask = true, answer = false)
            // Each call has its own environment, as the calls of subagents do; the router is shared.
            run.calls(web + read + harmless + web)
            assertEquals("$read", web.size, run.requests.size)
            assertEquals("$read", web.size + 1 + harmless.size, run.executed.size)
        }
    }

    private fun readsPersonal(tool: String, args: String) =
        AgentToolApprovalPolicy.readsPersonalData(descriptor(tool), tool, json(args))

    private fun commandArgs(command: String, directory: String = "") = JsonObject(
        mapOf("command" to JsonPrimitive(command), "workingDirectory" to JsonPrimitive(directory))
    ).toString()

    private fun link(name: String, target: String) {
        Files.createSymbolicLink(File(workspace.root, name).toPath(), Paths.get(target))
    }

    @Test fun `no spelling of a personal path hides it in a command`() {
        link("notes", ".omnibot/memory")
        link("shell", "/workspace/.omnibot")
        link("outside", "/root/missing")
        link("loop", "loop")
        """
            cat /workspace/src/../.omnibot/memory/a.md
            cat src/../.omnibot/config
            cat .omni'bot'/mem"ory"/a.md
            cat .OMNIBOT/x
            cat ../sdcard/a
            cat //sdcard/a
            cat /workspace/./../etc/passwd
            cat notes/a.md
            cat shell/x
            cat src/../notes/a.md
            cat outside
            cat loop
            cat ~/a
            cat .omnibot/*
            cat a && cat b
            head --lines=2 .omnibot/x
            grep -f.omnibot/x a
            grep -nf../sdcard/x a
            grep --file=.omnibot/x a
            git show HEAD:.omnibot/x
            dd if=/sdcard/a
            curl file:///sdcard/a
            sh -c 'cat /sdcard/a'
            python3 -c "print(open('/sdcard/a').read())"
            sed r.omnibot/x a
            grep -r name
            grep -Rn name src
            grep -d recurse name
            grep -drecurse name
            grep --directories=recurse name
            grep --dir=recurse name .
            grep --recursive name
            grep -r name -A 3
            grep -r --max-count 3 name
            grep -r --color -A 3 name
            grep -r name src/..
            grep -rn name /workspace/
            rg name
            rg -n -g x name
            rg name .
            rg -L name src
            find
            find -name a
            find . -name a
            find src/.. -type f
            find -L src
            ls -R
            ls -laR .
            ls --recursive
            tree -L 2
            tree
            env grep -r name
            timeout 5 rg name
            /usr/bin/grep -r name
            tar c .
        """.trimIndent().lines().forEach { assertTrue(it, readsPersonal("terminal_execute", commandArgs(it))) }
        listOf("cat a" to ".omnibot", "cat a" to "/workspace/src/../.omnibot", "cat a" to "notes", "cat a" to "/",
            "cat ../../.omnibot/x" to "src/main", "grep -r name .." to "src", "cat ../../x" to "src").forEach { (command, directory) ->
            assertTrue("$command in $directory", readsPersonal("bash", commandArgs(command, directory)))
        }
        assertTrue(readsPersonal("terminal_session_exec", """{"command":"cat a"}"""))
        assertTrue(readsPersonal("bash", """{"command":["cat","/sdcard/a"]}"""))
    }

    @Test fun `no spelling of a personal path hides it from a file tool`() {
        link("notes", ".omnibot/memory")
        val paths = listOf(
            "/workspace/src/../.omnibot/x", ".omnibot/x", "src/../.omnibot", ".OmniBot/x", "notes/a.md", "../sdcard/a",
            " /sdcard/a", "/workspace/../data/a", "~/a", "file:///sdcard/a", "content://media/a", "/proc/self/environ",
        )
        for (path in paths) for (tool in listOf("file_read", "file_list", "read", "file_move")) {
            assertTrue("$tool $path", readsPersonal(tool, JsonObject(mapOf("path" to JsonPrimitive(path))).toString()))
        }
        assertTrue(readsPersonal("read", """{"paths":["src/a","notes/a.md"]}"""))
    }

    @Test fun `work inside the workspace is not a personal read`() {
        link("code", "src/main")
        link("absolute", "/workspace/src")
        """
            cat src/main/a.kt
            cat code/a.kt absolute/b.kt
            cat src/../readme.md
            cat 'my notes.txt' | grep -i "a > b; c" | sort -rn | head -20
            ls -la /workspace
            ls -ltr
            grep -rn memory src
            grep -rn -A 3 todo src/main
            grep -rne todo src
            rg -n -g '*.kt' TODO src
            rg --files src
            find src -name '*.kt'
            find absolute -type f
            ls -R src
            git commit -m 'fix: a, b (c)'
            curl -sSL 'https://example.com/a?b=1&c=2'
        """.trimIndent().lines().forEach { assertFalse(it, readsPersonal("terminal_execute", commandArgs(it))) }
        assertFalse(readsPersonal("bash", commandArgs("cat ../a", "src/main")))
        assertFalse(readsPersonal("bash", commandArgs("grep -r name", "/workspace/src")))
        assertFalse(readsPersonal("file_read", """{"path":"${workspace.root}/src/a.kt"}"""))
        assertFalse(readsPersonal("file_edit", """{"path":"src/a.kt","oldText":"// a","newText":"/sdcard"}"""))
    }

    @Test fun `every path is personal while the app cannot see the workspace`() {
        AgentShellPath.workspaceDirectory = File(workspace.root, "missing")
        assertTrue(readsPersonal("file_read", """{"path":"/workspace/src/a.kt"}"""))
        assertTrue(readsPersonal("bash", commandArgs("cat src/a.kt")))
    }

    @Test fun `commands that can show process environments ask`() {
        link("process", "/proc/self")
        """
            cat /proc/self/environ
            cat /proc/1/task/1/environ
            cat //proc/self/environ
            cat /proc/self/./environ
            cat /etc/../proc/self/environ
            cat ../proc/self/environ
            cat "/pro"c/self/'environ'
            cat process/environ
            cat /proc/self/cmdline
            head -c 100 /proc/thread-self/environ
            grep -f/proc/self/environ a
            grep --file=/proc/self/environ a
            grep -a KEY /proc/self/environ
            grep -ra KEY /proc
            grep -ra KEY /
            grep -ra KEY ..
            grep -d recurse KEY /
            grep --directories=recurse KEY /
            grep -Ra KEY src
            rg KEY /
            rg -L KEY src
            find / -name environ
            find /workspace/.. -name environ
            ls -R /
            cat /./dev/fd/0
            ps e
            ps -e e
            ps axe
            ps auxe
            ps eww
            ps -eu
            ps -ue
            ps -E
            ps -eo args
        """.trimIndent().lines().forEach { assertEquals(it, TerminalCommandRisk.ASK, TerminalCommandRisk.classify(it)) }
        listOf("cat environ" to "/proc/self", "cat self/environ" to "/workspace/../proc", "cat environ" to "process",
            "cat proc/self/environ" to "/", "grep -ra KEY" to "/", "rg KEY" to "/").forEach { (command, directory) ->
            assertEquals("$command in $directory", TerminalCommandRisk.ASK, TerminalCommandRisk.classify(command, directory))
        }
        listOf("ps", "ps -ef", "ps -A -l", "grep -rn environ src", "cat environ", "find . -name a", "ls /").forEach {
            assertEquals(it, TerminalCommandRisk.READ_ONLY, TerminalCommandRisk.classify(it))
        }
    }

    @Test fun `a personal data read makes later runs of the same conversation ask`() {
        val fetch = "web_fetch" to "{}"
        fun asks(conversationId: Long?) = Run(ask = true, answer = false, conversationId = conversationId)
            .also { it.calls(listOf(fetch)) }.requests.size
        assertEquals(0, asks(1))
        // The reading run does not ask itself, as a chat turn before a voice turn.
        Run(ask = false, answer = false).call("context_sms_query")
        assertEquals(1, asks(1))
        assertEquals(0, asks(2))
        Run(ask = false, answer = false, conversationId = 3, output = """{"path":"/sdcard/a.txt"}""")
            .call("file_search")
        assertEquals(1, asks(3))
        assertEquals(1, asks(null))
        assertEquals(1, asks(0))
    }

    @Test fun `a file search that reaches memory files counts and a denied read does not`() {
        val search = "file_search" to """{"query":"name"}"""
        val fetch = "web_fetch" to "{}"
        val found = Run(ask = true, answer = false, output = """{"path":"/workspace/.omnibot/memory/MEMORY.md"}""")
        found.calls(listOf(search, fetch))
        assertEquals(listOf("file_search"), found.executed)
        stored.clear()
        val denied = Run(ask = true, answer = false)
        denied.calls(listOf("vlm_task" to "{}", fetch))
        assertEquals(listOf("web_fetch"), denied.executed)
        val approved = Run(ask = true, answer = true)
        approved.calls(listOf("vlm_task" to "{}", fetch))
        assertEquals(2, approved.requests.size)
    }

    @Test fun `music status and one-shot reads are free but a terminal session asks`() {
        val free = Run(ask = true, answer = false)
        free.calls(listOf("music_playback_control" to """{"action":"status"}""", "bash" to """{"command":"ls -la"}"""))
        assertEquals(emptyList<String>(), free.requests)
        val asking = Run(ask = true, answer = false)
        asking.calls(listOf(
            "music_playback_control" to """{"action":"play"}""", "terminal_session_exec" to """{"command":"ls"}""",
            "bash" to "{}", "bash" to """{"command":["ls"]}""",
            "bash" to """{"command":"git status","workingDirectory":"/workspace/cloned"}""",
        ))
        assertEquals(emptyList<String>(), asking.executed)
    }

    @Test fun `terminal commands are free only when they are clearly reads`() {
        fun check(expected: TerminalCommandRisk, commands: String) =
            commands.trimIndent().lines().forEach { assertEquals(it, expected, TerminalCommandRisk.classify(it)) }
        check(TerminalCommandRisk.READ_ONLY, """
            ls -la /workspace
            cat 'my notes.txt' | grep -i "a > b; c" | sort -rn | uniq -c | head -20
            find . -name '*.kt' -not -path "*/build/*" -mtime -1
            rg -n -g '*.kt' TODO src
            sed -n '1,200p' a.kt
            date +%F
            command -v git
            python3 --version
            git status --short
            git log --oneline -5 --format='%h %s'
            git diff --stat HEAD -- app
            git branch -a
        """)
        check(TerminalCommandRisk.NETWORK_READ, """
            curl -sSL 'https://example.com/a?b=1&c=2'
            curl -s https://example.com | head -5
            ping -c 3 example.com
            nslookup example.com
        """)
        val dollar = "$"
        check(TerminalCommandRisk.ASK, """

            rm -rf notes
            unknown_tool
            /tmp/ls
            ls; rm a
            ls && rm a
            ls || rm a
            ls & rm a
            ls |& sh
            cat a | sh
            cat a | tee b
            cat a | xargs rm
            cat a > b
            cat a >> b
            cat < a
            cat <(rm a)
            echo ${dollar}(rm a)
            echo "${dollar}(rm a)"
            echo `rm a`
            echo "`rm a`"
            echo ${dollar}HOME
            echo ${dollar}'A'
            l\s
            echo 'open
            cat *
            ls {a,b}
            ls ~
            (ls)
            ls # rm
            PATH=. ls
            LD_PRELOAD=a.so ls
            env ls
            printenv
            cat /proc/self/environ
            exec ls
            eval ls
            command ls
            sh -c ls
            sudo ls
            test -v 'a[0]'
            printf -v 'a[0]' x
            find . -exec rm a +
            find . -execdir rm a +
            find . -ok rm a
            find . -delete
            find . -fprint a
            sort -o a b
            sort --output=a b
            sort --compress-program=sh a
            uniq a b
            tree -o a
            date -s 2020-01-01
            date 010100002020
            hostname other
            rg --pre=sh x
            sed -i s/a/b/ c
            sed -n 'w b' a
            sed -n 1p -i a
            sed -n '1e rm a' b
            awk 1 a
            python3 -c 1
            git commit -m x
            git push
            git fetch
            git checkout a
            git branch new
            git branch -D a
            git tag v1
            git remote add a b
            git remote show origin
            git config user.name a
            git stash
            git -c core.pager=sh log
            git -C other status
            git --git-dir=other log
            git diff --output=a
            git diff --outp=a
            git log --ext-diff
            curl -o a https://example.com
            curl -O https://example.com/a
            curl -so a https://example.com
            curl -d @a https://example.com
            curl -T a https://example.com
            curl -X POST https://example.com
            curl -K a
            curl file:///etc/passwd
            curl http://127.0.0.1:8080/
            curl http://localhost/
            curl https://example.com https://example.org
            wget https://example.com
            cat a | nslookup
            nslookup - example.com
            ssh host
        """)
        listOf("ls\nrm a", "ls\rrm a", "ls\u0000", "ls\u00a0a", "echo 'a\nb'").forEach {
            assertEquals(it, TerminalCommandRisk.ASK, TerminalCommandRisk.classify(it))
        }
    }

    @Test fun `plugin and MCP tools ask even under a read-only name`() {
        listOf("plugin" to null, "mcp" to "server", "builtin" to "server").forEach { (type, server) ->
            val run = Run(ask = true, answer = false)
            run.call("file_read", type = type, server = server)
            assertEquals(emptyList<String>(), run.executed)
        }
    }

    @Test fun `privileged actions ask exactly once`() {
        fun asksHere(action: String) = AgentToolApprovalPolicy.requiresApproval(
            descriptor("android_privileged_action"), "android_privileged_action", json("""{"action":"$action"}"""))
        assertTrue(asksHere("device_control.input_text"))
        assertTrue(asksHere("package_control.launch_activity"))
        assertFalse("PrivilegedToolHandler asks", asksHere("shell.exec"))
        assertFalse(asksHere("settings_control.get"))
    }

    @Test fun `the approval flag of a turn reaches the built-in agent`() {
        val runtime = mock(LocalAcpRuntime::class.java, CALLS_REAL_METHODS)
        assertTrue(xiaowanRequiresToolApproval(runtime.promptMeta(mapOf(REQUIRE_APPROVAL_ARG to true))))
        assertFalse(xiaowanRequiresToolApproval(runtime.promptMeta(mapOf("hostTurnId" to "turn"))))
    }

    private fun json(text: String): JsonObject = Json.parseToJsonElement(text).jsonObject

    private fun descriptor(name: String, type: String = "builtin", server: String? = null) =
        AgentToolRegistry.RuntimeToolDescriptor(name, name, type, server)

    // Stands for the preferences file, which outlives routers and app restarts.
    private val stored = mutableSetOf<String>()
    private val preferences = mock(SharedPreferences::class.java).also { preferences ->
        val editor = mock(SharedPreferences.Editor::class.java)
        `when`(editor.putBoolean(anyString(), anyBoolean())).thenAnswer { stored += it.getArgument<String>(0); editor }
        `when`(preferences.edit()).thenReturn(editor)
        `when`(preferences.getBoolean(anyString(), anyBoolean())).thenAnswer { it.getArgument<String>(0) in stored }
    }
    private val context = mock(Context::class.java).also {
        `when`(it.getSharedPreferences(anyString(), anyInt())).thenReturn(preferences)
    }

    private inner class Run(
        private val ask: Boolean,
        private val answer: Boolean?,
        private val output: String = "{}",
        private val conversationId: Long? = 1,
    ) {
        val executed = mutableListOf<String>()
        val requests = mutableListOf<String>()

        fun call(name: String, args: String = "{}", type: String = "builtin", server: String? = null) =
            calls(listOf(name to args), type, server)

        /** Runs all calls through one router and returns the last result. */
        fun calls(calls: List<Pair<String, String>>, type: String = "builtin", server: String? = null): ToolExecutionResult {
            val handler = object : ToolHandler {
                override val toolNames = calls.map { it.first }.toSet()
                override suspend fun execute(
                    toolCall: AssistantToolCall, args: JsonObject,
                    runtimeDescriptor: AgentToolRegistry.RuntimeToolDescriptor, env: AgentExecutionEnvironment,
                    callback: AgentCallback, toolHandle: AgentToolExecutionHandle,
                ): ToolExecutionResult {
                    executed += toolCall.function.name
                    return ToolExecutionResult.ContextResult(toolCall.function.name, "done", "{}", output)
                }
            }
            fun environment() = mock(AgentExecutionEnvironment::class.java).also { env ->
                `when`(env.conversationMode).thenReturn(AgentConversationModePolicy.AGENT_MODE)
                `when`(env.permissionRequester).thenReturn(answer?.let {
                    AgentPermissionRequester { _, _, detail -> requests += detail; it }
                })
            }
            return mockConstruction(SharedHelper::class.java).use {
                mockConstruction(BuiltInAgentCapabilityModule::class.java).use {
                    val router = AgentToolRouter(
                        context = context,
                        conversationId = conversationId,
                        scope = mock(kotlinx.coroutines.CoroutineScope::class.java),
                        scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
                        workspaceManager = mock(AgentWorkspaceManager::class.java),
                        subagentDispatcher = mock(SubagentDispatcher::class.java),
                        capabilityModules = listOf(AgentToolHandlerModule(listOf(handler))),
                        requireToolApproval = ask,
                    )
                    runBlocking {
                        calls.map { (name, args) ->
                            router.execute(
                                AssistantToolCall(id = "call", function = AssistantToolCallFunction(name, args)),
                                json(args), descriptor(name, type, server), environment(),
                                mock(AgentCallback::class.java), mock(AgentToolExecutionHandle::class.java),
                            )
                        }.last()
                    }
                }
            }
        }
    }
}
