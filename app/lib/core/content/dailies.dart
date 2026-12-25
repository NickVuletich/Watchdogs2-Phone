import 'dart:math' as math;

import '../model/events.dart';

/// Something to do today, or this week. It counts by itself from what the
/// other apps report, then waits to be collected.
class Daily {
  const Daily(
    this.id,
    this.name,
    this.about,
    this.app,
    this.on, {
    this.goal = 1,
    this.where = const {},
    this.sum,
    this.best = false,
    this.unit = '',
    this.route,
    required this.scrip,
    required this.signal,
  });
  final String id, name, about, app, unit;
  final Ev on;
  final int goal, scrip, signal;
  final Map<String, Object?> where;

  /// Adds up this number of the events instead of counting them.
  final String? sum;

  /// Takes the highest [sum] instead of the total.
  final bool best;
  final String? route;

  String get link => route ?? '/app/$app';

  int progress(Iterable<GameEvent> events) {
    var n = 0;
    for (final e in events) {
      if (e.type != on || !where.entries.every((w) => e.data[w.key] == w.value)) continue;
      final v = sum == null ? 1 : e.integer(sum!);
      n = best ? math.max(n, v) : n + v;
    }
    return math.min(n, goal);
  }

  Reward get reward => Reward(signal: signal, scrip: scrip);
}

/// Only apps that every phone has, so the three of a day never depend on what
/// is installed.
const _daily = <Daily>[
  Daily('d_photo', 'Fresh Ink', 'Take three photos', 'cam', Ev.photoTaken, goal: 3, scrip: 40, signal: 20),
  Daily(
    'd_neon',
    'After Dark',
    'Take a photo with the Neon filter',
    'cam',
    Ev.photoTaken, //
    where: {'filter': 'neon'},
    route: '/app/cam?lens=neon',
    scrip: 35,
    signal: 20,
  ),
  Daily(
    'd_dots',
    'Dot Gain',
    'Take a photo with the Halftone filter',
    'cam',
    Ev.photoTaken, //
    where: {'filter': 'halftone'},
    route: '/app/cam?lens=halftone',
    scrip: 35,
    signal: 20,
  ),
  Daily(
    'd_visit',
    'Get Out',
    'Check in at two places',
    'atlas',
    Ev.placeVisited,
    goal: 2,
    scrip: 50,
    signal: 25,
  ),
  Daily('d_ride', 'Lights On', 'Drive two passengers', 'driver', Ev.rideDone, goal: 2, scrip: 60, signal: 25),
  Daily(
    'd_star',
    'Smooth Operator',
    'Get five stars on a ride',
    'driver',
    Ev.rideDone, //
    where: {'stars': 5},
    scrip: 60,
    signal: 30,
  ),
  Daily(
    'd_circuit',
    'Warm Solder',
    'Close two circuits',
    'ops',
    Ev.breakerSolved, //
    goal: 2,
    route: '/app/ops/circuits',
    scrip: 50,
    signal: 25,
  ),
  Daily(
    'd_post',
    'Say Something',
    'Post on the city feed',
    'scout',
    Ev.posted,
    route: '/app/scout/feed',
    scrip: 30,
    signal: 20,
  ),
  Daily(
    'd_like',
    'Good Neighbour',
    'Like three posts',
    'scout',
    Ev.liked, //
    where: {'on': true},
    goal: 3,
    route: '/app/scout/feed',
    scrip: 25,
    signal: 15,
  ),
  Daily(
    'd_trace',
    'Look Around',
    'Use three actions on targets',
    'ops',
    Ev.traceAction, //
    goal: 3,
    route: '/app/ops/targets',
    scrip: 45,
    signal: 25,
  ),
  Daily('d_film', 'Rough Cut', 'Finish a film in Director', 'film', Ev.filmMade, scrip: 60, signal: 30),
];

/// Bigger ones. Some need an app from App Shop.
const _weekly = <Daily>[
  Daily(
    'w_run',
    'Long Way Round',
    'Run five kilometres in Street Run',
    'dash',
    Ev.runDone,
    goal: 5000,
    sum: 'metres',
    unit: 'm',
    scrip: 220,
    signal: 90,
  ),
  Daily(
    'w_score',
    'Full Pockets',
    'Score 1,200 in one Street Run',
    'dash',
    Ev.runDone,
    goal: 1200,
    sum: 'score',
    best: true,
    scrip: 200,
    signal: 90,
  ),
  Daily(
    'w_hunt',
    'Clear the Air',
    'Catch sixty phantoms',
    'ghosts',
    Ev.huntDone,
    goal: 60,
    sum: 'hits',
    scrip: 200,
    signal: 90,
  ),
  Daily(
    'w_wave',
    'Wave Five',
    'Reach wave five in Phantoms',
    'ghosts',
    Ev.huntDone,
    goal: 5,
    sum: 'wave',
    best: true,
    scrip: 180,
    signal: 80,
  ),
  Daily(
    'w_duel',
    'House Rules',
    'Win three duels in Rivals',
    'rivals',
    Ev.duelDone,
    where: {'won': true},
    goal: 3,
    scrip: 200,
    signal: 90,
  ),
  Daily(
    'w_rides',
    'Night Shift',
    'Drive eight passengers',
    'driver',
    Ev.rideDone,
    goal: 8,
    scrip: 240,
    signal: 100,
  ),
  Daily(
    'w_photos',
    'Contact Sheet',
    'Take fifteen photos',
    'cam',
    Ev.photoTaken,
    goal: 15,
    scrip: 180,
    signal: 80,
  ),
  Daily(
    'w_places',
    'City Rounds',
    'Check in at six places',
    'atlas',
    Ev.placeVisited,
    goal: 6,
    scrip: 220,
    signal: 90,
  ),
  Daily(
    'w_circuits',
    'Test Bench',
    'Close eight circuits',
    'ops',
    Ev.breakerSolved,
    goal: 8,
    route: '/app/ops/circuits',
    scrip: 200,
    signal: 90,
  ),
];

final dailyById = {
  for (final d in [..._daily, ..._weekly]) d.id: d,
};

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime weekOf(DateTime t) => DateTime(t.year, t.month, t.day - t.weekday + 1);

/// "2026-06-01". Weeks are named by their Monday, with a w in front.
String dayKey(DateTime t) => '${t.year}-${'${t.month}'.padLeft(2, '0')}-${'${t.day}'.padLeft(2, '0')}';
String weekKey(DateTime t) => 'w${dayKey(weekOf(t))}';

/// Days since 1970, the same everywhere on the date.
int _number(DateTime t) => DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;

/// The three of [day]. No two for the same app.
List<Daily> dailiesOf(DateTime day) => _pick(_daily, _number(day) * 31 + 7);
List<Daily> weekliesOf(DateTime day) => _pick(_weekly, _number(weekOf(day)) * 17 + 3);

List<Daily> _pick(List<Daily> from, int seed) {
  final pool = [...from]..shuffle(math.Random(seed)), out = <Daily>[];
  for (final d in pool) {
    if (out.length < 3 && out.every((o) => o.app != d.app)) out.add(d);
  }
  return out;
}
