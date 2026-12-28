enum AgentSlashSubmitKind {
  none,
  openModelPicker,
  selectModel,
  startReview,
  startInit,
  togglePlan,
  startPlan,
  unsupported,
}

class AgentSlashSubmitIntent {
  const AgentSlashSubmitIntent(this.kind, {this.value});

  final AgentSlashSubmitKind kind;
  final String? value;
}

/// [commandsKnown] is false until the ACP session has advertised its commands,
/// which cannot happen before the first prompt of a new chat. Until then only
/// the Agent can tell which commands exist, so the text stays a normal prompt.
AgentSlashSubmitIntent resolveAgentSlashSubmitIntent(
  String messageText, {
  bool commandsKnown = true,
}) {
  final trimmed = messageText.trim();
  if (!trimmed.startsWith('/')) {
    return const AgentSlashSubmitIntent(AgentSlashSubmitKind.none);
  }

  final normalized = trimmed.toLowerCase();
  if (normalized == '/model') {
    return const AgentSlashSubmitIntent(AgentSlashSubmitKind.openModelPicker);
  }
  if (normalized.startsWith('/model ')) {
    final modelId = trimmed.substring('/model'.length).trim();
    if (modelId.isEmpty) {
      return const AgentSlashSubmitIntent(AgentSlashSubmitKind.openModelPicker);
    }
    return AgentSlashSubmitIntent(
      AgentSlashSubmitKind.selectModel,
      value: modelId,
    );
  }

  if (normalized == '/review' && commandsKnown) {
    return const AgentSlashSubmitIntent(AgentSlashSubmitKind.startReview);
  }
  if (normalized == '/init') {
    return const AgentSlashSubmitIntent(AgentSlashSubmitKind.startInit);
  }
  if (normalized == '/plan') {
    return const AgentSlashSubmitIntent(AgentSlashSubmitKind.togglePlan);
  }
  if (normalized.startsWith('/plan ')) {
    final prompt = trimmed.substring('/plan'.length).trim();
    if (prompt.isEmpty) {
      return const AgentSlashSubmitIntent(AgentSlashSubmitKind.togglePlan);
    }
    return AgentSlashSubmitIntent(
      AgentSlashSubmitKind.startPlan,
      value: prompt,
    );
  }

  return AgentSlashSubmitIntent(
    commandsKnown
        ? AgentSlashSubmitKind.unsupported
        : AgentSlashSubmitKind.none,
  );
}

/// A UI shortcut may select only a value advertised by the active ACP session.
String? advertisedPlanMode(Iterable<String> modes) {
  for (final mode in modes) {
    if (mode.trim().toLowerCase() == 'plan') return mode;
  }
  return null;
}

/// Commands the app runs itself. An advertised command of the same name wins.
enum AgentHostCommand {
  permissions('/permissions'),
  effort('/effort'),
  mcp('/mcp'),
  context('/context'),
  provider('/provider'),
  settings('/settings'),
  login('/login'),
  newChat('/new');

  const AgentHostCommand(this.slashName);

  final String slashName;

  static AgentHostCommand? forText(String text) {
    final normalized = text.trim().toLowerCase();
    for (final command in values) {
      if (command.slashName == normalized) return command;
    }
    return null;
  }
}

/// Finds the advertised command that [text] invokes, with or without arguments.
Map<String, dynamic>? advertisedCommandForText(
  List<Map<String, dynamic>> commands,
  String text,
) {
  final trimmed = text.trim();
  if (!trimmed.startsWith('/')) return null;
  final name = trimmed.substring(1).split(RegExp(r'\s+')).first.toLowerCase();
  if (name.isEmpty) return null;
  for (final command in commands) {
    final candidate = (command['name'] ?? '').toString().trim();
    if (candidate.replaceFirst(RegExp(r'^/'), '').toLowerCase() == name) {
      return command;
    }
  }
  return null;
}

/// Keeps the cards whose name contains the typed text, prefix matches first.
List<Map<String, dynamic>> filterSlashCommandCards(
  List<Map<String, dynamic>> cards,
  String text,
) {
  final query = text.trimLeft().toLowerCase().replaceFirst(RegExp(r'^/'), '');
  if (query.isEmpty) return cards;
  String nameOf(Map<String, dynamic> card) => (card['toolTitle'] ?? '')
      .toString()
      .toLowerCase()
      .replaceFirst(RegExp(r'^/'), '');
  return <Map<String, dynamic>>[
    ...cards.where((card) => nameOf(card).startsWith(query)),
    ...cards.where((card) => nameOf(card).indexOf(query) > 0),
  ];
}
