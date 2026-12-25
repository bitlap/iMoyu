import 'dart:async';

import 'package:imoyu/models/routine.dart';
import 'package:imoyu/services/native_channel.dart';

// Serialize reconciliation so a previous refresh cannot restore an old schedule.
class ReminderSync {
  static Future<String>? _tail;
  static Future<String> apply(Routine r) {
    final previous = _tail;
    Future<String> sync() async {
      if (previous != null) await previous;
      try {
        return await nativeChannel.invokeMethod<String>(
              'scheduleReminders',
              r.reminders.requests(r),
            ) ??
            'error';
      } catch (_) {
        return 'error';
      }
    }

    final task = _tail = sync();
    task.then((_) {
      if (identical(_tail, task)) _tail = null;
    });
    return task;
  }
}
