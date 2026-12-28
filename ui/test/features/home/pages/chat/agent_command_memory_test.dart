import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/chat/services/agent_command_memory.dart';
import 'package:ui/services/storage_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  List<Map<String, dynamic>> commands(Iterable<String> names) => [
    for (final name in names) {'name': name, 'description': 'd'},
  ];
  Iterable<Object?> names(String agent) =>
      AgentCommandMemory.read(agent).map((command) => command['name']);

  test('each update replaces the whole list of its Agent only', () async {
    await AgentCommandMemory.remember('a', commands(['one', 'two']));
    await AgentCommandMemory.remember('b', commands(['other']));
    await AgentCommandMemory.remember('a', commands(['three']));
    expect(names('a'), ['three']);
    expect(names('b'), ['other']);
    await AgentCommandMemory.remember('a', const []);
    expect(names('a'), isEmpty);
    expect(names('unknown'), isEmpty);
  });

  test('agents, commands and descriptions are bounded', () async {
    for (var i = 0; i <= AgentCommandMemory.maxAgents; i++) {
      await AgentCommandMemory.remember('agent-$i', commands(['c']));
    }
    expect(names('agent-0'), isEmpty);
    expect(names('agent-1'), ['c']);
    await AgentCommandMemory.remember('big', [
      for (var i = 0; i < AgentCommandMemory.maxCommands + 5; i++)
        {'name': 'c$i', 'description': 'x' * 1000},
    ]);
    final big = AgentCommandMemory.read('big');
    expect(big, hasLength(AgentCommandMemory.maxCommands));
    expect(
      big.first['description'],
      hasLength(AgentCommandMemory.maxDescriptionLength),
    );
  });

  test('unreadable storage counts as empty and is replaced', () async {
    await StorageService.setString(AgentCommandMemory.storageKey, '{broken');
    expect(names('a'), isEmpty);
    await AgentCommandMemory.remember('a', commands(['one']));
    expect(names('a'), ['one']);
  });
}
