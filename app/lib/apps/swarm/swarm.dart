import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/entities.dart';
import '../../core/content/research.dart';
import '../../core/model/modifiers.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class SwarmApp extends ConsumerStatefulWidget {
  const SwarmApp({super.key});
  @override
  ConsumerState<SwarmApp> createState() => _SwarmAppState();
}

class _SwarmAppState extends ConsumerState<SwarmApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    return AppPage(
      title: 'Swarm',
      color: Hue.dusk,
      sim: true,
      tabs: ['Pool', 'Nodes ${w.nodes.length}', 'Log'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: switch (_tab) {
        0 => _Pool(w, now),
        1 => _Nodes(w),
        _ => _Log(w),
      },
    );
  }
}

class _Pool extends StatelessWidget {
  const _Pool(this.w, this.now);
  final World w;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = w.cycles(now), heat = w.heat(now);
    final full = c >= w.cycleCap;
    final left = full ? 0 : ((w.cycleCap - c) / w.cycleRegen * 60).ceil();
    final heatColor = heat > 80
        ? Hue.alert
        : heat > 45
        ? Hue.brass
        : Hue.tide;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 300,
          child: SwarmCore(w, fill: c / w.cycleCap, value: c.floor()),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      full ? 'Full' : 'Full in ${mmss(Duration(seconds: left))}',
                      style: Type.strong(16),
                    ),
                  ),
                  Text('+${w.cycleRegen.toStringAsFixed(1)} a minute', style: Type.state(13, Hue.dusk)),
                ],
              ),
              const SizedBox(height: 8),
              Meter(c / w.cycleCap, color: Hue.dusk, height: 20, label: 'Cycles'),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: Text('Heat', style: Type.strong(16))),
                  Text('${heat.round()} of 100', style: Type.state(13, heatColor)),
                ],
              ),
              const SizedBox(height: 8),
              Meter(heat / 100, color: heatColor, height: 14, label: 'Heat'),
              const SizedBox(height: 6),
              Text(
                heat > 80
                    ? 'Everything costs double until heat is below 80.'
                    : 'Falls by 3 a minute. Above 80, every action costs double.',
                style: Type.body(13.5, Hue.mute),
              ),
              const Heading('Where capacity comes from'),
              const Fact('This phone', '40'),
              Fact('Research', '+${w.mods[Mod.swarmCap].round()}'),
              Fact(
                'Linked nodes',
                '+${w.nodes.keys.fold(0.0, (s, n) => s + (entityById[n]?.cap ?? 0)).round()}',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: InkButton(
                      'Find nodes',
                      color: Hue.tide,
                      wide: true,
                      onTap: () => context.push('/app/trace'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkButton(
                      'Research',
                      color: Hue.dusk,
                      wide: true,
                      onTap: () => context.push(
                        '/app/research/${abilities.firstWhere((a) => a.branch == Branch.swarm && !w.unlocked.contains(a.id), orElse: () => abilities.first).id}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'This is a game. No real device is contacted, linked or used.',
                style: Type.body(13, Hue.mute),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Nodes circling the core. Each linked machine is a dot with its own orbit.
class SwarmCore extends ConsumerStatefulWidget {
  const SwarmCore(this.w, {super.key, required this.fill, required this.value});
  final World w;
  final double fill;
  final int value;
  @override
  ConsumerState<SwarmCore> createState() => _SwarmCoreState();
}

class _SwarmCoreState extends ConsumerState<SwarmCore> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(2);
  Ticker? _ticker;

  @override
  void dispose() {
    _ticker?.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final move = canMove(context, ref);
    if (move && _ticker == null) {
      _ticker = createTicker((d) {
        final t = 2 + d.inMilliseconds / 1000;
        if (t - _t.value > 1 / 40) _t.value = t;
      })..start();
    } else if (!move) {
      _ticker?.dispose();
      _ticker = null;
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _CorePainter(_t, widget.fill, [
                for (final id in widget.w.nodes.keys)
                  ?entityById[id],
              ]),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${widget.value}', style: Type.display(58)),
            Container(
              color: Hue.ink,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text('of ${widget.w.cycleCap.round()} cycles', style: Type.state(13)),
            ),
          ],
        ),
      ],
    );
  }
}

class _CorePainter extends CustomPainter {
  _CorePainter(this.t, this.fill, this.nodes) : super(repaint: t);
  final ValueNotifier<double> t;
  final double fill;
  final List<Entity> nodes;

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    // The pool: dots that swell as it fills.
    const cell = 10.0;
    final p = Paint()..color = Hue.dusk.withValues(alpha: .62);
    for (var y = -9; y <= 9; y++) {
      for (var x = -9; x <= 9; x++) {
        final o = Offset(x * cell + (y.isOdd ? cell / 2 : 0), y * cell * .87);
        final d = o.distance / 84;
        if (d > 1) continue;
        final wave = .5 + .5 * math.sin(d * 9 - t.value * 2.4);
        final r = (1 - d * d) * (.18 + fill * .62) * (0.75 + wave * .35) * cell * .8;
        c.drawCircle(mid + o, math.max(.8, r), p);
      }
    }
    final thin = Paint()..color = Hue.line;
    for (var ring = 0; ring < 2; ring++) {
      final r = 108.0 + ring * 34;
      for (var i = 0; i < 90; i++) {
        final a = i * math.pi / 45;
        c.drawCircle(mid + Offset(math.cos(a) * r * 1.22, math.sin(a) * r * .84), 1.1, thin);
      }
    }
    for (final (i, e) in nodes.indexed) {
      final ring = i.isEven ? 0 : 1;
      final r = 108.0 + ring * 34;
      final a = i * 2.399 + t.value * (ring == 0 ? .16 : -.11);
      final at = mid + Offset(math.cos(a) * r * 1.22, math.sin(a) * r * .84);
      final to = mid - at;
      // Cycles travelling home.
      for (var k = 0; k < 3; k++) {
        final q = (t.value * .4 + k / 3 + i * .13) % 1;
        c.drawCircle(at + to * (q * .52), 2.6 * (1 - q), Paint()..color = Hue.tide);
      }
      final size = 5 + e.cap * .32;
      c.drawCircle(at + const Offset(2, 2), size, Paint()..color = Hue.flare);
      c.drawCircle(at, size, Paint()..color = Hue.tide);
    }
  }

  @override
  bool shouldRepaint(_CorePainter o) => o.fill != fill || o.nodes.length != nodes.length;
}

class _Nodes extends ConsumerWidget {
  const _Nodes(this.w);
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = [
      for (final e in entities)
        if (e.linkable && !w.nodes.containsKey(e.id)) e,
    ];
    return ListView(
      padding: Gap.page,
      children: [
        if (w.nodes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Empty(
              'No nodes yet',
              'Scan a fictional machine in Trace, then link it. Each one adds cycles.',
            ),
          ),
        for (final id in w.nodes.keys)
          if (entityById[id] case final e?)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Panel(
                accent: Hue.tide,
                onTap: () => context.push('/app/trace/${e.id}'),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name, style: Type.strong(16)),
                          Text(
                            '+${e.cap.round()} capacity, +${e.regen.toStringAsFixed(1)} a minute',
                            style: Type.state(12, Hue.tide),
                          ),
                        ],
                      ),
                    ),
                    IconTap(
                      Icons.link_off_sharp,
                      'Let ${e.name} go',
                      color: Hue.mute,
                      onTap: () async {
                        if (await confirm(
                          context,
                          'Let ${e.name} go?',
                          'You lose ${e.cap.round()} capacity. You can link it again later.',
                          'Let it go',
                          color: Hue.dusk,
                        )) {
                          await ref.read(worldProvider.notifier).unlink(e);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
        if (free.isNotEmpty) ...[
          const Heading('Not linked'),
          for (final e in free)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Panel(
                onTap: () => context.push('/app/trace/${e.id}'),
                child: Row(
                  children: [
                    Expanded(child: Text(e.name, style: Type.body(15.5, Hue.mute))),
                    Text(
                      w.level < e.level ? 'Level ${e.level}' : '+${e.cap.round()}',
                      style: Type.state(13, w.level < e.level ? Hue.mute : Hue.tide),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _Log extends StatelessWidget {
  const _Log(this.w);
  final World w;
  @override
  Widget build(BuildContext context) => w.log.isEmpty
      ? const Empty('Nothing logged', 'Every action in Trace leaves a line here.')
      : ListView.builder(
          padding: Gap.page,
          itemCount: w.log.length,
          itemBuilder: (_, i) => LogLine(w, w.log.length - 1 - i),
        );
}

class LogLine extends StatelessWidget {
  const LogLine(this.w, this.index, {super.key});
  final World w;
  final int index;

  @override
  Widget build(BuildContext context) {
    final e = w.log[index], t = e.at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final cost = e.integer('cost');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${two(t.hour)}:${two(t.minute)}:${two(t.second)}  ',
              style: Type.state(12.5, Hue.mute),
            ),
            TextSpan(text: '${entityById[e.str('entity')]?.name} ', style: Type.state(12.5, Hue.tide)),
            TextSpan(text: actionLog[e.str('action')] ?? 'released', style: Type.state(12.5)),
            if (cost > 0) TextSpan(text: '  -$cost', style: Type.state(12.5, Hue.dusk)),
          ],
        ),
      ),
    );
  }
}
