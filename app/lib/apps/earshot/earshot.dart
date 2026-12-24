import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/audio.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../core/services/secrets.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'listen.dart';

final _keyProvider = FutureProvider.autoDispose<bool>(
  (ref) async => await ref.watch(secretsProvider).read('audd') != null,
);

class EarshotApp extends ConsumerWidget {
  const EarshotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ear = ref.watch(earProvider), ears = ref.read(earProvider.notifier);
    final songs = ref.watch(worldProvider).songs, now = ref.read(clockProvider)();
    final hasKey = ref.watch(_keyProvider).value ?? false;
    final busy = ear.step == EarStep.listening || ear.step == EarStep.asking;
    ref.listen(earProvider.select((e) => e.step), (_, s) {
      if (s == EarStep.found) ref.slam();
    });
    return AppPage(
      title: 'Earshot',
      color: Hue.dusk,
      child: ListView(
        padding: Gap.page,
        children: [
          Semantics(
            container: true,
            button: true,
            label: busy ? 'Listening. Tap to stop' : 'Listen',
            child: GestureDetector(
              onTap: () {
                ref.thud();
                busy ? ears.cancel() : ears.listen();
              },
              child: SizedBox(
                height: 290,
                child: CustomPaint(
                  painter: _EarPainter(ear.levels, busy),
                  child: Center(
                    child: Text(switch (ear.step) {
                      EarStep.listening => 'Listening',
                      EarStep.asking => 'Looking\nit up',
                      _ => 'Tap to\nlisten',
                    }, style: Type.display(22, busy ? Hue.paper : Hue.ink)),
                  ),
                ),
              ),
            ),
          ),
          if (ear.step == EarStep.found)
            Panel(
              accent: Hue.dusk,
              color: Hue.ink3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Misprint(ear.title!, size: 30, a: Hue.dusk),
                  Text(ear.artist!, style: Type.body(16)),
                  const SizedBox(height: 4),
                  Text('Found in: ${ear.source}', style: Type.body(13, Hue.mute)),
                  if (ear.track != null) ...[
                    const SizedBox(height: 14),
                    InkButton(
                      'Play in Deck',
                      icon: Icons.play_arrow_sharp,
                      color: Hue.dusk,
                      onTap: () {
                        ref.read(playerProvider.notifier).playAll([ear.track!]);
                        context.push('/app/deck/now');
                      },
                    ),
                  ],
                ],
              ),
            )
          else if (ear.text != null)
            Text(
              ear.text!,
              textAlign: TextAlign.center,
              style: Type.body(15, ear.step == EarStep.problem ? Hue.brass : Hue.mute),
            )
          else
            Text(
              hasKey
                  ? 'Eight seconds is enough. Bundled tracks are checked on this phone first. Only songs it does not know are sent to AudD.'
                  : 'Eight seconds is enough. It knows the six bundled tracks without a connection. The recording stays on this phone.',
              textAlign: TextAlign.center,
              style: Type.body(14, Hue.mute),
            ),
          const Heading('Heard before'),
          if (songs.isEmpty) Text('Songs you find are listed here.', style: Type.body(14.5, Hue.mute)),
          for (final s in songs.reversed.take(50))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.str('title'), style: Type.strong(15.5)),
                        Text(s.str('artist'), style: Type.body(13.5, Hue.mute)),
                      ],
                    ),
                  ),
                  Text(ago(s.at, now), style: Type.state(12, Hue.mute)),
                ],
              ),
            ),
          const Heading('Any other song'),
          Text(
            hasKey ? 'Your AudD key is in the system keychain.' : 'AudD recognises commercial music. Get a key from audd.io and paste it here. They may charge after a free trial; this app never pays for anything.',
            style: Type.body(14, Hue.mute),
          ),
          const SizedBox(height: 12),
          InkButton(
            hasKey ? 'Change or remove key' : 'Add your key',
            icon: Icons.key_sharp,
            quiet: true,
            color: Hue.dusk,
            onTap: () => _key(context, ref, hasKey),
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
      color: Hue.dusk,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('AudD key', style: Type.display(24)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            style: Type.state(16),
            decoration: inkField('Paste the API token'),
          ),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: c,
            builder: (_, _) => InkButton(
              'Save in keychain',
              color: Hue.dusk,
              wide: true,
              onTap: c.text.trim().isEmpty ? null : () => save(ctx, c.text),
            ),
          ),
          if (has) ...[
            const SizedBox(height: 10),
            InkButton(
              'Remove the key',
              quiet: true,
              color: Hue.line,
              wide: true,
              onTap: () => save(ctx, null),
            ),
          ],
        ],
      ),
    );
  }
}

/// Rings of dots that take their size from the sound coming in.
class _EarPainter extends CustomPainter {
  _EarPainter(this.levels, this.busy);
  final List<double> levels;
  final bool busy;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    for (var ring = 0; ring < 7; ring++) {
      final r = 76.0 + ring * 11, i = levels.length - 1 - ring;
      final v = busy && i >= 0 ? levels[i] : .12;
      final n = (r * .52).round();
      for (var k = 0; k < n; k++) {
        final a = k * 2 * math.pi / n + ring * .09;
        c.drawCircle(
          m + Offset(math.cos(a), math.sin(a)) * r,
          1.2 + v * 4.6,
          Paint()..color = ring.isEven ? Hue.dusk : Hue.brass,
        );
      }
    }
    if (!busy) c.drawCircle(m + const Offset(5, 5), 68, Paint()..color = Hue.brass);
    c.drawCircle(m, 68, Paint()..color = busy ? Hue.ink3 : Hue.dusk);
  }

  @override
  bool shouldRepaint(_EarPainter o) => o.levels.length != levels.length || o.busy != busy;
}
