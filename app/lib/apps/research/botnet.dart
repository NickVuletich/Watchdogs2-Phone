import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/entities.dart';
import '../../core/content/research.dart';
import '../../core/model/modifiers.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../design/art.dart';
import '../../design/icons.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class BotnetPage extends ConsumerStatefulWidget {
  const BotnetPage({super.key});
  @override
  ConsumerState<BotnetPage> createState() => _BotnetPageState();
}

class _BotnetPageState extends ConsumerState<BotnetPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    return AppPage(
      title: 'Botnet',
      compact: true,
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

const _warm = Color(0xFFFF9D5C), _hot = Color(0xFFFF7A6B), _alive = Color(0xFF63E6D2);

class _Pool extends StatelessWidget {
  const _Pool(this.w, this.now);
  final World w;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), c = w.cycles(now), heat = w.heat(now);
    final full = c >= w.cycleCap;
    final left = full ? 0 : ((w.cycleCap - c) / w.cycleRegen * 60).ceil();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 350,
          child: BotnetCore(w, fill: c / w.cycleCap, value: c.floor(), heat: heat / 100),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Reading(
                        full ? 'Full' : mmss(Duration(seconds: left)),
                        full ? 'the pool is topped up' : 'until the pool is full',
                      ),
                    ),
                    VerticalDivider(color: l.line, width: 25, thickness: 1),
                    Expanded(child: _Reading('+${w.cycleRegen.toStringAsFixed(1)}', 'cycles a minute')),
                    VerticalDivider(color: l.line, width: 25, thickness: 1),
                    Expanded(
                      child: _Reading(
                        '${heat.round()}',
                        'heat, of 100',
                        color: heat > 80
                            ? _hot
                            : heat > 45
                            ? _warm
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                heat > 80
                    ? 'Everything costs double until heat is below 80.'
                    : 'Heat falls by 3 a minute. Above 80, every action costs double.',
                style: l.body(14.5, l.mute),
              ),
              const Heading('Where capacity comes from'),
              const Fact('This phone', '40'),
              Fact('Research', '+${w.mods[Mod.swarmCap].round()}'),
              Fact(
                'Linked nodes',
                '+${w.nodes.keys.fold(0.0, (s, n) => s + (entityById[n]?.cap ?? 0)).round()}',
              ),
              const SizedBox(height: 18),
              InkButton(
                'Find nodes',
                icon: Icons.radar_sharp,
                wide: true,
                onTap: () => context.push('/app/ops/targets'),
              ),
              const SizedBox(height: 10),
              InkButton(
                'Raise it in Research',
                quiet: true,
                wide: true,
                onTap: () => context.push(
                  '/app/research/${abilities.firstWhere((a) => a.branch == Branch.botnet && !w.unlocked.contains(a.id), orElse: () => abilities.first).id}',
                ),
              ),
              const SizedBox(height: 18),
              Text('This is a game. No real device is contacted, linked or used.', style: l.small(13.5)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading(this.value, this.about, {this.color});
  final String value, about;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(child: Text(value, style: l.title(27, color))),
        const SizedBox(height: 2),
        Text(about, style: l.small(13)),
      ],
    );
  }
}

/// A ring of separate cells that light up one by one, with the heat as a thin
/// line inside.
class RingPainter extends CustomPainter {
  RingPainter({
    required this.fill,
    required this.heat,
    required this.color,
    required this.back,
    this.face,
    this.parts = 40,
    this.thick = 18,
    this.inset = 0,
  });
  final double fill, heat, thick, inset;
  final Color color, back;
  final Color? face;
  final int parts;

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero), r = s.shortestSide / 2 - inset;
    if (face != null) c.drawCircle(mid, r, Paint()..color = face!);
    final step = 2 * math.pi / parts, ring = Rect.fromCircle(center: mid, radius: r - thick / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick;
    final lit = fill.clamp(0.0, 1.0) * parts;
    for (var i = 0; i < parts; i++) {
      final v = (lit - i).clamp(0.0, 1.0);
      c.drawArc(
        ring,
        -math.pi / 2 + i * step + step * .13,
        step * .74,
        false,
        p..color = Color.lerp(back, color, v)!,
      );
    }
    if (heat > .005) {
      c.drawArc(
        Rect.fromCircle(center: mid, radius: r - thick * 1.55),
        -math.pi / 2,
        heat.clamp(0.0, 1.0) * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = thick * .28
          ..color = heat > .8 ? _hot : _warm,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter o) => o.fill != fill || o.heat != heat || o.color != color;
}

/// The pool in the middle, and every linked machine on its own wire, sending
/// cycles in.
class BotnetCore extends ConsumerStatefulWidget {
  const BotnetCore(this.w, {super.key, required this.fill, required this.value, required this.heat});
  final World w;
  final double fill, heat;
  final int value;
  @override
  ConsumerState<BotnetCore> createState() => _BotnetCoreState();
}

class _BotnetCoreState extends ConsumerState<BotnetCore> with SingleTickerProviderStateMixin {
  late final _t = ArtClock(this, start: 2);

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    _t.running = canMove(context, ref);
    final nodes = [for (final id in widget.w.nodes.keys) ?entityById[id]];
    // Empty places show that there is room for more.
    final slots = math.max(6, nodes.length);
    return LayoutBuilder(
      builder: (context, box) {
        final mid = box.biggest.center(Offset.zero);
        Offset at(int i) {
          final a = -math.pi / 2 + (i + .5) * 2 * math.pi / slots;
          return mid + Offset(math.cos(a) * math.min(box.maxWidth / 2 - 32, 172), math.sin(a) * 146);
        }

        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _WirePainter(_t, [for (var i = 0; i < slots; i++) at(i)], nodes.length, l.line),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: Rect.fromCircle(center: mid, radius: 104),
              child: CustomPaint(
                painter: RingPainter(
                  fill: widget.fill,
                  heat: widget.heat,
                  color: l.text,
                  back: l.raised,
                  face: l.ground,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${widget.value}', textScaler: TextScaler.noScaling, style: l.title(60)),
                    Text('of ${widget.w.cycleCap.round()} cycles', style: l.small(13.5)),
                  ],
                ),
              ),
            ),
            for (var i = 0; i < slots; i++)
              Positioned.fromRect(
                rect: Rect.fromCircle(center: at(i), radius: 23),
                child: i < nodes.length
                    ? Semantics(
                        container: true,
                        button: true,
                        label: nodes[i].name,
                        child: GestureDetector(
                          onTap: () => context.push('/app/ops/targets/${nodes[i].id}'),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: _alive),
                            child: Icon(entityIcon(nodes[i]), size: 23, color: Hue.ink),
                          ),
                        ),
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: l.ground,
                          border: Border.all(color: l.line, width: 2),
                        ),
                        child: Icon(Icons.add_sharp, size: 18, color: l.line),
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _WirePainter extends CustomPainter {
  _WirePainter(this.t, this.spots, this.live, this.quiet) : super(repaint: t);
  final ValueNotifier<double> t;
  final List<Offset> spots;
  final int live;
  final Color quiet;

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    for (final (i, at) in spots.indexed) {
      final on = i < live;
      c.drawLine(
        at,
        mid,
        Paint()
          ..color = on ? _alive : quiet.withValues(alpha: .5)
          ..strokeWidth = on ? 3 : 1.5,
      );
      if (!on) continue;
      for (var k = 0; k < 2; k++) {
        final q = (t.value * .45 + i * .23 + k * .5) % 1;
        c.drawCircle(Offset.lerp(at, mid, q)!, 4.5, Paint()..color = const Color(0xFFFFFFFF));
      }
    }
  }

  @override
  bool shouldRepaint(_WirePainter o) => o.live != live || o.spots.length != spots.length;
}

class _Nodes extends ConsumerWidget {
  const _Nodes(this.w);
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final free = [
      for (final e in entities)
        if (e.linkable && !w.nodes.containsKey(e.id)) e,
    ];
    Widget row(Entity e, {required String about, required bool on, Widget? end}) => Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: () => context.push('/app/ops/targets/${e.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? _alive : l.raised),
                child: Icon(entityIcon(e), size: 22, color: on ? Hue.ink : l.mute),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: l.strong(16)),
                    Text(about, style: l.small(13.5)),
                  ],
                ),
              ),
              ?end,
            ],
          ),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 14, 32),
      children: [
        if (w.nodes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Empty(
              'No nodes yet',
              'Scan a fictional machine in Targets, then link it. Each one adds cycles.',
            ),
          ),
        for (final id in w.nodes.keys)
          if (entityById[id] case final e?)
            row(
              e,
              on: true,
              about: '+${e.cap.round()} capacity, +${e.regen.toStringAsFixed(1)} a minute',
              end: IconTap(
                Icons.link_off_sharp,
                'Let ${e.name} go',
                color: l.mute,
                onTap: () async {
                  if (await confirm(
                    context,
                    'Let ${e.name} go?',
                    'You lose ${e.cap.round()} capacity. You can link it again later.',
                    'Let it go',
                  )) {
                    await ref.read(worldProvider.notifier).unlink(e);
                  }
                },
              ),
            ),
        if (free.isNotEmpty) ...[
          const Heading('Not linked'),
          for (final e in free)
            row(
              e,
              on: false,
              about: w.level < e.level ? 'Opens at level ${e.level}' : 'Would add ${e.cap.round()} capacity',
              end: Icon(
                w.level < e.level ? Icons.lock_sharp : Icons.chevron_right_sharp,
                color: l.mute,
                size: 21,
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
      ? const Empty('Nothing logged', 'Every action on a target leaves a line here.')
      : ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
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
              style: Type.state(12.5, Look.of(context).mute),
            ),
            TextSpan(text: '${entityById[e.str('entity')]?.name} ', style: Type.state(12.5, _alive)),
            TextSpan(text: actionLog[e.str('action')] ?? 'released', style: Type.state(12.5)),
            if (cost > 0) TextSpan(text: '  -$cost', style: Type.state(12.5, _warm)),
          ],
        ),
      ),
    );
  }
}
