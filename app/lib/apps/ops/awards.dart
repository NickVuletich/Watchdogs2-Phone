import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/records.dart';
import '../../core/content/research.dart';
import '../../core/services/game.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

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
                    final n = math.max(2, box.maxWidth ~/ 170);
                    return Wrap(
                      runSpacing: 22,
                      children: [
                        for (final r in order)
                          SizedBox(
                            width: (box.maxWidth - .5) / n,
                            child: _Medal(r, w.earned.contains(r.id), r.progress(w)),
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

/// A bottle-cap medal. Until it is earned the edge shows how far it is.
class _Medal extends StatelessWidget {
  const _Medal(this.r, this.got, this.now);
  final Record r;
  final bool got;
  final int now;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final (icon, ink) = _marks[r.id] ?? (Icons.star_sharp, 0);
    final n = math.min(now, r.goal), c = _inks[ink];
    return MergeSemantics(
      child: Column(
        children: [
          Semantics(
            label: got ? 'Earned' : 'Progress ${grouped(n)} of ${grouped(r.goal)}',
            child: CustomPaint(
              size: const Size.square(108),
              painter: _MedalPainter(got ? 1 : n / r.goal, c, l.raised, l.line, got: got),
              child: SizedBox.square(
                dimension: 108,
                child: Icon(icon, size: 44, color: got ? Look.on(c) : l.mute),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(r.name, textAlign: TextAlign.center, style: l.title(22, got ? l.text : l.mute)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(r.about, textAlign: TextAlign.center, style: l.small(13)),
          ),
          Text(
            got ? '+${r.scrip} scrip' : '${grouped(n)} of ${grouped(r.goal)}',
            style: l.strong(13, got ? c : l.text),
          ),
        ],
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  _MedalPainter(this.v, this.color, this.face, this.line, {required this.got});
  final double v;
  final Color color, face, line;
  final bool got;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2;
    final edge = Path();
    const teeth = 24;
    for (var i = 0; i <= teeth * 8; i++) {
      final a = i / (teeth * 8) * math.pi * 2, q = r * (.955 + .045 * math.cos(a * teeth));
      final p = m + Offset(math.cos(a), math.sin(a)) * q;
      i == 0 ? edge.moveTo(p.dx, p.dy) : edge.lineTo(p.dx, p.dy);
    }
    c
      ..drawPath(edge, Paint()..color = got ? color : face)
      ..drawCircle(
        m,
        r * .77,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .05
          ..color = got ? Hue.ink.withValues(alpha: .5) : line,
      );
    if (got) {
      // Light from the upper left.
      c.drawPath(
        edge,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.5, -.6),
            radius: 1.1,
            colors: [const Color(0x66FFFFFF), const Color(0x00FFFFFF), Hue.ink.withValues(alpha: .28)],
            stops: const [0, .5, 1],
          ).createShader(Offset.zero & s),
      );
    } else if (v > 0) {
      c.drawArc(
        Rect.fromCircle(center: m, radius: r * .77),
        -math.pi / 2,
        math.pi * 2 * v.clamp(0, 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * .1
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_MedalPainter o) => o.v != v || o.got != got;
}
