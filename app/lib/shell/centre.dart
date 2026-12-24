import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/content/vehicles.dart';
import '../core/model/events.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// The notification centre, pulled down from the top.
Future<void> showCentre(BuildContext context) {
  // A banner can replace the strip that opened this, so its context cannot be
  // used later.
  final router = GoRouter.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Close notifications',
    barrierDismissible: true,
    barrierColor: Hue.ink.withValues(alpha: .7),
    transitionDuration: const Duration(milliseconds: 230),
    transitionBuilder: (_, a, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(0, -1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
      child: child,
    ),
    pageBuilder: (c, _, _) => _Centre(onOpen: (r) => router.push(r)),
  );
}

class _Centre extends ConsumerStatefulWidget {
  const _Centre({required this.onOpen});
  final void Function(String route) onOpen;
  @override
  ConsumerState<_Centre> createState() => _CentreState();
}

class _CentreState extends ConsumerState<_Centre> {
  late final Set<String> _fresh;
  late final Game _game;

  @override
  void initState() {
    super.initState();
    _game = ref.read(worldProvider.notifier);
    _fresh = {
      for (final n in ref.read(worldProvider).notices)
        if (!n.read) n.id,
    };
    if (_fresh.isNotEmpty) Future.microtask(() => _game.perform(const Draft(Ev.noticesRead)));
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider), prefs = ref.watch(prefsProvider);
    final set = ref.read(prefsProvider.notifier).set;
    final notices = w.notices.reversed.toList();
    final d = w.activeDelivery;
    return Align(
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onVerticalDragEnd: (e) {
          if ((e.primaryVelocity ?? 0) < -250) Navigator.pop(context);
        },
        child: Material(
          color: Hue.ink2,
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Hue.flare, width: 5)),
            ),
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: Misprint('Alerts', size: 30)),
                    if (notices.isNotEmpty)
                      TextButton(
                        onPressed: () => _game.perform(const Draft(Ev.noticeCleared)),
                        child: Text('Clear all', style: Type.strong(14, Hue.mute)),
                      ),
                    IconTap(Icons.close_sharp, 'Close', onTap: () => Navigator.pop(context)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Quick(
                      'Banners',
                      Icons.notifications_sharp,
                      prefs.banners,
                      () => set('banners', !prefs.banners),
                    ),
                    _Quick(
                      'Haptics',
                      Icons.vibration_sharp,
                      prefs.haptics,
                      () => set('haptics', !prefs.haptics),
                    ),
                    _Quick(
                      'Motion',
                      Icons.animation_sharp,
                      prefs.motion == MotionLevel.full,
                      () => set('motion', prefs.motion == MotionLevel.full ? 'calm' : 'full'),
                    ),
                    _Quick(
                      'Real GPS',
                      Icons.my_location_sharp,
                      prefs.realPosition,
                      () => set('realPosition', !prefs.realPosition),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (d != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      accent: Hue.brass,
                      color: Hue.ink3,
                      onTap: () => _open('/app/wheels'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${vehicleById[d.vehicle]?.name} is on its way, ${mmss(d.arrives.difference(now).isNegative ? Duration.zero : d.arrives.difference(now))}',
                            style: Type.strong(15),
                          ),
                          const SizedBox(height: 8),
                          Meter(d.progress(now), color: Hue.brass),
                        ],
                      ),
                    ),
                  ),
                if (notices.isEmpty)
                  const Empty('All quiet', 'Alerts from your apps appear here.')
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: notices.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final n = notices[i];
                        return Dismissible(
                          key: ValueKey(n.id),
                          onDismissed: (_) => _game.perform(Draft(Ev.noticeCleared, {'notice': n.id})),
                          child: Panel(
                            color: _fresh.contains(n.id) ? Hue.ink3 : Hue.ink,
                            accent: _fresh.contains(n.id) ? appById[n.app]?.color : null,
                            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                            onTap: n.route == null ? null : () => _open(n.route!),
                            child: Row(
                              children: [
                                AppIcon(n.app, size: 34),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(n.title, style: Type.strong(15)),
                                      Text(
                                        n.body,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Type.body(13.5, Hue.mute),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(ago(n.at, now), style: Type.state(11, Hue.mute)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(String route) {
    Navigator.pop(context);
    widget.onOpen(route);
  }
}

class _Quick extends ConsumerWidget {
  const _Quick(this.label, this.icon, this.on, this.onTap);
  final String label;
  final IconData icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Expanded(
    child: Semantics(
      toggled: on,
      enabled: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          ref.tick();
          onTap();
        },
        child: ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.only(right: 6),
            height: 62,
            color: on ? Hue.paper : Hue.ink3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 21, color: on ? Hue.ink : Hue.mute),
                const SizedBox(height: 4),
                Text(label, maxLines: 1, style: Type.body(12, on ? Hue.ink : Hue.mute, 600)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
