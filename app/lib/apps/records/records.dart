import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/records.dart';
import '../../core/content/research.dart';
import '../../core/services/game.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class RecordsApp extends ConsumerStatefulWidget {
  const RecordsApp({super.key});
  @override
  ConsumerState<RecordsApp> createState() => _RecordsAppState();
}

class _RecordsAppState extends ConsumerState<RecordsApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider);
    final order = [...records]
      ..sort((a, b) {
        double v(Record r) => w.earned.contains(r.id) ? 2 : (r.progress(w) / r.goal).clamp(0, 1).toDouble();
        return v(b).compareTo(v(a));
      });
    return AppPage(
      title: 'Records',
      color: Hue.leaf,
      sim: true,
      tabs: ['Stamps ${w.earned.length}/${records.length}', 'Numbers'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 0
          ? GridView.builder(
              padding: Gap.page,
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 204 * MediaQuery.textScalerOf(context).scale(10) / 10,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: order.length,
              itemBuilder: (_, i) {
                final r = order[i], got = w.earned.contains(r.id);
                final n = math.min(r.progress(w), r.goal);
                return Container(
                  color: Hue.ink2,
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 62,
                        width: 62,
                        child: CustomPaint(painter: _Stamp(records.indexOf(r), got)),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.strong(15.5, got ? Hue.paper : Hue.mute),
                      ),
                      Text(
                        r.about,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body(13, Hue.mute),
                      ),
                      const Spacer(),
                      if (got)
                        Text('+${r.scrip} scrip', style: Type.state(12, Hue.leaf))
                      else ...[
                        Meter(n / r.goal, color: Hue.leaf, height: 8, label: 'Progress'),
                        const SizedBox(height: 4),
                        Text('${grouped(n)} / ${grouped(r.goal)}', style: Type.state(12, Hue.mute)),
                      ],
                    ],
                  ),
                );
              },
            )
          : ListView(
              padding: Gap.page,
              children: [
                for (final (label, n, of) in [
                  ('Level', w.level, 0),
                  ('Signal earned', w.signal, 0),
                  ('Operations finished', w.opsDone.length, operations.length),
                  ('Abilities unlocked', w.unlocked.length, abilities.length),
                  ('Landmarks visited', w.visited.length, places.length),
                  ('Visited in person', w.realVisits, 0),
                  ('Photos taken', w.count('photoTaken'), 0),
                  ('Photo challenges', w.challengesDone.length, challenges.length),
                  ('Trace actions', w.count('traceAction'), 0),
                  ('Nodes linked now', w.nodes.length, 0),
                  ('Circuits broken', w.breakerSolved, 0),
                  ('Vehicles owned', w.garage.length, 0),
                  ('Deliveries taken', w.deliveries.where((d) => d.arrived).length, 0),
                  ('Posts', w.userPosts.length, 0),
                  ('Tracks played', w.count('trackPlayed'), 0),
                  ('Songs named', w.songs.length, 0),
                  ('Days on this phone', ref.read(clockProvider)().difference(w.started).inDays + 1, 0),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Expanded(child: Text(label, style: Type.body(16))),
                        Text(grouped(n), style: Type.display(22)),
                        if (of > 0) Text(' / $of', style: Type.state(13, Hue.mute)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// A postage stamp with its own geometric mark. Unearned ones are outlines.
class _Stamp extends CustomPainter {
  _Stamp(this.n, this.got);
  final int n;
  final bool got;
  static const _inks = [Hue.flare, Hue.tide, Hue.dusk, Hue.brass, Hue.leaf, Hue.rose];

  @override
  void paint(Canvas c, Size s) {
    final ink = got ? _inks[n % 6] : Hue.line, r = math.Random(n * 17 + 3);
    final edge = Path()..addRect(Offset.zero & s);
    final holes = Path();
    for (var i = 0; i <= 8; i++) {
      final k = i * s.width / 8;
      for (final o in [Offset(k, 0), Offset(k, s.height), Offset(0, k), Offset(s.width, k)]) {
        holes.addOval(Rect.fromCircle(center: o, radius: 2.4));
      }
    }
    c.drawPath(
      Path.combine(PathOperation.difference, edge, holes),
      Paint()..color = got ? Hue.paper : Hue.ink3,
    );
    c
      ..save()
      ..clipRect(Rect.fromLTWH(8, 8, s.width - 16, s.height - 16))
      ..drawColor(got ? ink : Hue.ink2, BlendMode.srcOver);
    final m = s.center(Offset.zero), p = Paint()..color = got ? Hue.ink : Hue.line;
    switch (n % 5) {
      case 0:
        for (var i = 4; i > 0; i--) {
          c.drawCircle(m, i * 5.5, Paint()..color = i.isEven ? p.color : (got ? ink : Hue.ink2));
        }
      case 1:
        for (var i = 0; i < 6; i++) {
          c.drawRect(Rect.fromLTWH(10 + i * 7.5, s.height - 14 - r.nextInt(28), 5, 60), p);
        }
      case 2:
        for (var i = 0; i < 10; i++) {
          c.drawPath(
            Path()
              ..moveTo(m.dx, m.dy)
              ..lineTo(m.dx + math.cos(i * .628) * 60, m.dy + math.sin(i * .628) * 60)
              ..lineTo(m.dx + math.cos(i * .628 + .3) * 60, m.dy + math.sin(i * .628 + .3) * 60),
            p,
          );
        }
      case 3:
        for (var y = 0; y < 6; y++) {
          for (var x = 0; x < 6; x++) {
            c.drawCircle(Offset(12 + x * 8, 12 + y * 8), 1 + (x + y) * .32, p);
          }
        }
      default:
        for (var i = 0; i < 5; i++) {
          c.drawLine(
            Offset(0, 10.0 + i * 11),
            Offset(s.width, i * 11 - 6 + r.nextDouble() * 20),
            Paint()
              ..color = p.color
              ..strokeWidth = 4,
          );
        }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Stamp o) => o.got != got || o.n != n;
}
