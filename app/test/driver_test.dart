import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/core/content/places.dart';
import 'package:halftone/core/content/riders.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/model/ride.dart';
import 'package:halftone/core/model/world.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/position.dart';
import 'package:halftone/core/services/rides.dart';
import 'package:halftone/core/services/routes.dart';

import 'phone.dart';

final _t0 = DateTime(2026, 6, 1, 21);

/// Drives a whole ride. [pick] chooses the pace at each moment.
RideResult _drive(Mood mood, Pace Function(Ride r, double at) pick, {bool answer = true}) {
  final who = riders.firstWhere((r) => r.mood == mood);
  var r = Ride(
    job: RideJob('test-1', who, places[0], places[1], 100),
    vehicle: null,
    start: (lat: 37.76, lon: -122.42),
    began: _t0,
    pickup: 5,
    length: 40,
    changes: [(_t0, Pace.steady)],
    answer: answer ? who.right : null,
  );
  var now = _t0;
  while (r.progress(now) < 1) {
    final want = pick(r, r.progress(now));
    if (want != r.pace) r = r.copy(changes: [...r.changes, (now, want)]);
    now = now.add(const Duration(milliseconds: 200));
  }
  // Waiting at the end changes nothing.
  expect(r.result(now).stars, r.result(now.add(const Duration(hours: 3))).stars);
  return r.result(now);
}

Pace _careful(Ride r, double at) => r.inTraffic(at + .03) || r.inTraffic(at) ? Pace.steady : Pace.fast;

void main() {
  test('driving the way a passenger likes it earns five stars, the opposite does not', () {
    expect(_drive(Mood.smooth, (_, _) => Pace.calm).stars, 5);
    expect(_drive(Mood.easy, (_, _) => Pace.steady).stars, 5);
    expect(_drive(Mood.hurry, _careful).stars, 5);

    expect(_drive(Mood.smooth, (_, _) => Pace.fast).stars, 1);
    expect(_drive(Mood.easy, (_, _) => Pace.fast).stars, lessThan(4));
    expect(_drive(Mood.hurry, (_, _) => Pace.calm).stars, lessThan(4));
    expect(_drive(Mood.hurry, (_, _) => Pace.fast).stars, lessThan(4), reason: 'two hard stops');
    final silent = _drive(Mood.easy, (_, _) => Pace.steady, answer: false);
    expect(silent.notes.where((n) => !n.$1), hasLength(1));
    expect(_drive(Mood.easy, (_, _) => Pace.steady).pay, 140);
  });

  test('offers stay the same for a while, are possible, and run out', () {
    final w = World();
    final a = rideOffers(w, _t0), b = rideOffers(w, _t0.add(const Duration(minutes: 9)));
    expect([for (final j in a) j.id], [for (final j in b) j.id]);
    expect(a, hasLength(4));
    for (var i = 0; i < 300; i++) {
      for (final j in rideOffers(w, _t0.add(Duration(minutes: 10 * i)))) {
        expect(j.from.id, isNot(j.to.id));
        expect(j.fare, inInclusiveRange(50, 170));
        expect(j.busy.last.$2, lessThan(1));
        expect(RideJob.fromJson(j.toJson())!.id, j.id);
      }
    }
    w.apply(GameEvent(Ev.rideDone, {'ride': a.first.id, 'stars': 4}, id: 'x', at: _t0));
    expect(rideOffers(w, _t0), hasLength(3));
    expect(Ride.fromJson(null), isNull);
    expect(Ride.fromJson({'job': 3}), isNull);
  });

  testWidgets('take a passenger, drive, survive a restart, get paid once', (t) async {
    var p = await Phone.start(t);
    await t.runAsync(() => p.container.read(streetsProvider.future));
    await p.open('/app/driver');
    await p.shot('driver');
    final job = rideOffers(p.world, p.game.now).first;
    await p.tap('Take ${job.rider.name.split(' ').first}');
    expect(p.container.read(rideProvider), isNotNull);
    await p.shot('driver_pickup');
    expect(find.text('Start the ride'), findsNothing);
    await p.wait(const Duration(seconds: 19));
    await p.shot('driver_hello');
    await p.tap('Start the ride');
    await p.wait(const Duration(seconds: 3));

    // Closed in the middle of the ride, opened again.
    final store = p.container.read(storeProvider);
    late Boot boot;
    await t.runAsync(() async => boot = await Boot.load(store));
    p = await Phone.start(t, events: boot.events, docs: boot.docs, at: p.game.now);
    await t.runAsync(() => p.container.read(streetsProvider.future));
    await p.open('/app/atlas');
    await p.shot('atlas_ride');
    await p.open('/app/driver');
    expect(find.text('Steady'), findsOneWidget);
    await p.tap(job.rider.mood == Mood.smooth ? 'Calm' : 'Steady');
    final length = p.container.read(rideProvider)!.length;
    await p.wait(Duration(seconds: length ~/ 2));
    await p.shot('driver_ride');
    await p.tap(job.rider.answers[job.rider.right]);
    await p.wait(const Duration(minutes: 2));
    final before = p.world.scrip;
    await p.tap('Let ${job.rider.name.split(' ').first} out');
    expect(p.world.rides.single.stars, greaterThanOrEqualTo(4));
    expect(p.world.scrip - before, greaterThanOrEqualTo(job.fare));
    expect(p.container.read(rideProvider), isNull);
    expect(p.container.read(positionProvider).sim, (lat: job.to.lat, lon: job.to.lon));
    expect(find.text('What they noticed'), findsOneWidget);
    await p.shot('driver_receipt');
    await p.tap('Next passenger');
    expect(await p.container.read(rideDeskProvider).take(job), contains('already'));
    await p.tap('History 1');
    await p.shot('driver_history');
    expect(find.text(job.rider.name), findsOneWidget);
  });
}
