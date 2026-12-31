import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/places.dart';
import 'game.dart';
import 'net.dart';
import 'position.dart';
import 'prefs.dart';

enum Sky { clear, partly, cloud, fog, rain, snow, storm }

typedef WeatherHour = ({DateTime at, double temp, int code, int rain});
typedef WeatherDay = ({DateTime at, double hi, double lo, int code, int rain});

@immutable
class Weather {
  const Weather(
    this.temp,
    this.code,
    this.day,
    this.hi,
    this.lo,
    this.hi2,
    this.lo2,
    this.code2,
    this.at,
    this.local, {
    this.hours = const [],
    this.days = const [],
    this.wind,
    this.humidity,
    this.up,
    this.down,
    this.made = false,
  });
  final double temp, hi, lo, hi2, lo2;
  final int code, code2;
  final bool day, local;
  final DateTime at;

  /// The next hours and days, the wind in km/h, and sunrise and sunset. Empty
  /// in forecasts saved by older versions.
  final List<WeatherHour> hours;
  final List<WeatherDay> days;
  final double? wind, humidity;
  final DateTime? up, down;

  /// Invented by the app, not measured.
  final bool made;

  static Sky skyOf(int c) => switch (c) {
    0 => Sky.clear,
    1 || 2 => Sky.partly,
    3 => Sky.cloud,
    45 || 48 => Sky.fog,
    >= 71 && <= 77 || 85 || 86 => Sky.snow,
    >= 95 => Sky.storm,
    _ => Sky.rain,
  };

  Sky get sky => skyOf(code);

  static String words(int c) => switch (skyOf(c)) {
    Sky.clear => 'Clear',
    Sky.partly => 'Broken cloud',
    Sky.cloud => 'Overcast',
    Sky.fog => 'Fog',
    Sky.rain => 'Rain',
    Sky.snow => 'Snow',
    Sky.storm => 'Thunder',
  };

  /// Dark outside, by the sun where it is known.
  bool nightAt(DateTime t) => up == null || down == null
      ? t.hour < 6 || t.hour >= 20
      : t.hour * 60 + t.minute < up!.hour * 60 + up!.minute ||
            t.hour * 60 + t.minute >= down!.hour * 60 + down!.minute;

  static Weather? fromJson(Map<String, Object?>? j) {
    if (j == null) return null;
    double n(String k) => (j[k]! as num).toDouble();
    return Weather(
      n('temp'),
      n('code').toInt(),
      j['day'] == true,
      n('hi'),
      n('lo'),
      n('hi2'),
      n('lo2'),
      n('code2').toInt(),
      DateTime.fromMillisecondsSinceEpoch(n('at').toInt()),
      j['local'] == true,
      hours: [
        for (final h in (j['hours'] as List? ?? const []).cast<List<Object?>>())
          (
            at: _time(h[0])!,
            temp: (h[1]! as num).toDouble(),
            code: (h[2]! as num).toInt(),
            rain: _whole(h[3]),
          ),
      ],
      days: [
        for (final d in (j['days'] as List? ?? const []).cast<List<Object?>>())
          (
            at: _time(d[0])!,
            hi: (d[1]! as num).toDouble(),
            lo: (d[2]! as num).toDouble(),
            code: (d[3]! as num).toInt(),
            rain: _whole(d[4]),
          ),
      ],
      wind: (j['wind'] as num?)?.toDouble(),
      humidity: (j['humidity'] as num?)?.toDouble(),
      up: _time(j['up']),
      down: _time(j['down']),
    );
  }

  static int _whole(Object? v) => (v as num? ?? 0).round();

  /// The service gives local times without a zone, and they stay that way.
  static DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;

  /// A day that fits [sky], for the time [now]. The same hour always gives the
  /// same numbers.
  factory Weather.invent(Sky sky, DateTime now) {
    final code = switch (sky) {
      Sky.clear => 0,
      Sky.partly => 2,
      Sky.cloud => 3,
      Sky.fog => 45,
      Sky.rain => 63,
      Sky.snow => 73,
      Sky.storm => 95,
    };
    // San Francisco: mild all year, warmest in September.
    final base = 14.5 - 3.2 * math.cos((now.month - 3) / 12 * 2 * math.pi);
    final off = switch (sky) {
      Sky.clear => 2.5,
      Sky.partly => 1.0,
      Sky.cloud => -.5,
      Sky.fog => -2.5,
      Sky.rain => -2.0,
      Sky.snow => -14.5,
      Sky.storm => -1.0,
    };
    final wet = switch (sky) {
      Sky.rain || Sky.snow => 85,
      Sky.storm => 95,
      Sky.cloud || Sky.fog => 15,
      _ => 0,
    };
    double at(DateTime t) => base + off + 3.4 * math.cos((t.hour + t.minute / 60 - 15) / 24 * 2 * math.pi);
    final day = DateTime(now.year, now.month, now.day),
        hour = DateTime(now.year, now.month, now.day, now.hour);
    return Weather(
      at(now),
      code,
      now.hour >= 6 && now.hour < 20,
      base + off + 3.4,
      base + off - 3.4,
      base + off + 4.1,
      base + off - 2.9,
      code,
      now,
      false,
      made: true,
      hours: [
        for (var i = 0; i < 24; i++)
          (at: hour.add(Duration(hours: i)), temp: at(hour.add(Duration(hours: i))), code: code, rain: wet),
      ],
      days: [
        for (var i = 0; i < 6; i++)
          (
            at: DateTime(day.year, day.month, day.day + i),
            hi: base + off + 3.4 + math.sin(i * 1.7),
            lo: base + off - 3.4 + math.cos(i * 1.3),
            code: code,
            rain: wet,
          ),
      ],
      wind: switch (sky) {
        Sky.storm => 46,
        Sky.rain => 27,
        Sky.fog => 9,
        _ => 14,
      },
      humidity: sky == Sky.clear ? 58 : 84,
      up: day.add(const Duration(hours: 6, minutes: 24)),
      down: day.add(const Duration(hours: 19, minutes: 12)),
    );
  }
}

/// The last real forecast.
final forecastProvider = Provider<Weather?>(
  (ref) => Weather.fromJson(ref.watch(docsProvider('weather'))['last']),
);

/// What the phone shows: the forecast, or the sky chosen in Settings.
final weatherProvider = Provider<Weather?>((ref) {
  final chosen = Sky.values.asNameMap()[ref.watch(prefsProvider.select((p) => p.sky))];
  if (chosen == null) return ref.watch(forecastProvider);
  // A new hour brings new numbers.
  ref.watch(tickProvider.select((t) => t.hour));
  return Weather.invent(chosen, ref.read(clockProvider)());
});

final weatherServiceProvider = Provider<WeatherService>(WeatherService.new);

class WeatherService {
  WeatherService(this._ref);
  final Ref _ref;
  bool _busy = false;

  /// Fetches at most every 30 minutes. The last forecast stays when offline.
  Future<String?> refresh({bool force = false}) async {
    final prefs = _ref.read(prefsProvider);
    if (!prefs.weather || prefs.sky != null || _busy) return null;
    final last = _ref.read(forecastProvider), now = _ref.read(clockProvider)();
    final fix = _ref.read(positionProvider).fix;
    final local = prefs.localWeather && fix != null;
    if (!force && last != null && last.local == local && now.difference(last.at).inMinutes < 30) return null;
    _busy = true;
    try {
      // About ten kilometres of precision is enough for weather.
      final lat = local ? fix.lat : cityCentre.lat, lon = local ? fix.lon : cityCentre.lon;
      final text = await _ref
          .read(netProvider.notifier)
          .send(
            Uri.https('api.open-meteo.com', '/v1/forecast', {
              'latitude': lat.toStringAsFixed(1),
              'longitude': lon.toStringAsFixed(1),
              'current': 'temperature_2m,weather_code,is_day,wind_speed_10m,relative_humidity_2m',
              'hourly': 'temperature_2m,weather_code,precipitation_probability',
              'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset',
              'timezone': 'auto',
              'forecast_days': '6',
            }),
            why: 'Forecast',
          );
      await _ref.read(docsProvider('weather').notifier).put('last', parse(text, now, local));
      return null;
    } on NetException catch (e) {
      return e.message;
    } on Object {
      return 'The forecast could not be read';
    } finally {
      _busy = false;
    }
  }

  @visibleForTesting
  static Map<String, Object?> parse(String text, DateTime now, bool local) {
    final j = jsonDecode(text) as Map<String, Object?>;
    final c = j['current']! as Map<String, Object?>, d = j['daily']! as Map<String, Object?>;
    num at(String k, int i) => (d[k]! as List)[i] as num;
    final h = j['hourly'] as Map<String, Object?>?, times = (h?['time'] as List? ?? const []).cast<String>();
    final from = math.max(0, times.lastIndexWhere((t) => t.compareTo('${c['time']}') <= 0));
    Object? of(Map<String, Object?>? m, String k, int i) => (m?[k] as List?)?.elementAtOrNull(i);
    final days = (d['time'] as List? ?? const []).cast<String>();
    return {
      if (times.isNotEmpty)
        'hours': [
          for (var i = from; i < math.min(from + 24, times.length); i++)
            if (of(h, 'temperature_2m', i) != null && of(h, 'weather_code', i) != null)
              [
                times[i],
                of(h, 'temperature_2m', i),
                of(h, 'weather_code', i),
                of(h, 'precipitation_probability', i),
              ],
        ],
      if (days.length > 2)
        'days': [
          for (var i = 0; i < days.length; i++)
            [
              days[i],
              at('temperature_2m_max', i),
              at('temperature_2m_min', i),
              at('weather_code', i),
              of(d, 'precipitation_probability_max', i),
            ],
        ],
      'wind': ?c['wind_speed_10m'],
      'humidity': ?c['relative_humidity_2m'],
      'up': ?of(d, 'sunrise', 0),
      'down': ?of(d, 'sunset', 0),
      'temp': c['temperature_2m'],
      'code': c['weather_code'],
      'day': c['is_day'] == 1,
      'hi': at('temperature_2m_max', 0),
      'lo': at('temperature_2m_min', 0),
      'hi2': at('temperature_2m_max', 1),
      'lo2': at('temperature_2m_min', 1),
      'code2': at('weather_code', 1),
      'at': now.millisecondsSinceEpoch,
      'local': local,
    };
  }
}
