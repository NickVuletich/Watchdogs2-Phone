import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/people.dart';
import '../../core/model/events.dart';
import '../../core/model/rules.dart';
import '../../core/model/world.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

/// Conversations with the fictional crew.
class Messages extends ConsumerWidget {
  const Messages({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider);
    final open = [
      for (final id in threads.keys)
        if (arrivedMessages(w, id).isNotEmpty) id,
    ];
    final quiet = [
      for (final id in threads.keys)
        if (!open.contains(id)) id,
    ];
    final l = Look.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Expanded(child: Text('Written by people who do not exist.', style: l.small(14))),
              const SimTag(),
            ],
          ),
        ),
        for (final id in open) _Row(personById[id]!, arrivedMessages(w, id), w),
        if (quiet.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Heading('Not talking yet')),
          for (final id in quiet)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 7, 20, 7),
              child: Row(
                children: [
                  Opacity(
                    opacity: .5,
                    child: Portrait(personById[id]!.name, personById[id]!.color, id: id, size: 48),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${personById[id]!.name} will write when there is a reason. Keep doing jobs.',
                      style: l.body(14.5, l.mute),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.p, this.messages, this.w);
  final Person p;
  final List<Message> messages;
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), last = messages.last, reply = w.replies[last.id];
    final unread = messages.where((m) => !w.readMessages.contains(m.id)).length;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/crew/${p.id}');
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          color: unread > 0 ? l.surface : null,
          child: Row(
            children: [
              Portrait(p.name, p.color, id: p.id, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: l.title(19)),
                    const SizedBox(height: 2),
                    Text(
                      reply == null ? last.text : last.answers[reply],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: l.body(14.5, unread > 0 ? l.text : l.mute),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (unread > 0)
                Tag('$unread new', color: l.accent, solid: true)
              else if (reply == null)
                Icon(Icons.reply_sharp, color: l.accent, semanticLabel: 'Waiting for your answer'),
            ],
          ),
        ),
      ),
    );
  }
}

class Thread extends ConsumerStatefulWidget {
  const Thread(this.p, {super.key});
  final Person p;
  @override
  ConsumerState<Thread> createState() => _ThreadState();
}

class _ThreadState extends ConsumerState<Thread> {
  final _scroll = ScrollController();

  /// The message whose answer is still being typed.
  String? _typing;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Future.microtask(_read);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (!mounted) return;
    final g = ref.read(worldProvider.notifier);
    for (final m in arrivedMessages(g.world, widget.p.id)) {
      if (!g.world.readMessages.contains(m.id)) {
        await g.perform(Draft(Ev.messageRead, {'message': m.id}, 'read:${m.id}'));
      }
    }
  }

  Future<void> _reply(Message m, int i) async {
    ref.tick();
    final motion = canMove(context, ref);
    setState(() => _typing = motion ? m.id : null);
    await ref
        .read(worldProvider.notifier)
        .perform(
          Draft(Ev.messageReplied, {
            'message': m.id,
            'choice': i,
            'reward': const Reward(signal: 5).toJson(),
          }, 'reply:${m.id}'),
        );
    if (!mounted) return;
    _toEnd();
    if (!motion) return;
    _timer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      setState(() => _typing = null);
      ref.tick();
      _toEnd();
    });
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    }
  });

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), p = widget.p, all = arrivedMessages(w, p.id);
    final waiting = all.where((m) => !w.replies.containsKey(m.id) && m.choices.isNotEmpty).firstOrNull;
    // Later messages wait until earlier ones have an answer.
    final shown = waiting == null ? all : all.sublist(0, all.indexOf(waiting) + 1);
    final l = Look.of(context);
    // Bubbles by the same side follow closely, and only the last has the face.
    final said = <({String text, bool mine, bool typing})>[
      for (final m in shown) ...[
        (text: m.text, mine: false, typing: false),
        if (w.replies[m.id] case final r?) ...[
          (text: m.choices[r], mine: true, typing: false),
          (text: m.answers[r], mine: false, typing: _typing == m.id),
        ],
      ],
    ];
    return ColoredBox(
      color: l.ground,
      child: Column(
        children: [
          Container(
            color: l.surface,
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
            child: Row(
              children: [
                Portrait(p.name, p.color, id: p.id, size: 52),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: Text(p.name, style: l.title(22))),
                      Text('Simulated, @${p.handle}', style: l.small(13.5)),
                    ],
                  ),
                ),
                IconTap(
                  Icons.badge_sharp,
                  'About ${p.name}',
                  onTap: () => context.push('/app/scout/feed/${p.id}'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              reverse: true,
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
              children: [
                for (final (i, b) in said.indexed)
                  () {
                    final last = i + 1 == said.length || said[i + 1].mine != b.mine;
                    return Padding(
                      padding: EdgeInsets.only(bottom: last ? 14 : 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!b.mine)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: last
                                  ? Portrait(p.name, p.color, id: p.id, size: 34)
                                  : const SizedBox(width: 34),
                            ),
                          Expanded(
                            child: b.typing ? const _Typing() : _Bubble(b.text, mine: b.mine, last: last),
                          ),
                        ],
                      ),
                    );
                  }(),
              ].reversed.toList(),
            ),
          ),
          if (waiting != null)
            Container(
              width: double.infinity,
              color: l.surface,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Answer', style: l.small(13)),
                  for (final (i, c) in waiting.choices.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _Choice(c, () => _reply(waiting, i)),
                    ),
                ],
              ),
            )
          else if (_typing == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
              child: Text(
                '${p.name} writes again when something happens.',
                textAlign: TextAlign.center,
                style: l.small(13.5),
              ),
            ),
        ],
      ),
    );
  }
}

/// What you could say, shaped like the bubble it becomes.
class _Choice extends StatelessWidget {
  const _Choice(this.text, this.onTap);
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: l.accent, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: l.accent.withValues(alpha: .3),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(text, style: l.strong(16, l.accent)),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.text, {required this.mine, required this.last});
  final String text;
  final bool mine, last;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    const round = Radius.circular(20), tight = Radius.circular(5);
    return Semantics(
      label: mine ? 'You said' : null,
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: math.min(420, MediaQuery.sizeOf(context).width * .74)),
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 11),
          decoration: BoxDecoration(
            color: mine ? l.accent : l.raised,
            borderRadius: BorderRadius.only(
              topLeft: round,
              topRight: round,
              bottomLeft: !mine && last ? tight : round,
              bottomRight: mine && last ? tight : round,
            ),
          ),
          child: Text(text, style: l.body(16, mine ? Hue.ink : l.text)),
        ),
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Look.of(context).raised, borderRadius: BorderRadius.circular(20)),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (_c.value * 3).floor() == i ? Look.of(context).accent : Look.of(context).line,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
