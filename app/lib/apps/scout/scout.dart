import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/places.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class ScoutApp extends ConsumerStatefulWidget {
  const ScoutApp({super.key});
  @override
  ConsumerState<ScoutApp> createState() => _ScoutAppState();
}

class _ScoutAppState extends ConsumerState<ScoutApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider);
    ref.watch(positionProvider);
    final real = ref.watch(prefsProvider).realPosition, here = ref.read(positionProvider.notifier).here;
    double far(Place p) => here == null ? 0 : metresBetween(here.lat, here.lon, p.lat, p.lon);
    final near = [...landmarks]..sort((a, b) => far(a).compareTo(far(b)));
    final seen = landmarks.where((p) => w.visited.containsKey(p.id)).length;
    final game = ref.read(worldProvider.notifier);
    return AppPage(
      title: 'Scout',
      color: Hue.leaf,
      actions: [
        if (!real) const SimTag(),
        const SizedBox(width: 8),
        Tag('$seen/${landmarks.length}', color: Hue.leaf, solid: true),
        const SizedBox(width: 6),
      ],
      tabs: const ['Places', 'Photo challenges'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 0
          ? ListView.builder(
              padding: Gap.page,
              itemCount: near.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      real
                          ? here == null
                                ? ref.read(positionProvider).problem ?? 'Looking for your position'
                                : 'Real visits pay three times as much. Check in from ${game.checkInRange.round()} m.'
                          : 'You are walking the story city. Switch on Real GPS in alerts or Atlas to visit places for real.',
                      style: Type.body(14.5, Hue.mute),
                    ),
                  );
                }
                final p = near[i - 1], done = w.visited.containsKey(p.id), d = far(p);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: EdgeInsets.zero,
                    label: p.name,
                    onTap: () => context.push('/app/atlas?place=${p.id}'),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 66,
                          height: 74,
                          child: Poster(
                            seed: p.id.codeUnits.fold(0, (a, b) => a + b),
                            cell: 3.6,
                            inks: done ? Inks.all[3] : const Inks('', Hue.line, Hue.ink3),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: Type.strong(16)),
                              Text(p.kind, style: Type.body(13.5, Hue.mute)),
                            ],
                          ),
                        ),
                        if (here != null)
                          Text(
                            d < 1000 ? '${d.round()} m' : '${(d / 1000).toStringAsFixed(1)} km',
                            style: Type.state(13, d <= game.checkInRange ? Hue.leaf : Hue.mute),
                          ),
                        SizedBox(
                          width: 42,
                          child: done ? const Icon(Icons.check_box_sharp, color: Hue.leaf, size: 20) : null,
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          : ListView(
              padding: Gap.page,
              children: [
                for (final c in challenges)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      accent: w.challengesDone.contains(c.id) ? Hue.leaf : Hue.line,
                      onTap: w.challengesDone.contains(c.id)
                          ? null
                          : () => context.push('/app/cam${c.filter == null ? '' : '?lens=${c.filter}'}'),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: Type.display(18)),
                                const SizedBox(height: 3),
                                Text(c.about, style: Type.body(14.5, Hue.mute)),
                                const SizedBox(height: 6),
                                Text(
                                  '+${c.signal} signal${c.scrip > 0 ? ' · +${c.scrip} scrip' : ''}',
                                  style: Type.state(12, Hue.brass),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            w.challengesDone.contains(c.id)
                                ? Icons.check_box_sharp
                                : Icons.photo_camera_sharp,
                            color: w.challengesDone.contains(c.id) ? Hue.leaf : Hue.paper,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
