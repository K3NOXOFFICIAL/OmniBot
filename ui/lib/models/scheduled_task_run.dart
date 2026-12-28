/// One run of a scheduled task, as the native run store reports it.
class ScheduledTaskRun {
  ScheduledTaskRun(Map<dynamic, dynamic> map)
    : title = map['title'] as String,
      startedAt = DateTime.fromMillisecondsSinceEpoch(map['startedAt'] as int),
      endedAt = switch (map['endedAt']) {
        final int millis => DateTime.fromMillisecondsSinceEpoch(millis),
        _ => null,
      },
      outcome = map['outcome'] as String?,
      error = map['error'] as String?,
      conversationId = map['conversationId'] as int?;

  final String title;
  final DateTime startedAt;

  /// Null while the run goes on, and for an interrupted or skipped run.
  final DateTime? endedAt;

  /// Null while the run goes on.
  final String? outcome;
  final String? error;

  /// Null when the run failed before its conversation was created.
  final int? conversationId;
}
