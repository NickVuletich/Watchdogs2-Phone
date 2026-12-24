import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/content/operations.dart';
import '../core/content/research.dart';
import '../core/model/events.dart';
import '../core/model/rules.dart';
import '../core/model/world.dart';
import '../core/services/actions.dart';
import '../core/services/files.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../core/services/weather.dart';
import '../design/art.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'centre.dart';
import 'drawer.dart';
import 'router.dart';

final editingProvider = NotifierProvider<Editing, bool>(Editing.new);

class Editing extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

const _defaultDock = ['cam', 'ops', 'crew', 'settings'];

/// Order of icons. New apps go to the end; removed apps drop out.
final layoutProvider = Provider<({List<String> dock, List<String> grid})>((ref) {
  final j = ref.watch(docsProvider('layout'))['home'];
  final installed = ref.watch(worldProvider).installed;
  final dock = [
    for (final id in (j?['dock'] as List? ?? _defaultDock).cast<String>())
      if (installed.contains(id)) id,
  ];
  final saved = [
    for (final id in (j?['grid'] as List? ?? const []).cast<String>())
      if (installed.contains(id) && !dock.contains(id)) id,
  ];
  final rest = [
    for (final a in catalogue)
      if (installed.contains(a.id) && !dock.contains(a.id) && !saved.contains(a.id)) a.id,
  ];
  return (dock: dock, grid: [...saved, ...rest]);
});

Map<String, int> badges(World w, Game g) => {
  'crew': unreadMessages(w),
  'ops': operations.where((o) => w.opAvailable(o) && w.stepOf(o) == 0).length,
  'research': w.points <= 0 ? 0 : abilities.where((a) => g.researchBlock(a) == null).length,
  'wheels': w.activeDelivery == null ? 0 : 1,
};

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(weatherServiceProvider).refresh();
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _save(List<String> dock, List<String> grid) =>
      ref.read(docsProvider('layout').notifier).put('home', {'dock': dock, 'grid': grid});

  void _drop(String id, String onto) {
    if (id == onto) return;
    final l = ref.read(layoutProvider);
    final dock = [...l.dock], grid = [...l.grid];
    final from = dock.contains(id) ? dock : grid, to = dock.contains(onto) ? dock : grid;
    final a = from.indexOf(id), b = to.indexOf(onto);
    if (identical(from, to)) {
      from
        ..removeAt(a)
        ..insert(b, id);
    } else {
      from[a] = onto;
      to[b] = id;
    }
    ref.tick();
    _save(dock, grid);
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider);
    final layout = ref.watch(layoutProvider);
    final marks = badges(w, ref.read(worldProvider.notifier));
    final tracked = operationById[w.tracked];
    return Stack(
      fit: StackFit.expand,
      children: [
        const Wallpaper(),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -300) showDrawerSheet(context);
            if (v > 300) showCentre(context);
          },
          onLongPress: () => ref.read(editingProvider.notifier).set(true),
          child: LayoutBuilder(
            builder: (context, box) {
              const cell = 100.0, dockH = 104.0, pager = 26.0;
              final track = tracked == null ? 0.0 : 74.0;
              final space = box.maxHeight - dockH - pager - track;
              final rows = ((space - 150) / cell).floor().clamp(1, 3);
              final per = rows * 4;
              final count = math.max(1, (layout.grid.length / per).ceil());
              final page = math.min(_page, count - 1);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _Sky(compact: space - rows * cell < 170)),
                  if (tracked != null) _Tracked(tracked, w),
                  SizedBox(
                    height: rows * cell + 6,
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: count,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, p) => Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                        child: Column(
                          children: [
                            for (var r = 0; r < rows; r++)
                              SizedBox(
                                height: cell,
                                child: Row(
                                  children: [
                                    for (var c = 0; c < 4; c++)
                                      Expanded(
                                        child: switch (p * per + r * 4 + c) {
                                          final i when i < layout.grid.length => _Slot(
                                            layout.grid[i],
                                            marks[layout.grid[i]] ?? 0,
                                            onDrop: _drop,
                                          ),
                                          _ => const SizedBox(),
                                        },
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: pager,
                    child: Semantics(
                      label: 'Page ${page + 1} of $count',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; count > 1 && i < count; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == page ? 20 : 7,
                              height: 7,
                              color: i == page ? Hue.paper : Hue.mute.withValues(alpha: .6),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: dockH,
                    color: Hue.ink.withValues(alpha: .82),
                    padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
                    child: Row(
                      children: [
                        for (final id in layout.dock)
                          Expanded(child: _Slot(id, marks[id] ?? 0, onDrop: _drop)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class Wallpaper extends ConsumerWidget {
  const Wallpaper({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider);
    final photo = p.wallpaper == 6 && p.wallpaperPhoto != null
        ? ref.watch(filesProvider).photo(p.wallpaperPhoto!)
        : null;
    if (photo != null && photo.existsSync()) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(photo.path),
            fit: BoxFit.cover,
            cacheWidth: 1300,
            errorBuilder: (_, _, _) => const ColoredBox(color: Hue.ink),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Hue.ink.withValues(alpha: .15), Hue.ink.withValues(alpha: .82)],
                stops: const [.25, .7],
              ),
            ),
          ),
        ],
      );
    }
    return Poster(
      seed: 7,
      scene: p.wallpaper.clamp(0, 5),
      inks: Inks.all[p.inks.clamp(0, Inks.all.length - 1)],
      cell: 6.5,
      shade: .88,
      animate: canMove(context, ref),
    );
  }
}

class _Sky extends ConsumerWidget {
  const _Sky({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wx = ref.watch(weatherProvider), p = ref.watch(prefsProvider), now = ref.watch(tickProvider);
    String t(double c) => '${(p.celsius ? c : c * 9 / 5 + 32).round()}°';
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final date = '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
    final big = compact ? 64.0 : 96.0;
    final show = wx != null && p.weather;
    // Text sits on moving artwork, so it carries its own dark edge.
    const edge = [Shadow(color: Hue.ink, blurRadius: 10), Shadow(color: Hue.ink, blurRadius: 3)];
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () async {
        final problem = await ref.read(weatherServiceProvider).refresh(force: true);
        if (context.mounted) say(context, problem);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: FittedBox(
          alignment: Alignment.topLeft,
          fit: BoxFit.scaleDown,
          child: DefaultTextStyle.merge(
            style: const TextStyle(shadows: edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  show ? t(wx.temp) : clockText(now, h24: p.clock24),
                  style: Type.display(big).copyWith(height: .98, shadows: edge),
                ),
                const SizedBox(height: 2),
                _Strip(
                  show ? '${Weather.words(wx.code)}, ${wx.local ? 'near you' : 'San Francisco'}' : date,
                  Type.strong(17),
                ),
                if (show && !compact) ...[
                  _Strip('Today ${t(wx.hi)}/${t(wx.lo)}  Tomorrow ${t(wx.hi2)}/${t(wx.lo2)}', Type.state(13)),
                  _Strip(
                    now.difference(wx.at).inMinutes > 90
                        ? '$date, forecast from ${ago(wx.at, now)} ago'
                        : date,
                    Type.state(13),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Text on a cut strip of ink, so it stays readable on any wallpaper.
class _Strip extends StatelessWidget {
  const _Strip(this.text, this.style);
  final String text;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => Container(
    color: Hue.ink,
    margin: const EdgeInsets.only(bottom: 3),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    child: Text(text, style: style),
  );
}

class _Tracked extends ConsumerWidget {
  const _Tracked(this.op, this.w);
  final Operation op;
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = w.currentStep(op);
    return Semantics(
      button: true,
      label: 'Tracked job: ${op.name}. Next: ${step?.text}',
      child: GestureDetector(
        onTap: () => context.push('/app/ops/${op.id}'),
        child: ExcludeSemantics(
          child: Container(
            height: 62,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            decoration: const BoxDecoration(
              color: Hue.paper,
              boxShadow: [BoxShadow(color: Hue.flare, offset: Offset(4, 4))],
            ),
            child: Row(
              children: [
                SizedBox(width: 62, child: Poster(seed: op.art, cell: 3.4)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        op.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body(13, const Color(0xFF55575F), 560),
                      ),
                      Text(
                        step?.text ?? 'Finishing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.strong(16, Hue.ink),
                      ),
                    ],
                  ),
                ),
                Text('${w.stepOf(op)}/${op.steps.length}', style: Type.state(14, Hue.ink)),
                const SizedBox(width: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Slot extends ConsumerWidget {
  const _Slot(this.id, this.badge, {required this.onDrop});
  final String id;
  final int badge;
  final void Function(String id, String onto) onDrop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = ref.watch(editingProvider);
    final m = appById[id]!;
    final open = ref.watch(worldProvider.select((w) => w.canOpen(id)));
    final icon = Stack(
      clipBehavior: Clip.none,
      children: [
        AppIcon(id, size: 60, dim: !open),
        if (badge > 0 && !editing)
          Positioned(
            right: -7,
            top: -5,
            child: Container(
              constraints: const BoxConstraints(minWidth: 21),
              height: 21,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Hue.alert,
                border: Border.all(color: Hue.ink, width: 2),
              ),
              child: Text('$badge', style: Type.state(11, Hue.ink).copyWith(height: 1.1)),
            ),
          ),
      ],
    );
    final tile = Column(
      children: [
        icon,
        const SizedBox(height: 7),
        Text(
          m.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Type.body(
            13,
            Hue.paper,
            560,
          ).copyWith(shadows: const [Shadow(color: Hue.ink, blurRadius: 6)]),
        ),
      ],
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != id,
      onAcceptWithDetails: (d) => onDrop(d.data, id),
      builder: (context, over, _) => LongPressDraggable<String>(
        data: id,
        delay: Duration(milliseconds: editing ? 90 : 380),
        onDragStarted: () {
          ref.thud();
          ref.read(editingProvider.notifier).set(true);
        },
        feedback: AppIcon(id, size: 74),
        childWhenDragging: Opacity(opacity: .25, child: tile),
        child: Semantics(
          button: true,
          label: '${m.name}${badge > 0 ? ', $badge new' : ''}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => wipeOrigin = d.globalPosition,
            onTap: () async {
              ref.tick();
              if (!editing) {
                await context.push('/app/$id');
              } else if (m.core) {
                say(context, '${m.name} is part of the phone');
              } else if (await confirm(
                context,
                'Remove ${m.name}?',
                'Your progress stays. You can add it back in Depot at no cost.',
                'Remove',
              )) {
                await ref.read(worldProvider.notifier).perform(Draft(Ev.moduleRemoved, {'app': id}));
              }
            },
            child: ExcludeSemantics(
              child: AnimatedScale(
                scale: over.isNotEmpty ? 1.14 : 1,
                duration: const Duration(milliseconds: 120),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    tile,
                    if (editing && !m.core)
                      Positioned(
                        left: 8,
                        top: -6,
                        child: Container(
                          width: 23,
                          height: 23,
                          color: Hue.paper,
                          child: const Icon(Icons.remove_sharp, size: 17, color: Hue.ink),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
