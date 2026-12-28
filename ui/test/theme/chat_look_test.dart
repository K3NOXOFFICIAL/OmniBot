import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/app_bootstrap.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/message_bubble.dart';
import 'package:ui/features/home/pages/settings/chat_look_setting.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/theme/chat_look.dart';
import 'package:ui/theme/chat_look_controller.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const custom = ChatLook(
    uiScale: 1.2,
    compact: true,
    bubbleRadius: 4,
    codeScale: 1.5,
    showTokens: false,
    showTimes: false,
  );

  Future<void> storage(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    await StorageService.init();
  }

  ChatLookController controller() {
    final controller = ChatLookController();
    addTearDown(controller.dispose);
    return controller;
  }

  test('new installs keep the shipped look', () async {
    await storage({});
    final look = controller().state;
    expect(look.isDefault, isTrue);
    expect(look.uiScale, 1);
    expect(look.spacingFactor, 1);
    expect(look.bubbleRadius, 16);
    expect(look.codeScale, 1);
    expect(look.showTokens && look.showTimes, isTrue);
  });

  test('every setting persists and reset restores the default', () async {
    await storage({});
    final first = controller();
    await first.update(custom);
    expect(controller().state, custom);
    await first.reset();
    expect(controller().state.isDefault, isTrue);
  });

  test('stored and set values are limited to their range', () async {
    await storage({
      ChatLookController.uiScaleKey: 9.0,
      ChatLookController.bubbleRadiusKey: -3.0,
      ChatLookController.codeScaleKey: 0.1,
    });
    final first = controller();
    expect(first.state.uiScale, ChatLook.maxUiScale);
    expect(first.state.bubbleRadius, ChatLook.minBubbleRadius);
    expect(first.state.codeScale, ChatLook.minCodeScale);

    await first.update(
      const ChatLook(uiScale: double.nan, bubbleRadius: 99, codeScale: 99),
    );
    expect(first.state.uiScale, 1);
    expect(first.state.bubbleRadius, ChatLook.maxBubbleRadius);
    expect(first.state.codeScale, ChatLook.maxCodeScale);
  });

  test('stored values of the wrong type fall back to the default', () async {
    await storage({
      ChatLookController.uiScaleKey: 'big',
      ChatLookController.compactKey: 3,
    });
    expect(controller().state.isDefault, isTrue);
  });

  testWidgets('the running app follows the stored and the changed look', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await storage({ChatLookController.uiScaleKey: 1.2});
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();

    BuildContext page() => tester.element(find.byType(Navigator).first);
    final navigator = tester.state(find.byType(Navigator).first);
    // The app multiplies the Android font size instead of replacing it.
    expect(MediaQuery.textScalerOf(page()).scale(10), closeTo(18, 0.001));

    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(MyApp)),
    ).read(chatLookProvider.notifier);
    await notifier.update(custom.copyWith(uiScale: 0.8));
    await tester.pump();
    expect(MediaQuery.textScalerOf(page()).scale(10), closeTo(12, 0.001));
    expect(ChatLookScope.of(page()).bubbleRadius, 4);

    await notifier.reset();
    await tester.pump();
    expect(MediaQuery.textScalerOf(page()).scale(10), closeTo(15, 0.001));
    expect(tester.state(find.byType(Navigator).first), same(navigator));
  });

  testWidgets('messages apply the look live', (tester) async {
    final look = ValueNotifier(const ChatLook());
    addTearDown(look.dispose);
    final question = ChatMessageModel(
      id: 'question',
      type: 1,
      user: 1,
      content: {'text': 'Hello'},
    );
    final answer = ChatMessageModel(
      id: 'answer',
      type: 1,
      user: 2,
      content: {'text': 'Done\n\n```\nprint(1)\n```\n'},
      turnUsage: {
        'in': 83,
        'out': 41,
        'cache': 7,
        'durationMs': 65400,
        'endedAt': DateTime(2026, 9, 6, 14, 5, 9).millisecondsSinceEpoch,
      },
    );
    final messages = Column(
      children: [
        MessageBubble(message: question),
        MessageBubble(message: answer, forceTextFinal: true),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder(
              valueListenable: look,
              builder: (_, value, child) =>
                  ChatLookScope(look: value, child: child!),
              child: messages,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bubble = find.byKey(const ValueKey('user-message-bubble-question'));
    double radius() {
      final decoration =
          tester.widget<Container>(bubble).decoration! as ShapeDecoration;
      final shape = decoration.shape as RoundedRectangleBorder;
      return (shape.borderRadius as BorderRadius).topLeft.x;
    }

    EdgeInsetsGeometry? margin() => tester
        .widget<Container>(
          find.ancestor(of: bubble, matching: find.byType(Container)).first,
        )
        .margin;

    double codeSize() {
      double? size;
      for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
        text.text.visitChildren((span) {
          if (span is TextSpan && (span.text ?? '').contains('print(1)')) {
            size = span.style?.fontSize ?? text.text.style?.fontSize;
          }
          return true;
        });
      }
      return size!;
    }

    expect(radius(), 16);
    expect(margin(), const EdgeInsets.only(top: 24, bottom: 16));
    final shippedCodeSize = codeSize();
    expect(find.text('83'), findsOneWidget);
    expect(find.text('14:05:09'), findsOneWidget);

    look.value = custom.copyWith(showTimes: true);
    await tester.pumpAndSettle();
    expect(radius(), 4);
    expect(margin(), const EdgeInsets.only(top: 12, bottom: 8));
    expect(codeSize(), closeTo(shippedCodeSize * 1.5, 0.001));
    expect(find.text('83'), findsNothing);
    expect(find.text('14:05:09'), findsOneWidget);

    look.value = const ChatLook(showTimes: false);
    await tester.pumpAndSettle();
    expect(find.text('83'), findsOneWidget);
    expect(find.text('14:05:09'), findsNothing);
    expect(find.text('1m 5s'), findsNothing);
  });

  testWidgets('the section saves each choice and resets', (tester) async {
    await storage({});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: ChatLookSetting()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatLookSetting)),
    );

    Future<Finder> show(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      return finder;
    }

    // A drag is applied once, on release.
    final scale = await show('look-ui-scale');
    final drag = await tester.startGesture(tester.getCenter(scale));
    await drag.moveBy(const Offset(40, 0));
    await drag.moveBy(const Offset(600, 0));
    await tester.pump();
    expect(tester.widget<OmniSlider>(scale).value, ChatLook.maxUiScale);
    expect(container.read(chatLookProvider).uiScale, 1);
    await drag.up();
    await tester.pumpAndSettle();
    expect(container.read(chatLookProvider).uiScale, ChatLook.maxUiScale);

    await tester.tap(find.text('Compact'));
    await tester.pumpAndSettle();
    for (final key in ['look-show-tokens', 'look-show-times']) {
      tester.widget<OmniSettingsSwitch>(await show(key)).onToggle(false);
      await tester.pumpAndSettle();
    }
    expect(
      controller().state,
      const ChatLook(
        uiScale: ChatLook.maxUiScale,
        compact: true,
        showTokens: false,
        showTimes: false,
      ),
    );

    await tester.tap(await show('look-reset'));
    await tester.pumpAndSettle();
    expect(controller().state.isDefault, isTrue);
  });
}
