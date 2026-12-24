import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/lessons.dart';
import '../../core/content/research.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/city_map.dart' show Measured;
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'botnet.dart';

/// The tree stands upright, like the phone: three branches grow up from the
/// core and three grow down.
const treeSize = Size(900, 1450);
const _core = Offset(450, 775);
const _columns = [
  Branch.hacking, Branch.botnet, Branch.vehicles, // up
  Branch.scouting, Branch.followers, Branch.circuits, // down
];

({double x, double way}) _lane(Branch b) {
  final i = _columns.indexOf(b);
  return (x: 145.0 + i % 3 * 305, way: i < 3 ? -1 : 1);
}

Offset nodeAt(Ability a) {
  final l = _lane(a.branch);
  return Offset(l.x + a.x * 128, _core.dy + l.way * (190 + a.y * 146));
}

/// Where the name of a branch stands: past its last ability.
Offset branchEnd(Branch b) {
  final l = _lane(b);
  final last = abilities.where((a) => a.branch == b).fold(0, (m, a) => math.max(m, a.y));
  return Offset(l.x, _core.dy + l.way * (190 + last * 146 + (l.way < 0 ? 92 : 128)));
}

class ResearchApp extends ConsumerStatefulWidget {
  const ResearchApp({super.key, this.page});

  /// An ability, or 'botnet'.
  final String? page;
  @override
  ConsumerState<ResearchApp> createState() => _ResearchAppState();
}

class _ResearchAppState extends ConsumerState<ResearchApp> with TickerProviderStateMixin {
  final _view = TransformationController();
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _flow = ArtClock(this);
  Matrix4Tween? _path;
  Size _box = Size.zero;
  double _covered = 0;
  String? _picked, _bursting;
  Branch? _branch;

  @override
  void initState() {
    super.initState();
    _picked = abilityById.containsKey(widget.page) ? widget.page : null;
    _fly.addListener(() {
      final p = _path;
      if (p != null) _view.value = p.transform(Curves.easeInOutCubic.transform(_fly.value));
    });
  }

  @override
  void dispose() {
    _fly.dispose();
    _burst.dispose();
    _view.dispose();
    _flow.dispose();
    super.dispose();
  }

  /// The part of the tree's window that no sheet covers.
  Size get _free => Size(_box.width, math.max(120, _box.height - _covered));

  /// Zoom at which the whole tree is in the window.
  double get _fitZoom => math.min(_box.width / treeSize.width, _box.height / treeSize.height);

  double get _zoom => _view.value.getMaxScaleOnAxis();

  Matrix4 _look(Offset at, double zoom, Size free) => Matrix4.identity()
    ..translateByDouble(free.width / 2 - at.dx * zoom, free.height / 2 - at.dy * zoom, 0, 1)
    ..scaleByDouble(zoom, zoom, zoom, 1);

  void _go(Offset at, double zoom, {Size? free}) {
    final to = _look(at, zoom, free ?? _free);
    if (MediaQuery.disableAnimationsOf(context)) {
      _fly.stop();
      _view.value = to;
      return;
    }
    _path = Matrix4Tween(begin: _view.value, end: to);
    unawaited(_fly.forward(from: 0));
  }

  void _fit() => _go(treeSize.center(Offset.zero), _fitZoom, free: _box);

  void _pick(Ability a) {
    ref.tick();
    setState(() => _picked = a.id);
    _go(nodeAt(a), math.max(.86, _zoom));
  }

  void _first(Size box) {
    if (_box == box) return;
    final fresh = _box.isEmpty, whole = !fresh && _zoom < _fitZoom * 1.08;
    _box = box;
    final a = abilityById[_picked];
    if (!fresh) {
      // Stays whole when the button below comes or goes.
      if (whole) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _view.value = _look(treeSize.center(Offset.zero), _fitZoom, box);
        });
      }
      return;
    }
    _view.value = a == null ? _look(treeSize.center(Offset.zero), _fitZoom, box) : _look(nodeAt(a), 1, _free);
  }

  Future<void> _unlock(Ability a) async {
    final no = await ref.read(worldProvider.notifier).unlock(a);
    if (!mounted) return;
    if (no != null) return say(context, no);
    ref.thud();
    setState(() => _bursting = a.id);
    if (MediaQuery.disableAnimationsOf(context)) return;
    // The current reaches the node a third of the way in.
    Timer(const Duration(milliseconds: 500), () {
      if (mounted) ref.slam();
    });
    await _burst.forward(from: 0);
    if (mounted) setState(() => _bursting = null);
  }

  void _show(int i) {
    setState(() {
      _branch = i == 0 ? null : Branch.values[i - 1];
      _picked = null;
      _covered = 0;
    });
    if (_branch == null) return _fit();
    final spots = [
      ...abilities.where((a) => a.branch == _branch).map(nodeAt),
      branchEnd(_branch!),
      Offset(_lane(_branch!).x, _core.dy),
    ];
    var r = Rect.fromCenter(center: spots.first, width: 0, height: 0);
    for (final s in spots) {
      r = r.expandToInclude(Rect.fromCenter(center: s, width: 170, height: 130));
    }
    _go(r.center, math.min(_box.width / r.width, _box.height / r.height).clamp(.5, 1.05), free: _box);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.page == 'botnet') return const BotnetPage();
    final l = Look.of(context);
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    _flow.running = canMove(context, ref);
    final picked = abilityById[_picked];
    final ready = [
      for (final a in abilities)
        if (!w.unlocked.contains(a.id) && game.researchBlock(a) == null) a,
    ];
    _State state(Ability a) => w.unlocked.contains(a.id)
        ? _State.got
        : game.researchBlock(a) == null
        ? _State.ready
        : a.needs.every(w.unlocked.contains)
        ? _State.near
        : _State.far;
    return ColoredBox(
      color: l.ground,
      child: CustomPaint(
        painter: const _GroundPainter(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text('Research', maxLines: 1, style: l.title(32))),
                        const SizedBox(height: 3),
                        Semantics(
                          label: 'Simulated. ${w.unlocked.length} of ${abilities.length} unlocked',
                          excludeSemantics: true,
                          child: Text(
                            '${w.unlocked.length} of ${abilities.length} unlocked, simulated',
                            style: l.small(13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _Purse(Icons.auto_awesome_sharp, w.points, w.points == 1 ? 'point' : 'points'),
                  const SizedBox(width: 18),
                  _Purse(Icons.key_sharp, w.keys, w.keys == 1 ? 'key' : 'keys'),
                ],
              ),
            ),
            InkTabs(
              ['All', for (final b in Branch.values) b.label],
              value: _branch == null ? 0 : _branch!.index + 1,
              onChanged: _show,
            ),
            Expanded(
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (context, box) {
                    _first(box.biggest);
                    final least = _fitZoom * .92;
                    // Room to bring any node to the middle, but not to get lost.
                    final margin = EdgeInsets.symmetric(
                      horizontal: math.max(200, (box.maxWidth / least - treeSize.width) / 2 + 8),
                      vertical: math.max(320, (box.maxHeight / least - treeSize.height) / 2 + 8),
                    );
                    return Stack(
                      children: [
                        GestureDetector(
                          onDoubleTapDown: (d) {
                            final at = _view.toScene(d.localPosition);
                            _zoom > .8 ? _fit() : _go(at, 1.05);
                          },
                          onDoubleTap: () {},
                          child: InteractiveViewer(
                            transformationController: _view,
                            constrained: false,
                            minScale: least,
                            maxScale: 1.8,
                            boundaryMargin: margin,
                            onInteractionStart: (_) => _fly.stop(),
                            child: SizedBox.fromSize(
                              size: treeSize,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned.fill(
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        painter: _WebPainter(_flow, _burst, _bursting, Set.of(w.unlocked)),
                                      ),
                                    ),
                                  ),
                                  for (final b in Branch.values) _BranchLabel(b, w),
                                  Positioned.fromRect(
                                    rect: Rect.fromCircle(center: _core, radius: 104),
                                    child: _CoreButton(w),
                                  ),
                                  for (final a in abilities)
                                    Positioned.fromRect(
                                      rect: Rect.fromLTWH(nodeAt(a).dx - 76, nodeAt(a).dy - 52, 152, 142),
                                      child: _Node(
                                        a,
                                        state: state(a),
                                        picked: _picked == a.id,
                                        view: _view,
                                        flow: _flow,
                                        burst: _bursting == a.id ? _burst : null,
                                        onTap: () => _pick(a),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 14,
                          bottom: _covered + 14,
                          child: AnimatedBuilder(
                            animation: _view,
                            // Not needed, and so not there, when all is in view.
                            builder: (context, _) => _zoom < _fitZoom * 1.08
                                ? const SizedBox()
                                : IconTap(
                                    Icons.zoom_out_map_sharp,
                                    'Show the whole tree',
                                    fill: l.text,
                                    onTap: () {
                                      setState(() {
                                        _branch = null;
                                        _picked = null;
                                        _covered = 0;
                                      });
                                      _fit();
                                    },
                                  ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: picked == null
                              ? const SizedBox()
                              : Measured(
                                  key: ValueKey(picked.id),
                                  onHeight: (h) {
                                    setState(() => _covered = h);
                                    _go(nodeAt(picked), math.max(.86, _zoom));
                                  },
                                  child: _Detail(
                                    picked,
                                    onUnlock: () => _unlock(picked),
                                    onClose: () => setState(() {
                                      _picked = null;
                                      _covered = 0;
                                    }),
                                  ),
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (picked == null && ready.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                child: InkButton(
                  ready.length == 1
                      ? '1 ability ready to unlock'
                      : '${ready.length} abilities ready to unlock',
                  icon: Icons.lock_open_sharp,
                  wide: true,
                  onTap: () => _pick(
                    ready.firstWhere(
                      (a) => _branch == null || a.branch == _branch,
                      orElse: () => ready.first,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Purse extends StatelessWidget {
  const _Purse(this.icon, this.n, this.unit);
  final IconData icon;
  final int n;
  final String unit;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      label: '$n $unit',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('$n', style: l.title(28)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: l.mute),
              const SizedBox(width: 4),
              Text(unit, style: l.small(13)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Deep blue that brightens towards the core, in printed dots.
class _GroundPainter extends CustomPainter {
  const _GroundPainter();

  @override
  void paint(Canvas c, Size s) {
    final box = Offset.zero & s;
    c.drawRect(
      box,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, .12),
          radius: .95,
          colors: [Color(0xFF2346D6), Color(0xFF122A97), Color(0xFF0A1758)],
          stops: [0, .5, 1],
        ).createShader(box),
    );
    const cell = 11.0;
    final mid = Offset(s.width / 2, s.height * .56), far = s.longestSide * .62;
    final small = <Offset>[], big = <Offset>[];
    var row = 0;
    for (var y = 0.0; y < s.height + cell; y += cell * .866, row++) {
      for (var x = row.isEven ? 0.0 : cell / 2; x < s.width + cell; x += cell) {
        final d = (Offset(x, y) - mid).distance / far;
        if (d > .92) continue;
        (d > .55 ? small : big).add(Offset(x, y));
      }
    }
    final p = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..strokeCap = StrokeCap.round;
    c
      ..drawPoints(ui.PointMode.points, small, p..strokeWidth = 1.5)
      ..drawPoints(ui.PointMode.points, big, p..strokeWidth = 2.6);
  }

  @override
  bool shouldRepaint(_GroundPainter o) => false;
}

/// The botnet in the middle of the tree. It powers every action on a target.
class _CoreButton extends ConsumerWidget {
  const _CoreButton(this.w);
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(tickProvider), c = w.cycles(now);
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      label:
          'Botnet, ${c.floor()} of ${w.cycleCap.round()} cycles, ${w.nodes.length} node${w.nodes.length == 1 ? '' : 's'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/research/botnet');
        },
        child: ExcludeSemantics(
          child: CustomPaint(
            painter: RingPainter(
              fill: c / w.cycleCap,
              heat: w.heat(now) / 100,
              color: l.text,
              back: l.raised,
              face: const Color(0xFF0A1758),
              parts: 24,
              thick: 15,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${c.floor()}', textScaler: TextScaler.noScaling, style: l.title(56)),
                Text(
                  'cycles',
                  textScaler: TextScaler.noScaling,
                  style: Type.body(24, l.mute, 560).copyWith(height: 1),
                ),
              ],
            ),
          ),
        ),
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
    final l = Look.of(context), all = abilities.where((a) => a.branch == b);
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: branchEnd(b), width: 290, height: 84),
      child: IgnorePointer(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              b.label,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: 'Archivo',
                fontVariations: const [FontVariation('wdth', 100), FontVariation('wght', 760)],
                fontSize: 38,
                height: 1.05,
                color: b.color,
              ),
            ),
            Text(
              '${all.where((a) => w.unlocked.contains(a.id)).length} of ${all.length}',
              textScaler: TextScaler.noScaling,
              style: Type.body(26, l.mute, 560).copyWith(height: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node(
    this.a, {
    required this.state,
    required this.picked,
    required this.view,
    required this.flow,
    required this.burst,
    required this.onTap,
  });
  final Ability a;
  final _State state;
  final bool picked;
  final TransformationController view;
  final ValueNotifier<double> flow;
  final Animation<double>? burst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: picked,
      label:
          '${a.name}, ${switch (state) {
            _State.got => 'unlocked',
            _State.ready => 'ready to unlock',
            _ => 'locked',
          }}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            children: [
              SizedBox.square(
                dimension: 104,
                child: CustomPaint(
                  painter: _HexPainter(a.branch.color, state, picked, flow, burst),
                  child: Center(
                    child: Icon(
                      abilityIcon(a),
                      size: 44,
                      color: switch (state) {
                        _State.got => const Color(0xFF0E1F78),
                        _State.ready => l.text,
                        _State.near => l.mute,
                        _State.far => l.mute.withValues(alpha: .62),
                      },
                    ),
                  ),
                ),
              ),
              // Names appear once they are large enough to read.
              AnimatedBuilder(
                animation: view,
                builder: (_, child) => AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: view.value.getMaxScaleOnAxis() > .6 ? 1 : 0,
                  child: child,
                ),
                child: DecoratedBox(
                  // Wires pass behind the name, not through it.
                  decoration: BoxDecoration(
                    color: const Color(0xD91A35AE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    child: Text(
                      a.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      textScaler: TextScaler.noScaling,
                      style: Type.body(
                        16.5,
                        state == _State.far ? l.mute : l.text,
                        620,
                      ).copyWith(height: 1.08),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
      (Branch.botnet, 0, _) => Icons.hub_sharp,
      (Branch.botnet, 1, -1) => Icons.storage_sharp,
      (Branch.botnet, 1, _) => Icons.speed_sharp,
      (Branch.botnet, 2, _) => Icons.nights_stay_sharp,
      (Branch.botnet, _, _) => Icons.blur_on_sharp,
      (Branch.hacking, _, _) => Icons.radar_sharp,
      (Branch.vehicles, 0, _) => Icons.two_wheeler_sharp,
      (Branch.vehicles, 1, -1) => Icons.local_shipping_sharp,
      (Branch.vehicles, 1, _) => Icons.sell_sharp,
      (Branch.vehicles, _, _) => Icons.bolt_sharp,
      (Branch.scouting, 0, _) => Icons.explore_sharp,
      (Branch.scouting, 1, -1) => Icons.photo_camera_sharp,
      (Branch.scouting, 1, _) => Icons.wifi_tethering_sharp,
      (Branch.scouting, _, _) => Icons.map_sharp,
      (Branch.followers, 0, _) => Icons.campaign_sharp,
      (Branch.followers, 1, -1) => Icons.trending_up_sharp,
      (Branch.followers, 1, _) => Icons.payments_sharp,
      (Branch.followers, _, _) => Icons.newspaper_sharp,
      (Branch.circuits, 0, _) => Icons.timer_sharp,
      (Branch.circuits, 1, -1) => Icons.tips_and_updates_sharp,
      (Branch.circuits, 1, _) => Icons.hourglass_bottom_sharp,
      (Branch.circuits, _, _) => Icons.build_sharp,
    };

Path _hex(Offset c, double r) {
  // Rounded corners: each one is cut and joined by a curve.
  Offset at(int i) {
    final a = i * math.pi / 3 - math.pi / 2;
    return c + Offset(math.cos(a), math.sin(a)) * r;
  }

  final p = Path();
  for (var i = 0; i < 6; i++) {
    final o = at(i), from = Offset.lerp(o, at(i - 1), .2)!, to = Offset.lerp(o, at(i + 1), .2)!;
    i == 0 ? p.moveTo(from.dx, from.dy) : p.lineTo(from.dx, from.dy);
    p.quadraticBezierTo(o.dx, o.dy, to.dx, to.dy);
  }
  return p..close();
}

/// Unlocked: solid white. Ready: a bright ring that breathes. Next in line: a
/// plain ring. Further away: a dashed one.
class _HexPainter extends CustomPainter {
  _HexPainter(this.color, this.state, this.picked, this.flow, this.burst)
    : super(repaint: Listenable.merge([if (state == _State.ready) flow, ?burst]));
  final Color color;
  final _State state;
  final bool picked;
  final ValueNotifier<double> flow;
  final Animation<double>? burst;

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    // While it unlocks, the plate waits for the current, then pops in.
    final b = burst?.value ?? 1;
    final pop = b >= 1 ? 1.0 : Curves.easeOutBack.transform(((b - .30) / .25).clamp(0.0, 1.0));
    Paint ring(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    if (picked) c.drawPath(_hex(mid, 51), ring(const Color(0xFFFFFFFF), 3));
    final hex = _hex(mid, 43);
    switch (state) {
      case _State.got:
        if (pop < 1) {
          c
            ..drawPath(hex, Paint()..color = const Color(0xFF1B34A6))
            ..drawPath(hex, ring(color, 3.5));
        }
        if (pop > 0) c.drawPath(_hex(mid, 43 * pop), Paint()..color = const Color(0xFFFFFFFF));
      case _State.ready:
        final breath = .5 + .5 * math.sin(flow.value * 2.4);
        c
          ..drawPath(
            _hex(mid, 47 + breath * 3),
            Paint()
              ..color = color.withValues(alpha: .30 + .22 * breath)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
          )
          ..drawPath(hex, Paint()..color = const Color(0xFF2747C8))
          ..drawPath(hex, ring(color, 5));
      case _State.near:
        c
          ..drawPath(hex, Paint()..color = const Color(0xFF152C95))
          ..drawPath(hex, ring(const Color(0xFF8FA2F2), 2.5));
      case _State.far:
        c.drawPath(hex, Paint()..color = const Color(0xFF10237B));
        final dash = Path();
        for (final m in hex.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 13) {
            dash.addPath(m.extractPath(d, d + 7), Offset.zero);
          }
        }
        c.drawPath(dash, ring(const Color(0xFF5E75D8), 2.2));
    }
  }

  @override
  bool shouldRepaint(_HexPainter o) => o.state != state || o.picked != picked || o.burst != burst;
}

class _WebPainter extends CustomPainter {
  _WebPainter(this.flow, this.burst, this.bursting, this.unlocked)
    : super(repaint: Listenable.merge([flow, burst]));
  final ValueNotifier<double> flow;
  final Animation<double> burst;
  final String? bursting;
  final Set<String> unlocked;

  static Path _wire(Offset a, Offset b) {
    final h = (b.dy - a.dy) / 2;
    return Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(a.dx, a.dy + h, b.dx, b.dy - h, b.dx, b.dy);
  }

  @override
  void paint(Canvas c, Size size) {
    Paint line(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    for (final a in abilities) {
      final to = nodeAt(a), got = unlocked.contains(a.id);
      final from = [
        for (final n in a.needs) (nodeAt(abilityById[n]!), unlocked.contains(n)),
        if (a.needs.isEmpty) (_core + Offset((to.dx - _core.dx) * .18, (to.dy - _core.dy).sign * 96), true),
      ];
      for (final (start, open) in from) {
        final wire = _wire(start, to);
        if (!got) {
          c.drawPath(wire, line(open ? const Color(0xFF8FA2F2) : const Color(0xFF3F57C4), open ? 3.5 : 2.5));
          continue;
        }
        final m = wire.computeMetrics().first;
        if (a.id == bursting && burst.value < 1) {
          // The current runs up to the new node.
          final v = Curves.easeIn.transform((burst.value / .33).clamp(0.0, 1.0));
          c
            ..drawPath(wire, line(const Color(0xFF8FA2F2), 3.5))
            ..drawPath(m.extractPath(0, m.length * v), line(a.branch.color, 8));
          final tip = m.getTangentForOffset(m.length * v)?.position;
          if (tip != null && v < 1) c.drawCircle(tip, 11, Paint()..color = const Color(0xFFFFFFFF));
          continue;
        }
        c.drawPath(wire, line(a.branch.color, 6));
        final at = m
            .getTangentForOffset(((flow.value * .22 + a.y * .27 + a.x * .3) % 1) * m.length)
            ?.position;
        if (at != null) c.drawCircle(at, 5, Paint()..color = const Color(0xFFFFFFFF));
      }
    }
    final b = abilityById[bursting];
    final v = ((burst.value - .33) / .67).clamp(0.0, 1.0);
    if (b == null || v <= 0 || v >= 1) return;
    final at = nodeAt(b), e = Curves.easeOutCubic.transform(v);
    c
      ..drawPath(_hex(at, 46 + e * 110), line(b.branch.color.withValues(alpha: 1 - e), 10 * (1 - e) + 1))
      ..drawPath(_hex(at, 46 + e * 62), line(const Color(0xFFFFFFFF).withValues(alpha: 1 - e), 5));
    final spark = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 1 - e);
    for (var i = 0; i < 14; i++) {
      final a = i * 2.39996, r = 50 + e * (70 + (i % 4) * 26);
      c.drawCircle(at + Offset(math.cos(a), math.sin(a)) * r, (i.isEven ? 6 : 4) * (1 - e), spark);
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
    final l = Look.of(context), w = ref.watch(worldProvider);
    final block = ref.read(worldProvider.notifier).researchBlock(a);
    final got = w.unlocked.contains(a.id);
    final lesson = a.lesson != null && !w.lessons.contains(a.lesson) ? lessonById[a.lesson] : null;
    const short = Color(0xFFFFC2BD);
    Widget price(IconData icon, int need, int have, String unit) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 19, color: have >= need ? l.text : short),
        const SizedBox(width: 6),
        Text('$need $unit${need == 1 ? '' : 's'}', style: l.strong(15.5, have >= need ? l.text : short)),
      ],
    );
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0C1A63),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Color(0x66060D3A), blurRadius: 24, offset: Offset(0, -6))],
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.branch.label, style: Type.strong(14, a.branch.color)),
                    const SizedBox(height: 2),
                    Text(a.name, style: l.title(25)),
                  ],
                ),
              ),
              IconTap(Icons.close_sharp, 'Close', onTap: onClose, color: l.mute),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                Text(a.effect, style: l.strong(16.5)),
                const SizedBox(height: 4),
                Text(a.about, style: l.body(14.5, l.mute)),
                const SizedBox(height: 16),
                if (got)
                  Row(
                    children: [
                      Icon(Icons.check_circle_sharp, color: a.branch.color),
                      const SizedBox(width: 8),
                      Text('Working now', style: l.strong(16)),
                    ],
                  )
                else ...[
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      price(Icons.auto_awesome_sharp, a.cost, w.points, 'point'),
                      if (a.keys > 0) price(Icons.key_sharp, a.keys, w.keys, 'key'),
                      Text(block ?? 'Leaves you ${w.points - a.cost}', style: l.small(14.5)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (lesson != null && a.needs.every(w.unlocked.contains))
                    InkButton(
                      'Lesson: ${lesson.title}',
                      icon: Icons.menu_book_sharp,
                      wide: true,
                      onTap: () => context.push('/app/guide/${lesson.id}'),
                    )
                  else
                    HoldButton(
                      'Unlock ${a.name}',
                      color: a.branch.color,
                      onDone: block == null ? onUnlock : null,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
