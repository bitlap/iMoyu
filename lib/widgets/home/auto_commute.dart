part of 'home.dart';

extension _AutoCommute on _Home {
  void resetRoute() {
    routeVersion++;
    routing = false;
    retryRoute = null;
    routeFailed = false;
    if (end == null && !customTrip) dailyTrip = null;
  }

  Future<void> syncRoute() async {
    final r = routine;
    if (!ready ||
        !mounted ||
        managing ||
        routing ||
        customTrip ||
        !r.autoRoute ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final now = DateTime.now();
    if (retryRoute?.isAfter(now) == true) return;
    if (end != null && (dailyTrip != null || !pendingRoute)) return;
    final last = DateTime.tryParse(dailyTrip?.queried ?? '');
    if (last != null) {
      final age = now.difference(last).inMinutes;
      if (age >= 0 && age < 60) return;
      if (start != null) {
        final homebound = r
            .at(DateTime.parse(day), r.finish)
            .subtract(const Duration(minutes: 60));
        if (now.isBefore(homebound) || !last.isBefore(homebound)) return;
      }
    }
    final target = day, version = ++routeVersion;
    final base = DateTime.parse(day);
    bool valid() =>
        mounted &&
        target == day &&
        version == routeVersion &&
        !customTrip &&
        r.routeKey == routine.routeKey;
    change(() => routing = true);
    try {
      final estimate = await mapEstimate(
        city: r.city.isEmpty ? city : r.city,
        home: r.home,
        homePoint: r.homePoint,
        officePoint: r.officePoint,
        office: r.office,
        mode: r.routeMode!,
        arrival: r.at(base, r.begin),
        departure: r.at(base, r.finish),
      );
      if (!valid() || managing) return;
      change(() {
        final outward = dailyTrip;
        dailyTrip = start != null && outward != null && outward.mapped
            ? outward.withReturnFrom(estimate)
            : estimate;
        pendingRoute = false;
        retryRoute = null;
        routeFailed = false;
      });
      // Previewing the route alone must never create a journal entry.
      if (start != null) await persist();
    } catch (_) {
      if (valid()) {
        change(() {
          retryRoute = DateTime.now().add(const Duration(minutes: 10));
          routeFailed = true;
        });
      }
    } finally {
      if (valid()) change(() => routing = false);
    }
  }

  Widget tripBar() {
    final c = trip;
    final label = c?.summary ?? (routeFailed ? '地图暂不可用，稍后自动重试' : '正在估算通勤…');
    final secondary = c == null || c.remote
        ? null
        : routeFailed
        ? '上次估算'
        : start == null
        ? '${c.leave(plan.begin)} 出门'
        : end == null
        ? '回程约 ${c.back} 分钟'
        : '约 ${c.arrive(end!.hour * 60 + end!.minute)} 到家';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          if (c == null) ...[
            Icon(
              routeFailed ? Icons.cloud_off_outlined : Icons.route_rounded,
              size: 18,
              color: grey,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(child: t(label, 14)),
          if (secondary != null) t(secondary, 12, color: grey),
        ],
      ),
    );
  }
}
