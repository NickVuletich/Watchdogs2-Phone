import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../core/services/routes.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'course.dart';
import 'play.dart';
import 'street_view.dart';
import 'walk.dart';

/// Collection runs on real streets, simulated or on foot.
class DashApp extends ConsumerWidget {
  const DashApp({super.key, this.page});
  final String? page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = courses.where((c) => c.id == page).firstOrNull;
    if (course != null) return PlayPage(course);
    final tab = switch (page) {
      'walk' => 1,
      'log' => 2,
      _ => 0,
    };
    return AppPage(
      title: 'Street Run',
      sim: tab == 0,
      tabs: const ['City', 'On foot', 'My runs'],
      tab: tab,
      onTab: (i) => context.go(const ['/app/dash', '/app/dash/walk', '/app/dash/log'][i]),
      child: switch (tab) {
        1 => const WalkPage(),
        2 => const _Log(),
        _ => const _Courses(),
      },
    );
  }
}

/// The streets round the start of a course, worked out once.
final townProvider = Provider.family<Town?, String>((ref, id) {
  final s = ref.watch(streetsProvider).value, c = courses.firstWhere((c) => c.id == id);
  return s == null ? null : Town(s, (lat: c.lat, lon: c.lon));
});

class _Courses extends ConsumerWidget {
  const _Courses();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Seventy-five seconds on the real streets of the city. Swipe to choose the next corner.',
            style: l.body(16),
          ),
        ),
        const SizedBox(height: 16),
        for (final c in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Sign(c, w.best(w.runs, 'score', course: c.id)),
          ),
      ],
    );
  }
}

/// A road sign with the streets of the course on it.
class _Sign extends ConsumerWidget {
  const _Sign(this.c, this.best);
  final Course c;
  final int best;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), town = ref.watch(townProvider(c.id));
    const ink = Color(0xFF17191D);
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        onTap: () {
          ref.tick();
          context.push('/app/dash/${c.id}');
        },
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: l.accent, borderRadius: BorderRadius.circular(16)),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: l.accent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ink, width: 3),
            ),
            child: Row(
              children: [
                Container(
                  width: 116,
                  height: 116,
                  color: ink,
                  child: town == null
                      ? null
                      : RepaintBoundary(child: CustomPaint(painter: PlanPainter(town, reach: 520))),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: l.title(21, ink)),
                        const SizedBox(height: 4),
                        Text(c.about, style: l.body(14, const Color(0xFF3B3521)).copyWith(height: 1.25)),
                        const SizedBox(height: 7),
                        Text(best == 0 ? 'Not run yet' : 'Best ${grouped(best)}', style: l.strong(14.5, ink)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Log extends ConsumerWidget {
  const _Log();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider), now = ref.read(clockProvider)();
    if (w.runs.isEmpty) {
      return Empty(
        'No runs yet',
        'Every run is kept here with its score and distance.',
        action: 'Choose a street',
        onAction: () => context.go('/app/dash'),
      );
    }
    double km(bool real) =>
        w.runs.where((e) => e.flag('real') == real).fold(0, (n, e) => n + e.integer('metres')) / 1000;
    Widget sum(String value, String name) => Expanded(
      child: Column(
        children: [
          Text(value, style: l.title(30)),
          Text(name, textAlign: TextAlign.center, style: l.small(13)),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sum('${w.runs.length}', w.runs.length == 1 ? 'run' : 'runs'),
            sum(km(false).toStringAsFixed(1), 'km in the city'),
            sum(km(true).toStringAsFixed(1), 'km on foot'),
          ],
        ),
        const SizedBox(height: 18),
        for (final e in w.runs.reversed.take(40)) _Line(e, now),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.e, this.now);
  final GameEvent e;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), real = e.flag('real');
    final name = courses.where((c) => c.id == e.str('course')).firstOrNull?.name ?? 'On foot';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: l.raised, width: 1.5)),
      ),
      child: Row(
        children: [
          Icon(real ? Icons.directions_run_sharp : Icons.location_city_sharp, color: l.accent, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: l.strong(16.5)),
                Text(
                  '${distanceText(e.integer('metres').toDouble())}, ${agoText(e.at, now)}',
                  style: l.small(14),
                ),
              ],
            ),
          ),
          Text(grouped(e.integer('score')), style: l.title(24)),
        ],
      ),
    );
  }
}
