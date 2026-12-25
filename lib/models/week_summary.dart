import 'package:imoyu/models/commute.dart';
import 'package:imoyu/models/day_review.dart';
import 'package:imoyu/models/journal_entry.dart';
import 'package:imoyu/models/pressure.dart';
import 'package:imoyu/models/routine.dart';
import 'package:imoyu/utils/statistics.dart';

class WeekSummary {
  final DateTime monday;
  final Map<String, dynamic> records;
  WeekSummary(this.records, DateTime date)
    : monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
  DateTime date(int i) => DateTime(monday.year, monday.month, monday.day + i);
  late final entries = List.generate(7, (i) {
    final key = dayKey(date(i));
    return JournalEntry(key, records[key] ?? {});
  });
  late final logged = entries.where((e) => e.hasData).toList();
  double? get stress => mean(logged.map((e) => e.pressure.score));
  double? get fish => mean(logged.map((e) => e.score));
  int get minutes => logged.fold(0, (sum, e) => sum + e.minutes);
  late final trips = logged
      .map((e) => e.trip)
      .whereType<Commute>()
      .where((c) => !c.remote)
      .toList();
  int get travel => trips.fold(0, (n, c) => n + c.total);
  late final costs = trips.map((c) => c.cost).whereType<double>().toList();
  double? get expense =>
      costs.isEmpty ? null : costs.fold<double>(0, (n, v) => n + v);
  int? get work {
    final shifts = logged.where((e) => e.start != null && e.end != null);
    if (shifts.isEmpty) return null;
    return shifts.fold<int>(0, (n, e) {
      final rest = e.raw['plan'] == null
          ? 0
          : Routine.read(e.raw['plan']).rest(e.start!, e.end!);
      return n + e.end!.difference(e.start!).inMinutes - rest;
    });
  }

  String? get reflection {
    final highlights = <String>[];
    final top = causes.firstOrNull;
    final factor = factors[top?.key];
    if (top != null && top.value >= 2 && factor != null && factor.$1 >= 0) {
      highlights.add(
        '这周有${top.value}天记了「${top.key}」。${Pressure.tips[factor.$1]}',
      );
    }
    final longer = logged
        .where((e) => e.worked != null && e.worked! > e.schedule!.net)
        .toList();
    final extra = longer.fold<int>(
      0,
      (n, e) => n + e.worked! - e.schedule!.net,
    );
    if (extra >= 30) {
      highlights.add(
        '有${longer.length}天净工时超过排班，这几天合计多了${shortDuration(extra)}。',
      );
    }
    final good = logged.where((e) => e.pressure.positives.isNotEmpty).length;
    if (good > 0) highlights.add('还有$good天记下了好事，翻回去看看吧。');
    if (highlights.isEmpty && trips.length >= 2) {
      highlights.add(
        '通勤日平均往返${trips.any((c) => c.estimated) ? "约" : ""}${shortDuration((travel / trips.length).round())}，路上也占了一段自己的时间。',
      );
    }
    return highlights.isEmpty ? null : highlights.join();
  }

  List<MapEntry<String, int>> get causes {
    final count = <String, int>{};
    for (final e in logged) {
      for (final n in e.pressure.names.expand((a) => a).toSet()) {
        count[n] = (count[n] ?? 0) + 1;
      }
    }
    return count.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }
}
