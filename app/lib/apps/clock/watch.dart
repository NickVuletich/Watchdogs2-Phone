import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';

String _split(Duration d) {
  final c = d.inMilliseconds ~/ 10, h = d.inHours;
  return '${h > 0 ? '$h:' : ''}${'${d.inMinutes % 60}'.padLeft(h > 0 ? 2 : 1, '0')}'
      ':${'${d.inSeconds % 60}'.padLeft(2, '0')}.${'${c % 100}'.padLeft(2, '0')}';
}

/// Keeps running when the app is closed, because only its start is saved.
class WatchPage extends ConsumerStatefulWidget {
  const WatchPage({super.key});
  @override
  ConsumerState<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends ConsumerState<WatchPage> with SingleTickerProviderStateMixin {
  late final Ticker _tick = createTicker((_) => setState(() {}));

  Map<String, Object?> get _doc => ref.read(docsProvider('clock'))['watch'] ?? const {};
  int get _now => ref.read(clockProvider)().millisecondsSinceEpoch;
  int? _started(Map<String, Object?> j) => (j['started'] as num?)?.toInt();
  int _kept(Map<String, Object?> j) => (j['kept'] as num? ?? 0).toInt();

  Future<void> _save(int? started, int kept, List<int> laps) => ref.read(docsProvider('clock').notifier).put(
    'watch',
    {'started': ?started, 'kept': kept, 'laps': laps},
  );

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(docsProvider('clock'));
    final l = Look.of(context), j = _doc, started = _started(j), kept = _kept(j), on = started != null;
    if (on != _tick.isActive) on ? _tick.start() : _tick.stop();
    final ms = math.max(0, kept + (on ? _now - started : 0));
    final laps = [for (final x in j['laps'] as List? ?? const []) (x as num).toInt()];
    final parts = [for (final (i, x) in laps.indexed) x - (i == 0 ? 0 : laps[i - 1])];
    final best = parts.length < 2 ? -1 : parts.reduce(math.min);
    final worst = parts.length < 2 ? -1 : parts.reduce(math.max);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            children: [
              LayoutBuilder(
                builder: (_, box) {
                  final side = (box.maxWidth * .82).clamp(200.0, 330.0);
                  return Center(
                    child: SizedBox.square(
                      dimension: side,
                      child: CustomPaint(
                        painter: _WatchPainter(ms, laps.isEmpty ? null : laps.last, l.ground),
                        child: Align(
                          alignment: const Alignment(0, .46),
                          child: Text(
                            _split(Duration(milliseconds: ms)),
                            textScaler: TextScaler.noScaling,
                            style: l
                                .title(side * .125, const Color(0xFF1F3042))
                                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              for (final (i, p) in parts.indexed.toList().reversed)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: l.line.withValues(alpha: .5))),
                  ),
                  child: Row(
                    children: [
                      SizedBox(width: 82, child: Text('Lap ${i + 1}', style: l.strong(16))),
                      if (p == best || p == worst)
                        Tag(p == best ? 'Fastest' : 'Slowest', color: l.text, solid: p == best),
                      const Spacer(),
                      Text(_split(Duration(milliseconds: p)), style: l.title(22)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: on
                    ? InkButton(
                        'Lap',
                        icon: Icons.flag_sharp,
                        quiet: true,
                        wide: true,
                        onTap: () => _save(started, kept, [...laps, kept + _now - started]),
                      )
                    : InkButton(
                        'Reset',
                        quiet: true,
                        wide: true,
                        onTap: ms == 0 ? null : () => _save(null, 0, []),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkButton(
                  on ? 'Stop' : 'Start',
                  icon: on ? Icons.stop_sharp : Icons.play_arrow_sharp,
                  wide: true,
                  onTap: () {
                    ref.thud();
                    on ? _save(null, kept + _now - started, laps) : _save(_now, kept, laps);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WatchPainter extends CustomPainter {
  _WatchPainter(this.ms, this.lap, this.red);
  final int ms;
  final int? lap;
  final Color red;

  @override
  void paint(Canvas c, Size s) {
    const ink = Color(0xFF1F3042);
    final r = s.width / 2, m = Offset(r, r);
    Offset at(Offset o, double turn, double d) =>
        o + Offset(math.sin(turn * 2 * math.pi), -math.cos(turn * 2 * math.pi)) * d;
    c.drawCircle(m, r, Paint()..color = const Color(0xFFFFFFFF));
    for (var i = 0; i < 240; i++) {
      final five = i % 20 == 0, one = i % 4 == 0;
      c.drawLine(
        at(m, i / 240, r * .96),
        at(m, i / 240, r * (five ? .86 : (one ? .9 : .93))),
        Paint()
          ..color = ink.withValues(alpha: five ? 1 : (one ? .6 : .28))
          ..strokeWidth = five ? 3.4 : 1.4,
      );
    }
    for (var i = 1; i <= 12; i++) {
      final t = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '${i * 5}',
          style: TextStyle(
            fontFamily: 'Archivo',
            fontVariations: const [FontVariation('wdth', 84), FontVariation('wght', 760)],
            fontSize: r * .13,
            color: ink,
          ),
        ),
      )..layout();
      t.paint(c, at(m, i / 12, r * .75) - Offset(t.width / 2, t.height / 2));
      t.dispose();
    }
    // Minutes on a small dial.
    final o = m - Offset(0, r * .33);
    c.drawCircle(o, r * .2, Paint()..color = const Color(0xFFEDEFF2));
    for (var i = 0; i < 30; i++) {
      c.drawLine(
        at(o, i / 30, r * .185),
        at(o, i / 30, r * (i % 5 == 0 ? .145 : .165)),
        Paint()
          ..color = ink.withValues(alpha: i % 5 == 0 ? 1 : .4)
          ..strokeWidth = 1.6,
      );
    }
    void hand(Offset from, double turn, double long, double tail, double wide, Color color) => c.drawLine(
      at(from, turn + .5, tail),
      at(from, turn, long),
      Paint()
        ..color = color
        ..strokeWidth = wide
        ..strokeCap = StrokeCap.round,
    );
    hand(o, ms / 1800000, r * .15, r * .04, 3.4, ink);
    if (lap case final l?) hand(m, (ms - l) / 60000, r * .86, r * .16, 2.6, ink.withValues(alpha: .45));
    hand(m, ms / 60000, r * .9, r * .18, 3.6, red);
    c
      ..drawCircle(m, r * .055, Paint()..color = red)
      ..drawCircle(m, r * .018, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_WatchPainter o) => o.ms != ms || o.lap != lap;
}
