import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/prefs.dart';
import '../design/art.dart';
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
      body: Poster(
        seed: 7,
        scene: p.wallpaper.clamp(0, 5),
        inks: Inks.all[p.inks.clamp(0, Inks.all.length - 1)],
        cell: 7.5,
        shade: .55,
        animate: canMove(context, ref),
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Hue.ink,
                    boxShadow: [BoxShadow(color: Hue.flare, offset: Offset(6, 6))],
                  ),
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...switch (_step) {
                        0 => [
                          const Misprint('You found\na phone.', size: 44),
                          const SizedBox(height: 14),
                          Text(
                            'It belongs to a crew of printers in a city that scores its people. They would like you to keep it.',
                            style: Type.body(18),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const SimTag(),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Anything with this tag is fiction. Camera, map, music and sensors are real.',
                                  style: Type.body(14, Hue.mute),
                                ),
                              ),
                            ],
                          ),
                        ],
                        1 => [
                          const Misprint('Who is\nholding it?', size: 40),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _name,
                            maxLength: 24,
                            textCapitalization: TextCapitalization.words,
                            style: Type.body(20),
                            inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                            decoration: inkField('Any name you like'),
                            onSubmitted: (_) => _next(),
                          ),
                          Text(
                            'Leave it empty to be Proof. It stays on this phone.',
                            style: Type.body(14, Hue.mute),
                          ),
                        ],
                        _ => [
                          const Misprint('Pick your ink.', size: 40),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (final (i, k) in Inks.all.indexed)
                                Expanded(
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    selected: p.inks == i,
                                    label: k.name,
                                    child: GestureDetector(
                                      onTap: () {
                                        ref.tick();
                                        set('inks', i);
                                      },
                                      child: Container(
                                        height: 56,
                                        margin: const EdgeInsets.only(right: 6),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: p.inks == i ? Hue.paper : Hue.ink,
                                            width: 3,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: ColoredBox(color: k.a, child: const SizedBox.expand()),
                                            ),
                                            Expanded(
                                              child: ColoredBox(color: k.b, child: const SizedBox.expand()),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          InkSwitch(
                            'Moving wallpaper',
                            about: 'Looks best. Uses a little more battery.',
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
      ),
    );
  }
}
