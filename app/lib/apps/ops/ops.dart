import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/entities.dart';
import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/records.dart';
import '../../core/model/events.dart';
import '../../core/model/world.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/widgets.dart';
import 'awards.dart';
import 'circuits.dart';
import 'targets.dart';

class OpsApp extends ConsumerStatefulWidget {
  const OpsApp({super.key, this.page, this.item});

  /// A job, or one of the pages 'targets', 'circuits' and 'awards'.
  final String? page, item;
  @override
  ConsumerState<OpsApp> createState() => _OpsAppState();
}

/// The spray colour of every poster.
const _spray = {
  'op_wake': Color(0xFFFFD21F), 'op_change': Color(0xFF3EE07A), 'op_flicker': Color(0xFFFF3D7F), //
  'op_wave': Color(0xFF25DB97), 'op_relay': Color(0xFF39B5E8), 'op_anselm': Color(0xFFB18BFF),
  'op_halo': Color(0xFFF7F6F1), 'op_wheels': Color(0xFFFF8A2B), 'op_driver': Color(0xFFFFAF2B),
  'op_bench': Color(0xFF6D97FF), 'op_swarm': Color(0xFF2BD6CC), 'op_overcast': Color(0xFFFF7644),
  'op_proof': Color(0xFFF2EFE6), 'op_high': Color(0xFFC6F135), 'op_walls': Color(0xFFFF55C4),
};

Color sprayOf(String op) => _spray[op] ?? const Color(0xFFFF4B33);

class _OpsAppState extends ConsumerState<OpsApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    switch (widget.page) {
      case 'targets':
        return TargetsPage(entity: widget.item);
      case 'circuits':
        return const CircuitsPage();
      case 'awards':
        return const AwardsPage();
    }
    final open = operationById[widget.page];
    if (open != null) return _OpPage(open);
    final w = ref.watch(worldProvider);
    final active = [
      for (final o in operations)
        if (w.opAvailable(o)) o,
    ];
    final done = [
      for (final o in operations.reversed)
        if (w.opsDone.containsKey(o.id)) o,
    ];
    return AppPage(
      title: 'Operations',
      tabs: ['Jobs ${active.length}', 'My goals', 'Done ${done.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: switch (_tab) {
        0 => _Wall(w, active),
        1 => const _Goals(),
        _ =>
          done.isEmpty
              ? const Empty('Nothing finished yet', 'Jobs you complete are kept here with what they paid.')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                  children: [
                    LayoutBuilder(
                      builder: (_, box) => Wrap(
                        spacing: 12,
                        runSpacing: 18,
                        children: [for (final o in done) _Poster(o, w, width: (box.maxWidth - 12.5) / 2)],
                      ),
                    ),
                  ],
                ),
      },
    );
  }
}

/// The job being followed as a big poster, then all others by kind.
class _Wall extends StatelessWidget {
  const _Wall(this.w, this.active);
  final World w;
  final List<Operation> active;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final lead = active.where((o) => o.id == w.tracked).firstOrNull ?? active.firstOrNull;
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        if (lead == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Empty('Every job is finished', 'The city is quiet. Circuits, rides and photos still pay.'),
          )
        else
          _Lead(lead, w),
        Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 0), child: _Tools(w)),
        for (final k in OpKind.values)
          if ([
                for (final o in operations)
                  if (o.kind == k && !w.opsDone.containsKey(o.id) && o != lead) o,
              ]
              case final some when some.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
              child: Semantics(header: true, child: Text(k.label, style: l.title(30))),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 20, right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // What can be done now comes first.
                  for (final o in [...some.where(w.opAvailable), ...some.where((o) => !w.opAvailable(o))])
                    Padding(padding: const EdgeInsets.only(right: 12), child: _Poster(o, w, width: 158)),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _Lead extends ConsumerWidget {
  const _Lead(this.o, this.w);
  final Operation o;
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), c = sprayOf(o.id), step = w.currentStep(o);
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/ops/${o.id}');
        },
        child: Stack(
          alignment: Alignment.bottomLeft,
          children: [
            SizedBox(height: 470, child: Pic(Art.job(o.id), align: const Alignment(0, -.2))),
            Positioned.fill(child: Fade(color: l.ground, from: .56, strength: 1)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 290, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (w.tracked == o.id)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.push_pin_sharp, size: 16, color: c),
                        const SizedBox(width: 5),
                        Text('Tracked', style: l.strong(14, c)),
                      ],
                    ),
                  Text(o.name, style: l.title(56).copyWith(height: .92)),
                  const SizedBox(height: 10),
                  if (step != null) Text(step.text, style: l.body(17)),
                  const SizedBox(height: 14),
                  RouteDots(total: o.steps.length, done: w.stepOf(o), color: c),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How far a job is: one stop for every step, joined by a painted line.
class RouteDots extends StatelessWidget {
  const RouteDots({super.key, required this.total, required this.done, required this.color, this.size = 16});
  final int total, done;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$done of $total steps done',
    child: CustomPaint(
      size: Size(double.infinity, size),
      painter: _DotsPainter(total, done, color, Look.of(context)),
    ),
  );
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.total, this.done, this.color, this.l);
  final int total, done;
  final Color color;
  final Look l;

  @override
  void paint(Canvas c, Size s) {
    final r = s.height / 2, gap = total < 2 ? 0.0 : (s.width - 2 * r) / (total - 1);
    Offset at(int i) => Offset(r + gap * i, r);
    final line = Paint()..strokeWidth = r * .55;
    if (total > 1) {
      c.drawLine(at(0), at(total - 1), line..color = l.line);
      if (done > 0) c.drawLine(at(0), at(math.min(done, total - 1)), line..color = color);
    }
    for (var i = 0; i < total; i++) {
      if (i < done) {
        c.drawCircle(at(i), r * .82, Paint()..color = color);
      } else {
        final now = i == done;
        c
          ..drawCircle(at(i), now ? r : r * .7, Paint()..color = now ? color : l.line)
          ..drawCircle(at(i), now ? r * .56 : r * .36, Paint()..color = l.ground);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter o) => o.done != done || o.total != total || o.color != color;
}

/// The other ways to make progress, with how far each one is.
class _Tools extends ConsumerWidget {
  const _Tools(this.w);
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return Column(
      children: [
        for (final (icon, name, state, v, color, page) in [
          (
            Icons.radar_sharp, 'Targets', '${w.scanned.length} of ${entities.length} scanned', //
            w.scanned.length / entities.length, const Color(0xFF2BD6CC), 'targets',
          ),
          (
            Icons.electric_bolt_sharp, 'Circuits', '${w.breakerStars.length} of $levels closed', //
            w.breakerStars.length / levels, const Color(0xFFFFC02B), 'circuits',
          ),
          (
            Icons.workspace_premium_sharp, 'Awards', '${earnedRecords(w)} of ${records.length} earned', //
            earnedRecords(w) / records.length, const Color(0xFFFF7644), 'awards',
          ),
        ])
          Semantics(
            container: true,
            button: true,
            label: '$name, $state',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ref.tick();
                context.push('/app/ops/$page');
              },
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: l.raised, width: 2)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 44,
                          child: CustomPaint(
                            painter: _DialPainter(v.clamp(0, 1), color, l.raised),
                            child: Icon(icon, size: 22, color: color),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: l.title(26)),
                              Text(state, style: l.small(13.5)),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_sharp, size: 20, color: l.mute),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.v, this.color, this.back);
  final double v;
  final Color color, back;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final r = (Offset.zero & s).deflate(2);
    c
      ..drawArc(r, 0, math.pi * 2, false, p..color = back)
      ..drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p..color = color);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.v != v;
}

class _Poster extends ConsumerWidget {
  const _Poster(this.o, this.w, {required this.width});
  final Operation o;
  final World w;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), c = sprayOf(o.id);
    final done = w.opsDone.containsKey(o.id), open = w.opAvailable(o) || done;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/ops/${o.id}');
        },
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: width * 1.2,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColorFiltered(
                      colorFilter: ColorFilter.matrix(open ? _asIs : _asleep),
                      child: Pic(Art.job(o.id), align: Alignment.topCenter),
                    ),
                    if (!open)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: l.ground.withValues(alpha: .75),
                          ),
                          child: const Icon(Icons.lock_sharp, size: 24),
                        ),
                      ),
                    if (done) Center(child: Stamp('Done', c, size: width * .24)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(o.name, style: l.title(23, open ? l.text : l.mute)),
              const SizedBox(height: 5),
              if (done)
                Text(o.reward.label.replaceAll(' · ', ', '), style: l.small(13))
              else if (open)
                RouteDots(total: o.steps.length, done: w.stepOf(o), color: c, size: 11)
              else
                Text('After ${_before(o, w)}', style: l.small(13)),
            ],
          ),
        ),
      ),
    );
  }
}

String _before(Operation o, World w) =>
    o.needs.where((n) => !w.opsDone.containsKey(n)).map((n) => operationById[n]!.name).join(' and ');

const _asIs = <double>[1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];
const _asleep = <double>[
  .13, .26, .05, 0, 0, .13, .26, .05, 0, 0, .13, .26, .05, 0, 0, 0, 0, 0, 1, 0, //
];

/// A rubber stamp, pressed on at an angle.
class Stamp extends StatelessWidget {
  const Stamp(this.text, this.color, {super.key, this.size = 44});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -.2,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: size * .34, vertical: size * .1),
        decoration: BoxDecoration(
          color: Look.of(context).ground.withValues(alpha: .72),
          border: Border.all(color: color, width: size * .1),
        ),
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: Look.of(context).title(size, color).copyWith(height: 1.1),
        ),
      ),
    ),
  );
}

class _OpPage extends ConsumerWidget {
  const _OpPage(this.o);
  final Operation o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final l = Look.of(context), c = sprayOf(o.id);
    final done = w.opsDone.containsKey(o.id), open = w.opAvailable(o);
    final at = done ? o.steps.length : w.stepOf(o), r = o.reward;
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            alignment: Alignment.bottomLeft,
            children: [
              SizedBox(
                height: 450,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix(open || done ? _asIs : _asleep),
                  child: Pic(Art.job(o.id), align: const Alignment(0, -.2)),
                ),
              ),
              Positioned.fill(child: Fade(color: l.ground, from: .55, strength: 1)),
              if (done)
                Positioned(
                  top: 96,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 420),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Opacity(
                        opacity: v.clamp(0, 1),
                        child: Transform.scale(scale: 1 + (1 - v) * 1.4, child: child),
                      ),
                      child: Stamp('Done', c, size: 62),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 290, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.kind.label, style: l.strong(15, c)),
                    Semantics(header: true, child: Text(o.name, style: l.title(62).copyWith(height: .9))),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(o.brief, style: l.body(17)),
                const SizedBox(height: 18),
                // What it pays.
                Wrap(
                  spacing: 22,
                  runSpacing: 10,
                  children: [
                    for (final (n, name) in [
                      (r.signal, 'signal'),
                      (r.scrip, 'scrip'),
                      (r.points, r.points == 1 ? 'research point' : 'research points'),
                      (r.keys, r.keys == 1 ? 'key' : 'keys'),
                      (r.reach, 'followers'),
                    ])
                      if (n > 0)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('+${grouped(n)}', style: l.title(30, c)),
                            Text(name, style: l.small(13)),
                          ],
                        ),
                  ],
                ),
                const SizedBox(height: 24),
                for (final (i, s) in o.steps.indexed)
                  _StepRow(
                    s,
                    number: i + 1,
                    done: i < at,
                    now: open && i == at,
                    last: i == o.steps.length - 1,
                    color: c,
                    count: i == at ? w.opCounts[o.id] ?? 0 : 0,
                  ),
                const SizedBox(height: 16),
                if (open && w.tracked != o.id)
                  InkButton(
                    'Track this job',
                    icon: Icons.push_pin_sharp,
                    wide: true,
                    quiet: true,
                    onTap: () => game.perform(Draft(Ev.opTracked, {'op': o.id})),
                  )
                else if (open)
                  InkButton(
                    'Stop tracking',
                    quiet: true,
                    wide: true,
                    onTap: () => game.perform(const Draft(Ev.opTracked)),
                  )
                else if (!done)
                  Row(
                    children: [
                      const Icon(Icons.lock_sharp, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Opens after ${_before(o, w)}', style: l.strong(15))),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A stop on the route of a job. The line behind it is painted as far as the
/// job has come.
class _StepRow extends StatelessWidget {
  const _StepRow(
    this.s, {
    required this.number,
    required this.done,
    required this.now,
    required this.last,
    required this.count,
    required this.color,
  });
  final OpStep s;
  final bool done, now, last;
  final int number, count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? color : l.ground,
                    border: Border.all(color: done || now ? color : l.line, width: now ? 4 : 2),
                  ),
                  child: done
                      ? Icon(Icons.check_sharp, size: 20, color: Look.on(color), semanticLabel: 'Done')
                      : Text(
                          '$number',
                          textScaler: TextScaler.noScaling,
                          style: l.title(19, now ? l.text : l.mute),
                        ),
                ),
                if (!last) Expanded(child: Container(width: 4, color: done ? color : l.raised)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: now ? 2 : 6, bottom: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.text, style: now ? l.title(27) : l.body(16, l.mute)),
                  if (now && s.count > 1) ...[
                    const SizedBox(height: 10),
                    RouteDots(total: s.count, done: count, color: color, size: 13),
                    const SizedBox(height: 4),
                    Text('$count of ${s.count}', style: l.small(13.5)),
                  ],
                  if (now && (s.route != null || s.place != null)) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (s.route != null)
                          InkButton(
                            'Go',
                            icon: Icons.arrow_forward_sharp,
                            color: color,
                            onTap: () => context.push(_link(s)),
                          ),
                        if (s.place != null && !(s.route ?? '').startsWith('/app/atlas')) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Semantics(
                              container: true,
                              button: true,
                              label: 'Show ${placeById[s.place]!.name} on the map',
                              excludeSemantics: true,
                              onTap: () => context.push('/app/atlas?place=${s.place}'),
                              child: InkButton(
                                placeById[s.place]!.name,
                                icon: Icons.place_sharp,
                                quiet: true,
                                onTap: () => context.push('/app/atlas?place=${s.place}'),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Opens the exact node, not only the app.
  static String _link(OpStep s) {
    final e = s.where['entity'], a = s.where['ability'], t = s.where['thread'], l = s.where['lesson'];
    if (e != null) return '/app/ops/targets/$e';
    if (a != null) return '/app/research/$a';
    if (t != null) return '/app/crew/$t';
    if (l != null) return '/app/guide/$l';
    return s.route!;
  }
}

class _Goals extends ConsumerWidget {
  const _Goals();

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController(), steps = TextEditingController();
    await showInkSheet<void>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('New goal', style: Look.of(c).title(34)),
          const SizedBox(height: 14),
          TextField(
            controller: name,
            autofocus: true,
            maxLength: 60,
            style: Look.of(c).body(17),
            decoration: inkField(context, 'What do you want to get done?'),
          ),
          TextField(
            controller: steps,
            minLines: 3,
            maxLines: 6,
            style: Look.of(c).body(16),
            decoration: inkField(context, 'Steps, one on each line (optional)'),
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: name,
            builder: (_, _) => InkButton(
              'Add goal',
              wide: true,
              onTap: name.text.trim().isEmpty
                  ? null
                  : () {
                      final lines = [
                        for (final l in steps.text.split('\n'))
                          if (l.trim().isNotEmpty) l.trim(),
                      ];
                      ref
                          .read(worldProvider.notifier)
                          .perform(
                            Draft(Ev.goalCreated, {
                              'name': name.text.trim(),
                              'steps': lines.isEmpty ? ['Done'] : lines,
                            }),
                          );
                      Navigator.pop(c);
                    },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    if (w.goals.isEmpty) {
      return Empty(
        'Your own list',
        'Goals from your real life, next to the fictional ones. They pay nothing. They still count.',
        action: 'Add a goal',
        onAction: () => _add(context, ref),
      );
    }
    final l = Look.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        for (final (n, g) in w.goals.reversed.indexed)
          () {
            final c = _spray.values.elementAt((w.goals.length - 1 - n) % _spray.length);
            final ticked = g.done.where((d) => d).length;
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.fromLTRB(16, 12, 6, 10),
              decoration: BoxDecoration(
                color: l.surface,
                border: Border(top: BorderSide(color: c, width: 6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(g.name, style: l.title(30))),
                      IconTap(
                        Icons.delete_sharp,
                        'Remove ${g.name}',
                        color: l.mute,
                        size: 20,
                        onTap: () async {
                          if (await confirm(
                            context,
                            'Remove this goal?',
                            '"${g.name}" and its steps go away.',
                            'Remove',
                          )) {
                            await game.perform(Draft(Ev.goalRemoved, {'goal': g.id}));
                          }
                        },
                      ),
                    ],
                  ),
                  if (g.steps.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 10, top: 6, bottom: 4),
                      child: RouteDots(total: g.steps.length, done: ticked, color: c, size: 12),
                    ),
                  for (final (i, s) in g.steps.indexed)
                    Semantics(
                      checked: g.done[i],
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ref.tick();
                          game.perform(Draft(Ev.goalStep, {'goal': g.id, 'step': i, 'done': !g.done[i]}));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: g.done[i] ? c : null,
                                  border: Border.all(color: g.done[i] ? c : l.mute, width: 2.5),
                                ),
                                child: g.done[i]
                                    ? Icon(Icons.check_sharp, size: 20, color: Look.on(c))
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  s,
                                  style: l
                                      .body(16, g.done[i] ? l.mute : l.text)
                                      .copyWith(decoration: g.done[i] ? TextDecoration.lineThrough : null),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }(),
        InkButton('Add a goal', icon: Icons.add_sharp, wide: true, onTap: () => _add(context, ref)),
      ],
    );
  }
}
