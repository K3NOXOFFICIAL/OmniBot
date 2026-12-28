import 'package:ui/features/home/pages/agent/agent_settings_catalog.dart';

const _bool = AgentSettingType.toggle;
const _choice = AgentSettingType.choice;
const _number = AgentSettingType.number;
const _text = AgentSettingType.text;

/// Documented keys of `settings.json`, see
/// https://code.claude.com/docs/en/settings-reference.
const claudeSettingsCatalog = AgentSettingsCatalog(
  harnessId: 'claude-code-acp',
  managed: [
    ManagedAgentSetting(
      ['model', 'availableModels'],
      SettingText('Model and Provider', '模型与提供商'),
      SettingText(
        'The app sets these from the selected Provider.',
        '由应用根据所选提供商设置。',
      ),
    ),
    ManagedAgentSetting(
      ['env', 'apiKeyHelper'],
      SettingText('Environment and keys', '环境变量与密钥'),
      SettingText('Values are never shown here.', '此处不会显示具体值。'),
    ),
  ],
  groups: [
    AgentSettingGroup(SettingText('Answers', '回答'), [
      AgentSetting(
        'language',
        _text,
        SettingText('Language', '语言'),
        SettingText(
          'Language Claude answers in, for example german.',
          'Claude 回答所用的语言，例如 german。',
        ),
      ),
      AgentSetting(
        'outputStyle',
        _choice,
        SettingText('Output style', '输出风格'),
        SettingText('How Claude writes its answers.', 'Claude 撰写回答的方式。'),
        defaultValue: 'default',
        choices: {
          'default': SettingText('Standard', '标准'),
          'Proactive': SettingText('Proactive', '主动'),
          'Explanatory': SettingText('Explanatory', '讲解'),
          'Learning': SettingText('Learning', '学习'),
        },
      ),
      AgentSetting(
        'alwaysThinkingEnabled',
        _bool,
        SettingText('Extended thinking', '扩展思考'),
        SettingText('Claude thinks before it answers.', 'Claude 在回答前先思考。'),
        defaultValue: true,
      ),
      AgentSetting(
        'effortLevel',
        _choice,
        SettingText('Effort', '推理强度'),
        SettingText(
          'How much work Claude puts into an answer. A choice in the chat wins.',
          'Claude 为回答投入的程度。聊天中的选择优先。',
        ),
        choices: {
          'low': SettingText('Low', '低'),
          'medium': SettingText('Medium', '中'),
          'high': SettingText('High', '高'),
          'xhigh': SettingText('Very high', '极高'),
        },
      ),
      AgentSetting(
        'fastMode',
        _bool,
        SettingText('Fast mode', '快速模式'),
        SettingText(
          'Faster answers at a higher price per token.',
          '回答更快，但每个 token 的价格更高。',
        ),
        defaultValue: false,
      ),
    ]),
    AgentSettingGroup(SettingText('Context and memory', '上下文与记忆'), [
      AgentSetting(
        'autoCompactEnabled',
        _bool,
        SettingText('Compact automatically', '自动压缩'),
        SettingText(
          'Summarises the conversation when the context is almost full.',
          '上下文将满时自动总结对话。',
        ),
        defaultValue: true,
      ),
      AgentSetting(
        'autoMemoryEnabled',
        _bool,
        SettingText('Automatic memory', '自动记忆'),
        SettingText(
          'Claude saves useful facts about a project for later sessions.',
          'Claude 会保存项目的有用信息供以后使用。',
        ),
        defaultValue: true,
      ),
      AgentSetting(
        'fileCheckpointingEnabled',
        _bool,
        SettingText('File checkpoints', '文件检查点'),
        SettingText(
          'Keeps copies of edited files so that changes can be undone.',
          '保留已编辑文件的副本，以便撤销更改。',
        ),
        defaultValue: true,
      ),
      AgentSetting(
        'cleanupPeriodDays',
        _number,
        SettingText('Keep sessions (days)', '会话保留天数'),
        SettingText(
          'Older sessions are deleted from the device.',
          '更早的会话会从设备中删除。',
        ),
        defaultValue: 30,
        min: 1,
      ),
      AgentSetting(
        'skillListingMaxDescChars',
        _number,
        SettingText('Skill description length', '技能描述长度'),
        SettingText(
          'Longest description per skill, in characters, that Claude sees.',
          'Claude 看到的每个技能描述的最大字符数。',
        ),
        defaultValue: 1536,
        min: 1,
      ),
    ]),
    AgentSettingGroup(SettingText('Permissions', '权限'), [
      AgentSetting(
        'permissions.defaultMode',
        _choice,
        SettingText('Default permission mode', '默认权限模式'),
        SettingText(
          'Used when the chat sends no permission choice of its own.',
          '聊天未指定权限时使用。',
        ),
        defaultValue: 'default',
        choices: {
          'default': SettingText('Ask first', '先询问'),
          'plan': SettingText('Plan only', '仅规划'),
          'acceptEdits': SettingText('Accept edits', '自动接受编辑'),
          'auto': SettingText('Automatic', '自动判断'),
          'dontAsk': SettingText('Deny instead of asking', '不询问直接拒绝'),
          'bypassPermissions': SettingText('Never ask', '从不询问'),
        },
        risks: {
          'acceptEdits': SettingText(
            'Claude changes files in the working folder without asking you.',
            'Claude 会不经询问修改工作目录中的文件。',
          ),
          'auto': SettingText(
            'A classifier, not you, decides which actions run.',
            '由分类器而不是你决定执行哪些操作。',
          ),
          'bypassPermissions': SettingText(
            'Claude runs every command and changes every file without asking you.',
            'Claude 会不经询问执行所有命令并修改任何文件。',
          ),
        },
      ),
      AgentSetting(
        'useAutoModeDuringPlan',
        _bool,
        SettingText('Automatic checks while planning', '规划时自动判断'),
        SettingText(
          'Read-only actions run without a question during planning.',
          '规划期间只读操作无需询问即可执行。',
        ),
        defaultValue: true,
        risks: {
          true: SettingText(
            'A classifier, not you, approves actions while Claude plans.',
            '规划期间由分类器而不是你批准操作。',
          ),
        },
      ),
      AgentSetting(
        'permissions.blockWritesOutsideWorkingDirectories',
        _bool,
        SettingText('Block writes outside the folder', '禁止写入目录之外'),
        SettingText(
          'File tools refuse paths outside the working folder.',
          '文件工具拒绝工作目录之外的路径。',
        ),
        defaultValue: false,
        risks: {
          false: SettingText(
            'Claude can then edit files outside the working folder again.',
            'Claude 将可以再次编辑工作目录之外的文件。',
          ),
        },
      ),
      AgentSetting(
        'skipWebFetchPreflight',
        _bool,
        SettingText('Skip the website check', '跳过网站检查'),
        SettingText(
          'Pages are fetched without a check against the blocklist.',
          '抓取网页时不检查屏蔽列表。',
        ),
        defaultValue: false,
        risks: {
          true: SettingText(
            'Claude can then open websites that are known to be unsafe.',
            'Claude 将可以打开已知不安全的网站。',
          ),
        },
      ),
    ]),
    AgentSettingGroup(SettingText('Sandbox', '沙盒'), [
      AgentSetting(
        'sandbox.enabled',
        _bool,
        SettingText('Sandbox commands', '在沙盒中运行命令'),
        SettingText(
          'Shell commands run with limited file and network access.',
          '命令在受限的文件和网络权限下运行。',
        ),
        defaultValue: false,
        risks: {
          false: SettingText(
            'Commands then have full access to files and the network.',
            '命令将可以完全访问文件和网络。',
          ),
        },
      ),
      AgentSetting(
        'sandbox.autoAllowBashIfSandboxed',
        _bool,
        SettingText('Allow sandboxed commands', '允许沙盒内的命令'),
        SettingText(
          'Commands inside the sandbox run without a question.',
          '沙盒内的命令无需询问即可运行。',
        ),
        defaultValue: true,
        risks: {
          true: SettingText(
            'Sandboxed commands then run without asking you.',
            '沙盒内的命令将不经询问直接运行。',
          ),
        },
      ),
      AgentSetting(
        'sandbox.allowUnsandboxedCommands',
        _bool,
        SettingText('Allow commands outside', '允许沙盒外的命令'),
        SettingText(
          'Claude may ask to run a command outside the sandbox.',
          'Claude 可以请求在沙盒外运行命令。',
        ),
        defaultValue: true,
        risks: {
          true: SettingText(
            'Claude can then leave the sandbox for single commands.',
            'Claude 将可以让个别命令离开沙盒运行。',
          ),
        },
      ),
      AgentSetting(
        'sandbox.failIfUnavailable',
        _bool,
        SettingText('Require the sandbox', '必须使用沙盒'),
        SettingText(
          'Claude does not start when the sandbox cannot start.',
          '沙盒无法启动时 Claude 也不会启动。',
        ),
        defaultValue: false,
        risks: {
          false: SettingText(
            'Commands then run unprotected when the sandbox cannot start.',
            '沙盒无法启动时命令将在无保护的情况下运行。',
          ),
        },
      ),
    ]),
    AgentSettingGroup(SettingText('Git', 'Git'), [
      AgentSetting(
        'includeGitInstructions',
        _bool,
        SettingText('Git instructions', 'Git 说明'),
        SettingText(
          'Claude gets the built-in rules for commits and pull requests.',
          'Claude 会收到内置的提交与拉取请求规则。',
        ),
        defaultValue: true,
      ),
      AgentSetting(
        'attribution.commit',
        _text,
        SettingText('Commit attribution', '提交署名'),
        SettingText(
          'Text added to commits. Save an empty text to add nothing.',
          '添加到提交中的文字。保存空文字则不添加。',
        ),
      ),
      AgentSetting(
        'attribution.pr',
        _text,
        SettingText('Pull request attribution', '拉取请求署名'),
        SettingText(
          'Text added to pull requests. Save an empty text to add nothing.',
          '添加到拉取请求中的文字。保存空文字则不添加。',
        ),
      ),
      AgentSetting(
        'worktree.baseRef',
        _choice,
        SettingText('New worktrees start from', '新工作树的起点'),
        SettingText(
          'Where a new Git worktree branches off.',
          '新的 Git 工作树从哪里分出。',
        ),
        defaultValue: 'fresh',
        choices: {
          'fresh': SettingText('Remote main branch', '远程主分支'),
          'head': SettingText('Local state', '本地状态'),
        },
      ),
    ]),
    AgentSettingGroup(SettingText('Skills and tools', '技能与工具'), [
      AgentSetting(
        'disableBundledSkills',
        _bool,
        SettingText('Turn off bundled skills', '关闭内置技能'),
        SettingText(
          'Removes the skills and workflows that ship with Claude Code.',
          '移除 Claude Code 自带的技能和工作流。',
        ),
        defaultValue: false,
      ),
      AgentSetting(
        'disableSkillShellExecution',
        _bool,
        SettingText('Block commands in skills', '禁止技能中的命令'),
        SettingText(
          'Skills cannot run shell commands while they load.',
          '技能加载时不能运行命令。',
        ),
        defaultValue: false,
        risks: {
          false: SettingText(
            'Skills can then run commands while they load.',
            '技能加载时将可以运行命令。',
          ),
        },
      ),
      AgentSetting(
        'disableWorkflows',
        _bool,
        SettingText('Turn off workflows', '关闭工作流'),
        SettingText(
          'Claude cannot start workflows with several agents.',
          'Claude 不能启动多代理工作流。',
        ),
        defaultValue: false,
      ),
      AgentSetting(
        'workflowSizeGuideline',
        _choice,
        SettingText('Workflow size', '工作流规模'),
        SettingText(
          'How many agents Claude aims for. This is advice, not a limit.',
          'Claude 的目标代理数量。仅为建议，不是上限。',
        ),
        defaultValue: 'unrestricted',
        choices: {
          'unrestricted': SettingText('No guideline', '不限'),
          'small': SettingText('Small', '小'),
          'medium': SettingText('Medium', '中'),
          'large': SettingText('Large', '大'),
        },
      ),
      AgentSetting(
        'disableClaudeAiConnectors',
        _bool,
        SettingText('Turn off claude.ai connectors', '关闭 claude.ai 连接器'),
        SettingText(
          'Connectors of your claude.ai account are not loaded.',
          '不加载 claude.ai 账号中的连接器。',
        ),
        defaultValue: false,
      ),
      AgentSetting(
        'enableAllProjectMcpServers',
        _bool,
        SettingText('Trust project MCP servers', '信任项目 MCP 服务器'),
        SettingText(
          'Starts every MCP server that a project brings along.',
          '启动项目自带的所有 MCP 服务器。',
        ),
        defaultValue: false,
        risks: {
          true: SettingText(
            'Any project you open can then start its own programs.',
            '你打开的任何项目都将可以启动自己的程序。',
          ),
        },
      ),
      AgentSetting(
        'disableAllHooks',
        _bool,
        SettingText('Turn off hooks', '关闭钩子'),
        SettingText(
          'No hook runs, neither yours nor one of a project.',
          '不运行任何钩子，包括你自己和项目的钩子。',
        ),
        defaultValue: false,
        risks: {
          true: SettingText(
            'Hooks that block dangerous actions then stop working too.',
            '用于阻止危险操作的钩子也将失效。',
          ),
        },
      ),
    ]),
  ],
);
