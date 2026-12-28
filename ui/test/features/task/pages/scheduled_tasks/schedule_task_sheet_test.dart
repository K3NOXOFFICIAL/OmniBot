import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/task/pages/scheduled_tasks/widgets/schedule_task_sheet.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/models/scheduled_task.dart';
import 'package:ui/widgets/omni_segmented_slider.dart';
import 'package:ui/widgets/omni_glass.dart';

void main() {
  testWidgets(
    'short Pad sheet scrolls settings with confirm always reachable',
    (tester) async {
      LegacyTextLocalizer.setResolvedLocale(const Locale('zh'));
      addTearDown(LegacyTextLocalizer.clearResolvedLocale);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 420);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      ScheduledTask? result;
      final task = ScheduledTask(
        id: 'pad-short-sheet',
        title: 'A scheduled task with a longer title that wraps on a tablet',
        type: ScheduledTaskType.fixedTime,
        fixedTime: '08:00',
        createdAt: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await ScheduleTaskSheet.show(
                    context: context,
                    existingTask: task,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ScheduleTaskSheet)).width,
        lessThanOrEqualTo(640),
      );
      final confirm = find.byKey(const ValueKey('schedule-task-confirm'));
      final confirmBounds = tester.getRect(confirm);
      expect(confirmBounds.bottom, lessThanOrEqualTo(420));
      expect(confirmBounds.top, greaterThan(0));
      expect(
        tester
            .getSize(find.byKey(const ValueKey('schedule-task-close')))
            .shortestSide,
        greaterThanOrEqualTo(48),
      );
      final countdown = find.byKey(const ValueKey('schedule-time-mode-1'));
      await tester.ensureVisible(countdown);
      await tester.pumpAndSettle();
      await tester.tap(countdown);
      await tester.pumpAndSettle();
      final increase = find.byTooltip('增加 5 分钟');
      await tester.ensureVisible(increase);
      await tester.pumpAndSettle();
      await tester.tap(increase);
      await tester.pumpAndSettle();
      expect(find.text('35分钟'), findsOneWidget);
      // Resizing keeps the current editor rather than recreating the schedule.
      tester.view.physicalSize = const Size(800, 600);
      await tester.pumpAndSettle();
      expect(find.text('35分钟'), findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(result?.id, task.id);
      expect(result?.type, ScheduledTaskType.countdown);
      expect(result?.countdownMinutes, 35);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('countdown input swipe closes only itself and preserves submit', (
    tester,
  ) async {
    LegacyTextLocalizer.setResolvedLocale(const Locale('zh'));
    addTearDown(LegacyTextLocalizer.clearResolvedLocale);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    ScheduledTask? result;
    final existing = ScheduledTask(
      id: 'countdown-input-test',
      title: 'Test task',
      type: ScheduledTaskType.countdown,
      countdownMinutes: 30,
      createdAt: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await ScheduleTaskSheet.show(
                  context: context,
                  existingTask: existing,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30分钟'));
    await tester.pumpAndSettle();
    await tester.dragFrom(
      tester.getTopLeft(find.byType(OmniGlassPanel)) + const Offset(100, 24),
      const Offset(0, 500),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OmniGlassAlertDialog), findsNothing);
    expect(find.byType(ScheduleTaskSheet), findsOneWidget);
    expect(result, isNull);

    await tester.tap(find.text('30分钟'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(OmniGlassAlertDialog),
        matching: find.byType(TextField),
      ),
      '45',
    );
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.byType(OmniGlassAlertDialog), findsNothing);
    expect(find.text('45分钟'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding();
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(result?.countdownMinutes, 45);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging time mode saves the selected schedule type', (
    tester,
  ) async {
    LegacyTextLocalizer.setResolvedLocale(const Locale('zh'));
    addTearDown(LegacyTextLocalizer.clearResolvedLocale);
    ScheduledTask? result;
    final existing = ScheduledTask(
      id: 'scheduled-segment-test',
      title: 'Test task',
      type: ScheduledTaskType.fixedTime,
      fixedTime: '08:00',
      createdAt: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await ScheduleTaskSheet.show(
                  context: context,
                  existingTask: existing,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('schedule-time-mode-0'));
    final second = find.byKey(const ValueKey('schedule-time-mode-1'));
    await tester.drag(
      first,
      tester.getCenter(second) - tester.getCenter(first),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OmniSegmentedSlider<int>>(
            find.byType(OmniSegmentedSlider<int>),
          )
          .value,
      1,
    );
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(result?.type, ScheduledTaskType.countdown);
    expect(result?.countdownMinutes, 30);
    expect(result?.id, existing.id);
    expect(tester.takeException(), isNull);
  });

  group('confirming an existing task', () {
    Future<ScheduledTask?> confirm(
      WidgetTester tester,
      ScheduledTask task, {
      Future<void> Function()? edit,
    }) async {
      ScheduledTask? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await ScheduleTaskSheet.show(
                    context: context,
                    existingTask: task,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await edit?.call();
      await tester.tap(find.byKey(const ValueKey('schedule-task-confirm')));
      await tester.pumpAndSettle();
      return result;
    }

    ScheduledTask fixed(
      String fixedTime, {
      bool repeatDaily = false,
      bool? ask,
    }) => ScheduledTask(
      id: 'fixed',
      title: 'Fixed',
      type: ScheduledTaskType.fixedTime,
      fixedTime: fixedTime,
      repeatDaily: repeatDaily,
      createdAt: 1,
      askBeforePrivilegedActions: ask,
    );

    final ask = find.byKey(const ValueKey('schedule-task-ask-privileged'));

    testWidgets('keeps the stored approval choice unless toggled', (
      tester,
    ) async {
      expect(
        (await confirm(tester, fixed('08:00')))?.askBeforePrivilegedActions,
        isNull,
      );
      expect(
        (await confirm(
          tester,
          fixed('08:00', ask: true),
        ))?.askBeforePrivilegedActions,
        isTrue,
      );
    });

    testWidgets('toggling approval saves the choice in both tabs', (
      tester,
    ) async {
      Future<void> toggle() async {
        await tester.ensureVisible(ask);
        await tester.pumpAndSettle();
        await tester.tap(ask);
        await tester.pumpAndSettle();
      }

      expect(
        (await confirm(
          tester,
          fixed('08:00'),
          edit: toggle,
        ))?.askBeforePrivilegedActions,
        isTrue,
      );
      final countdown = ScheduledTask(
        id: 'countdown',
        title: 'Countdown',
        type: ScheduledTaskType.countdown,
        countdownMinutes: 30,
        createdAt: 1,
        askBeforePrivilegedActions: true,
      );
      expect(
        (await confirm(
          tester,
          countdown,
          edit: toggle,
        ))?.askBeforePrivilegedActions,
        isFalse,
      );
    });

    testWidgets('editing a paused task keeps it paused', (tester) async {
      final paused = ScheduledTask(
        id: 'paused',
        title: 'Paused',
        type: ScheduledTaskType.countdown,
        countdownMinutes: 30,
        isEnabled: false,
        createdAt: 1,
      );
      expect((await confirm(tester, paused))?.isEnabled, isFalse);
      expect((await confirm(tester, fixed('08:00')))?.isEnabled, isTrue);
    });

    testWidgets('keeps the date of a future one-shot', (tester) async {
      final now = DateTime.now();
      final at = DateTime(now.year, now.month, now.day + 3, 18, 5);
      final result = await confirm(tester, fixed(at.toUtc().toIso8601String()));
      expect(DateTime.parse(result!.fixedTime!), at);
      expect(result.nextExecutionTime, at.millisecondsSinceEpoch);
    });

    testWidgets('drops the date when it is past or the task repeats', (
      tester,
    ) async {
      final past = await confirm(tester, fixed('2020-01-02T18:05:00'));
      expect(past?.fixedTime, '18:05');
      expect(
        past!.nextExecutionTime,
        greaterThan(DateTime.now().millisecondsSinceEpoch),
      );
      final daily = await confirm(
        tester,
        fixed('2999-01-02T18:05:00', repeatDaily: true),
      );
      expect(daily?.fixedTime, '18:05');
    });
  });
}
