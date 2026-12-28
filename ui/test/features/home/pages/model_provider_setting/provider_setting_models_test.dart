import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/model_provider_setting/provider_setting_models.dart';
import 'package:ui/services/model_provider_config_service.dart';

void main() {
  const endpoints = {
    'openrouter': 'https://openrouter.ai/api/v1',
    'groq': 'https://api.groq.com/openai/v1',
    'mistral': 'https://api.mistral.ai/v1',
    'xai': 'https://api.x.ai/v1',
    'ollama': 'http://localhost:11434/v1',
  };

  test('new presets survive a save, which stores them as custom', () {
    endpoints.forEach((value, baseUrl) {
      final preset = kProviderPresets.firstWhere((p) => p.value == value);
      expect(preset.baseUrl, baseUrl);
      expect(preset.sourceType, 'custom');
      final reopened = resolvePresetForValues(
        sourceType: 'custom',
        protocolType: preset.protocolType,
        wireApi: preset.wireApi,
        baseUrl: ModelProviderConfigService.normalizeApiBase(baseUrl)!,
      );
      expect(reopened.value, value);
      expect(
        describeMissingConfigItem(
          sourceType: preset.sourceType,
          baseUrl: baseUrl,
          hasApiKey: false,
          hasCustomHeaders: false,
          chatGptReady: false,
          english: true,
        ),
        preset.requiresCredentials ? 'Missing API Key' : isNull,
      );
    });
  });

  test('other endpoints and wire APIs still resolve to OpenAI', () {
    for (final (baseUrl, wireApi) in const [
      ('https://api.openai.com/v1', 'chat_completions'),
      ('https://openrouter.ai.evil.test/api/v1', 'chat_completions'),
      ('https://openrouter.ai/api/v1', 'responses'),
      ('https://api.x.ai/v1', 'chat_completions'),
    ]) {
      expect(
        resolvePresetForValues(
          sourceType: 'custom',
          protocolType: 'openai_compatible',
          wireApi: wireApi,
          baseUrl: baseUrl,
        ).value,
        'openai_compatible',
        reason: '$baseUrl $wireApi',
      );
    }
  });
}
