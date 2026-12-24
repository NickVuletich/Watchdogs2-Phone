import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/vehicles.dart';
import '../model/events.dart';
import '../model/modifiers.dart';
import '../model/ride.dart';
import '../model/world.dart';
import 'game.dart';
import 'position.dart';
import 'routes.dart';

/// The ride being driven, or null.
final rideProvider = Provider<Ride?>((ref) => Ride.fromJson(ref.watch(docsProvider('ride'))['now']));

final rideDeskProvider = Provider<RideDesk>(RideDesk.new);

/// The car used for passengers: the vehicle in use, or a loan car when that
/// has only two wheels.
Vehicle? rideVehicle(World w) {
  final v = vehicleById[w.riding];
  return v == null || v.kind == vehicleKinds.first ? null : v;
}

/// The model lent to drivers without a car.
const loanCar = 'serif';

/// Takes, drives and finishes simulated rides.
class RideDesk {
  RideDesk(this._ref);
  final Ref _ref;

  DateTime get _now => _ref.read(clockProvider)();
  Ride? get _ride => _ref.read(rideProvider);
  Future<void> _save(Ride r) => _ref.read(docsProvider('ride').notifier).put('now', r.toJson());

  /// The streets of a stretch, or a straight line while the map loads.
  StreetRoute way(Point from, Point to) =>
      _ref.read(routeProvider((from: from, to: to, drive: true))) ?? StreetRoute([from, to]);

  Future<String?> take(RideJob job) async {
    if (_ride != null) return 'Finish the ride you have first';
    final w = _ref.read(worldProvider);
    if (w.rides.any((r) => r.id == job.id)) return 'This passenger has already been driven';
    final pos = _ref.read(positionProvider.notifier);
    if (_ref.read(positionProvider).travel != null) pos.cancelTravel();
    final here = _ref.read(positionProvider).sim, v = rideVehicle(w);
    final speed = v?.metresPerSecond ?? 20;
    final a = (lat: job.from.lat, lon: job.from.lon), b = (lat: job.to.lat, lon: job.to.lon);
    await _save(
      Ride(
        job: job,
        vehicle: v?.id,
        start: here,
        began: _now,
        pickup: (way(here, a).metres / (speed * 14)).round().clamp(4, 18),
        length: (way(a, b).metres / (speed * 9)).round().clamp(26, 66),
      ),
    );
    return null;
  }

  /// The passenger gets in.
  Future<void> board() async {
    final r = _ride;
    if (r == null || r.aboard || r.toPickup(_now) < 1) return;
    await _save(r.copy(changes: [(_now, Pace.steady)]));
  }

  Future<void> pace(Pace p) async {
    final r = _ride;
    if (r == null || !r.aboard || r.pace == p || r.progress(_now) >= 1) return;
    await _save(r.copy(changes: [...r.changes, (_now, p)]));
  }

  Future<void> answer(int i) async {
    final r = _ride;
    if (r == null || r.answer != null || r.progress(_now) >= 1) return;
    await _save(r.copy(answer: i));
  }

  /// Pays the ride. Null when it is not over yet.
  Future<RideResult?> finish() async {
    final r = _ride;
    if (r == null || r.progress(_now) < 1) return null;
    final game = _ref.read(worldProvider.notifier), m = game.world.mods;
    final result = r.result(_now, bonus: m[Mod.scripBonus]);
    await game.perform(
      Draft(Ev.rideDone, {
        'ride': r.job.id,
        'rider': r.job.rider.id,
        'from': r.job.from.id,
        'to': r.job.to.id,
        'stars': result.stars,
        'reward': Reward(
          signal: 10 + result.stars * 3,
          scrip: result.pay,
          reach: switch (result.stars) {
            5 => 8,
            4 => 4,
            _ => 0,
          },
        ).toJson(),
      }, 'ride:${r.job.id}'),
    );
    await _ref.read(positionProvider.notifier).put((lat: r.job.to.lat, lon: r.job.to.lon));
    await _ref.read(docsProvider('ride').notifier).remove('now');
    return result;
  }

  /// Gives the ride back. The car stays where it is now.
  Future<void> cancel() async {
    final r = _ride;
    if (r == null) return;
    await _ref.read(positionProvider.notifier).put(whereIs(r, _now));
    await _ref.read(docsProvider('ride').notifier).remove('now');
  }

  Point whereIs(Ride r, DateTime now) {
    final a = (lat: r.job.from.lat, lon: r.job.from.lon), b = (lat: r.job.to.lat, lon: r.job.to.lon);
    return r.aboard ? way(a, b).along(r.progress(now)) : way(r.start, a).along(r.toPickup(now));
  }

  /// The part of the way that is still ahead.
  List<Point> ahead(Ride r, DateTime now) {
    final a = (lat: r.job.from.lat, lon: r.job.from.lon), b = (lat: r.job.to.lat, lon: r.job.to.lon);
    return r.aboard ? way(a, b).after(r.progress(now)) : way(r.start, a).after(r.toPickup(now));
  }
}
