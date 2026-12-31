import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../content/places.dart';
import '../content/riders.dart';
import 'world.dart';

typedef Point = ({double lat, double lon});

enum Pace {
  calm('Calm', .75),
  steady('Steady', 1),
  fast('Fast', 1.35);

  const Pace(this.label, this.speed);
  final String label;
  final double speed;
}

/// A passenger waiting for a car. Worked out from the time, so the same
/// offers are there after a restart.
@immutable
class RideJob {
  const RideJob(this.id, this.rider, this.from, this.to, this.fare);
  final String id;
  final Rider rider;
  final Place from, to;
  final int fare;

  /// Two stretches of the way with heavy traffic, as shares of the route.
  List<(double, double)> get busy {
    final h = _mix(id);
    final a = .2 + (h % 13) / 100, b = .6 + (h ~/ 13 % 13) / 100;
    return [(a, a + .14), (b, b + .14)];
  }

  Map<String, Object?> toJson() => {'id': id, 'rider': rider.id, 'from': from.id, 'to': to.id, 'fare': fare};

  static RideJob? fromJson(Map<String, Object?> j) {
    final r = riderById[j['rider']], a = placeById[j['from']], b = placeById[j['to']];
    if (r == null || a == null || b == null) return null;
    return RideJob('${j['id']}', r, a, b, (j['fare'] as num?)?.toInt() ?? 0);
  }
}

int _mix(String s) => s.codeUnits.fold(17, (a, b) => (a * 31 + b) & 0xffffff);

const _offerTime = Duration(minutes: 10);

/// When the next passengers appear.
DateTime nextOffers(DateTime now) =>
    DateTime.fromMillisecondsSinceEpoch((_slot(now) + 1) * _offerTime.inMilliseconds);

int _slot(DateTime now) => now.millisecondsSinceEpoch ~/ _offerTime.inMilliseconds;

/// Up to four passengers. Those already driven are gone.
List<RideJob> rideOffers(World w, DateTime now) {
  final slot = _slot(now), r = math.Random(slot);
  final people = [...riders]..shuffle(r);
  final done = {for (final x in w.rides) x.id};
  final out = <RideJob>[];
  for (var i = 0; i < 4; i++) {
    final from = places[r.nextInt(places.length)];
    final far = [
      for (final p in places)
        if (_km(from, p) > 1.2 && _km(from, p) < 9) p,
    ];
    final to = far[r.nextInt(far.length)];
    final job = RideJob('$slot-$i', people[i], from, to, 35 + (_km(from, to) * 14).round());
    if (!done.contains(job.id)) out.add(job);
  }
  return out;
}

double _km(Place a, Place b) {
  final x = (b.lon - a.lon) * math.cos(a.lat * math.pi / 180), y = b.lat - a.lat;
  return math.sqrt(x * x + y * y) * 111.2;
}

double rideKm(RideJob j) => _km(j.from, j.to);

/// How a finished ride went.
typedef RideResult = ({int stars, int pay, int tip, List<(bool good, String text)> notes});

/// A ride being driven. Everything follows from when the pace changed, so it
/// can be saved and picked up again at any time.
@immutable
class Ride {
  const Ride({
    required this.job,
    required this.vehicle,
    required this.start,
    required this.began,
    required this.pickup,
    required this.length,
    this.changes = const [],
    this.answer,
  });

  final RideJob job;

  /// Null for the loan car.
  final String? vehicle;
  final Point start;
  final DateTime began;

  /// Seconds to the passenger, and for the ride itself at a steady pace.
  final int pickup, length;

  /// When the passenger got in and every change of pace since.
  final List<(DateTime, Pace)> changes;
  final int? answer;

  bool get aboard => changes.isNotEmpty;
  Pace get pace => changes.isEmpty ? Pace.steady : changes.last.$2;

  double toPickup(DateTime now) => (now.difference(began).inMilliseconds / (pickup * 1000)).clamp(0.0, 1.0);

  /// The stretches driven so far, each at one pace.
  List<({double from, double to, double seconds, Pace pace})> _driven(DateTime now) {
    final out = <({double from, double to, double seconds, Pace pace})>[];
    var at = 0.0;
    for (final (i, (t, p)) in changes.indexed) {
      final end = i + 1 < changes.length ? changes[i + 1].$1 : now;
      final s = math.max(0, end.difference(t).inMilliseconds) / 1000;
      final to = math.min(1.0, at + s * p.speed / length);
      out.add((from: at, to: to, seconds: (to - at) * length / p.speed, pace: p));
      at = to;
    }
    return out;
  }

  double progress(DateTime now) => aboard ? _driven(now).last.to : 0;

  /// Busy stretches that were taken too fast.
  int hardStops(DateTime now) => [
    for (final (a, b) in job.busy)
      if (_driven(now).any((d) => d.pace == Pace.fast && math.min(d.to, b) - math.max(d.from, a) > .012)) a,
  ].length;

  bool inTraffic(double at) => job.busy.any((z) => at >= z.$1 && at <= z.$2);

  RideResult result(DateTime now, {double bonus = 0}) {
    final parts = _driven(now), mood = job.rider.mood;
    final time = parts.fold(0.0, (s, d) => s + d.seconds) / length;
    double share(Pace p) => parts.where((d) => d.pace == p).fold(0.0, (s, d) => s + d.to - d.from);
    final stops = hardStops(now), notes = <(bool, String)>[];
    var score = 5.0;
    switch (mood) {
      case Mood.hurry:
        final late = math.max(0.0, time - .88) * 6;
        score -= late;
        notes.add(late < .5 ? (true, 'Arrived on time') : (false, 'Got there later than hoped'));
      case Mood.smooth:
        final rough = share(Pace.fast) * 3 + share(Pace.steady) * .7;
        score -= rough;
        notes.add(rough < .5 ? (true, 'A calm ride') : (false, 'Would have liked it calmer'));
      case Mood.easy:
        final off = share(Pace.fast) * 1.6 + math.max(0.0, time - 1.1) * 4;
        score -= off;
        notes.add(
          off < .5
              ? (true, 'Just the right pace')
              : share(Pace.fast) > .2
              ? (false, 'Found it a little wild')
              : (false, 'Nearly fell asleep'),
        );
    }
    score -= stops * (mood == Mood.smooth ? 1.3 : .9);
    notes.add(switch (stops) {
      0 => (true, 'No hard braking'),
      1 => (false, 'Braked hard once in traffic'),
      _ => (false, 'Braked hard $stops times in traffic'),
    });
    if (answer == job.rider.right) {
      notes.add((true, 'Good company'));
    } else {
      score -= answer == null ? .5 : .8;
      notes.add((false, answer == null ? 'You never answered the question' : 'Your answer fell flat'));
    }
    final stars = score.round().clamp(1, 5);
    final tip =
        (job.fare *
                switch (stars) {
                  5 => .4,
                  4 => .15,
                  _ => 0,
                })
            .round();
    return (stars: stars, pay: ((job.fare + tip) * (1 + bonus)).round(), tip: tip, notes: notes);
  }

  Ride copy({List<(DateTime, Pace)>? changes, int? answer}) => Ride(
    job: job,
    vehicle: vehicle,
    start: start,
    began: began,
    pickup: pickup,
    length: length,
    changes: changes ?? this.changes,
    answer: answer ?? this.answer,
  );

  Map<String, Object?> toJson() => {
    'job': job.toJson(),
    'vehicle': ?vehicle,
    'lat': start.lat,
    'lon': start.lon,
    'began': began.millisecondsSinceEpoch,
    'pickup': pickup,
    'length': length,
    'changes': [
      for (final (t, p) in changes) [t.millisecondsSinceEpoch, p.index],
    ],
    'answer': ?answer,
  };

  /// Null when the notes cannot be read, for example after an update.
  static Ride? fromJson(Map<String, Object?>? j) {
    try {
      final job = RideJob.fromJson((j!['job']! as Map).cast());
      if (job == null) return null;
      DateTime time(Object? ms) => DateTime.fromMillisecondsSinceEpoch((ms! as num).toInt());
      return Ride(
        job: job,
        vehicle: j['vehicle'] as String?,
        start: (lat: (j['lat']! as num).toDouble(), lon: (j['lon']! as num).toDouble()),
        began: time(j['began']),
        pickup: math.max(1, (j['pickup']! as num).toInt()),
        length: math.max(1, (j['length']! as num).toInt()),
        changes: [
          for (final c in (j['changes']! as List).cast<List<Object?>>())
            (time(c[0]), Pace.values[(c[1]! as num).toInt()]),
        ],
        answer: (j['answer'] as num?)?.toInt(),
      );
    } on Object {
      return null;
    }
  }
}
