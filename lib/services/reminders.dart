import 'dart:async';

import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';

// Serialize reconciliation so a previous refresh cannot restore an old schedule.
class ReminderSync {
  static Future<void> _tail = Future.value();
  static Future<String> apply(Routine r) {
    final task = _tail.then((_) async {
      try {
        return await nativeChannel.invokeMethod<String>(
              'scheduleReminders',
              r.reminders.requests(r),
            ) ??
            'error';
      } catch (_) {
        return 'error';
      }
    });
    _tail = task.then((_) {});
    return task;
  }
}
