import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/services/contacts.dart';
import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/core/services/weather.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

/// The forecast in full, a sky of one's own, and what Contacts and Settings
/// gained with version 0.3.
void main() {
  final hours = [
    for (var d = 1; d <= 2; d++)
      for (var h = 0; h < 24; h++) '2026-06-0${d}T${'$h'.padLeft(2, '0')}:00',
  ];
  final answer = jsonEncode({
    'current': {
      'time': '2026-06-01T21:30',
      'temperature_2m': 13.4,
      'weather_code': 45,
      'is_day': 0,
      'wind_speed_10m': 19.2,
      'relative_humidity_2m': 91,
    },
    'hourly': {
      'time': hours,
      'temperature_2m': [for (var i = 0; i < 48; i++) i == 30 ? null : 10 + i / 10],
      'weather_code': [for (var i = 0; i < 48; i++) 45],
      'precipitation_probability': [for (var i = 0; i < 48; i++) i],
    },
    'daily': {
      'time': ['2026-06-01', '2026-06-02', '2026-06-03'],
      'weather_code': [45, 3, 0],
      'temperature_2m_max': [17.0, 18.0, 21.0],
      'temperature_2m_min': [10.0, 11.0, 12.0],
      'precipitation_probability_max': [5, null, 0],
      'sunrise': ['2026-06-01T05:50', '2026-06-02T05:49', '2026-06-03T05:49'],
      'sunset': ['2026-06-01T20:26', '2026-06-02T20:27', '2026-06-03T20:28'],
    },
  });

  test('reads the hours and days that are still to come', () {
    final w = Weather.fromJson(WeatherService.parse(answer, DateTime(2026, 6, 1, 21, 30), false))!;
    expect(w.hours.first.at, DateTime(2026, 6, 1, 21));
    expect(w.hours, hasLength(23), reason: 'one hour without a temperature is left out');
    expect((w.days.length, w.days[1].rain, w.wind), (3, 0, 19.2));
    expect(w.nightAt(DateTime(2026, 6, 1, 21)), isTrue);
    expect(w.nightAt(DateTime(2026, 6, 1, 20)), isFalse);
  });

  test('an invented sky fits its name, and stays the same within the hour', () {
    for (final s in Sky.values) {
      final w = Weather.invent(s, DateTime(2026, 9, 1, 14, 5));
      expect(w.sky, s);
      expect(w.made, isTrue);
      expect(w.temp, inInclusiveRange(w.lo, w.hi));
      expect(w.hours, hasLength(24));
    }
    expect(Weather.invent(Sky.snow, DateTime(2026, 1, 5, 4)).temp, lessThan(3));
    final a = Weather.invent(Sky.rain, DateTime(2026, 9, 1, 14)),
        b = Weather.invent(Sky.rain, DateTime(2026, 9, 1, 14));
    expect(a.temp, b.temp);
  });

  testWidgets('choose a sky, see it at home, and find a setting', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/settings/weather');
    await p.shot('settings_weather');
    await p.tap(find.bySemanticsLabel('Fog sky'));
    expect(p.container.read(prefsProvider).sky, 'fog');
    expect(p.container.read(weatherProvider)!.made, isTrue);
    await p.open('/');
    expect(find.text('in your own sky'), findsOneWidget);
    await p.open('/app/settings/weather');
    await p.tap(find.bySemanticsLabel('The real forecast'));
    expect(p.container.read(weatherProvider)!.made, isFalse);

    await p.open('/app/settings');
    await t.enterText(find.byType(TextField), 'haptic');
    await p.settle();
    await p.tap('Vibration and haptics');
    expect(find.text('Vibration'), findsOneWidget);
  });

  testWidgets('pick people from the address book, once and again', (t) async {
    const channel = MethodChannel('halftone/people');
    var phone = '+1 415 555 0100';
    final face = img.encodeJpg(img.Image(width: 40, height: 40)..clear(img.ColorRgb8(200, 80, 40)));
    final sent = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      if (c.method == 'message') {
        sent.add(c.arguments);
        return 'sent';
      }
      return [
        {'id': 'x1', 'name': 'Ada Lind', 'phone': phone, 'email': '', 'photo': face},
        {'id': 'x2', 'name': '  ', 'phone': '1', 'email': ''},
      ];
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final p = await Phone.start(t);
    await p.open('/app/crew');
    Future<void> pick() async {
      await p.tap(find.bySemanticsLabel('Bring in people from this phone'));
      await p.settle();
    }

    await pick();
    phone = '+1 415 555 0199';
    await pick();
    final c = p.container.read(contactsProvider).single;
    expect((c.name, c.phone), ('Ada Lind', '+1 415 555 0199'));
    expect(c.photo, isNotNull);
    await p.tap('Contacts 1');
    await p.tap('Ada Lind');
    await p.shot('contacts_face');
    await p.tap('Message');
    expect(sent.single, containsPair('to', ['+14155550199']));
    await p.tap('Send where I am');
    expect(sent, hasLength(1), reason: 'no real position, nothing is sent');
    expect(c.vcard, contains('FN:Ada Lind\r\n'));
    await p.settle(3000);
  });
}
