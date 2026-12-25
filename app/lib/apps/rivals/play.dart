import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/people.dart';
import '../../core/model/events.dart';
import '../../core/model/puzzle.dart';
import '../../core/services/game.dart';
import '../../core/services/nearby.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/widgets.dart';
import 'duel.dart';

const blueSide = Color(0xFF1450C4), redSide = Color(0xFFD62A3E), bolt = Color(0xFFFFD62A);

enum Mode { same, near, crew }

/// The table: blue below, red above, lightning between them.
class DuelPage extends ConsumerStatefulWidget {
  const DuelPage({super.key, required this.mode, this.bot, this.name = 'Red'});
  final Mode mode;
  final Bot? bot;

  /// Who plays red.
  final String name;
  @override
  ConsumerState<DuelPage> createState() => _DuelPageState();
}

class _DuelPageState extends ConsumerState<DuelPage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_frame);
  Duel? _d;
  Duration _last = Duration.zero;
  double _count = 3, _think = 0, _rest = 0;
  bool _saved = false, _gone = false;
  Reward _pay = const Reward();
  final _r = math.Random();

  // Another phone.
  StreamSubscription<Map<String, Object?>>? _sub;
  late final int _lot = _r.nextInt(1 << 30);
  double _other = 0;
  bool _otherReady = false, _ready = false;

  /// The phone that dealt also says who was first, so both agree.
  bool _judge = false;
  late final Nearby _near;

  @override
  void initState() {
    super.initState();
    _near = ref.read(nearbyProvider.notifier);
    if (widget.mode == Mode.near) {
      _sub = _near.messages.listen(_hear);
      _near.send({'t': 'hi', 'n': _lot});
    } else {
      _d = Duel(_r.nextInt(1 << 30));
    }
    unawaited(_ticker.start());
  }

  @override
  void dispose() {
    _ticker.dispose();
    unawaited(_sub?.cancel());
    if (widget.mode == Mode.near) unawaited(Future(_near.stop));
    super.dispose();
  }

  void _hear(Map<String, Object?> m) {
    if (!mounted) return;
    switch (m['t']) {
      // The higher number deals. Said again in case the first one came early.
      case 'hi':
        final n = m['n'];
        if (n is! int || _d != null) return;
        if (_lot > n) {
          final seed = _r.nextInt(1 << 30);
          _near.send({'t': 'deal', 'seed': seed});
          _judge = true;
          _begin(seed);
        } else {
          _near.send({'t': 'hi', 'n': _lot});
        }
      case 'deal':
        if (m['seed'] case final int seed when _d == null) _begin(seed.abs() % (1 << 30));
      case 'live':
        if (m['v'] case final num v) setState(() => _other = v.toDouble().clamp(0, 1));
      case 'surge':
        if (_d case final d? when d.winner == null) {
          ref.wrong();
          setState(d.blue.struck);
          _tell();
        }
      case 'closed':
        if (_d case final d? when _judge && m['round'] == d.round && d.win(1)) {
          _near.send({'t': 'won', 'round': d.round, 'you': true});
          _decided();
        }
      case 'won':
        if (_d case final d? when !_judge && m['round'] == d.round && d.win(m['you'] == true ? 0 : 1)) {
          _decided();
        }
      case 'ready':
        _otherReady = true;
        _maybeNext();
    }
  }

  void _begin(int seed) => setState(() {
    _d = Duel(seed);
    _count = 3;
  });

  void _tell() {
    if (widget.mode == Mode.near) _near.send({'t': 'live', 'v': _d!.blue.share});
  }

  void _frame(Duration at) {
    final dt = _last == Duration.zero ? 0.0 : math.min(.05, (at - _last).inMicroseconds / 1e6);
    _last = at;
    final d = _d;
    if (d == null) return;
    d.step(dt);
    if (_count > 0) {
      final was = _count.ceil();
      _count -= dt * 1.4;
      if (_count.ceil() != was) _count <= 0 ? ref.thud() : ref.tick();
      setState(() {});
      return;
    }
    if (d.winner != null) {
      _rest += dt;
      if (_rest < 1.2 || dt > 0 && d.over) setState(() {});
      return;
    }
    if (widget.bot case final b?) {
      _think -= dt;
      if (_think <= 0) {
        _think = b.pace * (.6 + _r.nextDouble() * .8);
        d.red.mend();
        if (d.red.surges > 0 && _r.nextDouble() < b.nerve) {
          d.surge(fromBlue: false);
          ref.wrong();
        }
        if (d.check()) _decided();
      }
    }
    setState(() {});
  }

  bool get _open => _count <= 0 && _d?.winner == null;

  void _tap(Side s, int i) {
    if (!_open) return;
    ref.tick();
    final d = _d!;
    setState(() => s.tap(i));
    if (identical(s, d.blue)) _tell();
    if (widget.mode == Mode.near && !_judge) {
      if (d.blue.closed) _near.send({'t': 'closed', 'round': d.round});
    } else if (d.check()) {
      if (widget.mode == Mode.near) _near.send({'t': 'won', 'round': d.round, 'you': false});
      _decided();
    }
  }

  void _surge(bool blue) {
    final d = _d!;
    if (!_open || (blue ? d.blue : d.red).surges <= 0) return;
    ref.thud();
    if (widget.mode == Mode.near) {
      setState(() => d.blue.surges--);
      _near.send({'t': 'surge'});
    } else {
      setState(() => d.surge(fromBlue: blue));
    }
  }

  void _decided() {
    final d = _d!;
    _rest = 0;
    _ready = _otherReady = false;
    d.winner == 0 ? ref.well() : ref.wrong();
    if (d.over && !_saved) {
      _saved = true;
      final won = d.wins[0] == 2;
      _pay = switch (widget.mode) {
        Mode.crew => Reward(signal: won ? 15 : 5, scrip: won ? widget.bot!.pay : 5),
        // Real people are the better prize, but nobody has to lose on purpose.
        Mode.near => const Reward(signal: 20, scrip: 30),
        Mode.same => const Reward(signal: 10, scrip: 10),
      };
      unawaited(
        ref
            .read(worldProvider.notifier)
            .perform(
              Draft(Ev.duelDone, {
                'rival': widget.bot?.id ?? widget.name,
                'kind': widget.mode.name,
                'won': won,
                'blue': d.wins[0],
                'red': d.wins[1],
                'reward': _pay.toJson(),
              }),
            ),
      );
    }
    setState(() {});
  }

  void _next() {
    if (widget.mode == Mode.near) {
      _near.send({'t': 'ready'});
      setState(() => _ready = true);
      return _maybeNext();
    }
    setState(() {
      _d!.next();
      _count = 3;
    });
  }

  void _maybeNext() {
    if (!mounted || !_ready || !_otherReady) return;
    setState(() {
      _d!.next();
      _other = 0;
      _count = 3;
      _ready = _otherReady = false;
    });
  }

  void _leave() => context.go('/app/rivals');

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), d = _d;
    if (widget.mode == Mode.near) {
      ref.listen(nearbyProvider, (_, s) {
        if (s.link != Link.joined && !(_d?.over ?? false)) setState(() => _gone = true);
      });
    }
    if (d == null || _gone) {
      return AppPage(
        title: 'Rivals',
        child: Empty(
          _gone ? '${widget.name} has left' : 'Dealing the board',
          _gone ? 'The connection ended, so this duel does not count.' : 'Both phones get the same circuit.',
          action: 'Leave',
          onAction: _leave,
        ),
      );
    }
    final same = widget.mode == Mode.same, person = personById[widget.bot?.id];
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: TablePainter(at: same ? .5 : .415)),
        Column(
          children: [
            Expanded(
              flex: same ? 1 : 2,
              child: RotatedBox(
                quarterTurns: same ? 2 : 0,
                child: same
                    ? _Half(
                        d.red,
                        redSide,
                        d.wins[1],
                        onTap: (i) => _tap(d.red, i),
                        onSurge: () => _surge(false),
                      )
                    : _Other(
                        widget.mode == Mode.near ? null : d.red,
                        share: widget.mode == Mode.near ? _other : d.red.share,
                        wins: d.wins[1],
                        name: person?.name ?? widget.name,
                        face: Portrait(
                          person?.name ?? widget.name,
                          person?.color ?? blueSide,
                          id: person?.id,
                          size: 58,
                        ),
                      ),
              ),
            ),
            SizedBox(height: same ? 26 : 34),
            Expanded(
              flex: same ? 1 : 3,
              child: _Half(
                d.blue,
                blueSide,
                d.wins[0],
                onTap: (i) => _tap(d.blue, i),
                onSurge: () => _surge(true),
              ),
            ),
          ],
        ),
        if (_count > 0)
          IgnorePointer(
            child: Center(
              child: Text(
                '${_count.ceil()}',
                textScaler: TextScaler.noScaling,
                style: l.title(150, bolt).copyWith(shadows: const [Shadow(blurRadius: 22)]),
              ),
            ),
          ),
        if (_count > 0 && d.round == 0)
          Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconTap(Icons.close_sharp, 'Leave the duel', onTap: _leave),
            ),
          ),
        if (d.winner != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(d.round),
                tween: Tween(begin: .7, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: _Result(
                  title: d.over
                      ? (d.winner == 0 ? 'Blue wins' : '${same ? 'Red' : person?.name ?? widget.name} wins')
                      : 'Round ${d.round + 1} to ${d.winner == 0 ? 'blue' : 'red'}',
                  score: '${d.wins[0]} : ${d.wins[1]}',
                  color: d.winner == 0 ? blueSide : redSide,
                  about: d.over ? '+${_pay.scrip} scrip, ${_pay.signal} signal' : null,
                  go: d.over ? 'Again' : (_ready ? 'Waiting' : 'Next round'),
                  onGo: d.over
                      ? (widget.mode == Mode.near
                            ? null
                            : () => setState(() {
                                _d = Duel(_r.nextInt(1 << 30));
                                _saved = false;
                                _count = 3;
                              }))
                      : (_ready ? null : _next),
                  onLeave: _leave,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.title,
    required this.score,
    required this.color,
    required this.go,
    required this.onGo,
    required this.onLeave,
    this.about,
  });
  final String title, score, go;
  final String? about;
  final Color color;
  final VoidCallback? onGo;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(26, 20, 26, 22),
      decoration: ShapeDecoration(
        color: const Color(0xFF0C1330),
        shape: SlantBorder(14, side: BorderSide(color: color, width: 6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, textAlign: TextAlign.center, style: l.title(28)),
          Text(score, textScaler: TextScaler.noScaling, style: l.title(70, bolt)),
          if (about != null) Text(about!, style: l.strong(15)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: InkButton('Leave', quiet: true, wide: true, onTap: onLeave)),
              if (onGo != null || go == 'Waiting') ...[
                const SizedBox(width: 8),
                Expanded(child: InkButton(go, wide: true, onTap: onGo)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Red and blue ground with a zigzag of lightning between them.
class TablePainter extends CustomPainter {
  const TablePainter({this.at = .5});

  /// Where the lightning crosses, from the top.
  final double at;

  @override
  void paint(Canvas c, Size s) {
    final y = s.height * at, h = math.min(34.0, s.height * .07);
    List<Offset> zig(double d) => [
      Offset(0, y - h * .6 + d),
      Offset(s.width * .3, y - h * .1 + d),
      Offset(s.width * .26, y + h * .35 + d),
      Offset(s.width * .62, y - h * .35 + d),
      Offset(s.width * .58, y + h * .1 + d),
      Offset(s.width, y + h * .6 + d),
    ];
    final mid = zig(0);
    c
      ..drawRect(Offset.zero & s, Paint()..color = redSide)
      ..drawPath(
        Path()..addPolygon([...mid, Offset(s.width, s.height), Offset(0, s.height)], true),
        Paint()..color = blueSide,
      )
      ..drawPath(Path()..addPolygon([...zig(-5), ...zig(5).reversed], true), Paint()..color = bolt);
  }

  @override
  bool shouldRepaint(TablePainter o) => o.at != at;
}

/// A board with its surge button.
class _Half extends StatelessWidget {
  const _Half(this.s, this.color, this.wins, {required this.onTap, required this.onSurge});
  final Side s;
  final Color color;
  final int wins;
  final ValueChanged<int> onTap;
  final VoidCallback onSurge;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), can = s.surges > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(aspectRatio: 1, child: BoardView(s, color, onTap: onTap)),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 70,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 2; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Icon(
                        Icons.bolt_sharp,
                        size: 32,
                        color: i < wins ? bolt : const Color(0x40000000),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Semantics(
                    container: true,
                    button: true,
                    enabled: can,
                    label: 'Surge, ${s.surges} ready. Turns two tiles of the other side',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: onSurge,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 70,
                        height: 78,
                        decoration: ShapeDecoration(
                          color: can ? bolt : const Color(0x33000000),
                          shape: const SlantBorder(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.flash_on_sharp,
                              size: 34,
                              color: can ? const Color(0xFF14183A) : const Color(0x66FFFFFF),
                            ),
                            Text(
                              can ? '${s.surges}' : 'Surge',
                              textScaler: TextScaler.noScaling,
                              style: l.strong(
                                can ? 17 : 13,
                                can ? const Color(0xFF14183A) : const Color(0x99FFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The other side when it is somebody else's phone, or a player of the crew.
class _Other extends StatelessWidget {
  const _Other(this.s, {required this.share, required this.wins, required this.name, required this.face});
  final Side? s;
  final double share;
  final int wins;
  final String name;
  final Widget face;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: box.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      face,
                      const SizedBox(height: 8),
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.title(22)),
                      Row(
                        children: [
                          for (var i = 0; i < 2; i++)
                            Icon(
                              Icons.bolt_sharp,
                              size: 26,
                              color: i < wins ? bolt : const Color(0x40000000),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Meter(
                        share,
                        color: bolt,
                        track: const Color(0x40000000),
                        height: 10,
                        label: '$name has current on',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (s case final s?) ...[
            const SizedBox(width: 16),
            AspectRatio(aspectRatio: 1, child: BoardView(s, redSide)),
          ],
        ],
      ),
    );
  }
}

class BoardView extends StatelessWidget {
  const BoardView(this.s, this.color, {super.key, this.onTap});
  final Side s;
  final Color color;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final n = s.p.size, hsl = HSLColor.fromColor(color), hit = s.shock < .45;
    final back = hsl.withLightness(hsl.lightness * .42).toColor();
    final still = MediaQuery.disableAnimationsOf(context);
    return Transform.translate(
      offset: hit && !still ? Offset(math.sin(s.shock * 60) * 5 * (1 - s.shock / .45), 0) : Offset.zero,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: hit ? bolt : const Color(0x33000000),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            for (var y = 0; y < n; y++)
              Expanded(
                child: Row(
                  children: [
                    for (var x = 0; x < n; x++)
                      Expanded(
                        child: () {
                          final i = y * n + x, live = s.live.contains(i);
                          final tile = Padding(
                            padding: const EdgeInsets.all(1.5),
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(5)),
                              child: AnimatedRotation(
                                turns: (s.turns[i] ?? 0) / 4,
                                duration: Duration(milliseconds: still ? 0 : 120),
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _WirePainter(s.dealt(i), i == s.p.source, live),
                                ),
                              ),
                            ),
                          );
                          if (onTap == null) return ExcludeSemantics(child: tile);
                          return Semantics(
                            container: true,
                            button: true,
                            label: 'Tile ${y + 1}, ${x + 1}${live ? ', live' : ''}',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (_) => onTap!(i),
                              child: tile,
                            ),
                          );
                        }(),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  _WirePainter(this.t, this.source, this.live);
  final int t;
  final bool source, live;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), w = s.shortestSide * .2;
    final p = Paint()
      ..color = live ? bolt : const Color(0x80FFFFFF)
      ..strokeWidth = w;
    for (final (bit, to) in [
      (up, Offset(m.dx, 0)),
      (right, Offset(s.width, m.dy)),
      (down, Offset(m.dx, s.height)),
      (left, Offset(0, m.dy)),
    ]) {
      if (t & bit != 0) c.drawLine(m, to, p);
    }
    if (source) {
      c
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromCircle(center: m, radius: w * 1.55), Radius.circular(w * .4)),
          Paint()..color = const Color(0xFFFFFFFF),
        )
        ..drawPath(
          Path()..addPolygon([
            m + Offset(w * .35, -w * 1.15),
            m + Offset(-w * .7, w * .2),
            m + Offset(-w * .05, w * .2),
            m + Offset(-w * .35, w * 1.15),
            m + Offset(w * .7, -w * .2),
            m + Offset(w * .05, -w * .2),
          ], true),
          Paint()..color = const Color(0xFF14183A),
        );
    } else if (const {up, right, down, left}.contains(t)) {
      c.drawCircle(m, w * 1.35, Paint()..color = live ? bolt : const Color(0xFFB8BED6));
      c.drawCircle(m, w * .8, Paint()..color = live ? const Color(0xFFFFFFFF) : const Color(0xFF3A3F5C));
    } else {
      c.drawCircle(m, w * .5, p);
    }
  }

  @override
  bool shouldRepaint(_WirePainter o) => o.live != live || o.t != t;
}
