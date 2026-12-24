import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/catalogue.dart';
import '../../core/model/events.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/icons.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class DepotApp extends ConsumerStatefulWidget {
  const DepotApp({super.key, this.app});
  final String? app;
  @override
  ConsumerState<DepotApp> createState() => _DepotAppState();
}

class _DepotAppState extends ConsumerState<DepotApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    if (appById[widget.app] case final a?) return _Detail(a);
    final w = ref.watch(worldProvider), g = ref.read(worldProvider.notifier);
    final missing = catalogue.where((a) => !w.isInstalled(a.id)).toList();
    final star = missing.where((a) => g.installBlock(a) == null).firstOrNull ?? missing.firstOrNull;
    final groups = <String, List<AppManifest>>{};
    for (final a in catalogue) {
      if (_tab == 0 || w.isInstalled(a.id)) (groups[a.category] ??= []).add(a);
    }
    return AppPage(
      title: 'Depot',
      color: Hue.leaf,
      tabs: ['Everything', 'On this phone ${w.installed.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: ListView(
        padding: Gap.page,
        children: [
          if (_tab == 0 && star != null) ...[
            Semantics(
              container: true,
              button: true,
              child: GestureDetector(
                onTap: () => context.push('/app/depot/${star.id}'),
                child: SizedBox(
                  height: 190,
                  child: Poster(
                    seed: star.id.codeUnits.fold(3, (a, b) => a + b),
                    inks: Inks('', star.color, Hue.dusk),
                    cell: 6,
                    shade: .7,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Misprint(star.name, size: 36, a: star.color),
                          const SizedBox(height: 4),
                          ColoredBox(
                            color: Hue.ink,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              child: Text(
                                star.about,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Type.body(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          for (final e in groups.entries) ...[Heading(e.key), for (final a in e.value) _Row(a)],
        ],
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.a);
  final AppManifest a;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), has = w.isInstalled(a.id);
    final paid = w.count('paid:${a.id}') > 0;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/app/depot/${a.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              AppIcon(a.id, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: Type.strong(17)),
                    Text(
                      a.about,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body(13.5, Hue.mute),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (w.paused.contains(a.id))
                const Tag('PAUSED', color: Hue.brass)
              else if (has)
                const Icon(Icons.check_sharp, size: 20, color: Hue.leaf)
              else if (w.level < a.level)
                Tag('LEVEL ${a.level}', color: Hue.alert)
              else
                Tag(a.price == 0 || paid ? 'FREE' : '§${a.price}', color: Hue.brass),
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail(this.a);
  final AppManifest a;
  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> with SingleTickerProviderStateMixin {
  late final AnimationController _print = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void dispose() {
    _print.dispose();
    super.dispose();
  }

  Future<void> _install() async {
    ref.thud();
    final g = ref.read(worldProvider.notifier);
    final no = g.installBlock(widget.a);
    if (no != null) return say(context, no);
    // The app is already inside this one, so the wait is only for show.
    if (canMove(context, ref)) await _print.forward(from: 0);
    final problem = await g.install(widget.a);
    if (!mounted) return;
    _print.reset();
    problem == null ? ref.slam() : say(context, problem);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a, w = ref.watch(worldProvider), g = ref.read(worldProvider.notifier);
    final has = w.isInstalled(a.id), paused = w.paused.contains(a.id);
    final paid = w.count('paid:${a.id}') > 0, block = has ? null : g.installBlock(a);
    return AppPage(
      title: a.name,
      color: a.color,
      sim: a.reality == Reality.simulated,
      compact: true,
      child: ListView(
        padding: Gap.page,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _print,
                builder: (_, child) => _print.isAnimating
                    ? Stack(
                        children: [
                          AppIcon(a.id, size: 92, dim: true),
                          ClipRect(
                            child: Align(
                              alignment: Alignment.topCenter,
                              heightFactor: _print.value,
                              child: child,
                            ),
                          ),
                        ],
                      )
                    : child!,
                child: AppIcon(a.id, size: 92, dim: paused),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.maker, style: Type.strong(16)),
                    Text(a.category, style: Type.body(14, Hue.mute)),
                    const SizedBox(height: 8),
                    Tag(
                      a.reality.label.toUpperCase(),
                      color: switch (a.reality) {
                        Reality.real => Hue.leaf,
                        Reality.simulated => Hue.dusk,
                        Reality.mixed => Hue.tide,
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!has)
            AnimatedBuilder(
              animation: _print,
              builder: (_, _) => InkButton(
                _print.isAnimating
                    ? 'Printing'
                    : a.price == 0 || paid
                    ? 'Install'
                    : 'Install for §${a.price}',
                icon: Icons.download_sharp,
                color: a.color,
                wide: true,
                onTap: block != null || _print.isAnimating ? null : _install,
              ),
            )
          else if (paused)
            InkButton(
              'Resume',
              icon: Icons.play_arrow_sharp,
              color: a.color,
              wide: true,
              onTap: () => g.perform(Draft(Ev.moduleToggled, {'app': a.id, 'on': true})),
            )
          else if (a.id != 'depot')
            InkButton(
              'Open',
              icon: Icons.arrow_forward_sharp,
              color: a.color,
              wide: true,
              onTap: () => context.go('/app/${a.id}'),
            ),
          if (block != null) ...[
            const SizedBox(height: 10),
            Text(block, style: Type.strong(14.5, Hue.brass)),
            Text('Jobs in Ops pay scrip and signal.', style: Type.body(14, Hue.mute)),
          ],
          const SizedBox(height: 20),
          Text(a.about, style: Type.body(18)),
          const Heading('Good to know'),
          Fact('Connection', a.offline),
          Fact('May ask for', a.needs.isEmpty ? 'Nothing' : a.needs.join(', ')),
          Fact('Price', a.price == 0 ? 'Free' : '§${a.price}, simulated money'),
          if (a.level > 1) Fact('Needs', 'Level ${a.level}'),
          if (has && !a.core) ...[
            const Heading('Manage'),
            InkSwitch(
              'Use this app',
              about: 'Paused apps keep their data and leave the home screen.',
              value: !paused,
              onChanged: (on) => g.perform(Draft(Ev.moduleToggled, {'app': a.id, 'on': on})),
            ),
            const SizedBox(height: 12),
            HoldButton(
              'Remove',
              color: Hue.alert,
              onDone: () => g.perform(Draft(Ev.moduleRemoved, {'app': a.id})),
            ),
            const SizedBox(height: 8),
            Text('Your progress stays. Installing it again is free.', style: Type.body(13.5, Hue.mute)),
          ] else if (a.core) ...[
            const SizedBox(height: 18),
            Text('Part of the phone, so it cannot be removed.', style: Type.body(14, Hue.mute)),
          ],
        ],
      ),
    );
  }
}
