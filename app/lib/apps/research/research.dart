import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/lessons.dart';
import '../../core/content/research.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

const _side = 1500.0;
const _mid = Offset(_side / 2, _side / 2);

/// Six branches around one centre.
Offset nodeAt(Ability a) {
  final turn = a.branch.index * math.pi / 3 - math.pi / 2;
  final r = 165 + a.y * 135.0;
  // Keep brothers the same distance apart on every ring.
  final spread = a.x * 118 / r;
  return _mid + Offset(math.cos(turn + spread), math.sin(turn + spread)) * r;
}

class ResearchApp extends ConsumerStatefulWidget {
  const ResearchApp({super.key, this.ability});
  final String? ability;
  @override
  ConsumerState<ResearchApp> createState() => _ResearchAppState();
}

class _ResearchAppState extends ConsumerState<ResearchApp> with TickerProviderStateMixin {
  final _view = TransformationController();
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  final _flow = ValueNotifier<double>(0);
  Ticker? _ticker;
  Matrix4Tween? _path;
  Size _box = Size.zero;
  String? _picked, _bursting;
  Branch? _branch;

  @override
  void initState() {
    super.initState();
    _picked = abilityById.containsKey(widget.ability) ? widget.ability : null;
    _fly.addListener(() {
      final p = _path;
      if (p != null) _view.value = p.transform(Curves.easeInOutCubic.transform(_fly.value));
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _fly.dispose();
    _burst.dispose();
    _view.dispose();
    _flow.dispose();
    super.dispose();
  }

  Matrix4 _look(Offset at, double zoom) => Matrix4.identity()
    ..translateByDouble(_box.width / 2 - at.dx * zoom, _box.height / 2 - at.dy * zoom, 0, 1)
    ..scaleByDouble(zoom, zoom, zoom, 1);

  void _go(Offset at, double zoom) {
    final to = _look(at, zoom);
    if (MediaQuery.disableAnimationsOf(context)) {
      _view.value = to;
      return;
    }
    _path = Matrix4Tween(begin: _view.value, end: to);
    _fly.forward(from: 0);
  }

  void _first(Size box) {
    if (_box == box) return;
    final fresh = _box.isEmpty;
    _box = box;
    if (!fresh) return;
    final a = abilityById[_picked];
    // The first ring fits the screen; everything else is a drag away.
    _view.value = a == null ? _look(_mid, box.width / 660) : _look(nodeAt(a) + const Offset(0, 110), 1);
  }

  Future<void> _unlock(Ability a) async {
    final no = await ref.read(worldProvider.notifier).unlock(a);
    if (!mounted) return;
    if (no != null) return say(context, no);
    ref.slam();
    setState(() => _bursting = a.id);
    if (!MediaQuery.disableAnimationsOf(context)) await _burst.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final move = canMove(context, ref);
    if (move && _ticker == null) {
      _ticker = createTicker((d) {
        final t = d.inMilliseconds / 1000;
        if (t - _flow.value > 1 / 30) _flow.value = t;
      })..start();
    } else if (!move) {
      _ticker?.dispose();
      _ticker = null;
    }
    final picked = abilityById[_picked];
    return AppPage(
      title: 'Research',
      color: Hue.dusk,
      sim: true,
      actions: [
        Tag('${w.points} PT', color: Hue.dusk, solid: true),
        const SizedBox(width: 6),
        Tag('${w.keys} KEY', color: Hue.brass),
        const SizedBox(width: 6),
      ],
      tabs: ['All', for (final b in Branch.values) b.label],
      tab: _branch == null ? 0 : _branch!.index + 1,
      onTab: (i) {
        setState(() {
          _branch = i == 0 ? null : Branch.values[i - 1];
          _picked = null;
        });
        if (_branch == null) {
          _go(_mid, _box.width / 1330);
        } else {
          final nodes = abilities.where((a) => a.branch == _branch).map(nodeAt).toList();
          final centre = nodes.reduce((a, b) => a + b) / nodes.length.toDouble();
          _go(centre, .8);
        }
      },
      child: LayoutBuilder(
        builder: (context, box) {
          _first(box.biggest);
          return Stack(
            children: [
              InteractiveViewer(
                transformationController: _view,
                constrained: false,
                minScale: .28,
                maxScale: 1.8,
                boundaryMargin: const EdgeInsets.all(500),
                child: SizedBox.square(
                  dimension: _side,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _WebPainter(w, _flow, _burst, _bursting, Set.of(w.unlocked)),
                          ),
                        ),
                      ),
                      for (final b in Branch.values) _BranchLabel(b, w),
                      for (final a in abilities)
                        Positioned.fromRect(
                          rect: Rect.fromCenter(center: nodeAt(a), width: 116, height: 108),
                          child: _Node(
                            a,
                            state: w.unlocked.contains(a.id)
                                ? _State.got
                                : game.researchBlock(a) == null
                                ? _State.ready
                                : a.needs.every(w.unlocked.contains)
                                ? _State.near
                                : _State.far,
                            picked: _picked == a.id,
                            onTap: () {
                              ref.tick();
                              setState(() => _picked = a.id);
                              _go(
                                nodeAt(a) + const Offset(0, 120),
                                math.max(.8, _view.value.getMaxScaleOnAxis()),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSize(
                  duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: picked == null
                      ? const SizedBox(width: double.infinity)
                      : _Detail(
                          picked,
                          onUnlock: () => _unlock(picked),
                          onClose: () => setState(() => _picked = null),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _State { got, ready, near, far }

class _BranchLabel extends StatelessWidget {
  const _BranchLabel(this.b, this.w);
  final Branch b;
  final World w;
  @override
  Widget build(BuildContext context) {
    final all = abilities.where((a) => a.branch == b);
    final turn = b.index * math.pi / 3 - math.pi / 2;
    final at = _mid + Offset(math.cos(turn), math.sin(turn)) * 82;
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: at, width: 104, height: 50),
      child: IgnorePointer(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(b.label, style: Type.display(17, b.color)),
            Text(
              '${all.where((a) => w.unlocked.contains(a.id)).length}/${all.length}',
              style: Type.state(12, Hue.mute),
            ),
          ],
        ),
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node(this.a, {required this.state, required this.picked, required this.onTap});
  final Ability a;
  final _State state;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: picked,
    label:
        '${a.name}, ${switch (state) {
          _State.got => 'unlocked',
          _State.ready => 'ready to unlock',
          _ => 'locked',
        }}',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          SizedBox(
            width: 68,
            height: 68,
            child: CustomPaint(
              painter: _HexPainter(a.branch.color, state, picked),
              child: Center(
                child: state == _State.got
                    ? Icon(abilityIcon(a), color: Hue.ink, size: 28)
                    : state == _State.far
                    ? Icon(abilityIcon(a), color: Hue.line, size: 26)
                    : Icon(abilityIcon(a), color: a.branch.color, size: 26),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            a.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            // Nodes have a fixed place on the tree. The full name is in the sheet.
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.12),
            style: Type.body(
              12.5,
              state == _State.far ? Hue.mute : Hue.paper,
              600,
            ).copyWith(height: 1.1, shadows: const [Shadow(color: Hue.ink, blurRadius: 5)]),
          ),
        ],
      ),
    ),
  );
}

IconData abilityIcon(Ability a) =>
    switch (a.action) {
      'siphon' => Icons.toll_sharp,
      'flicker' => Icons.lightbulb_sharp,
      'reroute' => Icons.traffic_sharp,
      'spoof' => Icons.badge_sharp,
      'blackout' => Icons.power_off_sharp,
      _ => null,
    } ??
    switch ((a.branch, a.y, a.x.sign.toInt())) {
      (Branch.swarm, 0, _) => Icons.hub_sharp,
      (Branch.swarm, 1, -1) => Icons.storage_sharp,
      (Branch.swarm, 1, _) => Icons.speed_sharp,
      (Branch.swarm, 2, _) => Icons.nights_stay_sharp,
      (Branch.swarm, _, _) => Icons.blur_on_sharp,
      (Branch.trace, _, _) => Icons.radar_sharp,
      (Branch.motor, 0, _) => Icons.two_wheeler_sharp,
      (Branch.motor, 1, -1) => Icons.local_shipping_sharp,
      (Branch.motor, 1, _) => Icons.sell_sharp,
      (Branch.motor, _, _) => Icons.bolt_sharp,
      (Branch.field, 0, _) => Icons.explore_sharp,
      (Branch.field, 1, -1) => Icons.photo_camera_sharp,
      (Branch.field, 1, _) => Icons.wifi_tethering_sharp,
      (Branch.field, _, _) => Icons.map_sharp,
      (Branch.press, 0, _) => Icons.campaign_sharp,
      (Branch.press, 1, -1) => Icons.trending_up_sharp,
      (Branch.press, 1, _) => Icons.payments_sharp,
      (Branch.press, _, _) => Icons.newspaper_sharp,
      (Branch.bench, 0, _) => Icons.timer_sharp,
      (Branch.bench, 1, -1) => Icons.tips_and_updates_sharp,
      (Branch.bench, 1, _) => Icons.hourglass_bottom_sharp,
      (Branch.bench, _, _) => Icons.build_sharp,
    };

Path _hex(Offset c, double r) {
  final p = Path();
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3 - math.pi / 2;
    final o = c + Offset(math.cos(a), math.sin(a)) * r;
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

class _HexPainter extends CustomPainter {
  _HexPainter(this.color, this.state, this.picked);
  final Color color;
  final _State state;
  final bool picked;

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    final hex = _hex(mid, 32);
    if (picked) {
      c.drawPath(
        _hex(mid, 38),
        Paint()
          ..color = Hue.paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    if (state == _State.got) {
      c.drawPath(hex.shift(const Offset(3, 3)), Paint()..color = Hue.paper);
      c.drawPath(hex, Paint()..color = color);
      return;
    }
    c.drawPath(hex, Paint()..color = state == _State.far ? Hue.ink2 : Hue.ink3);
    if (state == _State.ready) {
      // Half printed: ready for the last pass.
      c.save();
      c.clipPath(hex);
      final p = Paint()..color = color.withValues(alpha: .55);
      for (var y = 0.0; y < s.height; y += 6) {
        for (var x = 0.0; x < s.width; x += 6) {
          final r = ((y / s.height) - .35) * 4;
          if (r > .2) c.drawCircle(Offset(x + (y % 12 == 0 ? 3 : 0), y), r, p);
        }
      }
      c.restore();
    }
    c.drawPath(
      hex,
      Paint()
        ..color = state == _State.far
            ? Hue.line
            : state == _State.near
            ? color.withValues(alpha: .6)
            : color
        ..style = PaintingStyle.stroke
        ..strokeWidth = state == _State.ready ? 3 : 2,
    );
  }

  @override
  bool shouldRepaint(_HexPainter o) => o.state != state || o.picked != picked;
}

class _WebPainter extends CustomPainter {
  _WebPainter(this.w, this.flow, this.burst, this.bursting, this.unlocked)
    : super(repaint: Listenable.merge([flow, burst]));
  final World w;
  final ValueNotifier<double> flow;
  final Animation<double> burst;
  final String? bursting;
  final Set<String> unlocked;

  @override
  void paint(Canvas c, Size size) {
    final grid = Paint()..color = Hue.ink3;
    for (var r = 1; r < 6; r++) {
      final radius = 30 + r * 135.0, n = (radius * .42).round();
      for (var i = 0; i < n; i++) {
        final a = i * 2 * math.pi / n;
        c.drawCircle(_mid + Offset(math.cos(a), math.sin(a)) * radius, 1.7, grid);
      }
    }
    for (final a in abilities) {
      final to = nodeAt(a);
      final from = [for (final n in a.needs) (nodeAt(abilityById[n]!), unlocked.contains(n))];
      if (a.needs.isEmpty) {
        final turn = a.branch.index * math.pi / 3 - math.pi / 2;
        from.add((_mid + Offset(math.cos(turn), math.sin(turn)) * 108, true));
      }
      for (final (start, open) in from) {
        final got = unlocked.contains(a.id);
        final d = to - start, len = d.distance, u = d / len;
        if (got) {
          c.drawLine(
            start,
            to,
            Paint()
              ..color = a.branch.color
              ..strokeWidth = 4,
          );
          // Ink running outwards.
          final p = Paint()..color = Hue.paper;
          for (var k = 0; k < 2; k++) {
            final t = ((flow.value * .35 + k / 2 + a.y * .2) % 1) * len;
            c.drawCircle(start + u * t, 3.4, p);
          }
        } else {
          final p = Paint()..color = open ? a.branch.color.withValues(alpha: .8) : Hue.line;
          for (var t = 0.0; t < len; t += open ? 9 : 13) {
            c.drawCircle(start + u * t, open ? 2.2 : 1.6, p);
          }
        }
      }
    }
    final b = abilityById[bursting];
    if (b != null && burst.value > 0 && burst.value < 1) {
      final at = nodeAt(b), v = Curves.easeOutCubic.transform(burst.value);
      for (var ring = 0; ring < 5; ring++) {
        final r = 34 + v * (70 + ring * 34), n = 14 + ring * 8;
        final p = Paint()..color = ring.isEven ? b.branch.color : Hue.paper;
        for (var i = 0; i < n; i++) {
          final a = i * 2 * math.pi / n + ring * .3;
          c.drawCircle(at + Offset(math.cos(a), math.sin(a)) * r, (1 - v) * (8 - ring), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_WebPainter o) => true;
}

class _Detail extends ConsumerWidget {
  const _Detail(this.a, {required this.onUnlock, required this.onClose});
  final Ability a;
  final VoidCallback onUnlock, onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider);
    final block = ref.read(worldProvider.notifier).researchBlock(a);
    final got = w.unlocked.contains(a.id);
    final lesson = a.lesson != null && !w.lessons.contains(a.lesson) ? lessonById[a.lesson] : null;
    return Container(
      decoration: BoxDecoration(
        color: Hue.ink2,
        border: Border(top: BorderSide(color: a.branch.color, width: 5)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.name, style: Type.display(23))),
              Text(a.branch.label, style: Type.strong(14, a.branch.color)),
              IconTap(Icons.close_sharp, 'Close', onTap: onClose),
            ],
          ),
          Text(a.about, style: Type.body(15, Hue.mute)),
          const SizedBox(height: 8),
          Text(a.effect, style: Type.strong(15.5)),
          const SizedBox(height: 14),
          if (got)
            Row(
              children: [
                Icon(Icons.check_box_sharp, color: a.branch.color),
                const SizedBox(width: 8),
                Text('Working now', style: Type.strong(15, a.branch.color)),
              ],
            )
          else ...[
            Row(
              children: [
                Tag(
                  '${a.cost} POINT${a.cost == 1 ? '' : 'S'}',
                  color: w.points >= a.cost ? Hue.dusk : Hue.alert,
                ),
                if (a.keys > 0) ...[
                  const SizedBox(width: 8),
                  Tag(
                    '${a.keys} KEY${a.keys == 1 ? '' : 'S'}',
                    color: w.keys >= a.keys ? Hue.brass : Hue.alert,
                  ),
                ],
                const SizedBox(width: 10),
                if (block != null)
                  Expanded(child: Text(block, style: Type.body(14, Hue.mute)))
                else
                  Text('Leaves you ${w.points - a.cost}', style: Type.body(14, Hue.mute)),
              ],
            ),
            const SizedBox(height: 12),
            if (lesson != null && a.needs.every(w.unlocked.contains))
              InkButton(
                'Lesson: ${lesson.title}',
                wide: true,
                color: a.branch.color,
                onTap: () => context.push('/app/guide/${lesson.id}'),
              )
            else
              HoldButton('Unlock ${a.name}', color: a.branch.color, onDone: block == null ? onUnlock : null),
          ],
        ],
      ),
    );
  }
}
