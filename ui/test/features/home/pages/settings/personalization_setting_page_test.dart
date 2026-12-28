import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/settings/personalization_setting_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/agent_personalization.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const settings = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  const agents = MethodChannel('cn.com.omnimind.bot/AgentRuntime');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late String stored;
  late bool failLoad;
  late bool failSave;
  late List<String> saves;

  setUp(() {
    stored = '';
    failLoad = false;
    failSave = false;
    saves = [];
    messenger.setMockMethodCallHandler(settings, (call) async {
      switch (call.method) {
        case 'getAgentPersonalization':
          if (failLoad) throw PlatformException(code: 'LOAD');
          return {'content': stored};
        case 'saveAgentPersonalization':
          if (failSave) throw PlatformException(code: 'SAVE');
          stored = (call.arguments as Map)['content'] as String;
          saves.add(stored);
          return {'content': stored};
      }
      return null;
    });
    messenger.setMockMethodCallHandler(agents, (call) async {
      if (call.method != 'agent/list') return null;
      return {
        'agents': [
          {'id': 'codex', 'name': 'Codex', 'command': 'codex'},
          {'id': 'pi', 'name': 'Pi', 'command': 'pi', 'installed': false},
        ],
      };
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(settings, null);
    messenger.setMockMethodCallHandler(agents, null);
  });

  final save = find.byKey(const Key('personalization-save'));
  Finder field(String id) => find.descendant(
    of: find.byKey(ValueKey('personalization-$id')),
    matching: find.byType(TextField),
  );
  bool canSave(WidgetTester tester) =>
      tester.widget<ElevatedButton>(save).onPressed != null;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PersonalizationSettingPage(),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('saves a preset and instructions', (tester) async {
    await open(tester);
    expect(
      find.textContaining('Applies from your next message'),
      findsOneWidget,
    );
    expect(canSave(tester), isFalse);

    await tester.tap(
      find.byKey(const ValueKey('personalization-global-preset')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teacher').last);
    await tester.pumpAndSettle();
    await tester.enterText(field('global-instructions'), 'Use metric units');
    await tester.pump();
    expect(find.text('16/4000'), findsOneWidget);
    await tester.tap(save);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect((jsonDecode(saves.single) as Map)['global'], {
      'preset': 'teacher',
      'instructions': 'Use metric units',
    });
    expect(canSave(tester), isFalse);
  });

  testWidgets('links to the remembered feedback', (tester) async {
    await open(tester);
    expect(find.widgetWithText(OmniSettingsTile, 'Feedback'), findsOneWidget);
  });

  testWidgets('blocks saving text over the limit', (tester) async {
    await open(tester);
    await tester.enterText(field('global-personality'), 'x' * 1001);
    await tester.pump();
    expect(find.text('1001/1000'), findsOneWidget);
    expect(find.textContaining('Too long'), findsOneWidget);
    expect(canSave(tester), isFalse);
  });

  testWidgets('overrides one installed agent and clears it', (tester) async {
    await open(tester);
    expect(find.text('Pi'), findsNothing);
    await tester.tap(find.text('Codex'));
    await tester.pumpAndSettle();
    await tester.enterText(field('codex-language'), 'German');
    await tester.pump();
    expect(find.text('Has its own settings'), findsOneWidget);
    await tester.tap(save);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect((jsonDecode(saves.single) as Map)['overrides'], {
      'codex': {'language': 'German'},
    });

    await tester.tap(find.text('Clear own settings'));
    await tester.pump();
    expect(
      tester.widget<TextField>(field('codex-language')).controller!.text,
      '',
    );
    await tester.tap(save);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect((jsonDecode(saves.last) as Map)['overrides'], isEmpty);
  });

  testWidgets('stops new overrides at the limit', (tester) async {
    stored = AgentPersonalization(
      overrides: {
        for (var i = 0; i < 20; i++)
          'old-$i': const PersonalizationProfile(tone: 'warm'),
      },
    ).encode();
    await open(tester);
    expect(find.textContaining('At most 20 agents'), findsOneWidget);
    await tester.tap(find.text('Codex'));
    await tester.pumpAndSettle();
    expect(field('codex-language'), findsNothing);
    // An override whose Agent is gone is still reachable.
    expect(find.text('old-0'), findsOneWidget);
  });

  testWidgets('keeps the edits and shows an error when saving fails', (
    tester,
  ) async {
    failSave = true;
    await open(tester);
    await tester.enterText(field('global-instructions'), 'Keep me');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved.'), findsOneWidget);
    expect(find.text('Keep me'), findsOneWidget);
    expect(canSave(tester), isTrue);
  });

  testWidgets('a failed load offers retry instead of an empty form', (
    tester,
  ) async {
    failLoad = true;
    await open(tester);
    expect(save, findsNothing);
    failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(save, findsOneWidget);
  });

  testWidgets('asks before unsaved changes are dropped', (tester) async {
    await open(tester);
    await tester.enterText(field('global-instructions'), 'Draft');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonalizationSettingPage), findsNothing);
    expect(saves, isEmpty);
  });
}
