import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/catalogue.dart';
import '../../core/content/dailies.dart';
import '../../core/services/actions.dart';
import '../../core/services/alerts.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/icons.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

const _card = Color(0xFFFFF7E3), _ink = Color(0xFF1D2A24), _soft = Color(0xFF66705F);
const _gold = Color(0xFFFFC928), _green = Color(0xFF0E8A55);

/// Three challenges a day and three a week, on a card with stamps.
class TasksApp extends ConsumerWidget {
  const TasksApp({super.key});

  Future<void> _remind(BuildContext context, WidgetRef ref, bool on) async {
    final alerts = ref.read(alertsProvider), prefs = ref.read(prefsProvider.notifier);
    if (!on) {
      await alerts.drop('dailies');
      await prefs.set('dailyReminder', false);
      if (context.mounted) say(context, 'No more reminders');
      return;
    }
    final now = ref.read(clockProvider)();
    var at = DateTime(now.year, now.month, now.day, 18);
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, 18);
    final ok = await alerts.plan(
      'dailies',
      at,
      title: 'Three challenges are waiting',
      body: 'They change at midnight',
      route: '/app/tasks',
      daily: true,
    );
    if (ok) await prefs.set('dailyReminder', true);
    if (context.mounted) {
      say(context, ok ? 'Every day at six in the evening' : 'Allow notifications in the system settings');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    final reminded = ref.watch(prefsProvider.select((p) => p.dailyReminder));
    final streak = w.streak(now), game = ref.read(worldProvider.notifier);
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final monday = weekOf(now), next = DateTime(monday.year, monday.month, monday.day + 7);
    String left(Duration d) => d.inHours >= 24
        ? '${d.inDays} day${d.inDays == 1 ? '' : 's'} left'
        : d.inHours > 0
        ? '${d.inHours} h ${d.inMinutes % 60} min left'
        : '${d.inMinutes + 1} min left';
    return AppPage(
      title: 'Challenges',
      actions: [
        IconTap(
          reminded ? Icons.notifications_active_sharp : Icons.notifications_none_sharp,
          reminded ? 'Stop the daily reminder' : 'Remind me every evening',
          onTap: () => _remind(context, ref, !reminded),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _StampCard(monday, now),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Text(
              streak == 0
                  ? 'Collect all three of a day to start a row. Every day in it pays a tenth more.'
                  : streak == 1
                  ? 'One day in a row. Rewards are 10% higher.'
                  : '$streak days in a row. Rewards are ${(game.streakBonus * 100).round()}% higher.',
              style: l.body(15.5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Heading(
              'Today',
              trailing: Text(left(midnight.difference(now)), style: l.strong(14, l.mute)),
            ),
          ),
          for (final d in dailiesOf(now)) _Ticket(d, weekly: false, key: ValueKey('${dayKey(now)}${d.id}')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Heading(
              'This week',
              trailing: Text(left(next.difference(now)), style: l.strong(14, l.mute)),
            ),
          ),
          for (final d in weekliesOf(now)) _Ticket(d, weekly: true, key: ValueKey('${weekKey(now)}${d.id}')),
        ],
      ),
    );
  }
}

/// One week of the loyalty card.
class _StampCard extends ConsumerWidget {
  const _StampCard(this.monday, this.now);
  final DateTime monday, now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), l = Look.of(context), today = dayOf(now);
    final all = w.dailies.values.fold(0, (n, s) => n + s.length);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Week of ${months[monday.month - 1].substring(0, 3)} ${monday.day}',
                  style: l.title(26, _ink),
                ),
              ),
              Text(all == 1 ? '1 stamp so far' : '$all stamps so far', style: l.strong(14, _soft)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: () {
                    final day = DateTime(monday.year, monday.month, monday.day + i);
                    final n = w.dailies[dayKey(day)]?.length ?? 0;
                    return Semantics(
                      container: true,
                      label: '${weekdays[i]}, ${n >= 3 ? 'complete' : '$n of 3'}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 46,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: FittedBox(
                                child: n >= 3
                                    ? TweenAnimationBuilder<double>(
                                        tween: Tween(begin: 1.9, end: 1),
                                        duration: MediaQuery.disableAnimationsOf(context)
                                            ? Duration.zero
                                            : const Duration(milliseconds: 320),
                                        curve: Curves.easeInCubic,
                                        builder: (_, v, child) => Transform.scale(
                                          scale: v,
                                          child: Transform.rotate(
                                            angle: (i * 37 % 11 - 5) * .05,
                                            child: child,
                                          ),
                                        ),
                                        child: const AppIcon('tasks', size: 46),
                                      )
                                    : CustomPaint(
                                        size: const Size.square(46),
                                        painter: _SlotPainter(n, day == today, day.isBefore(today)),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            weekdays[i].substring(0, 2),
                            textScaler: TextScaler.noScaling,
                            style: l.strong(13, day == today ? _ink : _soft),
                          ),
                        ],
                      ),
                    );
                  }(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An empty place on the card, a third fuller for every challenge.
class _SlotPainter extends CustomPainter {
  _SlotPainter(this.n, this.today, this.past);
  final int n;
  final bool today, past;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 3;
    if (today) c.drawCircle(m, r, Paint()..color = _gold.withValues(alpha: .35));
    for (var i = 0; i < 3; i++) {
      c.drawArc(
        Rect.fromCircle(center: m, radius: r),
        -math.pi / 2 + i * 2 * math.pi / 3 + .1,
        2 * math.pi / 3 - .2,
        false,
        Paint()
          ..color = i < n ? _green : _ink.withValues(alpha: past ? .13 : .26)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(_SlotPainter o) => o.n != n || o.today != today || o.past != past;
}

/// A ticket with a stub. The stub is torn off when it is collected.
class _Ticket extends ConsumerWidget {
  const _Ticket(this.d, {super.key, required this.weekly});
  final Daily d;
  final bool weekly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final n = game.dailyProgress(d, weekly: weekly), taken = game.dailyCollected(d, weekly: weekly);
    final ready = !taken && n >= d.goal, still = MediaQuery.disableAnimationsOf(context);
    final open = w.canOpen(d.app);
    final pays = d.reward.scale(scrip: 1 + (taken ? 0 : game.streakBonus)).scrip;
    Future<void> tap() async {
      if (taken) return say(context, 'Already collected');
      if (!ready) {
        unawaited(context.push(open ? d.link : '/app/depot/${d.app}'));
        return;
      }
      final r = await game.collect(d, weekly: weekly);
      if (r == null) return;
      ref.slam();
      if (context.mounted) say(context, '+${r.scrip} scrip and ${r.signal} signal');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        button: true,
        label:
            '${d.name}. ${d.about}. ${taken
                ? 'Collected'
                : ready
                ? 'Ready. Collect $pays scrip'
                : '$n of ${d.goal}. Pays $pays scrip'}',
        excludeSemantics: true,
        onTap: tap,
        child: GestureDetector(
          onTap: () {
            ref.tick();
            unawaited(tap());
          },
          child: AnimatedOpacity(
            duration: still ? Duration.zero : const Duration(milliseconds: 260),
            opacity: taken ? .62 : 1,
            child: ClipPath(
              clipper: const _TicketShape(stub: 92),
              child: ColoredBox(
                color: _card,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 13, 14, 14),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Hue.ink,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: AppIcon(d.app, size: 44),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(d.name, style: l.title(20, _ink)),
                                    const SizedBox(height: 1),
                                    Text(d.about, style: Type.body(14, _soft).copyWith(height: 1.25)),
                                    if (d.goal > 1 && !taken) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Meter(
                                              n / d.goal,
                                              color: _green,
                                              track: const Color(0xFFE6DBBE),
                                              height: 7,
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Text(
                                            '${grouped(n)} of ${grouped(d.goal)}${d.unit.isEmpty ? '' : ' ${d.unit}'}',
                                            style: Type.strong(12.5, _soft),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (!open) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        'Get ${appById[d.app]!.name} in App Shop',
                                        style: Type.strong(13, _green),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedContainer(
                        duration: still ? Duration.zero : const Duration(milliseconds: 260),
                        width: 92,
                        color: ready ? _gold : (taken ? const Color(0xFFDDEBCF) : const Color(0xFFF1E6C8)),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: taken
                              ? [
                                  Transform.rotate(
                                    angle: -.16,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: _green, width: 3),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Paid',
                                        textScaler: TextScaler.noScaling,
                                        style: l.title(22, _green),
                                      ),
                                    ),
                                  ),
                                ]
                              : [
                                  Text('§$pays', textScaler: TextScaler.noScaling, style: l.title(27, _ink)),
                                  Text(
                                    ready ? 'Collect' : '+${d.signal} signal',
                                    textScaler: TextScaler.noScaling,
                                    style: Type.strong(ready ? 15 : 12.5, ready ? _ink : _soft),
                                  ),
                                ],
                        ),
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

/// Two notches and a row of holes where the stub begins.
class _TicketShape extends CustomClipper<Path> {
  const _TicketShape({required this.stub});
  final double stub;

  @override
  Path getClip(Size s) {
    final x = s.width - stub;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: 8))
      ..addOval(Rect.fromCircle(center: Offset(x, s.height), radius: 8));
    for (var y = 17.0; y < s.height - 12; y += 9) {
      holes.addOval(Rect.fromCircle(center: Offset(x, y), radius: 1.9));
    }
    return Path.combine(
      PathOperation.difference,
      Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(12))),
      holes,
    );
  }

  @override
  bool shouldReclip(_TicketShape o) => o.stub != stub;
}
