import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/clockwork.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../design/dial.dart';
import '../design/look.dart';
import '../design/widgets.dart';

/// Lies over the whole phone while an alarm or a timer rings.
class Ringing extends ConsumerWidget {
  const Ringing({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(clockworkProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: r != null, child: child),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          child: r == null
              ? const SizedBox()
              : Themed(
                  key: ValueKey(r.id),
                  look: looks['clock']!,
                  child: Material(color: looks['clock']!.ground, child: _Page(r)),
                ),
        ),
      ],
    );
  }
}

class _Page extends ConsumerStatefulWidget {
  const _Page(this.r);
  final Ring r;
  @override
  ConsumerState<_Page> createState() => _PageState();
}

class _PageState extends ConsumerState<_Page> with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  Timer? _buzz;
  var _beats = 0;

  @override
  void initState() {
    super.initState();
    _buzz = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      ref.slam();
      // Nobody is there. The tone would only empty the battery.
      if (++_beats > 370) unawaited(ref.read(clockworkProvider.notifier).stop());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    canMove(context, ref) ? _shake.repeat() : _shake.stop();
  }

  @override
  void dispose() {
    _buzz?.cancel();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), now = ref.watch(tickProvider), work = ref.read(clockworkProvider.notifier);
    final h24 = ref.watch(prefsProvider.select((p) => p.clock24));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
        child: Column(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    AnimatedBuilder(
                      animation: _shake,
                      builder: (_, child) {
                        final v = _shake.value, on = v < .55;
                        return Transform.rotate(
                          angle: on ? math.sin(v * 2 * math.pi * 14) * .06 * math.sin(v / .55 * math.pi) : 0,
                          child: child,
                        );
                      },
                      child: ClockDial(now, size: 236, seconds: widget.r.alarm),
                    ),
                    const SizedBox(height: 30),
                    Text(clockText(now, h24: h24), style: l.title(86)),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          widget.r.title,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: l.title(28),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (widget.r.alarm) ...[
              InkButton(
                'Nine more minutes',
                quiet: true,
                wide: true,
                onTap: () => work.stop(again: const Duration(minutes: 9)),
              ),
              const SizedBox(height: 12),
            ],
            Semantics(
              container: true,
              button: true,
              label: 'Stop',
              excludeSemantics: true,
              onTap: work.stop,
              child: GestureDetector(
                onTap: () {
                  ref.well();
                  unawaited(work.stop());
                },
                child: Container(
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: l.text, borderRadius: BorderRadius.circular(42)),
                  child: Text('Stop', style: l.title(32, l.ground)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
