import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/audio.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../core/services/secrets.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'deck.dart';
import 'listen.dart';
import 'sleeve.dart';

final _keyProvider = FutureProvider.autoDispose<bool>(
  (ref) async => await ref.watch(secretsProvider).read('audd') != null,
);

class FinderPage extends ConsumerWidget {
  const FinderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ear = ref.watch(earProvider), ears = ref.read(earProvider.notifier);
    final songs = ref.watch(worldProvider).songs, now = ref.read(clockProvider)();
    final hasKey = ref.watch(_keyProvider).value ?? false;
    final busy = ear.step == EarStep.listening || ear.step == EarStep.asking;
    ref.listen(earProvider.select((e) => e.step), (_, s) {
      if (s == EarStep.found) ref.slam();
    });
    final l = Look.of(context), known = {for (final t in ref.watch(libraryProvider)) t.id: t};
    final hit = ear.step == EarStep.found ? known[ear.track] : null;
    return AppPage(
      title: 'Song Finder',
      compact: true,
      backdrop: Glow(tintOf(hit), reach: .8),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Semantics(
            container: true,
            button: true,
            label: busy ? 'Listening. Tap to stop' : 'Listen',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ref.thud();
                busy ? ears.cancel() : ears.listen();
              },
              child: SizedBox(
                height: 300,
                child: CustomPaint(
                  painter: EarPainter(ear.levels, busy, l.text, l.text.withValues(alpha: .3)),
                  child: Center(
                    child: Text(
                      switch (ear.step) {
                        EarStep.listening => 'Listening',
                        EarStep.asking => 'Looking\nit up',
                        _ => 'Tap to\nlisten',
                      },
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: l.title(28, busy ? l.text : l.ground),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (ear.step == EarStep.found)
            Panel(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (hit != null) ...[
                        SizedBox.square(dimension: 92, child: Sleeve(hit, radius: 10)),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PageTitle(ear.title!, size: 28),
                            Text(ear.artist!, style: l.body(16)),
                            Text('Found in: ${ear.source}', style: l.small(13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (ear.track != null) ...[
                    const SizedBox(height: 12),
                    InkButton(
                      'Play',
                      icon: Icons.play_arrow_sharp,
                      wide: true,
                      onTap: () {
                        ref.read(playerProvider.notifier).playAll([ear.track!]);
                        context.push('/app/deck/now');
                      },
                    ),
                  ],
                ],
              ),
            )
          else
            Text(
              ear.text ??
                  (hasKey
                      ? 'Eight seconds is enough. Bundled tracks are checked on this phone first. Only songs it does not know are sent to AudD.'
                      : 'Eight seconds is enough. It knows the six bundled tracks without a connection. The recording stays on this phone.'),
              textAlign: TextAlign.center,
              style: l.body(15, ear.step == EarStep.problem ? Hue.brass : l.text.withValues(alpha: .82)),
            ),
          const Heading('Heard before'),
          if (songs.isEmpty) Text('Songs you find are listed here.', style: l.body(15, l.mute)),
          for (final s in songs.reversed.take(50))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 48,
                    child: Sleeve(
                      known.values.where((t) => t.title == s.str('title')).firstOrNull ??
                          Track(id: '', title: s.str('title'), artist: s.str('artist'), album: '', art: 0),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.str('title'), style: l.strong(16)),
                        Text(s.str('artist'), style: l.small(13.5)),
                      ],
                    ),
                  ),
                  Text(agoText(s.at, now), style: l.small(13)),
                ],
              ),
            ),
          const Heading('Any other song'),
          Text(
            hasKey ? 'Your AudD key is in the system keychain.' : 'AudD recognises commercial music. Get a key from audd.io and paste it here. They may charge after a free trial; this app never pays for anything.',
            style: l.body(14.5, l.mute),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: InkButton(
              hasKey ? 'Change or remove key' : 'Add your key',
              icon: Icons.key_sharp,
              quiet: true,
              onTap: () => _key(context, ref, hasKey),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _key(BuildContext context, WidgetRef ref, bool has) async {
    final c = TextEditingController();
    Future<void> save(BuildContext ctx, String? v) async {
      Navigator.pop(ctx);
      final ok = await ref.read(secretsProvider).write('audd', v?.trim());
      ref.invalidate(_keyProvider);
      if (context.mounted)
        say(context, ok ? (v == null ? 'Key removed' : 'Key saved') : 'The keychain refused');
    }

    await showInkSheet<void>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AudD key', style: Look.of(ctx).title(28)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            style: Type.state(16),
            decoration: inkField(context, 'Paste the API token'),
          ),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: c,
            builder: (_, _) => InkButton(
              'Save in keychain',
              wide: true,
              onTap: c.text.trim().isEmpty ? null : () => save(ctx, c.text),
            ),
          ),
          if (has) ...[
            const SizedBox(height: 10),
            InkButton('Remove the key', quiet: true, wide: true, onTap: () => save(ctx, null)),
          ],
        ],
      ),
    );
  }
}

/// A dial whose rays are as long as the sound coming in is loud.
class EarPainter extends CustomPainter {
  EarPainter(this.levels, this.busy, this.color, this.idle);
  final List<double> levels;
  final bool busy;
  final Color color, idle;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.shortestSide / 2, small = r < 40;
    final n = small ? 20 : 72, inner = r * .6;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = small ? 2.2 : 4;
    for (var i = 0; i < n; i++) {
      // The newest sound is at the top and runs down both sides.
      final back = math.min(i, n - i), at = levels.length - 1 - back;
      final v = busy && at >= 0 ? levels[at].clamp(0.0, 1.0) : 0.0;
      final rest = .06 + .1 * (1 + math.sin(i * math.pi * 12 / n)) / 2;
      final a = i / n * math.pi * 2 - math.pi / 2, d = Offset(math.cos(a), math.sin(a));
      final len = (busy ? .05 + v * .33 : rest * 1.6) * r;
      c.drawLine(
        m + d * (inner + r * .07),
        m + d * (inner + r * .07 + len),
        p..color = busy && v > .02 ? color : idle,
      );
    }
    c.drawCircle(m, inner, Paint()..color = busy ? color.withValues(alpha: .14) : color);
  }

  @override
  bool shouldRepaint(EarPainter o) => o.levels.length != levels.length || o.busy != busy;
}
