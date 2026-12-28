import 'package:flutter_test/flutter_test.dart';
import 'package:ui/models/scheduled_task.dart';

ScheduledTask _fixed(String? fixedTime, {bool repeatDaily = false}) =>
    ScheduledTask(
      id: 'task',
      title: 'Task',
      type: ScheduledTaskType.fixedTime,
      fixedTime: fixedTime,
      repeatDaily: repeatDaily,
      createdAt: 1,
    );

void main() {
  test('approval choice is written only when it is known', () {
    final unknown = _fixed('08:00');
    expect(unknown.toJson(), isNot(contains('askBeforePrivilegedActions')));
    expect(
      ScheduledTask.fromJson(unknown.toJson()).askBeforePrivilegedActions,
      isNull,
    );
    for (final ask in [true, false]) {
      final task = unknown.copyWith(askBeforePrivilegedActions: ask);
      expect(task.toJson()['askBeforePrivilegedActions'], ask);
      final restored = ScheduledTask.fromJson(task.toJson());
      expect(restored.copyWith().askBeforePrivilegedActions, ask);
    }
  });

  group('next execution of a fixed time', () {
    void expectInOneMinute(ScheduledTask task) {
      final before = DateTime.now().millisecondsSinceEpoch;
      final next = task.calculateNextExecutionTime();
      final after = DateTime.now().millisecondsSinceEpoch;
      expect(next, inInclusiveRange(before + 60000, after + 60000));
    }

    test('future ISO date is kept, with or without an offset', () {
      final now = DateTime.now();
      final at = DateTime(now.year, now.month, now.day + 3, 18, 5);
      for (final raw in [at.toIso8601String(), at.toUtc().toIso8601String()]) {
        expect(
          _fixed(raw).calculateNextExecutionTime(),
          at.millisecondsSinceEpoch,
        );
      }
    });

    test('overdue dated one-shot runs in one minute', () {
      expectInOneMinute(_fixed('2020-01-02T18:05:00'));
    });

    test('unreadable time runs in one minute', () {
      expectInOneMinute(_fixed('soon'));
      expectInOneMinute(_fixed(null));
    });

    test('overdue daily date uses the next time of day', () {
      final now = DateTime.now();
      final next = DateTime.fromMillisecondsSinceEpoch(
        _fixed(
          '2020-01-02T18:05:00',
          repeatDaily: true,
        ).calculateNextExecutionTime(),
      );
      expect((next.hour, next.minute), (18, 5));
      expect(next.isAfter(now), isTrue);
      expect(next.isAfter(DateTime(now.year, now.month, now.day + 2)), isFalse);
    });
  });

  test('display text never shows the raw ISO string', () {
    expect(_fixed('08:00').getDisplayTimeText(), '08:00');
    expect(_fixed(null).getDisplayTimeText(), '--:--');
    expect(
      _fixed('2026-12-25T18:05:00.000').getDisplayTimeText(),
      '2026-12-25 18:05',
    );
    expect(
      _fixed('2026-12-25T18:05:00', repeatDaily: true).getDisplayTimeText(),
      '18:05',
    );
  });
}
