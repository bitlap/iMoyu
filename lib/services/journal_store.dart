import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:imoyu/services/native_channel.dart';

/// Serializes writes and blocks overwrites if the device archive could not load.
class JournalStore {
  final MethodChannel channel;
  JournalStore({this.channel = nativeChannel});
  bool _readable = false;
  Future<void> _pending = Future.value();
  Future<Map<String, dynamic>> load() async {
    _readable = false;
    final data = await channel.invokeMethod<String>('loadShifts');
    final rows = data == null
        ? <String, dynamic>{}
        : jsonDecode(data) as Map<String, dynamic>;
    for (final row in rows.entries) {
      if (DateTime.tryParse(row.key) == null ||
          row.value is! Map ||
          (row.value['schema'] ?? 1) > 2) {
        throw const FormatException('Unsupported diary');
      }
    }
    _readable = true;
    return rows;
  }

  Future<void> write(Map<String, dynamic> records, {String? day}) async {
    if (!_readable) throw StateError('Archive unavailable');
    if (day != null && !records.containsKey(day)) {
      throw StateError('Missing day');
    }
    final encoded = jsonEncode(day == null ? records : {day: records[day]});
    final job = _pending.then((_) async {
      final ok = await channel.invokeMethod<bool>(
        day == null ? 'storeShifts' : 'upsertDay',
        encoded,
      );
      if (ok != true) throw StateError('Archive not saved');
    });
    _pending = job.catchError((Object _) {});
    await job;
  }
}
