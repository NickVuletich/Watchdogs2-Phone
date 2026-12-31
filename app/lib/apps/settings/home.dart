import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/game.dart';
import '../../core/services/net.dart';
import '../../core/services/secrets.dart';

@immutable
class Gadget {
  const Gadget(this.id, this.name, this.on, {this.room, this.reading, this.reachable = true});
  final String id, name;

  /// Null for things that only report a value.
  final bool? on;
  final int? room;
  final String? reading;
  final bool reachable;

  String get kind => id.split('.').first;
  Gadget flip(bool v) => Gadget(id, name, v, room: room, reading: reading, reachable: reachable);
}

/// Rooms of the demo flat, as parts of its plan.
const rooms = ['Workshop', 'Kitchen', 'Bedroom', 'Hall'];

const demoGadgets = [
  Gadget('light.press', 'Press lamp', true, room: 0),
  Gadget('light.bench', 'Bench strip', false, room: 0),
  Gadget('switch.fan', 'Ink fan', false, room: 0),
  Gadget('light.kitchen', 'Kitchen light', true, room: 1),
  Gadget('switch.kettle', 'Kettle', false, room: 1),
  Gadget('light.bed', 'Bedside lamp', false, room: 2),
  Gadget('light.hall', 'Hall light', false, room: 3),
  Gadget('sensor.damp', 'Humidity', null, reading: '61 %'),
  Gadget('sensor.warm', 'Temperature', null, reading: '18.5 °C'),
];

class DemoScene {
  const DemoScene(this.id, this.name, this.on);
  final String id, name;
  final Set<String> on;
}

const demoScenes = [
  DemoScene('night', 'Night shift', {'light.press', 'light.bench', 'switch.fan', 'switch.kettle'}),
  DemoScene('away', 'Nobody home', {'light.hall'}),
  DemoScene('dark', 'Lights out', {}),
];

/// Checks an address the user typed. The access token travels with every
/// request, so plain http is only accepted inside the home network.
({Uri? uri, String? problem}) readAddress(String text) {
  var t = text.trim();
  if (t.isEmpty) return (uri: null, problem: 'Type the address of your server');
  if (!t.contains('://')) t = 'http://$t';
  final u = Uri.tryParse(t);
  if (u == null || u.host.isEmpty || !{'http', 'https'}.contains(u.scheme)) {
    return (uri: null, problem: 'That does not look like an address');
  }
  if (u.scheme == 'http' && !isHomeHost(u.host)) {
    return (uri: null, problem: 'Outside your home network this needs https');
  }
  return (
    uri: Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : (u.scheme == 'http' ? 8123 : 443)),
    problem: null,
  );
}

bool isHomeHost(String host) {
  if (host == 'localhost' || host.endsWith('.local') || host.endsWith('.home.arpa')) return true;
  final a = InternetAddress.tryParse(host);
  if (a == null) return !host.contains('.');
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv6) return a.isLoopback || a.isLinkLocal || (b[0] & 0xfe) == 0xfc;
  return b[0] == 10 ||
      b[0] == 127 ||
      (b[0] == 192 && b[1] == 168) ||
      (b[0] == 172 && b[1] >= 16 && b[1] < 32) ||
      (b[0] == 169 && b[1] == 254);
}

@immutable
class HomeState {
  const HomeState({this.server, this.gadgets = demoGadgets, this.busy = false, this.problem});

  /// Null means the demo flat.
  final Uri? server;
  final List<Gadget> gadgets;
  final bool busy;
  final String? problem;
  bool get demo => server == null;
}

final homeProvider = NotifierProvider<Home, HomeState>(Home.new);

/// Your own Home Assistant server, or the demo flat when there is none.
class Home extends Notifier<HomeState> {
  static const _kinds = {'light', 'switch', 'input_boolean', 'fan', 'scene', 'sensor'};

  @override
  HomeState build() {
    final saved = ref.watch(docsProvider('relay'));
    final u = Uri.tryParse(saved['server']?['url'] as String? ?? '');
    if (u != null && u.host.isNotEmpty) {
      ref.read(netProvider.notifier).allowOwn(u.host);
      return HomeState(server: u, gadgets: const []);
    }
    final on = (saved['demo']?['on'] as List?)?.cast<String>().toSet();
    return HomeState(
      gadgets: [for (final g in demoGadgets) g.on == null || on == null ? g : g.flip(on.contains(g.id))],
    );
  }

  Future<String> _ask(Uri base, String path, {Object? body, String? token}) async {
    final key = token ?? await ref.read(secretsProvider).read('hass');
    if (key == null) throw const NetException('The access token is missing. Connect again');
    return ref
        .read(netProvider.notifier)
        .send(
          base.replace(path: path),
          why: 'Home control',
          method: body == null ? 'GET' : 'POST',
          headers: {'authorization': 'Bearer $key', 'content-type': 'application/json'},
          body: body == null ? null : utf8.encode(jsonEncode(body)),
        );
  }

  static List<Gadget> readStates(String text) {
    final out = <Gadget>[];
    for (final e in (jsonDecode(text) as List).cast<Map<String, Object?>>()) {
      final id = e['entity_id'] as String? ?? '', kind = id.split('.').first;
      if (!_kinds.contains(kind)) continue;
      final a = (e['attributes'] as Map?)?.cast<String, Object?>() ?? const {}, s = '${e['state']}';
      final unit = a['unit_of_measurement'];
      // Of the many sensors, only those with a unit mean something here.
      if (kind == 'sensor' && unit == null) continue;
      out.add(
        Gadget(
          id,
          a['friendly_name'] as String? ?? id,
          kind == 'sensor' ? null : s == 'on',
          reading: kind == 'sensor' ? '$s $unit' : null,
          reachable: s != 'unavailable',
        ),
      );
    }
    return out..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Tries the server first and saves it only when it answers.
  Future<String?> connect(String address, String token) async {
    final (:uri, :problem) = readAddress(address);
    if (uri == null) return problem;
    if (token.trim().isEmpty) return 'Paste a long-lived access token';
    ref.read(netProvider.notifier).allowOwn(uri.host);
    try {
      readStates(await _ask(uri, '/api/states', token: token.trim()));
    } on NetException catch (e) {
      return e.message.contains('401') ? 'The server refused this token' : e.message;
    } on Object {
      return 'This is not a Home Assistant server';
    }
    if (!await ref.read(secretsProvider).write('hass', token.trim())) return 'The keychain refused the token';
    await ref.read(docsProvider('relay').notifier).put('server', {'url': '$uri'});
    await refresh();
    return null;
  }

  Future<void> disconnect() async {
    await ref.read(secretsProvider).write('hass', null);
    await ref.read(docsProvider('relay').notifier).remove('server');
  }

  Future<void> refresh() async {
    final s = state.server;
    if (s == null || state.busy) return;
    state = HomeState(server: s, gadgets: state.gadgets, busy: true);
    try {
      final all = readStates(await _ask(s, '/api/states'));
      if (ref.mounted) state = HomeState(server: s, gadgets: all);
    } on Object catch (e) {
      if (ref.mounted) {
        state = HomeState(
          server: s,
          gadgets: state.gadgets,
          problem: e is NetException ? e.message : 'The answer could not be read',
        );
      }
    }
  }

  Future<String?> flip(Gadget g) async {
    final on = !(g.on ?? false), s = state.server;
    if (s == null) {
      await _saveDemo({
        for (final x in state.gadgets)
          if ((x.id == g.id ? on : x.on) ?? false) x.id,
      });
      return null;
    }
    try {
      final scene = g.kind == 'scene';
      await _ask(
        s,
        '/api/services/${scene ? 'scene' : 'homeassistant'}/${scene || on ? 'turn_on' : 'turn_off'}',
        body: {'entity_id': g.id},
      );
      if (!ref.mounted) return null;
      if (!scene) {
        state = HomeState(server: s, gadgets: [for (final x in state.gadgets) x.id == g.id ? x.flip(on) : x]);
      }
      return null;
    } on NetException catch (e) {
      return e.message;
    }
  }

  Future<void> demoScene(DemoScene s) => _saveDemo(s.on);

  Future<void> _saveDemo(Set<String> on) =>
      ref.read(docsProvider('relay').notifier).put('demo', {'on': on.toList()});
}
