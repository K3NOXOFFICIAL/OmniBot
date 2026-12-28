import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/chat/utils/agent_slash_commands.dart';

void main() {
  test('Plan shortcut requires an exact advertised value', () {
    expect(advertisedPlanMode(const []), isNull);
    expect(advertisedPlanMode(['default', 'explain', 'planning_disabled']), isNull);
    expect(advertisedPlanMode(['default', 'Plan']), 'Plan');
  });

  test('unadvertised pause and resume never resolve to execution controls', () {
    for (var attempt = 0; attempt < 20; attempt++) {
      for (final command in ['/pause', '/resume', '/PAUSE', '/resume task']) {
        expect(resolveAgentSlashSubmitIntent(command).kind,
            AgentSlashSubmitKind.unsupported);
      }
    }
  });

  test('commands stay ordinary prompts until the session advertises them', () {
    for (final command in ['/goal ship it', '/rename New name', '/review']) {
      expect(
        resolveAgentSlashSubmitIntent(command, commandsKnown: false).kind,
        AgentSlashSubmitKind.none,
      );
    }
    expect(
      resolveAgentSlashSubmitIntent('/init', commandsKnown: false).kind,
      AgentSlashSubmitKind.startInit,
    );
  });

  test('routes codex model command intents', () {
    expect(
      resolveAgentSlashSubmitIntent('/model').kind,
      AgentSlashSubmitKind.openModelPicker,
    );

    final intent = resolveAgentSlashSubmitIntent('/model gpt-5-codex');
    expect(intent.kind, AgentSlashSubmitKind.selectModel);
    expect(intent.value, 'gpt-5-codex');
  });

  test('routes codex review init and plan command intents', () {
    expect(
      resolveAgentSlashSubmitIntent('/review').kind,
      AgentSlashSubmitKind.startReview,
    );
    expect(
      resolveAgentSlashSubmitIntent('/init').kind,
      AgentSlashSubmitKind.startInit,
    );
    expect(
      resolveAgentSlashSubmitIntent('/plan').kind,
      AgentSlashSubmitKind.togglePlan,
    );

    final planIntent = resolveAgentSlashSubmitIntent('/plan inspect the diff');
    expect(planIntent.kind, AgentSlashSubmitKind.startPlan);
    expect(planIntent.value, 'inspect the diff');

    expect(
      resolveAgentSlashSubmitIntent('/chat').kind,
      AgentSlashSubmitKind.unsupported,
    );
    expect(
      resolveAgentSlashSubmitIntent('/normal').kind,
      AgentSlashSubmitKind.unsupported,
    );
  });

  test('rejects agent-only slash commands in codex mode', () {
    expect(
      resolveAgentSlashSubmitIntent('/compact').kind,
      AgentSlashSubmitKind.unsupported,
    );
    expect(
      resolveAgentSlashSubmitIntent('/effort high').kind,
      AgentSlashSubmitKind.unsupported,
    );
    expect(
      resolveAgentSlashSubmitIntent('/openclaw http://example.com').kind,
      AgentSlashSubmitKind.unsupported,
    );
  });

  test('typed text matches the middle of a name, prefix matches first', () {
    final cards = <Map<String, dynamic>>[
      for (final name in ['/export', '/effort', '/port', '/mcp'])
        <String, dynamic>{'toolTitle': name},
    ];
    List<Object?> names(String text) => [
      for (final card in filterSlashCommandCards(cards, text))
        card['toolTitle'],
    ];
    expect(names('/'), hasLength(4));
    expect(names('/Port'), ['/port', '/export']);
    expect(names('/ort'), ['/export', '/effort', '/port']);
    expect(names('/mcp now'), isEmpty);
  });

  test('host commands match the exact name only', () {
    expect(AgentHostCommand.forText(' /MCP '), AgentHostCommand.mcp);
    expect(AgentHostCommand.forText('/new'), AgentHostCommand.newChat);
    expect(AgentHostCommand.forText('/new idea'), isNull);
    expect(AgentHostCommand.forText('/compact'), isNull);
  });
}
