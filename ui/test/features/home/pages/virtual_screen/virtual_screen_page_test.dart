import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/settings/settings_page.dart';
import 'package:ui/features/home/pages/virtual_screen/virtual_screen_page.dart';
import 'package:ui/features/home/pages/virtual_screen/virtual_screen_picture.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/services/virtual_screen_service.dart';
import 'package:ui/widgets/settings_ui.dart';

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  const channel = VirtualScreenService.channel;
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Map<String, Object?> state;
  late List<MethodCall> calls;
  late Map<String, Object?> Function() capture;
  PlatformException? failure;

  Iterable<MethodCall> called(String method) =>
      calls.where((call) => call.method == method);

  setUp(() {
    calls = [];
    failure = null;
    capture = () => {'jpeg': _pixel, 'width': 432, 'height': 960};
    state = {
      'enabled': true,
      'available': true,
      'open': true,
      'width': 1080,
      'height': 2400,
      'foregroundPackage': 'org.maps',
      'foregroundLabel': 'Maps',
      'owner': 'Claude Code',
      'userControl': false,
      'lastAction': 'tap',
      'lastActionAt': DateTime(2026, 12, 25, 9, 5).millisecondsSinceEpoch,
      'blocked': [
        {
          'packageName': 'com.android.settings',
          'label': 'Settings',
          'locked': true,
        },
        {'packageName': 'com.bank', 'label': 'Bank', 'locked': false},
        {'packageName': 'com.wallet', 'label': 'Wallet', 'locked': false},
      ],
    };
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'getState') return state;
      if (call.method == 'capture') return capture();
      if (failure case final failure?) throw failure;
      switch (call.method) {
        case 'listApps':
          return [
            {'packageName': 'com.bank', 'label': 'Bank'},
            {'packageName': 'org.maps', 'label': 'Maps'},
            {'packageName': 'org.notes', 'label': 'Notes'},
          ];
        case 'setEnabled':
          state = {...state, 'enabled': (call.arguments as Map)['enabled']};
        case 'takeControl':
          state = {...state, 'userControl': true};
        case 'handBack':
          state = {...state, 'userControl': false};
        case 'stop':
          state = {...state, 'open': false};
        case 'setBlocked':
          break;
        default:
          return null;
      }
      return state;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> settle(WidgetTester tester) async {
    // The live picture keeps polling, so pumpAndSettle would not end.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester, {Widget? page}) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        // Toasts show on the root navigator.
        navigatorKey: GoRouterManager.rootNavigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: page ?? const VirtualScreenPage(),
      ),
    );
    await settle(tester);
  }

  Future<void> pushState(WidgetTester tester, Map<String, Object?> next) async {
    state = next;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        MethodCall('onStateChanged', {'state': next}),
      ),
      (_) {},
    );
    await tester.pump();
  }

  /// The part of the picture box that shows the display, without the bars.
  Rect shownRect(WidgetTester tester) {
    final box = tester.getRect(find.byType(VirtualScreenPicture));
    return Alignment.center.inscribe(
      applyBoxFit(BoxFit.contain, const Size(1080, 2400), box.size).destination,
      box,
    );
  }

  testWidgets('settings link to the page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    await pump(tester, page: const SettingsPage());
    expect(
      find.byKey(const ValueKey('settings-open-/home/virtual_screen')),
      findsOneWidget,
    );
  });

  test('a state with missing or odd fields gets safe defaults', () {
    final state = VirtualScreenState.fromMap({
      'width': 1080.0,
      'owner': null,
      'blocked': [
        {'packageName': 'com.bank'},
        {'label': 'No package'},
        'odd',
      ],
    });
    expect(state.enabled, isFalse);
    expect(state.available, isFalse);
    expect(state.open, isFalse);
    expect(state.userControl, isFalse);
    expect((state.width, state.height), (1080, 0));
    expect(state.lastActionAt, isNull);
    expect(state.blocked.single.label, 'com.bank');
    expect(state.blocked.single.locked, isFalse);
  });

  testWidgets('off shows the switch only and turns on', (tester) async {
    state = {...state, 'enabled': false, 'open': false};
    await pump(tester);

    final toggle = find.byType(OmniSettingsSwitch);
    expect(tester.widget<OmniSettingsSwitch>(toggle).value, isFalse);
    expect(find.text('Stop'), findsNothing);
    expect(called('capture'), isEmpty);

    await tester.tap(toggle);
    await settle(tester);
    expect(called('setEnabled').single.arguments, {'enabled': true});
    expect(tester.widget<OmniSettingsSwitch>(toggle).value, isTrue);
  });

  testWidgets('unavailable shows the reason and the permission button', (
    tester,
  ) async {
    state = {
      'enabled': false,
      'available': false,
      'availabilityMessage': 'Shizuku is not running',
    };
    await pump(tester);

    expect(find.text('Shizuku is not running'), findsOneWidget);
    expect(find.text('Open permissions'), findsOneWidget);
    expect(
      tester
          .widget<OmniSettingsSwitch>(find.byType(OmniSettingsSwitch))
          .enabled,
      isFalse,
    );
  });

  testWidgets('open shows the picture, app, owner and last action', (
    tester,
  ) async {
    await pump(tester);

    expect(find.byType(VirtualScreenPicture), findsOneWidget);
    expect(
      find.bySemanticsLabel('Live picture of the virtual screen: Maps'),
      findsOneWidget,
    );
    expect(find.text('Maps'), findsOneWidget);
    expect(find.text('Used by Claude Code'), findsOneWidget);
    expect(find.text('Last action: tap · 9:05 AM'), findsOneWidget);
    expect(find.text('Take control'), findsOneWidget);
    expect(find.byTooltip('Recents'), findsNothing);

    // Without control a touch is not sent.
    await tester.tap(find.byType(VirtualScreenPicture));
    await settle(tester);
    expect(called('userTap'), isEmpty);

    await tester.tap(find.text('Stop'));
    await settle(tester);
    expect(called('stop'), hasLength(1));
    expect(find.byType(VirtualScreenPicture), findsNothing);
  });

  test('mapping scales to display pixels', () {
    expect(
      mapToDisplay(
        point: const Offset(100, 300),
        box: const Size(540, 1200),
        picture: const Size(432, 960),
        display: const Size(1080, 2400),
      ),
      (x: 200, y: 600),
    );
  });

  test('mapping leaves out the bars beside and above the picture', () {
    ({int x, int y})? map(
      Offset point, {
      Size picture = const Size(432, 960),
      Size display = const Size(1080, 2400),
      bool clamp = false,
    }) => mapToDisplay(
      point: point,
      box: const Size(400, 400),
      picture: picture,
      display: display,
      clamp: clamp,
    );

    // The picture is 180 wide with bars of 110.
    expect(map(const Offset(155, 100)), (x: 270, y: 600));
    expect(map(const Offset(50, 100)), isNull);
    expect(map(const Offset(50, 100), clamp: true), (x: 0, y: 600));
    expect(map(const Offset(399, 500), clamp: true), (x: 1079, y: 2399));

    const wide = Size(960, 432);
    const display = Size(2400, 1080);
    expect(map(const Offset(100, 155), picture: wide, display: display), (
      x: 600,
      y: 270,
    ));
    expect(map(const Offset(100, 50), picture: wide, display: display), isNull);
    expect(map(Offset.zero, display: Size.zero), isNull);
  });

  testWidgets('user control sends taps, long presses, swipes, text and keys', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Take control'));
    await settle(tester);
    expect(called('takeControl'), hasLength(1));

    final shown = shownRect(tester);
    Offset at(double x, double y) =>
        shown.topLeft + Offset(shown.width * x, shown.height * y);
    void expectPixels(Map<dynamic, dynamic> sent, Map<String, num> expected) {
      for (final MapEntry(:key, :value) in expected.entries) {
        expect(sent[key], closeTo(value, 2), reason: key);
      }
    }

    await tester.tapAt(at(0.25, 0.75));
    await tester.pump();
    final tap = called('userTap').single.arguments as Map;
    expectPixels(tap, {'x': 270, 'y': 1800});
    expect(tap['long'], isFalse);

    calls.clear();
    await tester.longPressAt(at(0.5, 0.5));
    await tester.pump();
    final long = called('userTap').single.arguments as Map;
    expectPixels(long, {'x': 540, 'y': 1200});
    expect(long['long'], isTrue);

    calls.clear();
    await tester.timedDragFrom(
      at(0.5, 0.75),
      Offset(0, -shown.height / 2),
      const Duration(milliseconds: 300),
    );
    await tester.pump();
    final swipe = called('userSwipe').single.arguments as Map;
    expectPixels(swipe, {'fromX': 540, 'fromY': 1800, 'toX': 540, 'toY': 600});
    expect(swipe['durationMs'], closeTo(300, 50));
    expect(called('userTap'), isEmpty);
    // The page did not scroll with the swipe.
    expect(shownRect(tester), shown);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.byTooltip('Send text'));
    await settle(tester);
    expect(called('userText').single.arguments, {'text': 'hello'});
    expect(find.text('hello'), findsNothing);

    for (final key in ['Back', 'Recents', 'Delete', 'Enter']) {
      // The app bar has a Back button too.
      final button = find.descendant(
        of: find.byType(ListView),
        matching: find.byTooltip(key),
      );
      expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(button);
    }
    await settle(tester);
    expect(
      [for (final call in called('userKey')) (call.arguments as Map)['key']],
      ['BACK', 'RECENTS', 'DELETE', 'ENTER'],
    );

    calls.clear();
    await tester.tap(find.text('Hand back'));
    await settle(tester);
    expect(called('handBack'), hasLength(1));
    expect(find.byTooltip('Recents'), findsNothing);
    await tester.tapAt(shownRect(tester).center);
    await tester.pump();
    expect(called('userTap'), isEmpty);
  });

  testWidgets('polls twice a second and never two requests at once', (
    tester,
  ) async {
    await pump(tester);
    calls.clear();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(called('capture').length, inInclusiveRange(3, 5));

    final slow = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return slow.future;
    });
    calls.clear();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(called('capture'), hasLength(1));
    slow.complete({'jpeg': _pixel, 'width': 432, 'height': 960});
  });

  testWidgets('polling stops below another page and starts again', (
    tester,
  ) async {
    await pump(tester);
    final navigator = GoRouterManager.rootNavigatorKey.currentState!;
    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await settle(tester);
    calls.clear();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(called('capture'), isEmpty);

    navigator.pop();
    await settle(tester);
    expect(called('getState'), isNotEmpty);
    expect(called('capture'), isNotEmpty);
  });

  testWidgets('polling stops while the app is in the background', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await pump(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    calls.clear();
    await tester.pump(const Duration(seconds: 3));
    expect(called('capture'), isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(called('capture'), isNotEmpty);
  });

  testWidgets('a blocked app error clears the picture', (tester) async {
    await pump(tester);
    expect(find.byType(VirtualScreenPicture), findsOneWidget);

    capture = () => throw PlatformException(code: 'blocked_app');
    await settle(tester);
    expect(find.byType(VirtualScreenPicture), findsNothing);
    expect(find.text('This app is blocked'), findsOneWidget);

    capture = () => {'jpeg': _pixel, 'width': 432, 'height': 960};
    await settle(tester);
    expect(find.byType(VirtualScreenPicture), findsOneWidget);
  });

  testWidgets('a blocked app in front clears the picture at once', (
    tester,
  ) async {
    await pump(tester);
    await pushState(tester, {
      ...state,
      'foregroundPackage': 'com.bank',
      'foregroundLabel': 'Bank',
    });
    expect(find.byType(VirtualScreenPicture), findsNothing);
    expect(find.text('This app is blocked'), findsOneWidget);

    // A picture that still arrives is not shown.
    await settle(tester);
    expect(find.byType(VirtualScreenPicture), findsNothing);
  });

  testWidgets('removes a normal blocked app after a confirmation', (
    tester,
  ) async {
    state = {...state, 'open': false};
    await pump(tester);
    await tester.tap(find.byTooltip('Unblock Bank'));
    await settle(tester);
    expect(called('setBlocked'), isEmpty);
    await tester.tap(find.text('Unblock'));
    await settle(tester);
    expect(called('setBlocked').single.arguments, {
      'packageNames': ['com.wallet'],
    });
  });

  testWidgets('a locked entry has no remove action', (tester) async {
    state = {...state, 'open': false};
    await pump(tester);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byTooltip('Unblock Settings'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Always blocked')), findsOneWidget);
  });

  testWidgets('searches the installed apps and blocks one', (tester) async {
    state = {...state, 'open': false};
    await pump(tester);
    await tester.tap(find.text('Block an app'));
    await settle(tester);
    expect(find.text('org.maps'), findsOneWidget);
    expect(find.text('com.bank'), findsNothing);

    await tester.enterText(find.byType(TextField), 'note');
    await settle(tester);
    expect(find.text('org.maps'), findsNothing);
    await tester.tap(find.text('Notes'));
    await settle(tester);
    expect(called('setBlocked').single.arguments, {
      'packageNames': ['com.bank', 'com.wallet', 'org.notes'],
    });
  });

  testWidgets('shows the error of a failed action', (tester) async {
    await pump(tester);
    failure = PlatformException(code: 'in_use', message: 'Display is in use');
    await tester.tap(find.text('Take control'));
    await settle(tester);
    expect(find.text('Display is in use'), findsOneWidget);
    expect(find.text('Take control'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('shows a failed picture and a failed load', (tester) async {
    capture = () =>
        throw PlatformException(code: 'capture_failed', message: 'No frame');
    await pump(tester);
    expect(find.byType(VirtualScreenPicture), findsNothing);
    expect(find.text('No frame'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    messenger.setMockMethodCallHandler(
      channel,
      (call) => throw MissingPluginException(),
    );
    await pump(tester);
    expect(
      find.text('The virtual screen could not be loaded.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
  });
}
