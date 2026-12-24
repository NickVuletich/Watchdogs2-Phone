import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/places.dart';
import 'game.dart';
import 'net.dart';
import 'position.dart';
import 'prefs.dart';

enum Sky { clear, partly, cloud, fog, rain, snow, storm }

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
    this.local,
  );
  final double temp, hi, lo, hi2, lo2;
  final int code, code2;
  final bool day, local;
  final DateTime at;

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
    );
  }
}

final weatherProvider = Provider<Weather?>(
  (ref) => Weather.fromJson(ref.watch(docsProvider('weather'))['last']),
);

final weatherServiceProvider = Provider<WeatherService>(WeatherService.new);

class WeatherService {
  WeatherService(this._ref);
  final Ref _ref;
  bool _busy = false;

  /// Fetches at most every 30 minutes. The last forecast stays when offline.
  Future<String?> refresh({bool force = false}) async {
    final prefs = _ref.read(prefsProvider);
    if (!prefs.weather || _busy) return null;
    final last = _ref.read(weatherProvider), now = _ref.read(clockProvider)();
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
              'current': 'temperature_2m,weather_code,is_day',
              'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
              'timezone': 'auto',
              'forecast_days': '2',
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
    return {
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
