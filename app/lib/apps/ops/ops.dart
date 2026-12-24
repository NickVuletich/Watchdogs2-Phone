import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/model/events.dart';
import '../../core/model/world.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class OpsApp extends ConsumerStatefulWidget {
  const OpsApp({super.key, this.op});
  final String? op;
  @override
  ConsumerState<OpsApp> createState() => _OpsAppState();
}

class _OpsAppState extends ConsumerState<OpsApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final open = operationById[widget.op];
    if (open != null) return _OpPage(open);
    final w = ref.watch(worldProvider);
    final active = [
      for (final o in operations)
        if (w.opAvailable(o)) o,
    ];
    final locked = [
      for (final o in operations)
        if (!w.opAvailable(o) && !w.opsDone.containsKey(o.id)) o,
    ];
    final done = [
      for (final o in operations.reversed)
        if (w.opsDone.containsKey(o.id)) o,
    ];
    return AppPage(
      title: 'Ops',
      color: Hue.flare,
      tabs: ['Jobs ${active.length}', 'My goals', 'Done ${done.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: switch (_tab) {
        0 => ListView(
          padding: Gap.page,
          children: [
            if (active.isEmpty)
              const Empty('Every job is finished', 'The city is quiet. Breaker, Scout and Chorus still pay.'),
            for (final k in OpKind.values)
              if (active.any((o) => o.kind == k)) ...[
                Heading(k.label, top: k == OpKind.story ? 4 : 22),
                for (final o in active.where((o) => o.kind == k)) _OpCard(o, w),
              ],
            if (locked.isNotEmpty) ...[
              const Heading('Later'),
              for (final o in locked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Panel(
                    child: Row(
                      children: [
                        const Icon(Icons.lock_sharp, size: 18, color: Hue.mute),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.name, style: Type.strong(15, Hue.mute)),
                              Text(
                                'After ${o.needs.where((n) => !w.opsDone.containsKey(n)).map((n) => operationById[n]!.name).join(' and ')}',
                                style: Type.body(13, Hue.mute),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
        1 => const _Goals(),
        _ =>
          done.isEmpty
              ? const Empty('Nothing finished yet', 'Jobs you complete are kept here with what they paid.')
              : ListView(padding: Gap.page, children: [for (final o in done) _OpCard(o, w)]),
      },
    );
  }
}

class _OpCard extends StatelessWidget {
  const _OpCard(this.o, this.w);
  final Operation o;
  final World w;

  @override
  Widget build(BuildContext context) {
    final done = w.opsDone[o.id];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: EdgeInsets.zero,
        onTap: () => context.push('/app/ops/${o.id}'),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 92,
                child: Poster(seed: o.art, cell: 4, inks: inksFor(o.kind)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The tag drops below the name when there is no room.
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          runSpacing: 5,
                          children: [
                            Text(o.name, style: Type.display(18)),
                            if (w.tracked == o.id) const Tag('TRACKED', color: Hue.flare, solid: true),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      if (done != null)
                        Text(o.reward.label, style: Type.state(12, Hue.brass))
                      else ...[
                        Text(w.currentStep(o)?.text ?? '', style: Type.body(14, Hue.mute)),
                        const SizedBox(height: 10),
                        Meter(w.progressOf(o), height: 10),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Inks inksFor(OpKind k) => switch (k) {
  OpKind.story => Inks.all[0],
  OpKind.side => Inks.all[1],
  OpKind.field => Inks.all[3],
};

class _OpPage extends ConsumerWidget {
  const _OpPage(this.o);
  final Operation o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final done = w.opsDone.containsKey(o.id), open = w.opAvailable(o);
    final at = done ? o.steps.length : w.stepOf(o);
    return ColoredBox(
      color: Hue.ink,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 250,
            child: Poster(
              seed: o.art,
              inks: inksFor(o.kind),
              shade: .95,
              cell: 6,
              animate: canMove(context, ref),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Tag(o.kind.label, color: Hue.paper, solid: true),
                      const SizedBox(height: 8),
                      Misprint(o.name, size: 38),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: Gap.page,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(o.brief, style: Type.body(16)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.redeem_sharp, size: 18, color: Hue.brass),
                    const SizedBox(width: 8),
                    Expanded(child: Text(o.reward.label, style: Type.state(13, Hue.brass))),
                  ],
                ),
                const Heading('Steps'),
                for (final (i, s) in o.steps.indexed)
                  _StepRow(s, done: i < at, now: open && i == at, count: i == at ? w.opCounts[o.id] ?? 0 : 0),
                const SizedBox(height: 18),
                if (open && w.tracked != o.id)
                  InkButton(
                    'Track this job',
                    icon: Icons.push_pin_sharp,
                    wide: true,
                    onTap: () => game.perform(Draft(Ev.opTracked, {'op': o.id})),
                  )
                else if (open)
                  InkButton(
                    'Stop tracking',
                    quiet: true,
                    wide: true,
                    color: Hue.line,
                    onTap: () => game.perform(const Draft(Ev.opTracked)),
                  )
                else if (!done)
                  Text(
                    'Opens after ${o.needs.map((n) => operationById[n]!.name).join(' and ')}',
                    style: Type.body(15, Hue.mute),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.s, {required this.done, required this.now, required this.count});
  final OpStep s;
  final bool done, now;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Panel(
      accent: now ? Hue.flare : null,
      color: now ? Hue.ink3 : Hue.ink2,
      child: Row(
        children: [
          Icon(
            done ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp,
            size: 22,
            color: done
                ? Hue.tide
                : now
                ? Hue.paper
                : Hue.line,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.text, style: Type.body(15.5, now ? Hue.paper : Hue.mute, now ? 640 : 440)),
                if (now && s.count > 1) Text('$count of ${s.count}', style: Type.state(12, Hue.mute)),
              ],
            ),
          ),
          if (now && s.place != null && !(s.route ?? '').startsWith('/app/atlas'))
            IconTap(
              Icons.place_sharp,
              'Show ${placeById[s.place]!.name} on the map',
              onTap: () => context.push('/app/atlas?place=${s.place}'),
              color: Hue.tide,
            ),
          if (now && s.route != null) InkButton('Go', onTap: () => context.push(_link(s))),
        ],
      ),
    ),
  );

  /// Opens the exact node, not only the app.
  static String _link(OpStep s) {
    final e = s.where['entity'], a = s.where['ability'], t = s.where['thread'], l = s.where['lesson'];
    if (e != null) return '/app/trace/$e';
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
          Text('New goal', style: Type.display(24)),
          const SizedBox(height: 14),
          TextField(
            controller: name,
            autofocus: true,
            maxLength: 60,
            style: Type.body(17),
            decoration: inkField('What do you want to get done?'),
          ),
          TextField(
            controller: steps,
            minLines: 3,
            maxLines: 6,
            style: Type.body(16),
            decoration: inkField('Steps, one on each line (optional)'),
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
    return ListView(
      padding: Gap.page,
      children: [
        for (final g in w.goals.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              accent: g.finished ? Hue.tide : Hue.flare,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(g.name, style: Type.display(18))),
                      IconTap(
                        Icons.delete_sharp,
                        'Remove ${g.name}',
                        color: Hue.mute,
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
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Icon(
                                g.done[i] ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp,
                                color: g.done[i] ? Hue.tide : Hue.paper,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(s, style: Type.body(15.5, g.done[i] ? Hue.mute : Hue.paper)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        InkButton('Add a goal', icon: Icons.add_sharp, wide: true, onTap: () => _add(context, ref)),
      ],
    );
  }
}
