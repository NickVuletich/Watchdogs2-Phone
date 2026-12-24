import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/catalogue.dart';
import '../../core/content/lessons.dart';
import '../../core/content/research.dart';
import '../../core/model/events.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/icons.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class GuideApp extends ConsumerWidget {
  const GuideApp({super.key, this.page});
  final String? page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lessonById[page] case final l?) return _LessonPage(l);
    if (articles.where((a) => a.id == page).firstOrNull case final a?) return _ArticlePage(a);
    final done = ref.watch(worldProvider).lessons;
    return AppPage(
      title: 'Guide',
      color: Hue.dusk,
      child: ListView(
        padding: Gap.page,
        children: [
          const Heading('Lessons', top: 4),
          Text('Two minutes each, and true. Each one opens an ability.', style: Type.body(14.5, Hue.mute)),
          const SizedBox(height: 12),
          for (final l in lessons)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                accent: done.contains(l.id) ? Hue.leaf : Hue.dusk,
                onTap: () => context.push('/app/guide/${l.id}'),
                child: Row(
                  children: [
                    Expanded(child: Text(l.title, style: Type.strong(17))),
                    if (done.contains(l.id))
                      const Icon(Icons.check_sharp, color: Hue.leaf)
                    else
                      Text('+60 signal', style: Type.state(12, Hue.dusk)),
                  ],
                ),
              ),
            ),
          const Heading('How it works'),
          for (final a in articles)
            Semantics(
              container: true,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.push('/app/guide/${a.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(
                    children: [
                      Expanded(child: Text(a.title, style: Type.body(16.5))),
                      if (a.app != null) AppIcon(a.app!, size: 26),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArticlePage extends ConsumerWidget {
  const _ArticlePage(this.a);
  final Article a;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(
    title: 'Guide',
    color: Hue.dusk,
    compact: true,
    child: ListView(
      padding: Gap.page,
      children: [
        Misprint(a.title, size: 30, a: Hue.dusk, lines: 3),
        const SizedBox(height: 16),
        Text(a.body, style: Type.body(18)),
        if (a.app != null) ...[
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: InkButton(
              'Open ${appById[a.app]!.name}',
              icon: Icons.arrow_forward_sharp,
              color: Hue.dusk,
              onTap: () => context.push('/app/${a.app}'),
            ),
          ),
        ],
      ],
    ),
  );
}

class _LessonPage extends ConsumerStatefulWidget {
  const _LessonPage(this.l);
  final Lesson l;
  @override
  ConsumerState<_LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends ConsumerState<_LessonPage> {
  int _at = 0;
  int? _pick;

  Lesson get l => widget.l;
  int get _all => l.pages.length + l.quiz.length;

  Future<void> _next() async {
    if (_at + 1 == _all) {
      ref.slam();
      await ref
          .read(worldProvider.notifier)
          .perform(
            Draft(Ev.lessonDone, {
              'lesson': l.id,
              'reward': const Reward(signal: 60).toJson(),
            }, 'lesson:${l.id}'),
          );
    } else {
      ref.tick();
    }
    if (mounted) {
      setState(() {
        _at++;
        _pick = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _at >= l.pages.length && _at < _all ? l.quiz[_at - l.pages.length] : null;
    final opens = abilities.where((a) => a.lesson == l.id).firstOrNull;
    return AppPage(
      title: 'Lesson',
      color: Hue.dusk,
      compact: true,
      child: ListView(
        padding: Gap.page,
        children: [
          Meter(_at / _all, color: Hue.dusk, label: 'Lesson progress'),
          const SizedBox(height: 22),
          if (_at == _all) ...[
            const Misprint('Done.', size: 44, a: Hue.dusk),
            const SizedBox(height: 12),
            Text(
              opens == null ? 'You finished ${l.title}.' : '${opens.name} can now be unlocked in Research.',
              style: Type.body(18),
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: InkButton(
                'Open Research',
                color: Hue.dusk,
                icon: Icons.arrow_forward_sharp,
                onTap: () => context.push(opens == null ? '/app/research' : '/app/research/${opens.id}'),
              ),
            ),
          ] else if (q == null) ...[
            if (_at == 0) ...[Misprint(l.title, size: 34, a: Hue.dusk, lines: 3), const SizedBox(height: 16)],
            Text(l.pages[_at], style: Type.body(20)),
            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerRight,
              child: InkButton('Next', color: Hue.dusk, onTap: _next),
            ),
          ] else ...[
            Text(q.text, style: Type.display(25)),
            const SizedBox(height: 18),
            for (final (i, o) in q.options.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Panel(
                  color: i != _pick
                      ? Hue.ink2
                      : i == q.right
                      ? Hue.leaf
                      : Hue.alert,
                  onTap: _pick == q.right
                      ? null
                      : () {
                          setState(() => _pick = i);
                          i == q.right ? ref.thud() : ref.tick();
                        },
                  child: Text(o, style: Type.strong(17, i == _pick ? Hue.ink : Hue.paper)),
                ),
              ),
            const SizedBox(height: 10),
            if (_pick != null && _pick != q.right)
              Text('Not that one. Try again.', style: Type.strong(15, Hue.brass)),
            if (_pick == q.right) ...[
              Text(q.why, style: Type.body(17)),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerRight,
                child: InkButton(_at + 1 == _all ? 'Finish' : 'Next', color: Hue.dusk, onTap: _next),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
