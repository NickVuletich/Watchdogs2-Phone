import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/people.dart';
import '../../core/model/events.dart';
import '../../core/model/rules.dart';
import '../../core/model/world.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class CrewApp extends ConsumerWidget {
  const CrewApp({super.key, this.person});
  final String? person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (threads.containsKey(person)) return _Thread(personById[person]!);
    final w = ref.watch(worldProvider);
    final open = [
      for (final id in threads.keys)
        if (arrivedMessages(w, id).isNotEmpty) id,
    ];
    final quiet = [
      for (final id in threads.keys)
        if (!open.contains(id)) id,
    ];
    return AppPage(
      title: 'Crew',
      color: Hue.rose,
      sim: true,
      child: ListView(
        padding: Gap.page,
        children: [
          for (final id in open)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Row(personById[id]!, arrivedMessages(w, id), w),
            ),
          if (quiet.isNotEmpty) ...[
            const Heading('Not talking yet'),
            for (final id in quiet)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Opacity(
                      opacity: .45,
                      child: Avatar(personById[id]!.name, personById[id]!.color, size: 40),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        '${personById[id]!.name} will write when there is a reason. Keep doing jobs.',
                        style: Type.body(14, Hue.mute),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.p, this.messages, this.w);
  final Person p;
  final List<Message> messages;
  final World w;

  @override
  Widget build(BuildContext context) {
    final last = messages.last, reply = w.replies[last.id];
    final unread = messages.where((m) => !w.readMessages.contains(m.id)).length;
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => context.push('/app/crew/${p.id}'),
      child: Row(
        children: [
          Avatar(p.name, p.color, size: 76),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: Type.display(19)),
                const SizedBox(height: 3),
                Text(
                  reply == null ? last.text : last.answers[reply],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Type.body(14, unread > 0 ? Hue.paper : Hue.mute),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (unread > 0)
            Tag('$unread NEW', color: p.color, solid: true)
          else if (reply == null)
            Tag('REPLY', color: p.color),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class _Thread extends ConsumerStatefulWidget {
  const _Thread(this.p);
  final Person p;
  @override
  ConsumerState<_Thread> createState() => _ThreadState();
}

class _ThreadState extends ConsumerState<_Thread> {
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
    final me = ref.watch(prefsProvider).name;
    final lines = <Widget>[
      for (final m in shown) ...[
        _Bubble(m.text, p.color, mine: false),
        if (w.replies[m.id] case final r?) ...[
          _Bubble(m.choices[r], Hue.paper, mine: true, name: me),
          if (_typing == m.id) _Typing(p.color) else _Bubble(m.answers[r], p.color, mine: false),
        ],
      ],
    ];
    return AppPage(
      title: p.name,
      color: p.color,
      sim: true,
      compact: true,
      actions: [
        IconTap(Icons.person_sharp, 'About ${p.name}', onTap: () => context.push('/app/chorus/${p.id}')),
      ],
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              reverse: true,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              children: lines.reversed.toList(),
            ),
          ),
          if (waiting != null)
            Container(
              color: Hue.ink2,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in waiting.choices.indexed)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                      child: InkButton(c, color: p.color, wide: true, onTap: () => _reply(waiting, i)),
                    ),
                ],
              ),
            )
          else if (_typing == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
              child: Text('${p.name} writes again when something happens.', style: Type.body(13.5, Hue.mute)),
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.text, this.color, {required this.mine, this.name});
  final String text;
  final Color color;
  final bool mine;
  final String? name;

  @override
  Widget build(BuildContext context) => Semantics(
    label: mine ? 'You said' : null,
    child: Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
        decoration: BoxDecoration(
          color: mine ? color : Hue.ink3,
          border: mine ? null : Border(left: BorderSide(color: color, width: 5)),
        ),
        child: Text(text, style: Type.body(16, mine ? Hue.ink : Hue.paper)),
      ),
    ),
  );
}

class _Typing extends StatefulWidget {
  const _Typing(this.color);
  final Color color;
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Hue.ink3,
        border: Border(left: BorderSide(color: widget.color, width: 5)),
      ),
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
                  color: (_c.value * 3).floor() == i ? widget.color : Hue.line,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
