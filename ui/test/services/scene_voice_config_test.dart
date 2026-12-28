import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/assists_core_service.dart';
import 'package:ui/services/scene_model_config_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final channel = AssistsMessageService.assistCore;

  late Map<String, Object?> stored;
  late List<Map<String, Object?>> profiles;
  Map<dynamic, dynamic>? sent;

  Map<String, Object?> profile(
    String id, {
    String protocolType = 'openai_compatible',
    String sourceType = 'custom',
    bool configured = true,
  }) => {
    'id': id,
    'name': 'Name $id',
    'baseUrl': 'https://$id.example/v1',
    'protocolType': protocolType,
    'sourceType': sourceType,
    'configured': configured,
    'hasApiKey': true,
  };

  setUp(() {
    sent = null;
    profiles = [profile('lab')];
    stored = {
      'ttsMode': 'provider',
      'speechRecognitionProviderId': 'lab',
      'speechRecognitionModelId': 'whisper-1',
      'speechRecognitionLanguage': 'de',
      'speechSynthesisProviderId': 'lab',
      'speechSynthesisModelId': 'tts-1',
      'speechSynthesisSpeed': 1.5,
      'speechSynthesisInstructions': 'Calm',
      'speechProviders': [
        {'id': 'deepseek', 'label': 'DeepSeek', 'synthesis': true},
      ],
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getSceneVoiceConfig':
          return stored;
        case 'saveSceneVoiceConfig':
          sent = call.arguments as Map;
          return {...stored, ...sent!};
        case 'listModelProviderProfiles':
          return {'profiles': profiles, 'editingProfileId': 'lab'};
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('loads and saves the speech fields', () async {
    final config = await SceneModelConfigService.getSceneVoiceConfig();
    expect(config.speechRecognitionModelId, 'whisper-1');
    expect(config.speechRecognitionLanguage, 'de');
    expect(config.speechSynthesisModelId, 'tts-1');
    expect(config.speechSynthesisSpeed, 1.5);
    expect(config.speechSynthesisInstructions, 'Calm');

    await SceneModelConfigService.saveSceneVoiceConfig(
      config.copyWith(
        speechRecognitionModelId: 'parakeet',
        speechRecognitionLanguage: '',
        speechSynthesisModelId: 'kokoro',
        speechSynthesisSpeed: 0.75,
        speechSynthesisInstructions: '',
      ),
    );
    expect(sent, containsPair('speechRecognitionModelId', 'parakeet'));
    expect(sent, containsPair('speechRecognitionLanguage', ''));
    expect(sent, containsPair('speechSynthesisModelId', 'kokoro'));
    expect(sent, containsPair('speechSynthesisSpeed', 0.75));
    expect(sent, containsPair('speechSynthesisInstructions', ''));
  });

  test('sends 0 to reset the speed', () async {
    final config = await SceneModelConfigService.getSceneVoiceConfig();
    final reset = config.copyWith(resetSpeechSynthesisSpeed: true);
    expect(reset.speechSynthesisSpeed, isNull);
    expect(reset, isNot(config));
    await SceneModelConfigService.saveSceneVoiceConfig(reset);
    expect(sent, containsPair('speechSynthesisSpeed', 0.0));
  });

  test('adds the OpenAI-compatible profiles to the speech providers', () async {
    profiles = [
      profile('lab'),
      profile('off', configured: false),
      profile('claude', protocolType: 'anthropic'),
      profile('official', sourceType: 'omnibot_official'),
    ];
    final config = await SceneModelConfigService.getSceneVoiceConfig();
    expect(
      [for (final p in config.speechProviders) (p.id, p.ready)],
      [('deepseek', false), ('lab', true), ('off', false)],
    );
    expect(config.recognitionProvider?.label, 'Name lab');
    expect(config.synthesisProvider?.ready, isTrue);
    final saved = await SceneModelConfigService.saveSceneVoiceConfig(config);
    expect(saved.synthesisProvider?.id, 'lab');
  });

  test('a deleted profile resolves to no provider', () async {
    profiles = [profile('other')];
    final config = await SceneModelConfigService.getSceneVoiceConfig();
    expect(config.speechRecognitionProviderId, 'lab');
    expect(config.recognitionProvider, isNull);
    expect(config.synthesisProvider, isNull);
  });
}
