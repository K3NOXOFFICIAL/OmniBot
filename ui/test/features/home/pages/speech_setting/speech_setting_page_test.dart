import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/speech_setting/speech_model_picker.dart';
import 'package:ui/features/home/pages/speech_setting/speech_setting_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/model_provider_config_service.dart';
import 'package:ui/services/models_dev_catalog_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/services/voice_playback_coordinator.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Map<String, dynamic> voice;
  late bool configured;
  late List<Map<String, dynamic>> remoteModels;
  Object? fetchError;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    ModelsDevCatalogService.setCatalogForTesting(
      ModelsDevCatalogService.parseCatalog('{}'),
    );
    VoicePlaybackCoordinator.instance.debugSetAvailabilityForTest(
      isBound: false,
    );
    voice = {
      'speechProviders': [
        {
          'id': 'deepseek',
          'label': 'DeepSeek',
          'ready': true,
          'recognition': true,
          'synthesis': true,
          'voices': [
            {'id': 'stella', 'label': '海星', 'englishLabel': 'Stella'},
            {'id': 'tide', 'label': '暗潮', 'englishLabel': 'Tide'},
          ],
        },
      ],
    };
    configured = true;
    remoteModels = [];
    fetchError = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getSceneVoiceConfig':
          return voice;
        case 'saveSceneVoiceConfig':
          voice = {...voice, ...Map<String, dynamic>.from(call.arguments)};
          // The native side reads 0 as the normal speed.
          if (voice['speechSynthesisSpeed'] == 0.0) {
            voice['speechSynthesisSpeed'] = null;
          }
          return voice;
        case 'listModelProviderProfiles':
          return {
            'profiles': [
              {
                'id': 'p1',
                'name': 'Provider One',
                'baseUrl': 'https://example.com/v1',
                'configured': configured,
                'sourceType': 'custom',
                'ready': configured,
                'revision': 1,
                'protocolType': 'openai_compatible',
              },
            ],
            'editingProfileId': 'p1',
          };
        case 'fetchProviderModels':
          if (fetchError case final error?) throw error;
          return remoteModels;
        case 'getSceneModelCatalog' || 'getSceneModelBindings':
          return <Map<String, dynamic>>[];
      }
      return null;
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    ModelsDevCatalogService.resetForTesting();
    await VoicePlaybackCoordinator.instance.debugResetForTest();
  });

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String key, String label) async {
    await tap(tester, find.byKey(Key(key)));
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  void useProfile() => voice.addAll({
    'ttsMode': 'provider',
    'speechRecognitionProviderId': 'p1',
    'speechRecognitionModelId': 'whisper-1',
    'speechRecognitionLanguage': 'de',
    'speechSynthesisProviderId': 'p1',
    'speechSynthesisModelId': 'tts-1',
    'speechSynthesisVoiceId': 'nova',
    'speechSynthesisSpeed': 1.5,
    'speechSynthesisInstructions': 'calm',
  });

  group('page', () {
    testWidgets('shows the saved values', (tester) async {
      useProfile();
      await pumpApp(tester, const SpeechSettingPage());
      for (final text in [
        'whisper-1',
        'Deutsch',
        'tts-1',
        'calm',
        '1.50x',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('nova'), findsNWidgets(2));
      expect(
        find.text(
          'Your recording is sent to Provider One when you finish dictating.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Text is sent to Provider One'), findsOne);
      expect(find.byKey(const Key('speech-api-key-link')), findsNothing);
      expect(find.textContaining(RegExp('[一-鿿]')), findsNothing);
    });

    testWidgets('saves each dictation field', (tester) async {
      await pumpApp(tester, const SpeechSettingPage());
      await tap(tester, find.byKey(const Key('speech-dictation-switch')));
      expect(voice['speechRecognitionProviderId'], 'deepseek');
      expect(voice['ttsMode'], 'builtin');
      expect(find.byKey(const Key('speech-dictation-model')), findsNothing);

      await choose(tester, 'speech-dictation-provider', 'Provider One');
      expect(voice['speechRecognitionProviderId'], 'p1');
      await choose(tester, 'speech-dictation-language', 'Français');
      expect(voice['speechRecognitionLanguage'], 'fr');
      await choose(tester, 'speech-dictation-language', 'Automatic');
      expect(voice['speechRecognitionLanguage'], '');

      await tap(tester, find.byKey(const Key('speech-dictation-model')));
      await tester.enterText(find.byType(TextField).last, 'my-stt');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('speech-model-manual')));
      expect(voice['speechRecognitionModelId'], 'my-stt');

      // Off and on again keeps the provider and its model.
      await tap(tester, find.byKey(const Key('speech-dictation-switch')));
      expect(voice['speechRecognitionProviderId'], '');
      await tap(tester, find.byKey(const Key('speech-dictation-switch')));
      expect(voice['speechRecognitionProviderId'], 'p1');
      expect(voice['speechRecognitionModelId'], 'my-stt');

      await choose(tester, 'speech-dictation-provider', 'DeepSeek');
      expect(voice['speechRecognitionModelId'], '');
    });

    testWidgets('saves each read aloud field', (tester) async {
      await pumpApp(tester, const SpeechSettingPage());
      await choose(tester, 'speech-read-provider', 'Provider One');
      expect(voice['ttsMode'], 'provider');
      expect(voice['speechSynthesisProviderId'], 'p1');

      await tap(tester, find.byKey(const Key('speech-read-model')));
      await tester.enterText(find.byType(TextField).last, 'my-tts');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('speech-model-manual')));
      expect(voice['speechSynthesisModelId'], 'my-tts');

      await choose(tester, 'speech-read-voice', 'coral');
      expect(voice['speechSynthesisVoiceId'], 'coral');
      final voiceText = find.byKey(const Key('speech-read-voice-text'));
      await tester.enterText(voiceText, ' af_bella ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(voice['speechSynthesisVoiceId'], 'af_bella');

      final style = find.byKey(const Key('speech-read-style'));
      await tester.enterText(style, 'friendly');
      await tap(
        tester,
        find.descendant(of: style, matching: find.byTooltip('Save')),
      );
      expect(voice['speechSynthesisInstructions'], 'friendly');

      await tap(tester, find.byKey(const Key('speech-autoplay-switch')));
      expect(voice['autoPlay'], isTrue);
    });

    testWidgets('speed is saved and reset', (tester) async {
      useProfile();
      await pumpApp(tester, const SpeechSettingPage());
      final slider = find.byKey(const Key('speech-read-speed'));
      expect(tester.widget<OmniSlider>(slider).min, 0.25);
      expect(tester.widget<OmniSlider>(slider).max, 4);
      await tester.ensureVisible(slider);
      await tester.drag(slider, const Offset(900, 0));
      await tester.pumpAndSettle();
      expect(voice['speechSynthesisSpeed'], 4);

      await tap(tester, find.byKey(const Key('speech-read-speed-reset')));
      expect(voice['speechSynthesisSpeed'], isNull);
      expect(find.text('1.00x'), findsOneWidget);
    });

    testWidgets('another provider resets the voice and the model', (
      tester,
    ) async {
      useProfile();
      await pumpApp(tester, const SpeechSettingPage());
      await choose(tester, 'speech-read-provider', 'DeepSeek');
      expect(voice['speechSynthesisVoiceId'], 'stella');
      expect(voice['speechSynthesisModelId'], '');
      expect(find.byKey(const Key('speech-read-style')), findsNothing);
      await choose(tester, 'speech-read-voice', 'Tide');
      expect(voice['speechSynthesisVoiceId'], 'tide');
      await choose(tester, 'speech-read-provider', 'Provider One');
      expect(voice['speechSynthesisVoiceId'], '');
    });

    testWidgets('scene model links to the scene page, cURL only when saved', (
      tester,
    ) async {
      await pumpApp(tester, const SpeechSettingPage());
      expect(find.byKey(const Key('speech-scene-link')), findsOneWidget);
      final autoPlay = find.byKey(const Key('speech-autoplay-switch'));
      expect(tester.widget<OmniSettingsSwitch>(autoPlay).enabled, isFalse);
      await tap(tester, find.byKey(const Key('speech-read-provider')));
      expect(find.text('Custom cURL'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      voice['hasCustomCurlCommand'] = true;
      await pumpApp(tester, SpeechSettingPage(key: UniqueKey()));
      await choose(tester, 'speech-read-provider', 'Custom cURL');
      expect(voice['ttsMode'], 'custom_curl');
    });

    testWidgets('names a deleted provider and can turn dictation off', (
      tester,
    ) async {
      useProfile();
      voice['speechRecognitionProviderId'] = 'gone';
      voice['speechSynthesisProviderId'] = 'gone';
      await pumpApp(tester, const SpeechSettingPage());
      expect(
        find.text('The saved provider no longer exists. Choose another one.'),
        findsNWidgets(2),
      );
      expect(find.byKey(const Key('speech-read-model')), findsNothing);
      await tap(tester, find.byKey(const Key('speech-dictation-switch')));
      expect(voice['speechRecognitionProviderId'], '');
    });

    testWidgets('names a provider without a key and links to the setup', (
      tester,
    ) async {
      useProfile();
      configured = false;
      await pumpApp(tester, const SpeechSettingPage());
      expect(find.text('Provider One needs an API key.'), findsNWidgets(2));
      expect(find.byKey(const Key('speech-api-key-link')), findsOneWidget);
    });
  });

  group('model picker', () {
    late Future<String?> result;

    Future<void> openPicker(
      WidgetTester tester, {
      SpeechModelKind kind = SpeechModelKind.dictation,
    }) async {
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => result = showSpeechModelPicker(
                context,
                profileId: 'p1',
                kind: kind,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, String id) =>
        tester.getTopLeft(find.byKey(ValueKey('speech-model-$id'))).dy;

    testWidgets('puts likely models of the kind first', (tester) async {
      await ModelProviderConfigService.saveManualModelIds(
        profileId: 'p1',
        ids: ['a-chat', 'tts-1', 'whisper-1'],
      );
      await openPicker(tester);
      expect(top(tester, 'whisper-1'), lessThan(top(tester, 'a-chat')));
      expect(top(tester, 'whisper-1'), lessThan(top(tester, 'tts-1')));
      await tap(tester, find.byKey(const ValueKey('speech-model-tts-1')));
      expect(await result, 'tts-1');

      await openPicker(tester, kind: SpeechModelKind.readAloud);
      expect(top(tester, 'tts-1'), lessThan(top(tester, 'a-chat')));
      expect(top(tester, 'tts-1'), lessThan(top(tester, 'whisper-1')));
    });

    testWidgets('search waits for a pause, and a typed id can be used', (
      tester,
    ) async {
      await ModelProviderConfigService.saveManualModelIds(
        profileId: 'p1',
        ids: ['a-chat', 'whisper-1'],
      );
      await openPicker(tester);
      await tester.enterText(find.byType(TextField), 'WHISP');
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const ValueKey('speech-model-a-chat')), findsOne);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('speech-model-a-chat')), findsNothing);
      expect(find.byKey(const ValueKey('speech-model-whisper-1')), findsOne);

      await tester.enterText(find.byType(TextField), 'own/model');
      await tester.pumpAndSettle(const Duration(milliseconds: 250));
      expect(find.text('No models found'), findsOneWidget);
      await tap(tester, find.byKey(const Key('speech-model-manual')));
      expect(await result, 'own/model');
    });

    testWidgets('fetches 10,000 models and builds few rows', (tester) async {
      remoteModels = [
        for (var i = 0; i < 10000; i++) {'id': 'chat-$i', 'displayName': 'C$i'},
        {'id': 'whisper-1', 'displayName': 'Whisper'},
      ];
      await openPicker(tester);
      expect(find.text('No models saved for this provider'), findsOneWidget);
      await tap(tester, find.text('Fetch models'));
      expect(find.byKey(const ValueKey('speech-model-whisper-1')), findsOne);
      expect(top(tester, 'whisper-1'), lessThan(top(tester, 'chat-0')));
      expect(find.byType(InkWell).evaluate().length, lessThan(60));
    });

    testWidgets('shows why fetching failed', (tester) async {
      fetchError = PlatformException(code: 'x', message: 'HTTP 401');
      await openPicker(tester);
      await tap(tester, find.text('Fetch models'));
      expect(find.text('HTTP 401'), findsOneWidget);
      expect(find.text('Fetch models'), findsOneWidget);
    });

    test('modalities count when the name says nothing', () {
      const listener = ProviderModelOption(
        id: 'x',
        displayName: 'x',
        inputModalities: ['audio'],
      );
      const chat = ProviderModelOption(
        id: 'omni',
        displayName: 'omni',
        inputModalities: ['text', 'audio'],
      );
      const speaker = ProviderModelOption(
        id: 'y',
        displayName: 'y',
        outputModalities: ['audio'],
      );
      expect(isLikelySpeechModel(listener, SpeechModelKind.dictation), isTrue);
      expect(isLikelySpeechModel(chat, SpeechModelKind.dictation), isFalse);
      expect(isLikelySpeechModel(speaker, SpeechModelKind.readAloud), isTrue);
    });
  });
}
