import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/entities.dart';
import '../../core/content/places.dart';
import '../../core/content/research.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

const _kindColor = {EntityKind.device: Hue.tide, EntityKind.person: Hue.rose, EntityKind.system: Hue.flare};
const _actionIcon = {
  'scan': Icons.radar_sharp,
  'link': Icons.link_sharp,
  'siphon': Icons.toll_sharp,
  'distract': Icons.phone_in_talk_sharp,
  'flicker': Icons.lightbulb_sharp,
  'reroute': Icons.traffic_sharp,
  'spoof': Icons.badge_sharp,
  'blackout': Icons.power_off_sharp,
};

class TraceApp extends ConsumerStatefulWidget {
  const TraceApp({super.key, this.entity});
  final String? entity;
  @override
  ConsumerState<TraceApp> createState() => _TraceAppState();
}

class _TraceAppState extends ConsumerState<TraceApp> with TickerProviderStateMixin {
  late String _picked = entityById.containsKey(widget.entity) ? widget.entity! : entities.first.id;
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final _t = ArtClock(this);
  String? _action;
  bool _busy = false;

  @override
  void dispose() {
    _hit.dispose();
    _t.dispose();
    super.dispose();
  }

  Future<void> _do(Entity e, String action) async {
    if (_busy) return;
    final game = ref.read(worldProvider.notifier), no = game.traceBlock(e, action);
    if (no != null) return say(context, no);
    setState(() {
      _busy = true;
      _action = action;
    });
    ref.thud();
    if (!MediaQuery.disableAnimationsOf(context)) await _hit.forward(from: 0);
    final late = await game.trace(e, action);
    if (!mounted) return;
    setState(() => _busy = false);
    _hit.value = 0;
    if (late != null) return say(context, late);
    if (action == 'blackout') ref.slam();
    say(context, '${e.name}: ${actionLog[action]}', color: _kindColor[e.kind]!);
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    _t.running = canMove(context, ref);
    final e = entityById[_picked]!, heat = w.heat(now);
    return AppPage(
      title: 'Trace',
      color: Hue.tide,
      sim: true,
      compact: true,
      actions: [
        Semantics(
          container: true,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/app/swarm'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Row(
                children: [
                  if (heat > 1) ...[
                    Text('heat ${heat.round()}', style: Type.state(12, heat > 80 ? Hue.alert : Hue.mute)),
                    const SizedBox(width: 10),
                  ],
                  Tag('${w.cycles(now).floor()}/${w.cycleCap.round()} CYC', color: Hue.dusk, solid: true),
                ],
              ),
            ),
          ),
        ),
      ],
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                Offset at(Entity e) =>
                    Offset(34 + e.x * (box.maxWidth - 68), 30 + e.y * (box.maxHeight - 74));
                return Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _GridPainter(w, at, _picked, _t, _hit, _action)),
                      ),
                    ),
                    for (final n in entities)
                      Positioned.fromRect(
                        rect: Rect.fromCenter(center: at(n) + const Offset(0, 11), width: 104, height: 66),
                        child: Semantics(
                          container: true,
                          button: true,
                          selected: n.id == _picked,
                          label: w.scanned.contains(n.id) ? n.name : 'Unknown ${n.kind.name}',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _busy
                                ? null
                                : () {
                                    ref.tick();
                                    setState(() => _picked = n.id);
                                  },
                            child: ExcludeSemantics(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Text(
                                  w.scanned.contains(n.id) || n.id == _picked ? n.name : '???',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Type.body(
                                    11.5,
                                    n.id == _picked ? Hue.paper : Hue.mute,
                                    600,
                                  ).copyWith(backgroundColor: Hue.ink),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          _Profile(e, w: w, now: now, busy: _busy, onAction: (a) => _do(e, a)),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.w, this.at, this.picked, this.t, this.hit, this.action)
    : super(repaint: Listenable.merge([t, hit]));
  final World w;
  final Offset Function(Entity) at;
  final String picked;
  final ValueNotifier<double> t;
  final Animation<double> hit;
  final String? action;

  @override
  void paint(Canvas c, Size s) {
    // The city under the network: blocks as dots.
    final dot = Paint()..color = Hue.ink3;
    for (var y = 6.0; y < s.height; y += 12) {
      for (var x = 6.0; x < s.width; x += 12) {
        final v = math.sin(x * .031) * math.cos(y * .027) + math.sin((x + y) * .012 + t.value * .25);
        c.drawCircle(Offset(x, y), .9 + math.max(0, v) * 1.5, dot);
      }
    }
    for (final e in entities) {
      for (final l in e.links) {
        final o = entityById[l]!, a = at(e), b = at(o);
        final known = w.scanned.contains(e.id) || w.scanned.contains(l);
        final both = w.nodes.containsKey(e.id) && w.nodes.containsKey(l);
        // Streets have corners.
        final bend = Offset(b.dx, a.dy);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(bend.dx, bend.dy)
          ..lineTo(b.dx, b.dy);
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = both ? 3.5 : 1.6
            ..color = both
                ? Hue.tide
                : known
                ? Hue.mute.withValues(alpha: .7)
                : Hue.line,
        );
        if (known) {
          final m = path.computeMetrics().first;
          final p = m.getTangentForOffset(m.length * ((t.value * .16 + e.x) % 1));
          if (p != null)
            c.drawRect(Rect.fromCenter(center: p.position, width: 5, height: 5), Paint()..color = Hue.paper);
        }
      }
    }
    for (final e in entities) {
      final o = at(e), col = _kindColor[e.kind]!;
      final seen = w.scanned.contains(e.id), mine = w.nodes.containsKey(e.id), on = e.id == picked;
      if (on) {
        final v = hit.value;
        if (v > 0) {
          for (var k = 0; k < 4; k++) {
            final q = (v * 1.6 - k * .16).clamp(0.0, 1.0);
            if (q <= 0 || q >= 1) continue;
            final r = 16 + q * (action == 'blackout' ? 260 : 80), n = (r * .5).round();
            for (var i = 0; i < n; i++) {
              final a = i * 2 * math.pi / n;
              c.drawCircle(
                o + Offset(math.cos(a), math.sin(a)) * r,
                (1 - q) * 4.5,
                Paint()..color = k.isEven ? col : Hue.paper,
              );
            }
          }
        }
        _corners(c, o, 23 + math.sin(t.value * 3) * 1.5);
      }
      final r = e.kind == EntityKind.system ? 15.0 : 11.5;
      final fill = Paint()..color = seen ? col : Hue.ink3;
      final edge = Paint()
        ..color = seen ? Hue.ink : col.withValues(alpha: .75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      final shape = switch (e.kind) {
        EntityKind.device => Path()..addRect(Rect.fromCircle(center: o, radius: r)),
        EntityKind.person => Path()..addOval(Rect.fromCircle(center: o, radius: r)),
        EntityKind.system =>
          Path()
            ..moveTo(o.dx, o.dy - r * 1.2)
            ..lineTo(o.dx + r * 1.2, o.dy)
            ..lineTo(o.dx, o.dy + r * 1.2)
            ..lineTo(o.dx - r * 1.2, o.dy)
            ..close(),
      };
      if (mine) c.drawPath(shape.shift(const Offset(3.5, 3.5)), Paint()..color = Hue.dusk);
      c.drawPath(shape, fill);
      if (!seen) c.drawPath(shape, edge);
      if (seen) c.drawCircle(o, 3, Paint()..color = Hue.ink);
    }
  }

  void _corners(Canvas c, Offset o, double r) {
    final p = Paint()
      ..color = Hue.paper
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;
    for (final (x, y) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      c.drawPath(
        Path()
          ..moveTo(o.dx + x * r, o.dy + y * (r - 8))
          ..lineTo(o.dx + x * r, o.dy + y * r)
          ..lineTo(o.dx + x * (r - 8), o.dy + y * r),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => true;
}

class _Profile extends ConsumerWidget {
  const _Profile(this.e, {required this.w, required this.now, required this.busy, required this.onAction});
  final Entity e;
  final World w;
  final DateTime now;
  final bool busy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = w.scanned.contains(e.id), col = _kindColor[e.kind]!;
    final game = ref.read(worldProvider.notifier);
    final place = placeById[e.place];
    final last = w.log.isEmpty ? null : w.log.last;
    return Container(
      height: 322,
      decoration: BoxDecoration(
        color: Hue.ink2,
        border: Border(top: BorderSide(color: col, width: 5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Portrait(e, seen),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name, style: Type.display(20)),
                          const SizedBox(height: 2),
                          Text(e.role, style: Type.body(14, Hue.mute)),
                          const SizedBox(height: 4),
                          if (place != null)
                            Semantics(
                              container: true,
                              button: true,
                              child: GestureDetector(
                                onTap: () => context.push('/app/atlas?place=${place.id}'),
                                child: Row(
                                  children: [
                                    const Icon(Icons.place_sharp, size: 15, color: Hue.tide),
                                    const SizedBox(width: 4),
                                    Flexible(child: Text(place.name, style: Type.strong(13.5, Hue.tide))),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (w.nodes.containsKey(e.id)) const Tag('LINKED', color: Hue.dusk, solid: true),
                  ],
                ),
                const SizedBox(height: 10),
                if (seen)
                  for (final f in e.facts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 9),
                            child: Container(width: 6, height: 6, color: col),
                          ),
                          Expanded(child: Text(f, style: Type.body(14.5))),
                        ],
                      ),
                    )
                else
                  Text(
                    w.level < e.level
                        ? 'You need level ${e.level} to scan this.'
                        : 'Not scanned yet. A scan shows what it knows and what it can do.',
                    style: Type.body(14.5, Hue.mute),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 88,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 10, 6),
              children: [
                // Finished actions keep their place, so nothing slides under a finger.
                for (final a in e.actions)
                  _ActionTile(
                    a,
                    done: a == 'scan' ? seen : a == 'link' && w.nodes.containsKey(e.id),
                    cost: w.costOf(e, a, now),
                    block: game.traceBlock(e, a),
                    color: col,
                    onTap: busy ? null : () => onAction(a),
                    onResearch: seen && !w.mods.actions.contains(a)
                        ? () => context.push('/app/research/${abilities.firstWhere((x) => x.action == a).id}')
                        : null,
                  ),
              ],
            ),
          ),
          Container(
            height: 27,
            color: Hue.ink,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              last == null
                  ? 'simulated grid ready'
                  : '> ${entityById[last.str('entity')]?.name}: ${actionLog[last.str('action')] ?? 'released'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.state(12, Hue.tide),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(
    this.action, {
    required this.cost,
    required this.block,
    required this.color,
    required this.onTap,
    required this.done,
    this.onResearch,
  });
  final bool done;
  final String action;
  final int cost;
  final String? block;
  final Color color;
  final VoidCallback? onTap, onResearch;

  @override
  Widget build(BuildContext context) {
    final ok = block == null;
    return Semantics(
      container: true,
      button: true,
      enabled: !done,
      label: done
          ? '${actionNames[action]}, done'
          : '${actionNames[action]}, $cost cycles${ok ? '' : '. $block'}',
      child: GestureDetector(
        onTap: done ? null : onResearch ?? onTap,
        child: ExcludeSemantics(
          child: Container(
            width: 104,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.all(9),
            color: ok ? color : Hue.ink3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      !done && onResearch != null ? Icons.lock_sharp : _actionIcon[action],
                      size: 22,
                      color: ok ? Hue.ink : Hue.mute,
                    ),
                    const Spacer(),
                    if (done)
                      Icon(Icons.check_sharp, size: 18, color: color)
                    else
                      Text('$cost', style: Type.state(15, ok ? Hue.ink : Hue.mute)),
                  ],
                ),
                const Spacer(),
                Text(
                  actionNames[action]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.strong(14.5, ok ? Hue.ink : Hue.mute),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A generated likeness: blocks for machines, a face for people.
class _Portrait extends StatelessWidget {
  const _Portrait(this.e, this.seen);
  final Entity e;
  final bool seen;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(72, 72), painter: _PortraitPainter(e, seen));
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.e, this.seen);
  final Entity e;
  final bool seen;

  @override
  void paint(Canvas c, Size s) {
    final col = seen ? _kindColor[e.kind]! : Hue.line;
    c.drawRect(Offset.zero & s, Paint()..color = Hue.ink);
    final r = math.Random(e.id.hashCode);
    const n = 12;
    final u = s.width / n, p = Paint()..color = col;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n / 2; x++) {
        final cx = (x + .5) / n * 2 - 1, cy = (y + .5) / n * 2 - 1;
        double v;
        if (e.kind == EntityKind.person) {
          final head = cx * cx / .22 + (cy + .22) * (cy + .22) / .3,
              body = cx * cx / .75 + (cy - 1.1) * (cy - 1.1) / .42;
          v = head < 1 || body < 1 ? .55 + r.nextDouble() * .5 : .1;
          if (head < 1 && y == 4 && x == 4) v = 0;
        } else {
          v = cx.abs() < .78 && cy.abs() < .78 ? r.nextDouble() : .06;
        }
        if (!seen) v *= .7;
        for (final mx in [x, n - 1 - x]) {
          c.drawCircle(Offset((mx + .5) * u, (y + .5) * u), math.sqrt(v) * u * .56, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PortraitPainter o) => o.e != e || o.seen != seen;
}
