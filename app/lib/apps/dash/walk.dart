import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/motion.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/routes.dart';
import '../../design/city_map.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'street_view.dart';

/// A round trip with points to reach, from where the user stands.
class Loop {
  Loop(this.points, this.start);
  final List<Spot> points;
  final DateTime start;
  final done = <int>{}, skipped = <int>{};
  final path = <Spot>[];
  double metres = 0;

  int? get next => [
    for (var i = 0; i < points.length; i++)
      if (!done.contains(i) && !skipped.contains(i)) i,
  ].firstOrNull;

  int score(DateTime now) => done.length * 100 + (next == null && skipped.isEmpty ? 200 : 0);

  /// [count] points on a circle of [length] metres that runs through [from].
  /// Points move to the nearest corner where the bundled map knows one.
  static List<Spot> plan(Spot from, double length, int count, math.Random r, Streets? streets) {
    final radius = length / 2 / math.pi, dir = r.nextDouble() * 2 * math.pi;
    final k = math.cos(from.lat * math.pi / 180) * 111320,
        mid = (x: math.sin(dir) * radius, y: math.cos(dir) * radius);
    final way = r.nextBool() ? 1 : -1;
    return [
      for (var i = 1; i < count; i++)
        () {
          final a = dir + math.pi + way * i / count * 2 * math.pi,
              far = radius * (.88 + r.nextDouble() * .24);
          final p = (
            lat: from.lat + (mid.y + math.cos(a) * far) / 110540,
            lon: from.lon + (mid.x + math.sin(a) * far) / k,
          );
          return streets?.cornerNear(p) ?? p;
        }(),
      // Home again.
      from,
    ];
  }
}

final loopProvider = NotifierProvider<LoopRun, Loop?>(LoopRun.new);

/// Follows the position while a loop is open. Leaving the page keeps it.
class LoopRun extends Notifier<Loop?> {
  @override
  Loop? build() {
    ref.listen(positionProvider.select((p) => p.fix), (_, f) {
      if (f != null) _move(f);
    });
    return null;
  }

  void start(double length, int count) {
    final f = ref.read(positionProvider).fix;
    if (f == null) return;
    final now = ref.read(clockProvider)(), here = (lat: f.lat, lon: f.lon);
    final r = math.Random(now.millisecondsSinceEpoch);
    state = Loop(Loop.plan(here, length, count, r, ref.read(streetsProvider).value), now)..path.add(here);
  }

  void _move(Fix f) {
    final l = state;
    // A wild guess of the phone is not a step.
    if (l == null || f.accuracy > 45) return;
    final here = (lat: f.lat, lon: f.lon), last = l.path.last;
    final d = metresBetween(last.lat, last.lon, here.lat, here.lon);
    if (d < 4) return;
    l.metres += d;
    l.path.add(here);
    final n = l.next;
    if (n != null) {
      final p = l.points[n];
      if (metresBetween(here.lat, here.lon, p.lat, p.lon) < math.max(22, math.min(40, f.accuracy + 8))) {
        l.done.add(n);
      }
    }
    ref.notifyListeners();
  }

  void skip() {
    final l = state, n = l?.next;
    if (l == null || n == null) return;
    l.skipped.add(n);
    ref.notifyListeners();
  }

  Future<void> finish() async {
    final l = state;
    state = null;
    if (l == null || l.done.isEmpty) return;
    final now = ref.read(clockProvider)(), game = ref.read(worldProvider.notifier), score = l.score(now);
    await game.perform(
      Draft(Ev.runDone, {
        'course': 'walk',
        'score': score,
        'chips': l.done.length,
        'metres': l.metres.round(),
        'seconds': now.difference(l.start).inSeconds,
        'real': true,
        'reward': game.scorePay(score, per: 8, most: 150).toJson(),
      }),
    );
  }
}

class WalkPage extends ConsumerStatefulWidget {
  const WalkPage({super.key});
  @override
  ConsumerState<WalkPage> createState() => _WalkPageState();
}

class _WalkPageState extends ConsumerState<WalkPage> {
  int _size = 0;
  static const _sizes = [('Short', 1000.0, 5), ('Middle', 2500.0, 8), ('Long', 5000.0, 12)];

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), pos = ref.watch(positionProvider), loop = ref.watch(loopProvider);
    ref.listen(loopProvider.select((x) => x?.done.length ?? 0), (a, b) {
      if (b > (a ?? 0)) ref.well();
    });
    if (loop != null) return _Under(loop);
    final fix = pos.fix;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Text(
          'A round trip on your own feet. Points lie on a loop that starts and ends where you stand.',
          style: l.body(16),
        ),
        const SizedBox(height: 18),
        for (final (i, (name, length, count)) in _sizes.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              container: true,
              button: true,
              selected: i == _size,
              child: GestureDetector(
                onTap: () {
                  ref.tick();
                  setState(() => _size = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
                  decoration: BoxDecoration(
                    color: i == _size ? l.accent : l.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(name, style: l.title(24, i == _size ? const Color(0xFF17191D) : null)),
                      ),
                      Text(
                        'about ${distanceText(length)}, $count points',
                        style: l.strong(14.5, i == _size ? const Color(0xFF17191D) : l.mute),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        if (fix == null) ...[
          Text(
            pos.problem ??
                'This needs your real position. It stays on this phone and is forgotten after the run.',
            style: l.body(15, l.mute),
          ),
          const SizedBox(height: 14),
          InkButton(
            'Find my position',
            icon: Icons.my_location_sharp,
            wide: true,
            onTap: () => unawaited(ref.read(positionProvider.notifier).startReal()),
          ),
        ] else ...[
          InkButton(
            'Start here',
            icon: Icons.directions_run_sharp,
            wide: true,
            onTap: () => ref.read(loopProvider.notifier).start(_sizes[_size].$2, _sizes[_size].$3),
          ),
          const SizedBox(height: 10),
          Text('Position good to ${fix.accuracy.round()} metres.', style: l.small(14)),
        ],
        const SizedBox(height: 22),
        Panel(
          child: Text(
            'Look at the street, not at the phone. The app does not know fences, water or private ground. Skip a point you cannot reach safely.',
            style: l.body(15),
          ),
        ),
      ],
    );
  }
}

class _Under extends ConsumerStatefulWidget {
  const _Under(this.loop);
  final Loop loop;
  @override
  ConsumerState<_Under> createState() => _UnderState();
}

class _UnderState extends ConsumerState<_Under> {
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), loop = widget.loop, now = ref.watch(tickProvider);
    final fix = ref.watch(positionProvider).fix, n = loop.next, steps = ref.watch(stepsProvider).value;
    final here = fix == null ? loop.path.last : (lat: fix.lat, lon: fix.lon);
    final to = n == null ? null : loop.points[n];
    final away = to == null ? 0.0 : metresBetween(here.lat, here.lon, to.lat, to.lon);
    final run = ref.read(loopProvider.notifier);
    Widget sum(String value, String name) => Expanded(
      child: Column(
        children: [
          FittedBox(child: Text(value, style: l.title(28))),
          Text(name, style: l.small(13)),
        ],
      ),
    );
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: CityMap(
              centre: here,
              zoom: 15,
              fit: [here, ...loop.points],
              padding: const EdgeInsets.all(28),
              lines: [
                if (loop.path.length > 1) MapLine(loop.path, roadRed, width: 6),
                if (to != null) MapLine([here, to], l.accent, width: 4, dots: true),
              ],
              marks: [
                for (final (i, p) in loop.points.indexed)
                  MapMark(
                    p,
                    (_) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: loop.done.contains(i)
                            ? const Color(0xFF17191D)
                            : loop.skipped.contains(i)
                            ? const Color(0xFF8A8F9A)
                            : l.accent,
                        border: Border.all(color: const Color(0xFFFFFFFF), width: i == n ? 4 : 2),
                      ),
                      child: loop.done.contains(i)
                          ? const Icon(Icons.check_sharp, size: 18, color: Color(0xFFFFFFFF))
                          : Text(
                              i == loop.points.length - 1 ? 'H' : '${i + 1}',
                              textScaler: TextScaler.noScaling,
                              style: l.title(15, const Color(0xFF17191D)),
                            ),
                    ),
                    size: Size.square(i == n ? 40 : 30),
                    label: i == loop.points.length - 1 ? 'Home point' : 'Point ${i + 1}',
                    rank: i == n ? 2 : 1,
                  ),
                MapMark(
                  here,
                  (_) => const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: roadRed,
                      border: Border.fromBorderSide(BorderSide(color: Color(0xFFFFFFFF), width: 4)),
                    ),
                  ),
                  size: const Size(26, 26),
                  label: 'You',
                  rank: 3,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            children: [
              Text(
                n == null
                    ? 'All the way round'
                    : n == loop.points.length - 1
                    ? 'Home, ${distanceText(away)}'
                    : 'Point ${n + 1}, ${distanceText(away)}',
                style: l.title(32),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  sum(mmss(now.difference(loop.start)), 'time'),
                  sum(distanceText(loop.metres), 'so far'),
                  if (steps != null) sum(grouped(steps.steps), 'steps'),
                  sum('${loop.done.length} of ${loop.points.length}', 'points'),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (n != null) ...[
                    Expanded(child: InkButton('Skip this one', quiet: true, wide: true, onTap: run.skip)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: InkButton(
                      n == null ? 'Finish' : 'Stop',
                      wide: true,
                      onTap: () async {
                        if (n != null &&
                            !await confirm(
                              context,
                              'Stop the run?',
                              loop.done.isEmpty
                                  ? 'You have not reached a point yet, so it is not kept.'
                                  : 'It is kept with the points you have reached.',
                              'Stop',
                            )) {
                          return;
                        }
                        final kept = loop.done.isNotEmpty;
                        await run.finish();
                        if (context.mounted && kept) context.go('/app/dash/log');
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
