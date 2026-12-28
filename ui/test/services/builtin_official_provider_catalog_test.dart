import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/builtin_official_provider_catalog.dart';
import 'package:ui/services/model_provider_config_service.dart';

ModelProviderProfileSummary _profile(String baseUrl, {String apiKey = ''}) =>
    ModelProviderProfileSummary.fromMap({
      'id': 'p',
      'baseUrl': baseUrl,
      'apiKey': apiKey,
      'sourceType': 'custom',
    });

void main() {
  test('recognises URL-identified providers by exact endpoint', () {
    const expected = {
      'https://openrouter.ai/api/v1': 'openrouter',
      'https://openrouter.ai/api/v1/': 'openrouter',
      'https://api.groq.com/openai/v1': 'groq',
      'https://api.mistral.ai/v1': 'mistral',
      'https://api.x.ai/v1': 'xai',
      'http://localhost:11434/v1': 'ollama',
      'http://192.168.1.20:11434': 'ollama',
    };
    expected.forEach((url, key) {
      expect(
        BuiltinOfficialProviderCatalog.findByUrl(url)?.key,
        key,
        reason: url,
      );
    });
  });

  test('rejects lookalike, downgraded and unrelated endpoints', () {
    for (final url in const [
      'https://openrouter.ai.evil.test/api/v1',
      'https://evil-openrouter.ai/api/v1',
      'https://openrouter.ai@evil.test/api/v1',
      'http://openrouter.ai/api/v1',
      'https://openrouter.ai:8443/api/v1',
      'https://openrouter.ai/v1',
      'https://api.groq.com/v1',
      'https://api.x.ai.evil.test/v1',
      'http://localhost:8080/v1',
      'https://api.openai.com/v1',
      '',
    ]) {
      expect(
        BuiltinOfficialProviderCatalog.findByUrl(url),
        isNull,
        reason: url,
      );
    }
  });

  test('hosted presets need a key while Ollama and custom ones do not', () {
    expect(_profile('https://api.groq.com/openai/v1').needsPresetCredentials, isTrue);
    expect(
      _profile('https://api.groq.com/openai/v1', apiKey: 'k').needsPresetCredentials,
      isFalse,
    );
    expect(_profile('http://localhost:11434/v1').needsPresetCredentials, isFalse);
    expect(_profile('https://llm.example.test/v1').needsPresetCredentials, isFalse);
  });
}
