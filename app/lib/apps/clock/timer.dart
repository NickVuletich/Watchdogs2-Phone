import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/clockwork.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'alarm_sheet.dart';
import 'clock.dart';

/// Hours only when there are some: "1:02:03", "2:03".
String spanText(Duration d) {
  final s = (d.inMilliseconds / 1000).ceil(), h = s ~/ 3600;
  final rest = '${s ~/ 60 % 60}'.padLeft(h > 0 ? 2 : 1, '0');
  return '${h > 0 ? '$h:' : ''}$rest:${'${s % 60}'.padLeft(2, '0')}';
}

/// A kitchen timer: turn the dial, then start it. Several can run at once.
class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({super.key});
  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage> {
  double _minutes = 5;
  String _tone = 'pager';
  double? _last;
  final _label = TextEditingController();

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _turn(Offset p, double side) {
    final v = p - Offset(side / 2, side / 2), a = math.atan2(v.dx, -v.dy) / (2 * math.pi);
    if (_last case final last?) {
      var d = a - last;
      if (d > .5) d -= 1;
      if (d < -.5) d += 1;
      final next = (_minutes + d * 60).clamp(0.0, 180.0);
      if (next.round() != _minutes.round()) ref.tick();
      setState(() => _minutes = next);
    }
    _last = a;
  }

  Future<void> _start() async {
    ref.thud();
    final label = _label.text.trim();
    _label.clear();
    FocusScope.of(context).unfocus();
    final how = await ref
        .read(clockworkProvider.notifier)
        .start(
          Duration(minutes: _minutes.round()),
          label: label,
          tone: _tone,
        );
    if (mounted) sayHow(context, how);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), timers = ref.watch(timersProvider), n = _minutes.round();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        for (final t in timers)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Running(t, key: ValueKey(t.id)),
          ),
        if (timers.isNotEmpty) const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, box) {
            final side = (box.maxWidth * .74).clamp(200.0, 300.0);
            return Center(
              child: Semantics(
                container: true,
                slider: true,
                label: 'Minutes',
                value: '$n',
                increasedValue: '${n + 1}',
                decreasedValue: '${n - 1}',
                onIncrease: () => setState(() => _minutes = (n + 1).clamp(0, 180).toDouble()),
                onDecrease: () => setState(() => _minutes = (n - 1).clamp(0, 180).toDouble()),
                excludeSemantics: true,
                child: GestureDetector(
                  onPanStart: (d) {
                    _last = null;
                    _turn(d.localPosition, side);
                  },
                  onPanUpdate: (d) => _turn(d.localPosition, side),
                  onPanEnd: (_) => setState(() => _minutes = _minutes.roundToDouble()),
                  child: SizedBox.square(
                    dimension: side,
                    child: CustomPaint(
                      painter: _KnobPainter(_minutes, l.ground),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$n',
                              textScaler: TextScaler.noScaling,
                              style: l.title(64, const Color(0xFF1F3042)).copyWith(height: .95),
                            ),
                            Text(
                              n == 1 ? 'minute' : 'minutes',
                              textScaler: TextScaler.noScaling,
                              style: l.strong(15, const Color(0xFF5A6876)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in const [1, 3, 5, 10, 15, 30, 60])
              Semantics(
                container: true,
                button: true,
                selected: m == n,
                label: '$m minutes',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () {
                    ref.tick();
                    setState(() => _minutes = m.toDouble());
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: m == n ? l.text : l.surface),
                    child: Text(
                      '$m',
                      textScaler: TextScaler.noScaling,
                      style: l.title(19, m == n ? l.ground : l.text),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _label,
          maxLength: 30,
          style: l.body(17),
          textCapitalization: TextCapitalization.sentences,
          decoration: inkField(context, 'What for').copyWith(counterText: ''),
        ),
        const SizedBox(height: 14),
        InkButton('Start', icon: Icons.play_arrow_sharp, wide: true, onTap: n == 0 ? null : _start),
        const SizedBox(height: 24),
        Text('Tone', style: l.title(20)),
        const SizedBox(height: 8),
        TonePicker(_tone, onChanged: (t) => setState(() => _tone = t)),
      ],
    );
  }
}

/// A knob with a wedge for the minutes. Every full turn is an hour.
class _KnobPainter extends CustomPainter {
  _KnobPainter(this.minutes, this.red);
  final double minutes;
  final Color red;

  @override
  void paint(Canvas c, Size s) {
    const ink = Color(0xFF1F3042);
    final r = s.width / 2, m = Offset(r, r), box = Rect.fromCircle(center: m, radius: r);
    c.drawCircle(m, r, Paint()..color = const Color(0xFFFFFFFF));
    final turns = minutes / 60, part = turns >= 1 && minutes % 60 == 0 ? 1.0 : turns % 1;
    if (turns > 1) c.drawCircle(m, r * .97, Paint()..color = red.withValues(alpha: .22));
    c.drawArc(box.deflate(r * .03), -math.pi / 2, part * 2 * math.pi, true, Paint()..color = red);
    for (var i = 0; i < 60; i++) {
      final a = i / 60 * 2 * math.pi, big = i % 5 == 0, covered = i / 60 < part;
      final d = Offset(math.sin(a), -math.cos(a));
      c.drawLine(
        m + d * r * .93,
        m + d * r * (big ? .8 : .87),
        Paint()
          ..color = (covered ? const Color(0xFFFFFFFF) : ink).withValues(alpha: big ? 1 : .45)
          ..strokeWidth = big ? 4 : 2,
      );
    }
    c.drawCircle(
      m + const Offset(0, 3),
      r * .63,
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    c.drawCircle(m, r * .62, Paint()..color = const Color(0xFFFFFFFF));
    // The grip.
    final a = part * 2 * math.pi, d = Offset(math.sin(a), -math.cos(a)), side = Offset(-d.dy, d.dx);
    c.drawPath(
      Path()..addPolygon([
        m + d * r * .74,
        m + d * r * .58 + side * r * .09,
        m + d * r * .58 - side * r * .09,
      ], true),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_KnobPainter o) => o.minutes != minutes || o.red != red;
}

class _Running extends ConsumerWidget {
  const _Running(this.t, {super.key});
  final Countdown t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), now = ref.watch(tickProvider), left = t.remaining(now);
    final work = ref.read(clockworkProvider.notifier), on = t.ends != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 58,
            child: CustomPaint(
              painter: _PiePainter(left.inMilliseconds / math.max(1, t.total.inMilliseconds), l),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(spanText(left), style: l.title(36)),
                Text(
                  [
                    if (t.label.isNotEmpty) t.label,
                    if (!on) 'Paused' else if (t.label.isEmpty) 'of ${spanText(t.total)}',
                  ].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: l.small(14),
                ),
              ],
            ),
          ),
          IconTap(
            Icons.exposure_plus_1_sharp,
            'One more minute',
            onTap: () => work.goOn(t, more: const Duration(minutes: 1)),
          ),
          IconTap(
            on ? Icons.pause_sharp : Icons.play_arrow_sharp,
            on ? 'Pause' : 'Go on',
            onTap: () => on ? work.pause(t) : work.goOn(t),
          ),
          IconTap(Icons.close_sharp, 'Cancel timer', onTap: () => work.cancel(t.id)),
        ],
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.v, this.l);
  final double v;
  final Look l;

  @override
  void paint(Canvas c, Size s) {
    final box = Offset.zero & s;
    c
      ..drawOval(box, Paint()..color = l.raised)
      ..drawArc(box.deflate(4), -math.pi / 2, v.clamp(0, 1) * 2 * math.pi, true, Paint()..color = l.text);
  }

  @override
  bool shouldRepaint(_PiePainter o) => o.v != v;
}
