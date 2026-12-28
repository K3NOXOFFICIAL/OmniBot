import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_services_controller.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_services_section.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/l10n/generated/app_localizations_en.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/widgets/flclash/page_activity.dart';
import 'package:ui/widgets/omni_status_tag.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cn.com.omnimind.bot/SpecialPermissionEvent');
  const getTasks = 'getEmbeddedTerminalAutoStartTasks';
  const saveTask = 'saveEmbeddedTerminalAutoStartTask';
  const restartTask = 'restartEmbeddedTerminalAutoStartTask';
  final l10n = AppLocalizationsEn();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late List<Map<String, Object?>> tasks;
  PlatformException? saveError;

  Map<String, Object?> service([Map<String, Object?> values = const {}]) => {
    'id': 'api',
    'name': 'API',
    'command': 'node server.js',
    'workingDirectory': '/workspace',
    'enabled': true,
    'running': false,
    'state': 'stopped',
    ...values,
  };

  setUp(() {
    LegacyTextLocalizer.setResolvedLocale(const Locale('en'));
    calls = [];
    tasks = [];
    saveError = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case getTasks:
          return {'tasks': tasks, 'startAfterReboot': false};
        case saveTask:
          if (saveError case final error?) throw error;
          return service();
      }
      return null;
    });
  });
  tearDown(() {
    LegacyTextLocalizer.clearResolvedLocale();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Iterable<MethodCall> named(String method) =>
      calls.where((call) => call.method == method);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  Future<TerminalServicesController> pumpSection(
    WidgetTester tester, {
    ValueNotifier<bool>? active,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1800);
    addTearDown(tester.view.reset);
    final controller = TerminalServicesController(
      waitUntilReady: () async => true,
    );
    addTearDown(controller.dispose);
    final activity = FlClashPageActivityController(selectedIndex: 0);
    addTearDown(activity.dispose);
    final section = Scaffold(
      body: SingleChildScrollView(
        child: TerminalServicesSection(
          controller: controller,
          errorBuilder: Text.new,
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: GoRouterManager.rootNavigatorKey,
        locale: const Locale('en'),
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ValueListenableBuilder(
          valueListenable: active ?? ValueNotifier(true),
          child: section,
          builder: (_, isActive, child) => FlClashPageActivityScope(
            controller: activity,
            index: 0,
            isActive: isActive,
            child: child!,
          ),
        ),
      ),
    );
    await controller.refresh();
    await settle(tester);
    calls.clear();
    return controller;
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  Finder toggle(String title) => find.descendant(
    of: find.widgetWithText(OmniSettingsTile, title),
    matching: find.byType(OmniSettingsSwitch),
  );
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pump();
  }

  Future<void> clearToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
  }

  group('states', () {
    final cases = {
      'stopped': (
        l10n.serviceStateStopped,
        OmniStatusTone.neutral,
        [l10n.alpineStartNow],
      ),
      'running': (
        l10n.alpineRunning,
        OmniStatusTone.success,
        [l10n.serviceStop, l10n.serviceRestart],
      ),
      'unhealthy': (
        l10n.serviceStateUnhealthy,
        OmniStatusTone.warning,
        [l10n.serviceStop, l10n.serviceRestart],
      ),
      'restarting': (
        l10n.serviceStateRestarting,
        OmniStatusTone.info,
        [l10n.serviceStop, l10n.serviceRestart],
      ),
      'gaveUp': (
        l10n.serviceStateGaveUp,
        OmniStatusTone.error,
        [l10n.serviceRestart],
      ),
    };
    for (final MapEntry(key: state, value: (label, tone, actions))
        in cases.entries) {
      testWidgets('$state shows its chip and actions', (tester) async {
        tasks = [
          service({
            'state': state,
            'restartCount': state == 'gaveUp' ? 5 : 0,
            'lastExitCode': 127,
            'lastOutput': 'one\ntwo\nthree\nfour\nnode: not found',
          }),
        ];
        await pumpSection(tester);
        final chip = find.widgetWithText(OmniStatusTag, label);
        expect(tester.widget<OmniStatusTag>(chip).tone, tone);
        for (final action in [
          l10n.alpineStartNow,
          l10n.serviceStop,
          l10n.serviceRestart,
        ]) {
          expect(
            find.text(action),
            actions.contains(action) ? findsOneWidget : findsNothing,
            reason: action,
          );
        }
        final gaveUp = state == 'gaveUp' ? findsOneWidget : findsNothing;
        expect(find.text(l10n.serviceRestartCount(5)), gaveUp);
        expect(find.text(l10n.serviceRestartCount(0)), findsNothing);
        expect(find.textContaining(l10n.serviceExitCode(127)), gaveUp);
        expect(find.text('two\nthree\nfour\nnode: not found'), gaveUp);
      });
    }

    testWidgets('a give-up shows the health error before the output', (
      tester,
    ) async {
      tasks = [
        service({
          'state': 'gaveUp',
          'lastHealthError': 'HTTP 503',
          'lastOutput': 'listening',
        }),
      ];
      await pumpSection(tester);
      expect(find.text('HTTP 503'), findsOneWidget);
      expect(find.text('listening'), findsNothing);
      expect(find.text(l10n.serviceGaveUpDesc), findsOneWidget);
    });
  });

  testWidgets('start, stop, restart and reboot call the platform', (
    tester,
  ) async {
    tasks = [service()];
    final controller = await pumpSection(tester);
    await tap(tester, find.text(l10n.alpineStartNow));
    expect(named('runEmbeddedTerminalAutoStartTask').single.arguments, {
      'id': 'api',
    });
    tasks = [
      service({'state': 'running', 'running': true}),
    ];
    await controller.refresh();
    await settle(tester);
    await tap(tester, find.text(l10n.serviceStop));
    expect(named('stopEmbeddedTerminalAutoStartTask').single.arguments, {
      'id': 'api',
    });
    await tap(tester, find.text(l10n.serviceRestart));
    expect(named(restartTask).single.arguments, {'id': 'api'});
    await tap(tester, toggle(l10n.serviceStartAfterReboot));
    expect(named('setEmbeddedTerminalStartAfterReboot').single.arguments, {
      'enabled': true,
    });
    await clearToasts(tester);
  });

  testWidgets('create sends every visible watchdog setting', (tester) async {
    await pumpSection(tester);
    await tap(tester, find.text(l10n.alpineAddTask));
    expect(field(l10n.serviceRestartDelay), findsNothing);
    await enter(tester, l10n.alpineTaskName, 'Web');
    await enter(tester, l10n.alpineStartCommand, 'python app.py');
    await tap(tester, toggle(l10n.serviceWatchdog));
    await enter(tester, l10n.serviceRestartDelay, '10');
    await enter(tester, l10n.serviceMaxRestarts, '7');
    await enter(tester, l10n.serviceWindowMinutes, '20');
    expect(field(l10n.serviceHealthInterval), findsNothing);
    await tap(tester, find.byKey(const ValueKey('service-health-tcp')));
    await tester.enterText(
      find.byKey(const ValueKey('service-health-target-tcp')),
      '8080',
    );
    await enter(tester, l10n.serviceHealthInterval, '45');
    await enter(tester, l10n.serviceHealthFailures, '4');
    await tap(tester, find.text('Create'));
    expect(named(saveTask).single.arguments, {
      'id': null,
      'name': 'Web',
      'command': 'python app.py',
      'workingDirectory': '/workspace',
      'enabled': true,
      'watchdog': true,
      'restartDelaySeconds': 10,
      'maxRestarts': 7,
      'windowMinutes': 20,
      'healthType': 'tcp',
      'healthTarget': '8080',
      'healthIntervalSeconds': 45,
      'healthFailureThreshold': 4,
    });
    await clearToasts(tester);
  });

  testWidgets('edit is prefilled and omits the settings it hides', (
    tester,
  ) async {
    tasks = [
      service({
        'state': 'running',
        'running': true,
        'watchdog': true,
        'restartDelaySeconds': 12,
        'healthType': 'http',
        'healthTarget': 'http://127.0.0.1/ok',
      }),
    ];
    await pumpSection(tester);
    await tap(tester, find.byTooltip(l10n.alpineEdit));
    expect(find.text('12'), findsOneWidget);
    expect(find.text('http://127.0.0.1/ok'), findsOneWidget);
    await tap(tester, toggle(l10n.serviceWatchdog));
    await tap(tester, find.text('Save'));
    expect(named(saveTask).single.arguments, {
      'id': 'api',
      'name': 'API',
      'command': 'node server.js',
      'workingDirectory': '/workspace',
      'enabled': true,
      'watchdog': false,
    });
    // Watchdog settings apply live.
    expect(find.text(l10n.serviceRestartNowTitle), findsNothing);
    await clearToasts(tester);
  });

  testWidgets('invalid input is marked in place and not saved', (tester) async {
    await pumpSection(tester);
    await tap(tester, find.text(l10n.alpineAddTask));
    await tap(tester, find.text('Create'));
    expect(
      find.descendant(
        of: field(l10n.alpineTaskName),
        matching: find.text(l10n.alpineTaskNameHint),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.alpineCommandHint), findsOneWidget);
    await enter(tester, l10n.alpineTaskName, 'Web');
    await enter(tester, l10n.alpineStartCommand, 'run');
    await tap(tester, toggle(l10n.serviceWatchdog));
    await tap(tester, find.byKey(const ValueKey('service-health-tcp')));

    Future<void> expectRange(Finder input, int min, int max) async {
      final error = find.descendant(
        of: input,
        matching: find.text(l10n.serviceRangeError(min, max)),
      );
      for (final (value, valid) in [
        ('${min - 1}', false),
        ('$min', true),
        ('', false),
        ('$max', true),
        ('${max + 1}', false),
      ]) {
        await tester.enterText(input, value);
        await tester.pump();
        expect(error, valid ? findsNothing : findsOneWidget, reason: value);
      }
      await tester.enterText(input, '$min');
      await tester.pump();
    }

    await expectRange(field(l10n.serviceRestartDelay), 1, 300);
    await expectRange(field(l10n.serviceMaxRestarts), 1, 100);
    await expectRange(field(l10n.serviceWindowMinutes), 1, 1440);
    await expectRange(field(l10n.serviceHealthInterval), 30, 86400);
    await expectRange(field(l10n.serviceHealthFailures), 1, 20);
    await expectRange(
      find.byKey(const ValueKey('service-health-target-tcp')),
      1,
      65535,
    );
    await tap(tester, find.byKey(const ValueKey('service-health-http')));
    await tester.enterText(
      find.byKey(const ValueKey('service-health-target-http')),
      'ftp://host',
    );
    await tap(tester, find.text('Create'));
    expect(find.text(l10n.serviceUrlError), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('service-health-command')));
    await tap(tester, find.text('Create'));
    expect(find.text(l10n.serviceHealthCommandError), findsOneWidget);
    expect(named(saveTask), isEmpty);
  });

  testWidgets('a rejected save shows the reason from the error details', (
    tester,
  ) async {
    tasks = [service()];
    saveError = PlatformException(
      code: 'SAVE',
      message: 'generic',
      details: 'The name is taken',
    );
    await pumpSection(tester);
    await tap(tester, find.byTooltip(l10n.alpineEdit));
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('The name is taken'), findsOneWidget);
    await clearToasts(tester);
  });

  testWidgets('a rejected save keeps the form and can be retried', (
    tester,
  ) async {
    tasks = [service()];
    saveError = PlatformException(code: 'SAVE', message: 'generic');
    await pumpSection(tester);
    await tap(tester, find.byTooltip(l10n.alpineEdit));
    await enter(tester, l10n.alpineStartCommand, 'my edited command');
    await tap(tester, find.text('Save'));
    await clearToasts(tester);
    expect(find.text('my edited command'), findsOneWidget);
    saveError = null;
    await tap(tester, find.text('Save'));
    await clearToasts(tester);
    expect(find.text('Save'), findsNothing);
    expect(named(saveTask), hasLength(2));
  });

  group('restart question', () {
    Future<void> edit(
      WidgetTester tester, {
      required String state,
      String? command,
      String? folder,
    }) async {
      tasks = [
        service({
          'state': state,
          'running': state == 'running' || state == 'unhealthy',
        }),
      ];
      await pumpSection(tester);
      await tap(tester, find.byTooltip(l10n.alpineEdit));
      if (command != null) {
        await enter(tester, l10n.alpineStartCommand, command);
      }
      if (folder != null) await enter(tester, l10n.alpineWorkDir, folder);
      await tap(tester, find.text('Save'));
      expect(named(saveTask), hasLength(1));
    }

    final question = find.text(l10n.serviceRestartNowTitle);

    testWidgets('restarts a running service with a new command', (
      tester,
    ) async {
      await edit(tester, state: 'running', command: 'node new.js');
      expect(question, findsOneWidget);
      expect(named(restartTask), isEmpty);
      await tap(tester, find.text(l10n.serviceRestart).last);
      expect(named(restartTask).single.arguments, {'id': 'api'});
      await clearToasts(tester);
    });

    testWidgets('leaves the service alone on Later', (tester) async {
      await edit(tester, state: 'unhealthy', folder: '/srv');
      expect(question, findsOneWidget);
      await tap(tester, find.text(l10n.serviceRestartLater));
      expect(named(restartTask), isEmpty);
      await clearToasts(tester);
    });

    testWidgets('is not asked without a start change', (tester) async {
      await edit(tester, state: 'running');
      expect(question, findsNothing);
      await clearToasts(tester);
    });

    testWidgets('is not asked for a stopped service', (tester) async {
      await edit(tester, state: 'stopped', command: 'node new.js');
      expect(question, findsNothing);
      await clearToasts(tester);
    });
  });

  group('polling', () {
    const interval = TerminalServicesSection.pollInterval;

    testWidgets('updates the state while visible', (tester) async {
      tasks = [service()];
      await pumpSection(tester);
      tasks = [
        service({'state': 'running', 'running': true}),
      ];
      await tester.pump(interval);
      await tester.pump();
      expect(find.text(l10n.alpineRunning), findsOneWidget);
    });

    testWidgets('stops below another page', (tester) async {
      await pumpSection(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await settle(tester);
      calls.clear();
      await tester.pump(interval * 3);
      expect(named(getTasks), isEmpty);
      navigator.pop();
      await settle(tester);
      expect(named(getTasks), isNotEmpty);
    });

    testWidgets('stops on an inactive tab', (tester) async {
      final active = ValueNotifier(true);
      addTearDown(active.dispose);
      await pumpSection(tester, active: active);
      active.value = false;
      await tester.pump();
      calls.clear();
      await tester.pump(interval * 3);
      expect(named(getTasks), isEmpty);
    });

    testWidgets('stops while the app is not resumed', (tester) async {
      await pumpSection(tester);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      calls.clear();
      await tester.pump(interval * 3);
      expect(named(getTasks), isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(named(getTasks), hasLength(1));
    });
  });
}
