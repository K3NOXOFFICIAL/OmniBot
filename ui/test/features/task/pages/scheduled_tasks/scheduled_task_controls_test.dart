import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/task/pages/scheduled_tasks/scheduled_task_list_page.dart';
import 'package:ui/features/task/pages/scheduled_tasks/widgets/schedule_task_sheet.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/models/scheduled_task.dart';
import 'package:ui/services/storage_service.dart';

ScheduledTask _task({String? recurrence, String? model, bool enabled = true}) =>
    ScheduledTask(
      id: 'task',
      title: 'Report',
      subagentPrompt: 'Write the report',
      type: ScheduledTaskType.fixedTime,
      fixedTime: '08:30',
      createdAt: 1,
      isEnabled: enabled,
      recurrence: recurrence,
      model: model,
    );

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  final calls = <MethodCall>[];
  final runs = [
    for (var day = 4; day < 7; day++) DateTime(2027, 1, day, 9, 15),
  ];

  setUp(() {
    calls.clear();
    LegacyTextLocalizer.setResolvedLocale(const Locale('en'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'previewWorkspaceScheduledTaskRecurrence':
              final recurrence = call.arguments['recurrence'] as String;
              if (recurrence == 'every 5m' || recurrence == 'bad') {
                throw PlatformException(code: 'INVALID', message: 'Too often');
              }
              return [for (final run in runs) run.millisecondsSinceEpoch];
            case 'runWorkspaceScheduledTaskNow':
              return true;
            case 'upsertWorkspaceScheduledTask':
              return {'taskId': 'task'};
          }
          return null;
        });
  });
  tearDown(() {
    LegacyTextLocalizer.clearResolvedLocale();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<ScheduledTask? Function()> openSheet(
    WidgetTester tester,
    ScheduledTask task,
  ) async {
    ScheduledTask? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await ScheduleTaskSheet.show(
                context: context,
                existingTask: task,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return () => result;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final confirm = find.byKey(const ValueKey('schedule-task-confirm'));

  testWidgets('weekdays are saved as a recurrence with a preview', (
    tester,
  ) async {
    final result = await openSheet(tester, _task());
    await tap(tester, find.text('Weekdays'));
    expect(find.textContaining('09:15'), findsNWidgets(3));
    await tap(tester, confirm);
    expect(result()!.recurrence, '30 8 * * 1-5');
  });

  testWidgets('an invalid interval shows the reason and cannot be saved', (
    tester,
  ) async {
    final result = await openSheet(tester, _task());
    await tap(tester, find.text('Interval'));
    final field = find.byKey(const ValueKey('schedule-task-interval'));
    await tester.enterText(field, '5');
    await tester.pumpAndSettle();
    expect(find.text('Too often'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(confirm).onPressed, isNull);
    await tester.enterText(field, '90');
    await tester.pumpAndSettle();
    await tap(tester, confirm);
    expect(result()!.recurrence, 'every 90m');
  });

  testWidgets('a cron task reopens as cron and keeps its model', (
    tester,
  ) async {
    final result = await openSheet(
      tester,
      _task(recurrence: '0 9 1 * *', model: 'm1'),
    );
    expect(find.text('0 9 1 * *'), findsOneWidget);
    expect(find.text('m1'), findsOneWidget);
    await tap(tester, confirm);
    expect(result()!.recurrence, '0 9 1 * *');
    expect(result()!.model, 'm1');
    expect(result()!.toJson()['recurrence'], '0 9 1 * *');
  });

  Future<void> choose(WidgetTester tester, String action) async {
    await tap(tester, find.byKey(const ValueKey('scheduled-task-menu-task')));
    await tester.tap(find.text(action));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
  }

  Future<void> openList(WidgetTester tester, ScheduledTask task) async {
    SharedPreferences.setMockInitialValues({
      'scheduled_tasks': [jsonEncode(task.toJson())],
    });
    await StorageService.init();
    await tester.pumpWidget(const MaterialApp(home: ScheduledTaskListPage()));
    await tester.pumpAndSettle();
  }

  testWidgets('the task menu runs, pauses and duplicates', (tester) async {
    await openList(tester, _task());
    await choose(tester, 'Run now');
    expect(calls.last.method, 'runWorkspaceScheduledTaskNow');
    expect(calls.last.arguments, {'taskId': 'task'});

    await choose(tester, 'Pause');
    final pause = calls.lastWhere(
      (call) => call.method == 'upsertWorkspaceScheduledTask',
    );
    expect(pause.arguments['task']['isEnabled'], false);
    expect(
      calls.map((call) => call.method),
      isNot(contains('deleteWorkspaceScheduledTask')),
    );

    await choose(tester, 'Duplicate');
    final duplicate = calls.lastWhere(
      (call) => call.method == 'duplicateWorkspaceScheduledTask',
    );
    expect(duplicate.arguments, {'taskId': 'task', 'title': 'Report (copy)'});
  });

  testWidgets('the create button saves a new task with the typed prompt', (
    tester,
  ) async {
    await openList(tester, _task());
    await tap(tester, find.byKey(const ValueKey('scheduled-task-create')));
    expect(tester.widget<ElevatedButton>(confirm).onPressed, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('schedule-task-title')),
      'Digest',
    );
    await tester.enterText(
      find.byKey(const ValueKey('schedule-task-prompt')),
      '  Summarise my inbox  ',
    );
    await tester.pumpAndSettle();
    await tap(tester, confirm);
    await tester.pump(const Duration(seconds: 5));
    final create = calls.lastWhere(
      (call) => call.method == 'upsertWorkspaceScheduledTask',
    );
    final task = create.arguments['task'] as Map;
    expect(task['subagentPrompt'], 'Summarise my inbox');
    expect(task['title'], 'Digest');
    expect(task['targetKind'], 'subagent');
    expect(task['id'], isNot(anyOf('', 'task')));
    expect(task['createdAt'], greaterThan(0));
    expect(task['isEnabled'], true);
    expect(task['askBeforePrivilegedActions'], true);
    expect(
      task['nextExecutionTime'],
      greaterThan(DateTime.now().millisecondsSinceEpoch),
    );
  });

  testWidgets('a paused task says so and can be resumed', (tester) async {
    await openList(tester, _task(enabled: false, recurrence: 'every 120m'));
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Every 2 h'), findsOneWidget);
    await choose(tester, 'Resume');
    final resume = calls.lastWhere(
      (call) => call.method == 'upsertWorkspaceScheduledTask',
    );
    expect(resume.arguments['task']['isEnabled'], true);
  });

  testWidgets('a past one-shot that cannot resume is resumed by editing it', (
    tester,
  ) async {
    await openList(tester, _task(enabled: false));
    var rejected = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method != 'upsertWorkspaceScheduledTask') return null;
          if (rejected) return {'taskId': 'task'};
          rejected = true;
          return null;
        });
    await choose(tester, 'Resume');
    await tap(tester, confirm);
    await tester.pump(const Duration(seconds: 5));
    final upserts = calls.where(
      (call) => call.method == 'upsertWorkspaceScheduledTask',
    );
    // The rejected resume, then the save from the sheet.
    expect(upserts, hasLength(2));
    expect(upserts.last.arguments['task']['isEnabled'], true);
  });
}
