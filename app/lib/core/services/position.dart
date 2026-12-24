import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' as geo;

import '../content/places.dart';
import '../content/vehicles.dart';
import 'actions.dart';
import 'game.dart';
import 'prefs.dart';

typedef Fix = ({double lat, double lon, double accuracy});

/// A simulated trip. Straight line, compressed time.
@immutable
class Travel {
  const Travel(this.from, this.to, this.place, this.start, this.end);
  final ({double lat, double lon}) from, to;
  final String? place;
  final DateTime start, end;

  double at(DateTime now) =>
      (now.difference(start).inMilliseconds / math.max(1, end.difference(start).inMilliseconds)).clamp(
        0.0,
        1.0,
      );
}

@immutable
class Position {
  const Position({required this.sim, this.fix, this.travel, this.problem});

  /// Where you are in the story. Starts at the Press Room.
  final ({double lat, double lon}) sim;

  /// Real position, when allowed and known.
  final Fix? fix;
  final Travel? travel;

  /// Why there is no real position, in words.
  final String? problem;

  ({double lat, double lon}) simAt(DateTime now) {
    final t = travel;
    if (t == null) return sim;
    final p = t.at(now);
    return (lat: t.from.lat + (t.to.lat - t.from.lat) * p, lon: t.from.lon + (t.to.lon - t.from.lon) * p);
  }

  Position copy({
    ({double lat, double lon})? sim,
    Fix? fix,
    Travel? travel,
    String? problem,
    bool stop = false,
  }) => Position(
    sim: sim ?? this.sim,
    fix: fix ?? this.fix,
    travel: stop ? null : travel ?? this.travel,
    problem: problem,
  );
}

final positionProvider = NotifierProvider<PositionService, Position>(PositionService.new);

class PositionService extends Notifier<Position> {
  StreamSubscription<geo.Position>? _sub;
  Timer? _timer;

  @override
  Position build() {
    ref.onDispose(() {
      _sub?.cancel();
      _timer?.cancel();
    });
    final saved = ref.read(docsProvider('me'))['sim'];
    final start = placeById['sim_press']!;
    return Position(
      sim: (
        lat: (saved?['lat'] as num?)?.toDouble() ?? start.lat,
        lon: (saved?['lon'] as num?)?.toDouble() ?? start.lon,
      ),
    );
  }

  bool get real => ref.read(prefsProvider).realPosition;

  /// The position in use: real or simulated.
  ({double lat, double lon})? get here {
    if (!real) return state.simAt(ref.read(clockProvider)());
    final f = state.fix;
    return f == null ? null : (lat: f.lat, lon: f.lon);
  }

  /// Asks for permission if needed and starts listening. Never throws.
  Future<bool> startReal() async {
    if (_sub != null) return true;
    try {
      if (!await geo.Geolocator.isLocationServiceEnabled()) {
        state = state.copy(problem: 'Location is switched off on this device');
        return false;
      }
      var p = await geo.Geolocator.checkPermission();
      if (p == geo.LocationPermission.denied) p = await geo.Geolocator.requestPermission();
      if (p == geo.LocationPermission.denied || p == geo.LocationPermission.deniedForever) {
        state = state.copy(problem: 'Location is not allowed. You can change that in the system settings');
        return false;
      }
      _sub =
          geo.Geolocator.getPositionStream(
            locationSettings: const geo.LocationSettings(
              accuracy: geo.LocationAccuracy.best,
              distanceFilter: 5,
            ),
          ).listen(
            (e) => state = state.copy(fix: (lat: e.latitude, lon: e.longitude, accuracy: e.accuracy)),
            onError: (Object _) => state = state.copy(problem: 'No position yet'),
          );
      return true;
    } on Object {
      state = state.copy(problem: 'This device cannot give a position');
      return false;
    }
  }

  Future<void> stopReal() async {
    await _sub?.cancel();
    _sub = null;
  }

  /// Seconds a simulated trip takes with the vehicle in use.
  int secondsTo(double lat, double lon) {
    final h = state.simAt(ref.read(clockProvider)());
    final v = vehicleById[ref.read(worldProvider).riding];
    final metres = metresBetween(h.lat, h.lon, lat, lon);
    return (metres / ((v?.metresPerSecond ?? 5) * 14)).clamp(3, 60).round();
  }

  void travelTo(double lat, double lon, {String? place}) {
    final now = ref.read(clockProvider)(), from = state.simAt(now);
    final seconds = secondsTo(lat, lon);
    _timer?.cancel();
    state = state.copy(
      sim: from,
      travel: Travel(from, (lat: lat, lon: lon), place, now, now.add(Duration(seconds: seconds))),
    );
    _timer = Timer(Duration(seconds: seconds), arrive);
  }

  void cancelTravel() {
    _timer?.cancel();
    state = state.copy(sim: state.simAt(ref.read(clockProvider)()), stop: true);
  }

  /// Ends the trip and checks in at the destination.
  Future<void> arrive() async {
    final t = state.travel;
    if (t == null) return;
    state = state.copy(sim: t.to, stop: true);
    await ref.read(docsProvider('me').notifier).put('sim', {'lat': t.to.lat, 'lon': t.to.lon});
    final p = placeById[t.place];
    if (p != null) await ref.read(worldProvider.notifier).visit(p, sim: true);
  }
}
