import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/agent_personalization.dart';
import 'package:ui/services/workspace_memory_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('saves set fields only and returns the stored value', () async {
    MethodCall? sent;
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent = call;
      return {'content': '{"global":{"tone":"warm"}}'};
    });

    final stored = await WorkspaceMemoryService.saveAgentPersonalization(
      const AgentPersonalization(
        global: PersonalizationProfile(tone: 'warm', personality: '  calm '),
        overrides: {
          'codex': PersonalizationProfile(length: 'short'),
          'pi': PersonalizationProfile(personality: '  '),
        },
      ),
    );

    expect(sent?.method, 'saveAgentPersonalization');
    expect(jsonDecode((sent!.arguments as Map)['content'] as String), {
      'global': {'personality': 'calm', 'tone': 'warm'},
      'overrides': {
        'codex': {'length': 'short'},
      },
    });
    expect(stored.global.tone, 'warm');
    expect(stored.overrides, isEmpty);
  });

  test('blank stored content means nothing is configured', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => {'content': ''});
    final value = await WorkspaceMemoryService.getAgentPersonalization();
    expect(value.encode(), const AgentPersonalization().encode());
  });

  test('allowed values and limits match the native owner', () {
    final kotlin = File(
      '../app/src/main/java/cn/com/omnimind/bot/agent/settings/'
      'AgentPersonalization.kt',
    ).readAsStringSync();
    int limit(String name) => int.parse(
      RegExp('$name = ([0-9_]+)').firstMatch(kotlin)![1]!.replaceAll('_', ''),
    );
    List<String?> keys(String name) => RegExp(r'"(\w+)" to "')
        .allMatches(
          RegExp(
            '$name = mapOf\\((.*?)\\n        \\)',
            dotAll: true,
          ).firstMatch(kotlin)![1]!,
        )
        .map((match) => match[1])
        .toList();

    expect(keys('PRESETS'), PersonalizationProfile.presets);
    expect(keys('TONES'), PersonalizationProfile.tones);
    expect(keys('LENGTHS'), PersonalizationProfile.lengths);
    expect(
      limit('MAX_PERSONALITY_CHARS'),
      PersonalizationProfile.maxPersonalityChars,
    );
    expect(
      limit('MAX_INSTRUCTIONS_CHARS'),
      PersonalizationProfile.maxInstructionsChars,
    );
    expect(
      limit('MAX_LANGUAGE_CHARS'),
      PersonalizationProfile.maxLanguageChars,
    );
    expect(limit('MAX_OVERRIDES'), AgentPersonalization.maxOverrides);
  });
}
