package cn.com.omnimind.bot.agent

/**
 * Local risk check for one-shot terminal commands. It accepts only what it fully understands:
 * literal words, pipes, listed programs and listed options. Everything else is [ASK].
 */
internal enum class TerminalCommandRisk {
    READ_ONLY, NETWORK_READ, ASK;

    /** [flags] null: the program has no option that writes, executes or connects. */
    private class Rule(
        val flags: Regex? = null,
        val minOperands: Int = 0,
        val maxOperands: Int = Int.MAX_VALUE,
        val operand: Regex? = null,
        val risk: TerminalCommandRisk = READ_ONLY,
    ) {
        fun accepts(args: List<String>): Boolean {
            val (options, operands) = args.partition { it.startsWith("-") && it != "-" }
            return (flags == null || options.all(flags::matches)) &&
                operands.size in minOperands..maxOperands && (operand == null || operands.all(operand::matches))
        }
    }

    companion object {
        private val anyOptions = Rule()
        private val noArguments = Rule(Regex("(?!)"), maxOperands = 0)

        // Not here on purpose: env/printenv (runs programs, prints keys), test and printf (bash
        // evaluates substitutions inside their arguments), awk, xargs, tee, less, interpreters.
        private val rules: Map<String, Rule> = listOf(
            "ls", "pwd", "whoami", "id", "uname", "nproc", "uptime", "free", "df", "du", "stat",
            "cat", "head", "tail", "wc", "cut", "tr", "nl", "od", "cmp", "echo", "true", "false",
            "basename", "dirname", "realpath", "readlink", "which",
            "md5sum", "sha1sum", "sha256sum", "grep", "egrep", "fgrep",
        ).associateWith { anyOptions } + mapOf(
            "hostname" to noArguments,
            // Without a dash, "e" prints environments. ps reads "-u" without a known user that way too.
            "ps" to Rule(Regex("-[eAfl]+"), maxOperands = 0),
            "date" to Rule(Regex("-u|-R|-I\\w*"), operand = Regex("\\+.*")),
            "sort" to Rule(Regex("-[nrufbghVck0-9,]+|-t.?")),
            "uniq" to Rule(Regex("-[cdui]+"), maxOperands = 1), // a second operand is the output file
            "diff" to Rule(Regex("-[ruNqwbBia]+|-U\\d+|--(brief|recursive|unified)")),
            "file" to Rule(Regex("-[biL]+|--(brief|mime-type)")),
            "tree" to Rule(Regex("-[adfshDpiL]+")),
            "rg" to Rule(
                Regex(
                    "-[nilcwvSsFNHuUx.]+|-[ABCgtTem]\\d*|" +
                        "--(files|hidden|no-ignore|line-number|ignore-case|count|files-with-matches|fixed-strings)"
                )
            ),
            "find" to Rule(
                Regex(
                    "-(name|iname|path|ipath|regex|iregex|type|maxdepth|mindepth|size|mtime|mmin|newer|" +
                        "empty|perm|user|group|print|print0|ls|not|a|o|and|or|prune|[LHP]|\\d+[A-Za-z]?)"
                )
            ),
            "curl" to Rule(
                Regex("-[sSfLIi46]+|--(silent|show-error|fail|location|head|include)"), maxOperands = 1,
                // Named hosts only: no local services by address, no file: or other schemes.
                operand = Regex("https?://([A-Za-z0-9-]+\\.)+[A-Za-z]{2,}(:\\d+)?([/?#].*)?"), risk = NETWORK_READ,
            ),
            "ping" to Rule(Regex("-[cW46]\\d*"), operand = Regex("[A-Za-z0-9.:-]+"), risk = NETWORK_READ),
            // Without a host, nslookup reads commands from its input.
            "nslookup" to Rule(Regex("(?!)"), minOperands = 1, operand = Regex("[A-Za-z0-9][A-Za-z0-9.:-]*"), risk = NETWORK_READ),
        )

        private val gitDiffFlags = Regex(
            "-\\d+|-[npsw]|-U\\d+|--(oneline|stat|shortstat|numstat|name-only|name-status|graph|decorate|all|cached|" +
                "staged|no-color|no-ext-diff|no-textconv|no-patch|patch|merges|no-merges|reverse|follow)|" +
                "--(format|pretty|since|until|after|before|author|grep|max-count|date)=.*|--"
        )
        private val gitRules = mapOf(
            "status" to Rule(Regex("-[sbu]+|--(short|long|branch|porcelain|ignored)")),
            "log" to Rule(gitDiffFlags), "show" to Rule(gitDiffFlags), "diff" to Rule(gitDiffFlags),
            "rev-parse" to Rule(Regex("--(abbrev-ref|short|show-toplevel|verify)")),
            "ls-files" to Rule(Regex("-[smocd]+|--(others|cached|modified|exclude-standard)")),
            // An operand would create a branch, tag or remote.
            "branch" to Rule(Regex("-[arv]+|--(list|all|remotes|show-current)"), maxOperands = 0),
            "tag" to Rule(Regex("-l|--list"), maxOperands = 0),
            "remote" to Rule(Regex("-v"), maxOperands = 0),
        )
        private val versionPrograms = setOf("python", "python3", "node", "git")

        private val grepPrograms = setOf("grep", "egrep", "fgrep")
        private val searchPrograms = setOf("rg", "find", "tree", "du", "rgrep", "ag", "ack", "fd")
        private val shortOptionsWithValue = grepPrograms.associateWith { "efmABCdD" } +
            mapOf("rg" to "efgtTmABCEMjrd", "ls" to "ITw", "tree" to "LPIHTo", "du" to "BXdt")
        private val longOptionsWithoutValue = setOf(
            "--files", "--hidden", "--no-ignore", "--line-number", "--ignore-case", "--count",
            "--files-with-matches", "--fixed-strings", "--recursive",
        )
        private val plainWord = Regex("[A-Za-z0-9_./:=,@%+-]*")
        private const val MAX_PATH_LENGTH = 4096

        fun classify(command: String, workingDirectory: String = ""): TerminalCommandRisk {
            val stages = parse(command.trim()) ?: return ASK
            return stages.maxOf { stage(it, workingDirectory) }
        }

        /** True when the command can read personal data. What cannot be parsed or resolved counts. */
        fun readsPersonalData(command: String, workingDirectory: String): Boolean {
            val stages = parse(command.trim()) ?: return true
            val directory = AgentShellPath.workingDirectory(workingDirectory)
            return directory.isPersonal || stages.any { words ->
                runsCode(words, workingDirectory) || paths(words, directory).any { it.isPersonal } ||
                    searchRoots(words, directory).any { it.containsMemory }
            }
        }

        /** True when an argument is a program of its own, whose paths are not visible as words. */
        private fun runsCode(words: List<String>, workingDirectory: String): Boolean {
            val program = words.firstOrNull() ?: return false
            return when {
                program in rules -> false
                program == "sed" -> stage(words, workingDirectory) == ASK
                program == "git" && words.getOrNull(1)?.startsWith("-") != true -> false
                else -> !words.all(plainWord::matches)
            }
        }

        /** Every place an argument can name, also as the value of an option (`-fa`, `--file=a`, `if=a`). */
        private fun paths(words: List<String>, directory: AgentShellPath): List<AgentShellPath> =
            words.drop(1).flatMap { word ->
                val starts = word.indices.filter { word[it] in "=@,:" && !word.startsWith("//", it + 1) }.map { it + 1 } +
                    if (word.startsWith("-")) maxOf(1, word.length - MAX_PATH_LENGTH) until word.length else listOf(0)
                starts.map(word::substring).filter { it.isNotEmpty() }.map(directory::resolve)
            }

        /** The places where a recursive search can start; empty for a command that does not search. */
        private fun searchRoots(words: List<String>, directory: AgentShellPath): List<AgentShellPath> {
            val program = words.firstOrNull() ?: return emptyList()
            // An unlisted program can start another one, as in "timeout 5 rg name".
            val commands = if (program in rules || program == "git") listOf(words) else words.indices.map(words::drop)
            return commands.filter(::isRecursive).flatMap { command ->
                paths(command, directory) + listOfNotNull(
                    directory.takeIf { searchesWorkingDirectory(command) },
                    AgentShellPath.anywhere.takeIf { followsLinks(command) },
                )
            }
        }

        private fun name(words: List<String>) = words.first().substringAfterLast('/')

        private fun hasOption(words: List<String>, letters: String, long: Regex) = words.drop(1).any { word ->
            if (word.startsWith("--")) long.matches(word) else word.startsWith("-") && word.any { it in letters }
        }

        // GNU programs accept shortened long options.
        private fun isRecursive(words: List<String>): Boolean = when (val program = name(words)) {
            in searchPrograms -> true
            in grepPrograms -> hasOption(words, "rRd", Regex("--(rec|de|di).*"))
            "ls" -> hasOption(words, "R", Regex("--rec.*"))
            "diff" -> hasOption(words, "r", Regex("--rec.*"))
            else -> program !in rules && program !in setOf("git", "sed")
        }

        private fun followsLinks(words: List<String>): Boolean = when (name(words)) {
            in grepPrograms -> hasOption(words, "R", Regex("--de.*"))
            "rg" -> hasOption(words, "L", Regex("--fol.*"))
            "ls" -> hasOption(words, "L", Regex("--deref.*"))
            "tree" -> hasOption(words, "l", Regex("(?!)"))
            "find" -> words.any { it == "-L" || it == "-follow" }
            else -> false
        }

        /** True when a search names no start. When an option is not known, its next word is not counted. */
        private fun searchesWorkingDirectory(words: List<String>): Boolean {
            val program = name(words)
            val args = words.drop(1)
            if (program == "find") return args.firstOrNull { it !in setOf("-H", "-L", "-P") }?.startsWith("-") != false
            val withValue = shortOptionsWithValue[program] ?: return program in searchPrograms
            var needsPattern = program == "rg" || program in grepPrograms
            var operands = 0
            var index = 0
            while (index < args.size) {
                val word = args[index++]
                if (word == "--") {
                    operands += args.size - index
                    break
                }
                if (word.startsWith("--")) {
                    if (word == "--files" || word.startsWith("--regexp=") || word.startsWith("--file=")) needsPattern = false
                    if ('=' !in word && word !in longOptionsWithoutValue && args.getOrNull(index)?.startsWith("-") == false) index++
                } else if (word.startsWith("-") && word != "-") {
                    val option = word.indices.drop(1).firstOrNull { word[it] in withValue } ?: continue
                    if (word[option] in "ef") needsPattern = false
                    if (option == word.lastIndex) index++
                } else {
                    operands++
                }
            }
            return operands <= if (needsPattern) 1 else 0
        }

        private fun stage(words: List<String>, workingDirectory: String): TerminalCommandRisk {
            val program = words.firstOrNull() ?: return ASK
            val args = words.drop(1)
            val directory = AgentShellPath.workingDirectory(workingDirectory)
            if (directory.isKernelFile || paths(words, directory).any { it.isKernelFile }) return ASK
            // Such a search reaches /proc.
            if (searchRoots(words, directory).any { it.isRoot }) return ASK
            if (program in versionPrograms && args == listOf("--version")) return READ_ONLY
            if (program == "command" && args.size == 2 && args[0] == "-v") return READ_ONLY
            // sed scripts can write and execute: only "print these lines" is known to be a read.
            if (program == "sed") {
                return if (args.size >= 2 && args[0] == "-n" && Regex("\\d+(,(\\d+|\\$))?p").matches(args[1]) &&
                    args.drop(2).none { it.startsWith("-") }
                ) READ_ONLY else ASK
            }
            if (program == "git") {
                // Repository settings can name programs to run, so a repository the call selects asks.
                if (workingDirectory.trim().trimEnd('/') !in setOf("", AgentWorkspaceManager.SHELL_ROOT_PATH)) return ASK
                return if (gitRules[args.firstOrNull()]?.accepts(args.drop(1)) == true) READ_ONLY else ASK
            }
            val rule = rules[program] ?: return ASK
            return if (rule.accepts(args)) rule.risk else ASK
        }

        /** Splits into pipe stages of literal words, or null when the shell would do anything more. */
        private fun parse(command: String): List<List<String>>? {
            val stages = mutableListOf(mutableListOf<String>())
            var word: StringBuilder? = null
            var quote: Char? = null
            for (char in command) {
                if (char.isISOControl() && char != '\t') return null
                when {
                    quote != null -> when {
                        char == quote -> quote = null
                        quote == '"' && char in setOf('$', '`', '\\', '!') -> return null
                        else -> word!!.append(char)
                    }
                    char == '\'' || char == '"' -> {
                        quote = char
                        word = word ?: StringBuilder()
                    }
                    char == ' ' || char == '\t' || char == '|' -> {
                        word?.let { stages.last() += it.toString() }
                        word = null
                        if (char == '|') stages += mutableListOf<String>()
                    }
                    char.isLetterOrDigit() || char in "_-./:=,@%+" ->
                        word = (word ?: StringBuilder()).append(char)
                    else -> return null
                }
            }
            if (quote != null) return null
            word?.let { stages.last() += it.toString() }
            return stages
        }
    }
}
