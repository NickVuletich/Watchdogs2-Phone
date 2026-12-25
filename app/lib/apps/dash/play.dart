import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'course.dart';
import 'dash.dart';
import 'street_view.dart';

enum _Stage { ready, running, paused, done }

/// One run, from the count to the result.
class PlayPage extends ConsumerStatefulWidget {
  const PlayPage(this.course, {super.key});
  final Course course;
  @override
  ConsumerState<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends ConsumerState<PlayPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_frame);
  Run? _run;
  _Stage _stage = _Stage.ready;
  Duration _last = Duration.zero;
  double _t = 0, _count = 3;
  int _before = 0;
  Reward _pay = const Reward();

  /// Words that fly up when something is picked up.
  final _pops = <({String text, Color color, double at})>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _before = ref.read(worldProvider).best(ref.read(worldProvider).runs, 'score', course: widget.course.id);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed && _stage == _Stage.running) _pause();
  }

  void _begin(Town town) {
    setState(() {
      _run = Run(town, ref.read(clockProvider)().millisecondsSinceEpoch & 0xffffff);
      _stage = _Stage.running;
      _count = 3;
      _pops.clear();
    });
    _go();
  }

  void _go() {
    _last = Duration.zero;
    if (!_ticker.isActive) unawaited(_ticker.start());
  }

  void _pause() {
    _ticker.stop();
    setState(() => _stage = _Stage.paused);
  }

  void _frame(Duration at) {
    final dt = _last == Duration.zero ? 0.0 : math.min(.05, (at - _last).inMicroseconds / 1e6);
    _last = at;
    _t += dt;
    final run = _run!;
    if (_count > 0) {
      final was = _count.ceil();
      _count -= dt * 1.4;
      if (_count.ceil() != was) _count <= 0 ? ref.thud() : ref.tick();
      return setState(() {});
    }
    final was = run.factor;
    for (final got in run.step(dt)) {
      switch (got) {
        case Loot.chip:
          ref.tick();
          if (run.factor > was) _pops.add((text: 'Times ${run.factor}', color: roadYellow, at: _t));
        case Loot.time:
          ref.thud();
          _pops.add((text: '4 seconds more', color: roadTeal, at: _t));
        case Loot.bad:
          ref.wrong();
          _pops.add((text: 'Static, 3 seconds less', color: roadRed, at: _t));
      }
    }
    _pops.removeWhere((p) => _t - p.at > 1.1);
    if (run.over) return _finish(run);
    setState(() {});
  }

  void _finish(Run run) {
    _ticker.stop();
    ref.slam();
    final game = ref.read(worldProvider.notifier);
    _pay = game.scorePay(run.score);
    unawaited(
      game.perform(
        Draft(Ev.runDone, {
          'course': widget.course.id,
          'score': run.score,
          'chips': run.chips,
          'metres': run.metres.round(),
          'seconds': run.seconds.round(),
          'reward': _pay.toJson(),
        }),
      ),
    );
    setState(() => _stage = _Stage.done);
  }

  void _wish(int side) {
    if (_stage != _Stage.running) return;
    ref.tick();
    setState(() => _run!.wish = side);
  }

  void _back() {
    if (_stage != _Stage.running) return;
    ref.thud();
    setState(() => _run!.turnBack());
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), town = ref.watch(townProvider(widget.course.id));
    if (town == null) return ColoredBox(color: l.ground);
    final run = _run ??= Run(town, 1), calm = !canMove(context, ref);
    return GestureDetector(
      onPanEnd: (d) {
        final v = d.velocity.pixelsPerSecond;
        if (v.distance < 120) return;
        if (v.dx.abs() > v.dy.abs()) {
          _wish(v.dx > 0 ? 1 : -1);
        } else if (v.dy > 0) {
          _back();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: StreetPainter(run, _t, calm: calm)),
          if (_stage != _Stage.done) _Hud(run, town),
          for (final p in _pops)
            Align(
              alignment: Alignment(0, -.12 - (_t - p.at) * .35),
              child: Opacity(
                opacity: (1.6 - (_t - p.at) * 1.5).clamp(0, 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xB3000000),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    child: Text(p.text, style: l.title(24, p.color)),
                  ),
                ),
              ),
            ),
          if (_stage == _Stage.running && _count > 0)
            Center(
              child: Text(
                '${_count.ceil()}',
                style: l.title(170).copyWith(shadows: const [Shadow(blurRadius: 24)]),
              ),
            ),
          if (_stage == _Stage.running)
            Positioned(
              left: 14,
              right: 14,
              bottom: 16,
              child: _Pad(
                run,
                onTurn: _wish,
                onBack: _back,
                onSprint: (on) => run.sprinting = on,
                onPause: _pause,
              ),
            ),
          if (_stage != _Stage.running)
            Positioned(
              left: 14,
              right: 14,
              bottom: 16,
              child: _Card(
                stage: _stage,
                course: widget.course,
                run: run,
                before: _before,
                pay: _pay,
                onStart: () {
                  _before = math.max(_before, _stage == _Stage.done ? run.score : 0);
                  _begin(town);
                },
                onResume: () {
                  setState(() => _stage = _Stage.running);
                  _go();
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud(this.run, this.town);
  final Run run;
  final Town town;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), late = run.left < 10;
    const dark = [Shadow(color: Color(0xAA000000), blurRadius: 10)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${run.left.ceil()}',
                    style: l.title(62, late ? roadRed : l.text).copyWith(shadows: dark, height: 1),
                  ),
                  Text(grouped(run.score), style: l.title(28, roadYellow).copyWith(shadows: dark)),
                  if (run.factor > 1)
                    Text('Times ${run.factor}', style: l.strong(16).copyWith(shadows: dark)),
                ],
              ),
            ),
          ),
          Container(
            width: 104,
            height: 104,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xCC14171F),
              border: Border.all(color: l.text, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
            ),
            child: CustomPaint(
              painter: PlanPainter(town, run: run, reach: 260, road: const Color(0xFF7D8597)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad(
    this.run, {
    required this.onTurn,
    required this.onBack,
    required this.onSprint,
    required this.onPause,
  });
  final Run run;
  final ValueChanged<int> onTurn;
  final VoidCallback onBack, onPause;
  final ValueChanged<bool> onSprint;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), turns = [for (final e in run.exits) e.turn];
    Widget arrow(int side) {
      final can = turns.any((t) => t * side > .35), on = run.wish == side;
      return Semantics(
        container: true,
        button: true,
        selected: on,
        label: side < 0 ? 'Turn left' : 'Turn right',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => onTurn(on ? 0 : side),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: on ? l.accent : const Color(0xCC1B1E25),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? const Color(0xFF17191D) : l.line, width: 3),
            ),
            child: Icon(
              side < 0 ? Icons.turn_left_sharp : Icons.turn_right_sharp,
              size: 50,
              color: on ? const Color(0xFF17191D) : l.text.withValues(alpha: can ? 1 : .35),
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        arrow(-1),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconTap(
                    Icons.u_turn_left_sharp,
                    'Turn round',
                    onTap: onBack,
                    fill: const Color(0xCC1B1E25),
                    color: l.text,
                  ),
                  const SizedBox(width: 12),
                  IconTap(
                    Icons.pause_sharp,
                    'Pause',
                    onTap: onPause,
                    fill: const Color(0xCC1B1E25),
                    color: l.text,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Semantics(
                container: true,
                button: true,
                label: 'Sprint. Press and hold',
                value: '${(run.sprint * 100).round()}%',
                excludeSemantics: true,
                child: Listener(
                  onPointerDown: (_) => onSprint(true),
                  onPointerUp: (_) => onSprint(false),
                  onPointerCancel: (_) => onSprint(false),
                  child: Container(
                    height: 58,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xCC1B1E25),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: l.line, width: 3),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: run.sprint,
                          child: ColoredBox(color: run.sprinting ? l.accent : const Color(0xFF8B6F14)),
                        ),
                        Center(
                          child: FittedBox(
                            child: Text(
                              'Sprint',
                              style: l.title(20, run.sprinting ? const Color(0xFF17191D) : l.text),
                            ),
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
        const SizedBox(width: 10),
        arrow(1),
      ],
    );
  }
}

/// Before, between and after.
class _Card extends StatelessWidget {
  const _Card({
    required this.stage,
    required this.course,
    required this.run,
    required this.before,
    required this.pay,
    required this.onStart,
    required this.onResume,
  });
  final _Stage stage;
  final Course course;
  final Run run;
  final int before;
  final Reward pay;
  final VoidCallback onStart, onResume;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    Widget key(Color c, IconData i, String text) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            child: Icon(i, size: 20, color: const Color(0xFF17191D)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: l.body(15.5))),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: l.ground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: l.accent, width: 4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (stage) {
          _Stage.done => [
            Text(run.score > before ? 'New best' : 'Time is up', style: l.title(22, l.accent)),
            Text(grouped(run.score), style: l.title(66)),
            const SizedBox(height: 6),
            Fact('Best before', before == 0 ? 'None' : grouped(before)),
            Fact('Chips', '${run.chips}, longest chain ${run.bestChain}'),
            Fact('Distance', distanceText(run.metres)),
            Fact('Paid', '${pay.scrip} scrip, ${pay.signal} signal'),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: InkButton('Streets', quiet: true, wide: true, onTap: () => context.go('/app/dash')),
                ),
                const SizedBox(width: 10),
                Expanded(child: InkButton('Again', wide: true, onTap: onStart)),
              ],
            ),
          ],
          _Stage.paused => [
            Text('Paused', style: l.title(34)),
            const SizedBox(height: 14),
            InkButton('Go on', icon: Icons.play_arrow_sharp, wide: true, onTap: onResume),
            const SizedBox(height: 10),
            InkButton('Leave this run', quiet: true, wide: true, onTap: () => context.go('/app/dash')),
          ],
          _ => [
            Text(course.name, style: l.title(30)),
            const SizedBox(height: 4),
            key(roadYellow, Icons.circle, 'Chips. Six in a row raise what they are worth.'),
            key(roadTeal, Icons.timer_sharp, 'Clocks give four seconds.'),
            key(roadRed, Icons.blur_on_sharp, 'Static takes three, and your chain.'),
            key(const Color(0xFFFFFFFF), Icons.swipe_sharp, 'Swipe to the side to turn, down to turn round.'),
            const SizedBox(height: 16),
            InkButton('Run', icon: Icons.directions_run_sharp, wide: true, onTap: onStart),
          ],
        },
      ),
    );
  }
}
