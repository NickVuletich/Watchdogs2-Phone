import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/game.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'game.dart';
import 'hunt.dart';
import 'scene.dart';

/// Creatures that only the camera shows.
class GhostsApp extends StatelessWidget {
  const GhostsApp({super.key, this.page});
  final String? page;

  @override
  Widget build(BuildContext context) => page == 'hunt' ? const HuntPage() : const _Front();
}

class _Front extends ConsumerStatefulWidget {
  const _Front();
  @override
  ConsumerState<_Front> createState() => _FrontState();
}

class _FrontState extends ConsumerState<_Front> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    canMove(context, ref) ? _c.repeat() : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), w = ref.watch(worldProvider);
    int caught(Kind k) =>
        w.hunts.fold(0, (n, e) => n + (((e.data['kinds'] as Map?)?[k.name] as num?)?.toInt() ?? 0));
    Widget sum(String value, String name) => Expanded(
      child: Column(
        children: [
          Text(value, style: l.title(32)),
          Text(name, style: l.small(14)),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 60;
        return AppPage(
          title: 'Phantoms',
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: SizedBox(
                  height: 250,
                  child: LayoutBuilder(
                    builder: (_, box) => Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(painter: RoomPainter(Gaze(box.biggest, t * .05, .1, 0), t)),
                        for (final (k, x, y, size) in const [
                          (Kind.shell, -.95, -.5, 110.0),
                          (Kind.darter, 1.0, -.25, 120.0),
                          (Kind.drifter, 0.0, .15, 230.0),
                        ])
                          Align(
                            alignment: Alignment(x, y),
                            child: Transform.translate(
                              offset: Offset(0, 6 * ((t * .7 + x) % 2 - 1).abs()),
                              child: PhantomPicture(k, size: size, t: t + x),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Hold the phone up and turn round. They come from every side. Tap one to throw the net.',
                style: l.body(16),
              ),
              const SizedBox(height: 16),
              InkButton(
                'Start the hunt',
                icon: Icons.camera_sharp,
                wide: true,
                onTap: () => context.push('/app/ghosts/hunt'),
              ),
              const SizedBox(height: 24),
              if (w.hunts.isNotEmpty)
                Row(
                  children: [
                    sum(grouped(w.best(w.hunts, 'score')), 'best score'),
                    sum('${w.best(w.hunts, 'wave')}', 'best wave'),
                    sum(grouped(w.hunts.fold(0, (n, e) => n + e.integer('hits'))), 'caught'),
                  ],
                ),
              const Heading('Field notes'),
              for (final k in Kind.values)
                () {
                  final n = caught(k);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Panel(
                      padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
                      child: Row(
                        children: [
                          // An outline in the dark until the first one is caught.
                          ColorFiltered(
                            colorFilter: n == 0
                                ? ColorFilter.mode(l.raised, BlendMode.srcIn)
                                : const ColorFilter.mode(Color(0x00000000), BlendMode.dst),
                            child: PhantomPicture(k, size: 88, t: n == 0 ? .4 : t + k.index),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n == 0 ? 'Not caught yet' : k.label,
                                  style: l.title(21, n == 0 ? l.mute : null),
                                ),
                                Text(
                                  n == 0
                                      ? switch (k) {
                                          Kind.drifter => 'Seen in every wave.',
                                          Kind.darter => 'Seen from wave two.',
                                          Kind.shell => 'Seen from wave three.',
                                          Kind.howler => 'Seen in wave five.',
                                        }
                                      : k.about,
                                  style: l.small(14.5),
                                ),
                              ],
                            ),
                          ),
                          if (n > 0) Text('$n', style: l.title(26, colorOf(k))),
                        ],
                      ),
                    ),
                  );
                }(),
            ],
          ),
        );
      },
    );
  }
}
