import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/speech_setting/speech_setting_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/services/voice_playback_channel_service.dart';
import 'package:ui/services/voice_playback_coordinator.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const config = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  const input = MethodChannel('cn.com.omnimind.bot/SpeechInput');
  const playback = MethodChannel('cn.com.omnimind.bot/VoicePlayback');
  const events = MethodChannel('cn.com.omnimind.bot/VoicePlaybackEvents');
  const readAloud = Key('speech-test-readAloud');
  const readAloudResult = Key('speech-test-readAloud-result');
  const dictation = Key('speech-test-dictation');
  const dictationResult = Key('speech-test-dictation-result');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Map<String, dynamic> voice;
  late List<MethodCall> inputCalls;
  late List<MethodCall> playbackCalls;
  late String permission;
  late String requested;
  late bool accepts;
  late Completer<String?> transcript;
  Completer<void>? saving;
  Object? finishError;

  // The event stream is static, so it must not belong to the zone of one test.
  setUpAll(() {
    messenger.setMockMethodCallHandler(events, (_) async => null);
    VoicePlaybackChannelService.events.listen((_) {});
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    VoicePlaybackCoordinator.instance.debugSetAvailabilityForTest(
      isBound: false,
    );
    voice = {
      'ttsMode': 'provider',
      'speechProviders': [
        {
          'id': 'deepseek',
          'label': 'DeepSeek',
          'ready': true,
          'recognition': true,
          'synthesis': true,
          'voices': [
            {'id': 'tide', 'label': '暗潮', 'englishLabel': 'Tide'},
          ],
        },
      ],
      'speechRecognitionProviderId': 'deepseek',
      'speechSynthesisProviderId': 'deepseek',
      'speechSynthesisVoiceId': 'tide',
    };
    inputCalls = [];
    playbackCalls = [];
    permission = 'granted';
    requested = 'denied';
    accepts = true;
    saving = null;
    finishError = null;
    messenger.setMockMethodCallHandler(config, (call) async {
      switch (call.method) {
        case 'getSceneVoiceConfig':
          return voice;
        case 'saveSceneVoiceConfig':
          await saving?.future;
          return voice = {
            ...voice,
            ...Map<String, dynamic>.from(call.arguments),
          };
        case 'listModelProviderProfiles':
          return {
            'profiles': [
              {
                'id': 'p1',
                'name': 'Provider One',
                'baseUrl': 'https://example.com/v1',
                'configured': true,
                'sourceType': 'custom',
                'ready': true,
                'revision': 1,
                'protocolType': 'openai_compatible',
              },
            ],
            'editingProfileId': 'p1',
          };
        case 'getSceneModelCatalog' || 'getSceneModelBindings':
          return <Map<String, dynamic>>[];
      }
      return null;
    });
    messenger.setMockMethodCallHandler(input, (call) async {
      inputCalls.add(call);
      switch (call.method) {
        case 'permissionStatus':
          return permission;
        case 'requestPermission':
          return requested;
        case 'start':
          // Made here to belong to the zone of the test.
          transcript = Completer();
          return transcript.future;
        case 'finish':
          if (finishError case final error?) throw error;
          return true;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(playback, (call) async {
      playbackCalls.add(call);
      return call.method == 'speakText' ? accepts : true;
    });
  });

  tearDown(() async {
    for (final channel in [config, input, playback]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    await VoicePlaybackCoordinator.instance.debugResetForTest();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/speech',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const SizedBox(),
          routes: [
            GoRoute(
              path: 'speech',
              builder: (_, _) => const SpeechSettingPage(),
            ),
          ],
        ),
        for (final path in [
          '/home/scene_model_setting',
          '/home/model_provider_setting',
        ])
          GoRoute(path: path, builder: (_, _) => Text('at $path')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> leave(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    expect(find.byType(SpeechSettingPage), findsNothing);
  }

  Future<void> emit(
    WidgetTester tester,
    String id,
    String status, [
    String error = '',
  ]) async {
    await tester.runAsync(() async {
      await messenger.handlePlatformMessage(
        events.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'messageId': id,
          'status': status,
          'error': error,
        }),
        (_) {},
      );
    });
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, Key key) =>
      tester.widget<ButtonStyleButton>(find.byKey(key)).enabled;

  String? result(WidgetTester tester, Key key) =>
      tester.widgetList<Text>(find.byKey(key)).firstOrNull?.data;

  Finder label(Key key, String text) =>
      find.descendant(of: find.byKey(key), matching: find.text(text));

  String spokenId() =>
      playbackCalls
              .lastWhere((call) => call.method == 'speakText')
              .arguments['messageId']
          as String;

  List<String> methods(List<MethodCall> calls) => [
    for (final call in calls) call.method,
  ];

  group('read aloud', () {
    testWidgets('speaks the sample until the player is done', (tester) async {
      await pumpPage(tester);
      expect(tester.getSize(find.byKey(readAloud)).height, greaterThan(47));
      await tap(tester, readAloud);
      expect(
        playbackCalls.single.arguments['text'],
        'This is how your replies will sound.',
      );
      expect(label(readAloud, 'Stop'), findsOneWidget);
      expect(enabled(tester, dictation), isFalse);

      await emit(tester, 'another-message', 'completed');
      expect(label(readAloud, 'Stop'), findsOneWidget);
      await emit(tester, spokenId(), 'playing');
      expect(label(readAloud, 'Stop'), findsOneWidget);
      await emit(tester, spokenId(), 'completed');
      expect(label(readAloud, 'Test read aloud'), findsOneWidget);
      expect(find.byKey(readAloudResult), findsNothing);
      expect(enabled(tester, dictation), isTrue);
    });

    testWidgets('shows the error of the event in a live region', (
      tester,
    ) async {
      await pumpPage(tester);
      await tap(tester, readAloud);
      await emit(tester, spokenId(), 'error', 'HTTP 401: bad key');
      expect(result(tester, readAloudResult), 'HTTP 401: bad key');
      expect(
        tester.getSemantics(find.byKey(readAloudResult)),
        isSemantics(isLiveRegion: true, label: 'HTTP 401: bad key'),
      );
      expect(label(readAloud, 'Test read aloud'), findsOneWidget);
    });

    testWidgets('a refused sample fails, and a late reason replaces it', (
      tester,
    ) async {
      accepts = false;
      await pumpPage(tester);
      await tap(tester, readAloud);
      expect(result(tester, readAloudResult), 'The test failed. Try again.');
      await emit(tester, spokenId(), 'error', 'No voice');
      expect(result(tester, readAloudResult), 'No voice');
    });

    testWidgets('stop stops this sample only', (tester) async {
      await pumpPage(tester);
      await tap(tester, readAloud);
      await tap(tester, readAloud);
      expect(playbackCalls.last.method, 'stopPlayback');
      expect(playbackCalls.last.arguments['messageId'], spokenId());
      expect(label(readAloud, 'Test read aloud'), findsOneWidget);
      await emit(tester, spokenId(), 'error', 'late');
      expect(find.byKey(readAloudResult), findsNothing);
    });

    testWidgets('leaving the page stops it', (tester) async {
      await pumpPage(tester);
      await tap(tester, readAloud);
      await leave(tester);
      expect(playbackCalls.last.method, 'stopPlayback');
      expect(playbackCalls.last.arguments['messageId'], spokenId());
    });
  });

  group('dictation', () {
    testWidgets('listens for 3 s and shows the text', (tester) async {
      await pumpPage(tester);
      await tap(tester, dictation);
      expect(methods(inputCalls), ['permissionStatus', 'start']);
      expect(playbackCalls.single.method, 'stopPlayback');
      expect(result(tester, dictationResult), 'Listening… 3 s');
      expect(enabled(tester, readAloud), isFalse);

      await tester.pump(const Duration(milliseconds: 1500));
      expect(methods(inputCalls), isNot(contains('finish')));
      await tester.pump(const Duration(milliseconds: 1600));
      expect(inputCalls.last.method, 'finish');
      expect(inputCalls.last.arguments, inputCalls[1].arguments);
      expect(result(tester, dictationResult), 'Transcribing…');

      transcript.complete(' hello there ');
      await tester.pumpAndSettle();
      expect(result(tester, dictationResult), 'hello there');
      expect(methods(inputCalls), isNot(contains('cancel')));
      expect(enabled(tester, readAloud), isTrue);
    });

    testWidgets('names an empty text', (tester) async {
      await pumpPage(tester);
      await tap(tester, dictation);
      transcript.complete('  ');
      await tester.pumpAndSettle();
      expect(result(tester, dictationResult), 'Nothing heard');
      // The timer is gone too.
      await tester.pump(const Duration(seconds: 4));
      expect(methods(inputCalls), isNot(contains('finish')));
    });

    testWidgets('shows the error text and cancels', (tester) async {
      await pumpPage(tester);
      await tap(tester, dictation);
      transcript.completeError(
        PlatformException(code: 'network', message: 'HTTP 500: broken'),
      );
      await tester.pumpAndSettle();
      expect(result(tester, dictationResult), 'HTTP 500: broken');
      expect(inputCalls.last.method, 'cancel');
      expect(label(dictation, 'Test dictation'), findsOneWidget);
    });

    testWidgets('a failing finish ends the test', (tester) async {
      finishError = PlatformException(code: 'x', message: 'No session');
      await pumpPage(tester);
      await tap(tester, dictation);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(result(tester, dictationResult), 'No session');
      expect(inputCalls.last.method, 'cancel');
    });

    testWidgets('does not record without permission', (tester) async {
      permission = 'denied';
      await pumpPage(tester);
      await tap(tester, dictation);
      expect(methods(inputCalls), ['permissionStatus', 'requestPermission']);
      expect(
        result(tester, dictationResult),
        'Allow the microphone to test dictation.',
      );

      permission = 'settings';
      inputCalls.clear();
      await tap(tester, dictation);
      expect(methods(inputCalls), [
        'permissionStatus',
        'openPermissionSettings',
      ]);

      permission = 'denied';
      requested = 'granted';
      await tap(tester, dictation);
      expect(inputCalls.last.method, 'start');
      await tap(tester, dictation);
      expect(inputCalls.last.method, 'cancel');
      expect(find.byKey(dictationResult), findsNothing);
    });

    testWidgets('leaving the page cancels it', (tester) async {
      await pumpPage(tester);
      await tap(tester, dictation);
      await leave(tester);
      expect(inputCalls.last.method, 'cancel');
      expect(inputCalls.last.arguments, inputCalls[1].arguments);
      transcript.complete(null);
      await tester.pump(const Duration(seconds: 4));
      expect(methods(inputCalls), isNot(contains('finish')));
    });
  });

  group('disabled', () {
    testWidgets('without a provider', (tester) async {
      voice
        ..['ttsMode'] = 'builtin'
        ..['speechRecognitionProviderId'] = '';
      await pumpPage(tester);
      expect(enabled(tester, dictation), isFalse);
      expect(enabled(tester, readAloud), isFalse);
      VoicePlaybackCoordinator.instance.debugSetAvailabilityForTest(
        isBound: true,
      );
      await tester.pumpAndSettle();
      expect(enabled(tester, readAloud), isTrue);
    });

    testWidgets('without a model', (tester) async {
      voice
        ..['speechRecognitionProviderId'] = 'p1'
        ..['speechSynthesisProviderId'] = 'p1';
      await pumpPage(tester);
      expect(enabled(tester, dictation), isFalse);
      expect(enabled(tester, readAloud), isFalse);
    });

    testWidgets('without a key', (tester) async {
      ((voice['speechProviders'] as List).single as Map)['ready'] = false;
      await pumpPage(tester);
      expect(enabled(tester, dictation), isFalse);
      expect(enabled(tester, readAloud), isFalse);
    });

    testWidgets('while a save runs, which also stops the test', (tester) async {
      await pumpPage(tester);
      await tap(tester, readAloud);
      saving = Completer();
      await tap(tester, const Key('speech-dictation-switch'));
      expect(playbackCalls.last.method, 'stopPlayback');
      expect(enabled(tester, dictation), isFalse);
      expect(enabled(tester, readAloud), isFalse);
      saving!.complete();
      await tester.pumpAndSettle();
      expect(enabled(tester, readAloud), isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  group('links', () {
    testWidgets('the scene link opens the scene page', (tester) async {
      voice['ttsMode'] = 'builtin';
      await pumpPage(tester);
      await tap(tester, dictation);
      await tap(tester, const Key('speech-scene-link'));
      expect(find.text('at /home/scene_model_setting'), findsOneWidget);
      expect(inputCalls.last.method, 'cancel');
    });

    testWidgets('the API key link opens the providers', (tester) async {
      ((voice['speechProviders'] as List).single as Map)['ready'] = false;
      await pumpPage(tester);
      await tap(tester, const Key('speech-api-key-link'));
      expect(find.text('at /home/model_provider_setting'), findsOneWidget);
    });
  });
}
