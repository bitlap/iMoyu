part of 'main.dart';

extension _AutoWeather on _Home {
  Future<void> openLocationSettings() async {
    try {
      if (await routineChannel.invokeMethod<bool>('locationSettings') == true) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请在系统设置中允许摸鱼鱼使用定位。')));
    }
  }

  Future<void> syncWeather() async {
    final now = DateTime.now();
    final target = day;
    if (!ready ||
        !mounted ||
        weatherBusy ||
        target != keyOf(now) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        (target == weatherDay && nextWeather?.isAfter(now) == true)) {
      return;
    }
    bool valid() => mounted && target == day && target == keyOf(DateTime.now());
    weatherDay = target;
    nextWeather = now.add(const Duration(minutes: 5));
    change(() => weatherBusy = true);
    try {
      final location = (await routineChannel.invokeMethod<String>('city'))
          ?.trim();
      if (!valid()) return;
      change(() => weatherBlocked = false);
      if (location == null || location.isEmpty) return;
      if (city != location) {
        change(() {
          city = location;
          sky = weatherInfo = '';
        });
        if (records.containsKey(target)) await persist();
      }
      if (!valid()) return;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        nextWeather = null;
        return;
      }
      final result = await widget.weather(location);
      if (!valid() || city != location) return;
      change(() {
        sky = result.$1;
        weatherInfo = result.$2;
      });
      nextWeather = now.add(const Duration(minutes: 30));
      // Merely opening the app must not add a day to the calendar.
      if (records.containsKey(target)) await persist();
    } on PlatformException catch (error) {
      if (valid() && error.code == 'denied') {
        nextWeather = now.add(const Duration(days: 1));
        change(() => weatherBlocked = true);
      }
    } catch (_) {
      // Keep the timestamped reading for this city until the next attempt.
    } finally {
      if (mounted) {
        change(() => weatherBusy = false);
        if (target != day) syncWeather();
      }
    }
  }
}
