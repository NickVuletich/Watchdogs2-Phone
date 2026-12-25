import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/records.dart';
import '../../core/content/research.dart';
import '../../core/services/game.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'sticker.dart';

class AwardsPage extends ConsumerStatefulWidget {
  const AwardsPage({super.key});
  @override
  ConsumerState<AwardsPage> createState() => _AwardsPageState();
}

class _AwardsPageState extends ConsumerState<AwardsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), l = Look.of(context);
    final order = [...records]
      ..sort((a, b) {
        double v(Record r) => w.earned.contains(r.id) ? 2 : (r.progress(w) / r.goal).clamp(0, 1).toDouble();
        return v(b).compareTo(v(a));
      });
    return AppPage(
      title: 'Awards',
      compact: true,
      sim: true,
      tabs: ['Awards ${w.earned.length}/${records.length}', 'Numbers'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 0
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                LayoutBuilder(
                  builder: (_, box) {
                    final n = MediaQuery.textScalerOf(context).scale(10) > 13
                        ? 2
                        : math.max(3, box.maxWidth ~/ 140);
                    return Wrap(
                      runSpacing: 18,
                      children: [
                        for (final r in order)
                          SizedBox(
                            width: (box.maxWidth - .5) / n,
                            child: _Award(r, w.earned.contains(r.id), r.progress(w)),
                          ),
                      ],
                    );
                  },
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                LayoutBuilder(
                  builder: (_, box) => Wrap(
                    runSpacing: 22,
                    children: [
                      for (final (i, (label, n, of)) in [
                        ('Level', w.level, 0),
                        ('Signal earned', w.signal, 0),
                        ('Operations finished', w.opsDone.length, operations.length),
                        ('Abilities unlocked', w.unlocked.length, abilities.length),
                        ('Landmarks visited', w.visited.length, places.length),
                        ('Visited in person', w.realVisits, 0),
                        ('Photos taken', w.count('photoTaken'), 0),
                        ('Photo challenges', w.challengesDone.length, challenges.length),
                        ('Target actions', w.count('traceAction'), 0),
                        ('Nodes linked now', w.nodes.length, 0),
                        ('Circuits broken', w.breakerSolved, 0),
                        ('Vehicles owned', w.garage.length, 0),
                        ('Deliveries taken', w.deliveries.where((d) => d.arrived).length, 0),
                        ('Passengers driven', w.rides.length, 0),
                        ('Posts', w.userPosts.length, 0),
                        ('Tracks played', w.count('trackPlayed'), 0),
                        ('Songs named', w.songs.length, 0),
                        ('Days on this phone', ref.read(clockProvider)().difference(w.started).inDays + 1, 0),
                      ].indexed)
                        SizedBox(
                          width: i < 2 ? box.maxWidth / 2 : (box.maxWidth - .5) / 3,
                          child: MergeSemantics(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    text: grouped(n),
                                    style: l.title(i < 2 ? 76 : 42, _inks[i % _inks.length]),
                                    children: [
                                      if (of > 0) TextSpan(text: ' of $of', style: l.title(19, l.mute)),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: Text(label, style: l.small(13.5)),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

const _inks = [
  Color(0xFFFF7644), Color(0xFFFFD21F), Color(0xFF3EE07A), Color(0xFF39B5E8), //
  Color(0xFFB18BFF), Color(0xFFFF55C4), Color(0xFFC6F135),
];

const _marks = <String, (IconData, int)>{
  'r_first': (Icons.flag_sharp, 0), 'r_five': (Icons.layers_sharp, 0), 'r_all': (Icons.star_sharp, 0), //
  'r_nodes': (Icons.link_sharp, 3), 'r_swarm': (Icons.hub_sharp, 3), 'r_audit': (Icons.shield_sharp, 3),
  'r_photo': (Icons.camera_alt_sharp, 5), 'r_photo2': (Icons.photo_library_sharp, 5),
  'r_challenge': (Icons.visibility_sharp, 5), 'r_places': (Icons.place_sharp, 6),
  'r_places2': (Icons.map_sharp, 6), 'r_boots': (Icons.directions_walk_sharp, 6),
  'r_drop': (Icons.local_shipping_sharp, 2), 'r_garage': (Icons.garage_sharp, 2),
  'r_rides': (Icons.local_taxi_sharp, 1), 'r_rides2': (Icons.sentiment_satisfied_sharp, 1),
  'r_breaker': (Icons.electric_bolt_sharp, 1), 'r_perfect': (Icons.auto_awesome_sharp, 1),
  'r_research': (Icons.science_sharp, 4), 'r_tree': (Icons.account_tree_sharp, 4),
  'r_lessons': (Icons.menu_book_sharp, 1), 'r_reach': (Icons.campaign_sharp, 5),
  'r_streak': (Icons.verified_sharp, 1), 'r_run': (Icons.directions_run_sharp, 6),
  'r_run2': (Icons.timer_sharp, 6), 'r_hunt': (Icons.blur_on_sharp, 3),
  'r_duel': (Icons.sports_mma_sharp, 2), 'r_film': (Icons.movie_sharp, 0),
  'r_reach2': (Icons.groups_sharp, 5), 'r_music': (Icons.headphones_sharp, 0),
};

/// The number of an award decides its cut, its second ink and how crooked it
/// was stuck on.
Sticker _sticker(Record r, double done, double size) {
  final (icon, ink) = _marks[r.id] ?? (Icons.star_sharp, 0);
  final i = records.indexOf(r);
  return Sticker(
    cut: Cut.values[(i * 3 + i ~/ 8) % Cut.values.length],
    icon: icon,
    color: _inks[ink],
    second: _inks[(ink + 2 + i % 3) % _inks.length],
    done: done,
    size: size,
    turn: ((i * 37) % 11 - 5) * .022,
  );
}

class _Award extends StatelessWidget {
  const _Award(this.r, this.got, this.now);
  final Record r;
  final bool got;
  final int now;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), n = math.min(now, r.goal);
    final state = got ? 'Earned' : '${grouped(n)} of ${grouped(r.goal)}';
    return Semantics(
      container: true,
      button: true,
      label: '${r.name}. ${r.about}. $state',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_show(context, n)),
        child: Column(
          children: [
            _sticker(r, got ? 1 : math.min(.98, n / r.goal), 112),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(r.name, textAlign: TextAlign.center, style: l.title(18, got ? l.text : l.mute)),
            ),
            if (!got) Text(state, style: l.strong(13, l.mute)),
          ],
        ),
      ),
    );
  }

  Future<void> _show(BuildContext context, int n) => showInkSheet<void>(context, (c) {
    final l = Look.of(c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .82, end: 1),
            duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(c) ? 0 : 320),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: _sticker(r, got ? 1 : math.min(.98, n / r.goal), 230),
          ),
        ),
        const SizedBox(height: 14),
        Text(r.name, textAlign: TextAlign.center, style: l.title(38)),
        const SizedBox(height: 4),
        Text(r.about, textAlign: TextAlign.center, style: l.body(17)),
        const SizedBox(height: 18),
        if (!got) ...[Meter(n / r.goal, height: 12, label: 'Progress'), const SizedBox(height: 10)],
        Fact(got ? 'Paid' : 'Pays', '${r.scrip} scrip'),
        if (!got) Fact('So far', '${grouped(n)} of ${grouped(r.goal)}'),
      ],
    );
  });
}
