import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/widgets/settings_ui.dart';
import 'package:ui/features/home/pages/settings/experience_misc_setting_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/chat_send_behavior.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const assistChannel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');

  const permissionChannel = MethodChannel(
    'cn.com.omnimind.bot/SpecialPermissionEvent',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(assistChannel, (call) async {
          if (call.method == 'getConversations') {
            return <dynamic>[];
          }
          return 'SUCCESS';
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(assistChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, null);
  });

  testWidgets(
    'misc settings retain home entry and remove the retired back toggle',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('zh'),
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ExperienceMiscSettingPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('首页设置'), findsOneWidget);
      expect(find.byIcon(LucideIcons.house), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('振动反馈'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('预测性返回手势'), findsNothing);
      expect(find.byIcon(Icons.swipe_left_rounded), findsNothing);
    },
  );

  testWidgets('recent seven-day conversations switch defaults to disabled', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ExperienceMiscSettingPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('仅显示近7天会话');
    expect(title, findsOneWidget);
    final tile = find.ancestor(of: title, matching: find.byType(InkWell));
    final toggle = find.descendant(
      of: tile,
      matching: find.byType(OmniSettingsSwitch),
    );
    expect(tester.widget<OmniSettingsSwitch>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(
      StorageService.getBool(StorageService.kRecentConversationsOnlyEnabledKey),
      isTrue,
    );
    expect(tester.widget<OmniSettingsSwitch>(toggle).value, isTrue);
  });

  testWidgets(
    'default assistant entry opens settings and refreshes on resume',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var selected = false;
      var opened = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(permissionChannel, (call) async {
            if (call.method == 'isDefaultAssistant') return selected;
            if (call.method == 'openAssistantSettings') opened++;
            return true;
          });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('en'),
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ExperienceMiscSettingPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Default digital assistant'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Not selected'), findsOneWidget);
      expect(
        find.textContaining('SMS and call log permissions'),
        findsOneWidget,
      );

      await tester.tap(find.text('Default digital assistant'));
      await tester.pumpAndSettle();
      expect(opened, 1);

      selected = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Selected'), findsOneWidget);
    },
  );

  testWidgets('send behavior has a default and per-agent overrides', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const agentChannel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      agentChannel,
      (call) async => call.method == 'agent/list'
          ? {
              'agents': [
                {'id': 'codex', 'name': 'Codex', 'command': 'codex'},
              ],
            }
          : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(agentChannel, null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ExperienceMiscSettingPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('While the agent is working'), findsOneWidget);
    expect(find.text('Codex'), findsOneWidget);

    Future<void> choose(String dropdown, String label) async {
      await tester.tap(find.byKey(ValueKey(dropdown)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('busy-send-default')));
    await tester.pumpAndSettle();
    for (final explanation in [
      'Sends your message after the current reply ends',
      'Adds your message to the running task, or queues it if the agent cannot take it',
      'Stops the current task, then sends your message',
    ]) {
      expect(find.text(explanation), findsWidgets);
    }
    await tester.tap(find.text('Steer').last);
    await tester.pumpAndSettle();
    expect(
      ChatSendBehaviorSettings.defaultBehavior,
      ChatBusySendBehavior.steer,
    );
    expect(ChatSendBehaviorSettings.overrideFor('codex'), isNull);

    await choose('busy-send-agent-codex', 'Stop and send now');
    expect(
      ChatSendBehaviorSettings.overrideFor('codex'),
      ChatBusySendBehavior.stopAndSend,
    );
    expect(
      ChatSendBehaviorSettings.defaultBehavior,
      ChatBusySendBehavior.steer,
    );

    await choose('busy-send-agent-codex', 'Use default');
    expect(ChatSendBehaviorSettings.overrideFor('codex'), isNull);
  });
}
