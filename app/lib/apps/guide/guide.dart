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
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/widgets.dart';
import 'drawings.dart';

class GuideApp extends ConsumerWidget {
  const GuideApp({super.key, this.page});
  final String? page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lessonById[page] case final l?) return _LessonPage(l);
    if (articles.where((a) => a.id == page).firstOrNull case final a?) return _ArticlePage(a);
    final done = ref.watch(worldProvider).lessons, l = Look.of(context);
    final first = articles.firstWhere((a) => a.id == 'start');
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Semantics(header: true, child: Text('Guide', style: l.title(72))),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '${done.length} of ${lessons.length}\nlessons',
                  textAlign: TextAlign.right,
                  style: l.strong(15),
                ),
              ),
            ],
          ),
          Container(height: 6, color: l.line),
          const SizedBox(height: 16),
          _Tap(
            onTap: () => context.push('/app/guide/${first.id}'),
            child: Stack(
              children: [
                const SizedBox(height: 224, child: Plate('start', align: Alignment(0, -.2))),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Container(
                    color: l.line,
                    padding: const EdgeInsets.fromLTRB(14, 9, 16, 10),
                    child: Row(
                      children: [
                        Text(first.title, style: l.title(25, l.ground)),
                        const SizedBox(width: 10),
                        Icon(Icons.arrow_forward_sharp, size: 22, color: l.ground),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Semantics(header: true, child: Text('Lessons', style: l.title(40))),
          Text('Two minutes each, and true. Each one opens an ability.', style: l.body(15.5)),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, box) => Wrap(
              spacing: 12,
              runSpacing: 18,
              children: [
                for (final (i, e) in lessons.indexed)
                  SizedBox(
                    width: (box.maxWidth - 12.5) / 2,
                    child: _Tap(
                      onTap: () => context.push('/app/guide/${e.id}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              AspectRatio(
                                aspectRatio: 1.12,
                                child: Plate(e.id, align: const Alignment(.1, 0)),
                              ),
                              Container(
                                color: l.line,
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                child: done.contains(e.id)
                                    ? Icon(
                                        Icons.check_sharp,
                                        size: 26,
                                        color: l.ground,
                                        semanticLabel: 'Finished',
                                      )
                                    : Text(
                                        '${i + 1}',
                                        textScaler: TextScaler.noScaling,
                                        style: l.title(25, l.ground),
                                      ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(e.title, style: l.title(23)),
                          Text(
                            done.contains(e.id) ? 'Finished' : '+60 signal',
                            style: l.strong(13.5, l.mute),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Semantics(header: true, child: Text('How it works', style: l.title(40))),
          const SizedBox(height: 10),
          Container(height: 6, color: l.line),
          for (final a in articles.where((a) => a != first))
            _Tap(
              onTap: () => context.push('/app/guide/${a.id}'),
              child: Container(
                constraints: const BoxConstraints(minHeight: 58),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: l.line, width: 2)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 46,
                      child: a.app == null
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: Icon(Icons.info_sharp, size: 32),
                            )
                          : Align(alignment: Alignment.centerLeft, child: AppIcon(a.app!, size: 34)),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(a.title, style: l.title(22)),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_sharp, size: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tap extends ConsumerWidget {
  const _Tap({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        ref.tick();
        onTap();
      },
      child: child,
    ),
  );
}

class _ArticlePage extends ConsumerWidget {
  const _ArticlePage(this.a);
  final Article a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    // The first sentence says what it is about. The others are the steps.
    final all = a.body.split(RegExp(r'(?<=[.!?])\s+(?=[A-Z])'));
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Semantics(header: true, child: Text(a.title, style: l.title(48).copyWith(height: .95))),
          const SizedBox(height: 14),
          Container(height: 6, color: l.line),
          const SizedBox(height: 16),
          SizedBox(
            height: 250,
            child: a.id == 'start' || a.app == null
                ? const Plate('start', align: Alignment(0, -.2))
                : DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(border: Border.all(color: l.line, width: 3)),
                    child: ColoredBox(
                      color: looks[a.app]?.ground ?? l.surface,
                      child: Pic(Art.screen(a.app!, _picture[a.id] ?? 1), align: Alignment.topCenter),
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          Text(all.first, style: l.title(27).copyWith(height: 1.12)),
          const SizedBox(height: 14),
          for (final (i, t) in all.skip(1).indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: l.line, width: 2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 36,
                    child: ExcludeSemantics(child: Text('${i + 1}', style: l.title(26))),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(t, style: l.body(17)),
                    ),
                  ),
                ],
              ),
            ),
          if (a.app != null) ...[
            const SizedBox(height: 14),
            InkButton(
              'Open ${appById[a.app]!.name}',
              icon: Icons.arrow_forward_sharp,
              wide: true,
              onTap: () => context.push(['/app', a.app!, ?a.page].join('/')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Articles whose subject is on another picture of the app than the first.
const _picture = {'swarm': 2, 'trace': 2, 'feed': 2, 'song': 2, 'lights': 2, 'circuits': 3, 'backup': 3};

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
    final look = Look.of(context);
    return ColoredBox(
      color: look.ground,
      child: Column(
        children: [
          // One box for every page and question.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Semantics(
              label: 'Lesson progress',
              value: '$_at of $_all',
              child: Row(
                children: [
                  for (var i = 0; i < _all; i++)
                    Expanded(
                      child: Container(
                        height: 14,
                        margin: EdgeInsets.only(right: i + 1 == _all ? 0 : 5),
                        decoration: BoxDecoration(
                          color: i < _at ? look.line : (i == _at ? look.raised : null),
                          border: Border.all(color: look.line, width: 2.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(_at),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                if (_at == _all) ...[
                  SizedBox(height: 236, child: Plate(l.id)),
                  const SizedBox(height: 18),
                  Text('Done.', style: look.title(80)),
                  Text(
                    opens == null
                        ? 'You finished ${l.title}.'
                        : '${opens.name} can now be unlocked in Research.',
                    style: look.body(19),
                  ),
                  const SizedBox(height: 22),
                  InkButton(
                    'Open Research',
                    icon: Icons.arrow_forward_sharp,
                    wide: true,
                    onTap: () => context.push(opens == null ? '/app/research' : '/app/research/${opens.id}'),
                  ),
                ] else if (q == null) ...[
                  Text(l.title, style: look.title(_at == 0 ? 46 : 26).copyWith(height: .98)),
                  const SizedBox(height: 14),
                  LessonDrawing(l.id, _at),
                  const SizedBox(height: 18),
                  Text(l.pages[_at], style: look.body(20)),
                  const SizedBox(height: 22),
                  Align(
                    alignment: Alignment.centerRight,
                    child: InkButton('Next', icon: Icons.arrow_forward_sharp, onTap: _next),
                  ),
                ] else ...[
                  Text(q.text, style: look.title(38).copyWith(height: 1)),
                  const SizedBox(height: 20),
                  for (final (i, o) in q.options.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Panel(
                        padding: const EdgeInsets.fromLTRB(12, 13, 14, 13),
                        color: i != _pick
                            ? look.raised
                            : i == q.right
                            ? const Color(0xFF8BE3A8)
                            : const Color(0xFFFFB0A3),
                        onTap: _pick == q.right
                            ? null
                            : () {
                                setState(() => _pick = i);
                                i == q.right ? ref.thud() : ref.tick();
                              },
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              color: look.line,
                              child: i == _pick
                                  ? Icon(
                                      i == q.right ? Icons.check_sharp : Icons.close_sharp,
                                      color: look.raised,
                                    )
                                  : ExcludeSemantics(
                                      child: Text(
                                        'ABC'[i],
                                        textScaler: TextScaler.noScaling,
                                        style: look.title(21, look.ground),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(child: Text(o, style: look.strong(17.5))),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (_pick != null && _pick != q.right)
                    Text('Not that one. Try again.', style: look.strong(16.5)),
                  if (_pick == q.right) ...[
                    Text(q.why, style: look.body(18)),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkButton(
                        _at + 1 == _all ? 'Finish' : 'Next',
                        icon: Icons.arrow_forward_sharp,
                        onTap: _next,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
