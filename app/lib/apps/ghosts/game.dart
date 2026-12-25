import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/actions.dart';
import '../../core/services/camera.dart';
import '../../core/services/game.dart';
import '../../core/services/motion.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'hunt.dart';
import 'scene.dart';

/// The hunt: the camera behind, phantoms in front. The phone knows its
/// direction but not where it stands, so they keep theirs and only come closer.
class HuntPage extends ConsumerStatefulWidget {
  const HuntPage({super.key});
  @override
  ConsumerState<HuntPage> createState() => _HuntPageState();
}

class _HuntPageState extends ConsumerState<HuntPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_frame);
  late Hunt _h = Hunt(ref.read(clockProvider)().millisecondsSinceEpoch);
  CameraController? _camera;
  bool _looked = false, _paused = false, _done = false;
  Duration _last = Duration.zero;
  double _t = 0, _roll = 0;
  Push? _down;
  DateTime? _spun;
  bool _sensed = false;
  final _throws = <({Offset at, double since, bool hit})>[];
  final _words = <({String text, Color color, Offset at, double since})>[];
  int _before = 0;
  Reward _pay = const Reward();
  Size _size = const Size(400, 800);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _before = ref.read(worldProvider).best(ref.read(worldProvider).hunts, 'score');
    unawaited(_open());
    unawaited(_ticker.start());
    ref
      ..listenManual(gravityProvider, (_, g) => _lean(g.value))
      ..listenManual(spinProvider, (_, g) => _spin(g.value));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    unawaited(_camera?.dispose());
    super.dispose();
  }

  Future<void> _open() async {
    CameraController? c;
    try {
      final all = await ref.read(camerasProvider)();
      final back =
          all.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull ?? all.firstOrNull;
      if (back != null) {
        c = CameraController(back, ResolutionPreset.high, enableAudio: false);
        await c.initialize();
      }
    } on Object {
      // Not allowed, or none here. The drawn room takes its place.
      await c?.dispose();
      c = null;
    }
    if (!mounted) return unawaited(c?.dispose());
    setState(() {
      _camera = c;
      _looked = true;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      if (_camera == null && _looked) unawaited(_open());
    } else if (s == AppLifecycleState.inactive || s == AppLifecycleState.paused) {
      if (!_done) _pause();
      final c = _camera;
      if (c != null) {
        setState(() => _camera = null);
        unawaited(c.dispose());
      }
    }
  }

  void _lean(Push? g) {
    if (g == null) return;
    final n = math.sqrt(g.x * g.x + g.y * g.y + g.z * g.z);
    if (n < 1) return;
    _down = (x: g.x / n, y: g.y / n, z: g.z / n);
    // Up and down come from gravity, which never drifts.
    final want = math.asin((-g.z / n).clamp(-1.0, 1.0));
    _h.pitch += (want - _h.pitch) * (_sensed ? .18 : 1);
    _roll += ((leanOf(g) ?? _roll) - _roll) * .18;
    _sensed = true;
  }

  void _spin(Push? w) {
    final up = _down,
        now = DateTime.now(),
        dt = _spun == null ? 0.0 : now.difference(_spun!).inMicroseconds / 1e6;
    _spun = now;
    if (w == null || up == null || dt > .2 || _paused) return;
    _h.yaw -= (w.x * up.x + w.y * up.y + w.z * up.z) * dt;
  }

  void _pause() {
    if (_paused) return;
    _ticker.stop();
    setState(() => _paused = true);
  }

  void _resume() {
    _last = Duration.zero;
    unawaited(_ticker.start());
    setState(() => _paused = false);
  }

  void _frame(Duration at) {
    final dt = _last == Duration.zero ? 0.0 : math.min(.05, (at - _last).inMicroseconds / 1e6);
    _last = at;
    _t += dt;
    if (!_done && _looked) {
      for (final n in _h.step(dt)) {
        if (n == News.bitten) ref.wrong();
        if (n == News.wave) {
          ref.thud();
          _words.add((
            text: _h.wave % 5 == 0 ? 'A howler' : 'Wave ${_h.wave}',
            color: const Color(0xFFFFFFFF),
            at: Offset(_size.width / 2, _size.height * .3),
            since: _h.time,
          ));
        }
      }
      _throws.removeWhere((n) => _h.time - n.since > .3);
      _words.removeWhere((n) => _h.time - n.since > 1.3);
      if (_h.over) _finish();
    }
    if (_done) _h.hurt += dt;
    setState(() {});
  }

  void _finish() {
    _done = true;
    ref.slam();
    final game = ref.read(worldProvider.notifier);
    _pay = game.scorePay(_h.score, per: 30);
    unawaited(
      game.perform(
        Draft(Ev.huntDone, {
          'score': _h.score,
          'wave': _h.wave,
          'hits': _h.total,
          'shots': _h.shots,
          'kinds': {for (final e in _h.caught.entries) e.key.name: e.value},
          'reward': _pay.toJson(),
        }),
      ),
    );
  }

  Gaze get _view => Gaze(_size, _h.yaw, _h.pitch, _roll);

  void _tap(Offset at) {
    if (_paused || _done) return;
    final v = _view;
    // Straight at the finger, or else at the middle of the screen.
    var (y, p) = v.aim(at);
    final near = _h.phantoms.any((g) {
      final q = g.caught ? null : v.place(g.yaw, g.pitch);
      return q != null && (q - at).distance < g.kind.size * .55 / g.far * v.focal + v.focal * .055;
    });
    final to = near ? at : _size.center(Offset.zero);
    if (!near) (y, p) = v.aim(to);
    final news = _h.fire(y, p);
    if (news == null) return ref.tick();
    _throws.add((at: to, since: _h.time, hit: news != News.miss));
    switch (news) {
      case News.caught:
        ref.thud();
        _words.add((
          text: _h.chain > 1 ? '${_h.chain} in a row' : 'Got it',
          color: teal,
          at: to - const Offset(0, 40),
          since: _h.time,
        ));
      case News.struck:
        ref.thud();
      default:
        ref.tick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), calm = !canMove(context, ref);
    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        final v = _view, c = _camera;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (c != null && c.value.isInitialized && c.value.previewSize != null)
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: c.value.previewSize!.height,
                    height: c.value.previewSize!.width,
                    child: CameraPreview(c),
                  ),
                ),
              )
            else
              CustomPaint(painter: RoomPainter(v, _t)),
            Semantics(
              container: true,
              button: true,
              label: 'The hunt. Throws the net at the middle of the screen',
              onTap: () => _tap(_size.center(Offset.zero)),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _tap(d.localPosition),
                onPanUpdate: (d) {
                  _h.yaw -= d.delta.dx / v.focal;
                  if (!_sensed) _h.pitch = (_h.pitch + d.delta.dy / v.focal).clamp(-1.1, 1.1);
                },
                child: CustomPaint(
                  painter: HuntPainter(_h, v, throws: _throws, calm: calm),
                  foregroundPainter: _done ? null : _SightPainter(_h, v),
                ),
              ),
            ),
            for (final w in _words)
              Positioned(
                left: w.at.dx - 150,
                width: 300,
                top: w.at.dy - 20 - (_h.time - w.since) * 46,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (1.6 - (_h.time - w.since) * 1.3).clamp(0, 1),
                    child: Text(
                      w.text,
                      textAlign: TextAlign.center,
                      style: l
                          .title(w.text.startsWith('W') || w.text.startsWith('A ') ? 44 : 22, w.color)
                          .copyWith(shadows: const [Shadow(blurRadius: 12)]),
                    ),
                  ),
                ),
              ),
            if (!_done) Positioned(left: 16, right: 10, top: 12, child: _Top(_h, onPause: _pause)),
            if (!_done && !_paused)
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: IgnorePointer(
                  child: Column(
                    children: [
                      CustomPaint(size: const Size.square(104), painter: _RadarPainter(_h)),
                      if (!_sensed && _looked && _h.wave <= 1) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Drag to look round',
                          style: l.strong(15).copyWith(shadows: const [Shadow(blurRadius: 8)]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (_paused || _done)
              Positioned(
                left: 16,
                right: 16,
                bottom: 18,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                  decoration: BoxDecoration(
                    color: l.ground.withValues(alpha: .94),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_done) ...[
                        Text(_h.score > _before ? 'New best' : 'They got you', style: l.title(23, l.accent)),
                        Text(grouped(_h.score), style: l.title(66)),
                        const SizedBox(height: 6),
                        Fact('Best before', _before == 0 ? 'None' : grouped(_before)),
                        Fact('Caught', '${_h.total} in ${_h.wave} wave${_h.wave == 1 ? '' : 's'}'),
                        Fact(
                          'Aim',
                          _h.shots == 0
                              ? 'No throws'
                              : '${(_h.hits / _h.shots * 100).round()}% of ${_h.shots}',
                        ),
                        Fact('Paid', '${_pay.scrip} scrip, ${_pay.signal} signal'),
                      ] else
                        Text('Paused', style: l.title(36)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: InkButton(
                              'Leave',
                              quiet: true,
                              wide: true,
                              onTap: () => context.go('/app/ghosts'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkButton(
                              _done ? 'Again' : 'Go on',
                              wide: true,
                              onTap: () {
                                if (!_done) return _resume();
                                setState(() {
                                  _before = math.max(_before, _h.score);
                                  _h = Hunt(ref.read(clockProvider)().millisecondsSinceEpoch)..yaw = _h.yaw;
                                  _throws.clear();
                                  _words.clear();
                                  _done = false;
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Top extends StatelessWidget {
  const _Top(this.h, {required this.onPause});
  final Hunt h;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    const dark = [Shadow(color: Color(0xAA000000), blurRadius: 10)];
    return Row(
      children: [
        Semantics(
          label: '${h.hearts} hearts left',
          child: Row(
            children: [
              for (var i = 0; i < 3; i++)
                Icon(
                  Icons.favorite_sharp,
                  size: 30,
                  color: i < h.hearts ? pink : const Color(0x66000000),
                  shadows: dark,
                ),
            ],
          ),
        ),
        const Spacer(),
        Text(grouped(h.score), style: l.title(34).copyWith(shadows: dark)),
        const SizedBox(width: 6),
        IconTap(Icons.pause_sharp, 'Pause', onTap: onPause, size: 28),
      ],
    );
  }
}

/// The sight in the middle, with how many nets are ready, and arrows to
/// phantoms outside the picture.
class _SightPainter extends CustomPainter {
  _SightPainter(this.h, this.v);
  final Hunt h;
  final Gaze v;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = 34.0;
    final p = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    c.drawCircle(m, 2.5, Paint()..color = const Color(0xFFFFFFFF));
    for (var i = 0; i < 6; i++) {
      final full = (h.charge * 6 - i).clamp(0.0, 1.0);
      final from = -math.pi / 2 + i * math.pi / 3 + .1;
      c.drawArc(
        Rect.fromCircle(center: m, radius: r),
        from,
        math.pi / 3 - .2,
        false,
        p..color = const Color(0x55FFFFFF),
      );
      if (full > 0) {
        c.drawArc(
          Rect.fromCircle(center: m, radius: r),
          from,
          (math.pi / 3 - .2) * full,
          false,
          p..color = teal,
        );
      }
    }
    for (final g in h.phantoms) {
      if (g.caught) continue;
      final at = v.place(g.yaw, g.pitch);
      if (at != null && (Offset.zero & s).inflate(-10).contains(at)) continue;
      final side = turnBetween(h.yaw, g.yaw) > 0 ? 1.0 : -1.0;
      final y = (at?.dy ?? s.height / 2).clamp(120.0, s.height - 190), x = side > 0 ? s.width - 16 : 16.0;
      final near = (1 - (g.far - 2) / 18).clamp(.25, 1.0), k = 9 + near * 12;
      c.drawPath(
        Path()..addPolygon([
          Offset(x, y),
          Offset(x - side * k, y - k * .8),
          Offset(x - side * k, y + k * .8),
        ], true),
        Paint()..color = colorOf(g.kind).withValues(alpha: .35 + near * .65),
      );
    }
  }

  @override
  bool shouldRepaint(_SightPainter o) => true;
}

/// Everyone round the player, from above.
class _RadarPainter extends CustomPainter {
  _RadarPainter(this.h);
  final Hunt h;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2;
    c
      ..drawCircle(m, r, Paint()..color = const Color(0xB3051A1E))
      ..drawArc(
        Rect.fromCircle(center: m, radius: r),
        -math.pi / 2 - .38,
        .76,
        true,
        Paint()..color = teal.withValues(alpha: .25),
      );
    final ring = Paint()
      ..color = teal.withValues(alpha: .6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    c
      ..drawCircle(m, r - 1, ring)
      ..drawCircle(m, r * .5, ring..strokeWidth = 1)
      ..drawCircle(m, 4, Paint()..color = const Color(0xFFFFFFFF));
    for (final g in h.phantoms) {
      if (g.caught) continue;
      final a = turnBetween(h.yaw, g.yaw), d = (g.far / 22).clamp(0.0, 1.0) * (r - 6);
      c.drawCircle(
        m + Offset(math.sin(a), -math.cos(a)) * d,
        g.kind == Kind.howler ? 8 : 5,
        Paint()..color = colorOf(g.kind),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter o) => true;
}
