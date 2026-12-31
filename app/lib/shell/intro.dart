import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/prefs.dart';
import '../design/icons.dart';
import '../design/look.dart';
import '../design/pictures.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// Shown once, before the home screen: who you are and how it should look.
class Intro extends ConsumerStatefulWidget {
  const Intro({super.key});
  @override
  ConsumerState<Intro> createState() => _IntroState();
}

class _IntroState extends ConsumerState<Intro> {
  int _step = 0;
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    ref.thud();
    FocusScope.of(context).unfocus();
    if (_step < 2) return setState(() => _step++);
    final prefs = ref.read(prefsProvider.notifier), name = _name.text.trim();
    if (name.isNotEmpty) {
      await prefs.set('name', name);
      final handle = name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '.');
      if (handle.replaceAll('.', '').isNotEmpty) await prefs.set('handle', handle);
    }
    await prefs.set('intro', true);
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(prefsProvider), set = ref.read(prefsProvider.notifier).set;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Backdrop(),
          const Fade(color: Hue.ink, from: .3, strength: .85),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Hue.ink.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...switch (_step) {
                          0 => [
                            // The crew, side by side.
                            SizedBox(
                              height: 74,
                              child: Stack(
                                children: [
                                  for (final (i, (id, c)) in const [
                                    ('pica', Hue.flare),
                                    ('kern', Hue.amber),
                                    ('moth', Hue.dusk),
                                    ('gutter', Hue.leaf),
                                  ].indexed)
                                    Positioned(
                                      left: i * 58,
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Hue.ink,
                                        ),
                                        child: Portrait(id, c, id: id, size: 68),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            const PageTitle('You found\na phone.', size: 44),
                            const SizedBox(height: 14),
                            Text(
                              'It belongs to a crew of printers in a city that scores its people. They would like you to keep it.',
                              style: Look.shell.body(18),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                const SimTag(),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Anything with this tag is fiction. Camera, map, music and sensors are real.',
                                    style: Look.shell.small(14.5, Hue.paper2),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          1 => [
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Portrait('you', Hue.flare, id: 'you', size: 92),
                            ),
                            const SizedBox(height: 14),
                            const PageTitle('Who is\nholding it?', size: 40),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _name,
                              maxLength: 24,
                              textCapitalization: TextCapitalization.words,
                              style: Type.body(20),
                              inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                              decoration: inkField(context, 'Any name you like'),
                              onSubmitted: (_) => _next(),
                            ),
                            Text(
                              'Leave it empty to be Proof. It stays on this phone.',
                              style: Look.shell.small(14.5, Hue.paper2),
                            ),
                          ],
                          _ => [
                            const PageTitle('Set it up.', size: 40),
                            const SizedBox(height: 8),
                            InkSwitch('24-hour clock', value: p.clock24, onChanged: (v) => set('clock24', v)),
                            InkSwitch('Celsius', value: p.celsius, onChanged: (v) => set('celsius', v)),
                            InkSwitch(
                              'Animations',
                              about: 'Uses a little more battery.',
                              value: p.motion == MotionLevel.full,
                              onChanged: (v) => set('motion', v ? 'full' : 'calm'),
                            ),
                          ],
                        },
                        const SizedBox(height: 22),
                        InkButton(
                          const ['Pick it up', 'That is me', 'Switch it on'][_step],
                          wide: true,
                          onTap: _next,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
