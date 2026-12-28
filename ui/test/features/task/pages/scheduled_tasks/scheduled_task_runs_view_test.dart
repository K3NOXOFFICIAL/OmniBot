import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/task/pages/scheduled_tasks/scheduled_task_list_page.dart';
import 'package:ui/features/task/pages/scheduled_tasks/widgets/scheduled_task_runs_view.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/models/conversation_model.dart';
import 'package:ui/models/conversation_thread_target.dart';
import 'package:ui/models/scheduled_task.dart';
import 'package:ui/services/storage_service.dart';

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  final start = DateTime(2027, 1, 4, 9, 15);
  late List<Map<String, Object?>> runs;
  late List<Object?> requestedTasks;

  Map<String, Object?> run(
    String? outcome, {
    int? seconds,
    String? error,
    int? conversationId = 7,
  }) => {
    'runId': '$outcome',
    'taskId': 'task',
    'title': 'Report',
    'startedAt': start.millisecondsSinceEpoch,
    'endedAt': seconds == null
        ? null
        : start.add(Duration(seconds: seconds)).millisecondsSinceEpoch,
    'outcome': outcome,
    'error': error,
    'conversationId': conversationId,
  };

  setUp(() {
    runs = [];
    requestedTasks = [];
    LegacyTextLocalizer.setResolvedLocale(const Locale('en'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'listWorkspaceScheduledTaskRuns') return null;
          requestedTasks.add(call.arguments['taskId']);
          return runs;
        });
  });
  tearDown(() {
    LegacyTextLocalizer.clearResolvedLocale();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<List<ConversationThreadTarget>> openView(
    WidgetTester tester, {
    String? taskId = 'task',
  }) async {
    final opened = <ConversationThreadTarget>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScheduledTaskRunsView(
            title: 'History',
            taskId: taskId,
            onOpenConversation: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('each outcome is shown with start, duration and error', (
    tester,
  ) async {
    runs = [
      run(null),
      run('needs_approval'),
      run('completed', seconds: 42),
      run('failed', seconds: 185, error: 'No model'),
      run('cancelled', seconds: 3720),
      run('interrupted'),
      run('skipped'),
    ];
    await openView(tester);
    for (final label in [
      'Running',
      'Needs approval',
      'Completed',
      'Failed',
      'Cancelled',
      'Interrupted',
      'Skipped (already running)',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('2027-01-04 09:15'), findsNWidgets(4));
    expect(find.text('2027-01-04 09:15  ·  42 s'), findsOneWidget);
    expect(
      find.text('2027-01-04 09:15  ·  3 min 5 s\nNo model'),
      findsOneWidget,
    );
    expect(find.text('2027-01-04 09:15  ·  1 h 2 min'), findsOneWidget);
  });

  testWidgets('a run opens its subagent conversation if it has one', (
    tester,
  ) async {
    runs = [
      run('completed', seconds: 1),
      run('failed', seconds: 1, conversationId: null),
    ];
    final opened = await openView(tester);
    await tester.tap(find.text('Failed'));
    expect(opened, isEmpty);
    await tester.tap(find.text('Completed'));
    expect(opened.single.conversationId, 7);
    expect(opened.single.mode, ConversationMode.subagent);
  });

  testWidgets('finished one-time tasks show their title, in Chinese too', (
    tester,
  ) async {
    LegacyTextLocalizer.setResolvedLocale(const Locale('zh'));
    runs = [run('completed', seconds: 1)];
    await openView(tester, taskId: null);
    expect(requestedTasks, [null]);
    expect(find.text('Report  ·  已完成'), findsOneWidget);
  });

  Future<void> openList(WidgetTester tester, List<ScheduledTask> tasks) async {
    SharedPreferences.setMockInitialValues({
      'scheduled_tasks': [for (final task in tasks) jsonEncode(task.toJson())],
    });
    await StorageService.init();
    await tester.pumpWidget(const MaterialApp(home: ScheduledTaskListPage()));
    await tester.pumpAndSettle();
  }

  testWidgets('the task menu opens the history of that task', (tester) async {
    await openList(tester, [
      ScheduledTask(
        id: 'task',
        title: 'Report',
        subagentPrompt: 'Write the report',
        type: ScheduledTaskType.fixedTime,
        fixedTime: '08:30',
        createdAt: 1,
      ),
    ]);
    expect(find.text('Finished one-time tasks'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scheduled-task-menu-task')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run history'));
    await tester.pumpAndSettle();
    expect(requestedTasks, ['task']);
    expect(find.text('No runs yet'), findsOneWidget);
  });

  testWidgets('finished one-time tasks are reachable from an empty list', (
    tester,
  ) async {
    runs = [run('completed', seconds: 1)];
    await openList(tester, []);
    await tester.tap(find.text('Finished one-time tasks'));
    await tester.pumpAndSettle();
    expect(requestedTasks, [null]);
    expect(find.text('Report  ·  Completed'), findsOneWidget);
  });
}
