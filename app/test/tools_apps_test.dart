import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/settings/checks.dart';
import 'package:halftone/apps/settings/home.dart';
import 'package:halftone/apps/settings/sensors.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/backup.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/net.dart';
import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/core/services/secrets.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'phone.dart';

class FakeSecrets implements Secrets {
  final saved = <String, String>{};
  @override
  Future<String?> read(String name) async => saved[name];
  @override
  Future<bool> write(String name, String? value) async {
    value == null ? saved.remove(name) : saved[name] = value;
    return true;
  }
}

/// Answers instead of the internet and remembers what was asked.
class FakeNet extends NetGate {
  FakeNet(this.answer);
  final String Function(Uri u, String method, Map<String, String> headers, List<int>? body) answer;
  final asked = <Uri>[];
  @override
  Future<String> send(
    Uri u, {
    required String why,
    String method = 'GET',
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    if (!allowed(u)) throw NetException('${u.host} is not on the allowed list');
    asked.add(u);
    return answer(u, method, headers, body);
  }
}

Future<Phone> withApps(WidgetTester t, List<String> apps, [List<Override> more = const []]) async {
  final p = await Phone.start(t, more: more);
  await p.game.perform(
    const Draft(Ev.testGrant, {
      'reward': {'scrip': 5000},
    }),
  );
  for (final a in apps) {
    expect(await p.game.install(appById[a]!), isNull);
  }
  return p;
}

void main() {
  testWidgets('settings change the phone and are saved', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/settings');
    await p.shot('settings');
    await p.open('/app/settings/look');
    await p.shot('settings_look');
    await p.tap(find.bySemanticsLabel('Original'));
    await p.container.read(docsProvider('layout').notifier).put('home', {
      'dock': ['ops'],
      'grid': <String>[],
    });
    await p.settle();
    await p.tap('Reset icon order');
    expect(p.container.read(docsProvider('layout'))['home'], isNull);
    await p.tap('Late show');
    await p.tap('Calm');
    final prefs = p.container.read(prefsProvider);
    expect((prefs.wallpaper, prefs.inks, prefs.motion), (0, 1, MotionLevel.calm));
    for (final s in ['you', 'alerts', 'privacy', 'storage', 'about', 'reset']) {
      await p.open('/app/settings/$s');
      await p.shot('settings_$s');
    }
    await p.game.perform(const Draft(Ev.placeVisited, {'place': 'ferry', 'sim': true}));
    await p.tap('Reset the simulation');
    await p.hold(find.byType(HoldButton));
    await p.settle();
    expect(p.world.visited, isEmpty);
    expect(p.world.scrip, 300);
    expect(p.container.read(prefsProvider).wallpaper, 0, reason: 'settings stay');
  });

  testWidgets('a backup brings everything back, a bad file changes nothing', (t) async {
    final p = await withApps(t, ['deck']);
    await p.container.read(prefsProvider.notifier).set('name', 'Ada');
    final file = await p.container.read(backupProvider).write();
    final scrip = p.world.scrip, events = p.world.count('moduleInstalled');
    await p.game.reset();
    await p.container.read(prefsProvider.notifier).set('name', 'Someone');
    final backup = p.container.read(backupProvider);
    for (final bad in ['', '{}', '[1]', '{"format":"halftone-backup","version":9,"events":[],"docs":{}}']) {
      expect(await backup.restore(Uint8List.fromList(utf8.encode(bad))), isNotNull);
    }
    expect(p.container.read(prefsProvider).name, 'Someone');
    expect(await backup.restore(file), isNull);
    await p.settle();
    expect((p.world.scrip, p.world.count('moduleInstalled')), (scrip, events));
    expect(p.world.canOpen('deck'), isTrue);
    expect(p.container.read(prefsProvider).name, 'Ada');
    expect((await p.container.read(storeProvider).events()).length, greaterThan(2));
  });

  testWidgets('a leaked password is found without sending it', (t) async {
    final hash = sha1.convert(utf8.encode('password1')).toString().toUpperCase();
    final net = FakeNet(
      (u, _, _, _) => '00000000000000000000000000000000000:3\r\n${hash.substring(5)}:2413945\r\n',
    );
    final p = await withApps(t, <String>[], [netProvider.overrideWith(() => net)]);
    await p.open('/app/settings/check');
    await p.shot('privacy_check');
    await p.tap('Password');
    await t.enterText(find.byType(TextField), 'password1');
    await p.settle();
    net.asked.clear();
    await p.tap('Check');
    expect(find.text('Seen 2,413,945 times'), findsOneWidget);
    expect(net.asked.single.path, '/range/${hash.substring(0, 5)}');
    await p.shot('privacy_check_password');
    expect(p.world.count('auditDone'), 1);
    expect(LeakCheck.find('ABC:0\nDEF:5', 'XYZ'), 0);
    await p.tap('Habits');
    await p.tap(find.byType(InkSwitch).first);
    await p.shot('privacy_check_habits');
  });

  testWidgets('instruments show readings and say when there are none', (t) async {
    final p = await withApps(t, <String>[], [
      accelProvider.overrideWith((_) => Stream.value((x: .3, y: -.2, z: 9.7))),
      spinProvider.overrideWith((_) => Stream.value((x: .1, y: .4, z: 0))),
      magnetProvider.overrideWith((_) => Stream.value((x: -20.0, y: 20.0, z: -35.0))),
      pressureProvider.overrideWith((_) => Stream.value(1009.2)),
      wiresProvider.overrideWith((_) async => [(name: 'en0', address: '192.168.1.20', six: false)]),
    ]);
    await p.open('/app/settings/sensors');
    await p.shot('sensors');
    for (final tab in ['Level', 'Motion', 'Phone', 'Network']) {
      await p.tap(tab);
      await p.shot('scope_${tab.toLowerCase()}');
    }
  });

  testWidgets('a missing sensor is said plainly', (t) async {
    final p = await withApps(t, <String>[], [
      accelProvider.overrideWith((_) => Stream.error('none')),
      magnetProvider.overrideWith((_) => Stream.error('none')),
    ]);
    await p.open('/app/settings/sensors');
    expect(find.text('This device has no compass.'), findsOneWidget);
  });

  test('compass and height', () {
    const flat = (x: 0.0, y: 0.0, z: 9.8);
    expect(heading(flat, (x: 0, y: 20, z: -40)), closeTo(0, .01));
    expect(heading(flat, (x: -20, y: 0, z: -40)), closeTo(90, .01));
    expect(heading(flat, (x: 0, y: -20, z: -40)), closeTo(180, .01));
    expect(heading(flat, (x: 20, y: 0, z: -40)), closeTo(270, .01));
    // Tilted 30 degrees back while still facing north.
    expect(
      heading((x: 0, y: 4.9, z: 8.487), (x: 0, y: 20 * .866 - 40 * .5, z: -20 * .5 - 40 * .866)),
      closeTo(0, .1),
    );
    expect(compassPoint(350), 'North');
    expect(altitudeOf(1013.25), closeTo(0, .1));
    expect(altitudeOf(898.7), closeTo(1000, 5));
  });

  testWidgets('demo flat, then a real server', (t) async {
    final secrets = FakeSecrets();
    var light = 'off';
    final net = FakeNet((u, method, headers, body) {
      if (headers['authorization'] != 'Bearer good') throw const NetException('The service answered 401');
      if (method == 'POST') {
        light = u.path.endsWith('turn_on') ? 'on' : 'off';
        expect(jsonDecode(utf8.decode(body!)), {'entity_id': 'light.desk'});
        return '[]';
      }
      return jsonEncode([
        {
          'entity_id': 'light.desk',
          'state': light,
          'attributes': {'friendly_name': 'Desk'},
        },
        {
          'entity_id': 'sensor.t',
          'state': '21',
          'attributes': {'friendly_name': 'Room', 'unit_of_measurement': '°C'},
        },
        {'entity_id': 'automation.x', 'state': 'on', 'attributes': <String, Object?>{}},
      ]);
    });
    final p = await withApps(t, <String>[], [
      netProvider.overrideWith(() => net),
      secretsProvider.overrideWithValue(secrets),
    ]);
    await p.open('/app/settings/home');
    await p.shot('home_control');
    await p.tap('Night shift');
    expect(p.container.read(homeProvider).gadgets.where((g) => g.on ?? false), hasLength(4));
    final home = p.container.read(homeProvider.notifier);
    expect(await home.connect('homeassistant.local', 'bad'), 'The server refused this token');
    expect(p.container.read(homeProvider).demo, isTrue);
    expect(await home.connect('homeassistant.local', 'good'), isNull);
    await p.settle();
    expect(p.container.read(homeProvider).gadgets.map((g) => g.name), ['Desk', 'Room']);
    await p.tap(find.byType(InkSwitch));
    expect(light, 'on');
    await p.shot('home_control_real');
    await home.disconnect();
    expect(secrets.saved, isEmpty);
    expect(p.container.read(homeProvider).demo, isTrue);
  });

  test('a token is never sent over plain http to the internet', () {
    for (final ok in [
      'homeassistant.local',
      '192.168.1.5:8123',
      'http://10.0.0.2',
      '172.20.1.1',
      'https://home.example.com',
      'ha',
    ]) {
      expect(readAddress(ok).uri, isNotNull, reason: ok);
    }
    for (final bad in [
      '',
      'http://example.com',
      'example.com',
      '172.40.1.1',
      '8.8.8.8',
      'ftp://ha.local',
      'http://',
    ]) {
      expect(readAddress(bad).uri, isNull, reason: bad);
    }
    expect('${readAddress('homeassistant.local').uri}', 'http://homeassistant.local:8123');
  });

  test('only listed services can be reached', () {
    final g = NetGate();
    expect(g.allowed(Uri.parse('https://api.open-meteo.com/x')), isTrue);
    expect(g.allowed(Uri.parse('http://api.open-meteo.com/x')), isFalse);
    expect(g.allowed(Uri.parse('https://example.com')), isFalse);
  });
}
