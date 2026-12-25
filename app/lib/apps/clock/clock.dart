import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/clockwork.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/dial.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'alarm_sheet.dart';
import 'timer.dart';
import 'watch.dart';
import 'world.dart';

/// Alarms, timers, a stopwatch and the time elsewhere.
class ClockApp extends StatelessWidget {
  const ClockApp({super.key, this.page});
  final String? page;

  static const _pages = ['', 'timer', 'watch', 'world'];

  @override
  Widget build(BuildContext context) {
    final tab = _pages.indexOf(page ?? '').clamp(0, 3);
    return AppPage(
      title: 'Clock',
      tabs: const ['Alarm', 'Timer', 'Stopwatch', 'World'],
      tab: tab,
      onTab: (i) => context.go(i == 0 ? '/app/clock' : '/app/clock/${_pages[i]}'),
      actions: [
        if (tab == 0) IconTap(Icons.add_sharp, 'New alarm', size: 28, onTap: () => editAlarm(context, null)),
      ],
      child: switch (tab) {
        1 => const TimerPage(),
        2 => const WatchPage(),
        3 => const WorldPage(),
        _ => const _Alarms(),
      },
    );
  }
}

/// "in 7 h 12 min".
String untilText(Duration d) {
  final m = (d.inSeconds / 60).ceil();
  if (m < 60) return 'in $m min';
  if (m < 24 * 60) return 'in ${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}';
  final days = (m / 1440).round();
  return 'in $days day${days == 1 ? '' : 's'}';
}

String daysText(Alarm a, DateTime now) {
  final d = a.days;
  if (d.length == 7) return 'Every day';
  if (d.length == 5 && !d.contains(6) && !d.contains(7)) return 'Weekdays';
  if (d.length == 2 && d.contains(6) && d.contains(7)) return 'Weekends';
  if (d.isNotEmpty) return [for (final x in d.toList()..sort()) weekdays[x - 1].substring(0, 3)].join(', ');
  final t = a.on ? a.once ?? a.after(now) : a.after(now);
  return t.day == now.day ? 'Today' : 'Tomorrow';
}

class _Alarms extends ConsumerWidget {
  const _Alarms();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), alarms = ref.watch(alarmsProvider), now = ref.watch(tickProvider);
    final h24 = ref.watch(prefsProvider.select((p) => p.clock24));
    Alarm? first;
    DateTime? due;
    for (final a in alarms) {
      final t = a.next(now);
      if (t != null && t.isAfter(now) && (due == null || t.isBefore(due))) (first, due) = (a, t);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        LayoutBuilder(
          builder: (_, box) => Center(
            child: ClockDial(now, size: (box.maxWidth * .68).clamp(180, 280), mark: due, numbers: true),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(
            due == null ? 'No alarm is set' : 'Rings ${untilText(due.difference(now))}',
            textAlign: TextAlign.center,
            style: l.title(30),
          ),
        ),
        if (first != null && first.label.isNotEmpty)
          Text(first.label, textAlign: TextAlign.center, style: l.body(16, l.mute)),
        const SizedBox(height: 20),
        if (alarms.isEmpty)
          InkButton('Set an alarm', icon: Icons.add_sharp, wide: true, onTap: () => editAlarm(context, null)),
        for (final a in alarms)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Row(a, now, h24, key: ValueKey(a.id)),
          ),
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.a, this.now, this.h24, {super.key});
  final Alarm a;
  final DateTime now;
  final bool h24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), t = DateTime(2000, 1, 1, a.hour, a.minute);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: a.on ? 1 : .72,
      child: Material(
        color: l.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                child: InkWell(
                  onTap: () => editAlarm(context, a),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 4, 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: clockText(t, h24: h24),
                            style: l.title(46),
                            children: [
                              if (!h24)
                                TextSpan(text: a.hour < 12 ? ' AM' : ' PM', style: l.title(20, l.mute)),
                            ],
                          ),
                        ),
                        Text(
                          [if (a.label.isNotEmpty) a.label, daysText(a, now)].join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: l.small(14.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 92,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: Semantics(
                  container: true,
                  toggled: a.on,
                  label: 'Alarm at ${clockText(t, h24: h24)}',
                  onTap: () => _flip(context, ref),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _flip(context, ref),
                    child: SizedBox(
                      height: 72,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 64,
                          height: 36,
                          padding: const EdgeInsets.all(4),
                          alignment: a.on ? Alignment.centerRight : Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: a.on ? l.text : l.raised,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: a.on ? l.ground : l.mute,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _flip(BuildContext context, WidgetRef ref) async {
    ref.tick();
    final how = await ref.read(clockworkProvider.notifier).save(a.copy(on: !a.on));
    if (!a.on && context.mounted) sayHow(context, how);
  }
}

/// Says it only when the alarm may not wake them.
void sayHow(BuildContext context, Waker how) {
  if (how == Waker.none) {
    say(context, 'Rings only while the app is open. Allow notifications in the system settings');
  }
}
