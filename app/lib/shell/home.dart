import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/content/operations.dart';
import '../core/content/places.dart';
import '../core/content/research.dart';
import '../core/model/events.dart';
import '../core/model/rules.dart';
import '../core/model/world.dart';
import '../core/services/actions.dart';
import '../core/services/files.dart';
import '../core/services/game.dart';
import '../core/services/photos.dart';
import '../core/services/position.dart';
import '../core/services/prefs.dart';
import '../core/services/rides.dart';
import '../core/services/weather.dart';
import '../design/icons.dart';
import '../design/look.dart';
import '../design/pictures.dart';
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

const _defaultDock = ['cam', 'guide', 'crew', 'settings'];

/// The first page. Apps that do not fit follow on the next one.
const _defaultGrid = ['atlas', 'ops', 'research', 'wheels', 'depot', 'deck', 'driver', 'scout', 'roll'];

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
    for (final id in {..._defaultGrid, for (final a in catalogue) a.id})
      if (installed.contains(id) && !dock.contains(id) && !saved.contains(id)) id,
  ];
  return (dock: dock, grid: [...saved, ...rest]);
});

Map<String, int> badges(World w, Game g, {bool riding = false}) => {
  'crew': unreadMessages(w),
  'ops': operations.where((o) => w.opAvailable(o) && w.stepOf(o) == 0).length,
  'research': w.points <= 0 ? 0 : abilities.where((a) => g.researchBlock(a) == null).length,
  'wheels': w.activeDelivery == null ? 0 : 1,
  'driver': riding ? 1 : 0,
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
    final marks = badges(w, ref.read(worldProvider.notifier), riding: ref.watch(rideProvider) != null);
    final tracked = operationById[w.tracked];
    return Stack(
      fit: StackFit.expand,
      children: [
        const Wallpaper(),
        const _Shade(),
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
              const pager = 24.0;
              final track = tracked == null ? 0.0 : 78.0;
              // Two rows and a dock, spaced out as far as the screen allows.
              final room = box.maxHeight - pager - track - 22;
              final rows = room < 430 ? 1 : 2;
              final cell = ((room - 170) / (rows + 1)).clamp(100.0, 122.0);
              final per = rows * 4;
              final count = math.max(1, (layout.grid.length / per).ceil());
              final page = math.min(_page, count - 1);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _Sky(compact: room - (rows + 1) * cell < 190)),
                  if (tracked != null) _Tracked(tracked, w),
                  SizedBox(
                    height: rows * cell + 6,
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: count,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, p) => Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Column(
                          children: [
                            for (var r = 0; r < rows; r++)
                              SizedBox(
                                height: cell,
                                child: r > 0 && p * per + r * 4 >= layout.grid.length
                                    // A row without icons shows something useful.
                                    ? (p * per + (r - 1) * 4 < layout.grid.length
                                          ? const _Glances()
                                          : const SizedBox())
                                    : Row(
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
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: i == page ? 20 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: i == page ? Hue.paper : Hue.paper.withValues(alpha: .45),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    height: cell + 8,
                    margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                    decoration: BoxDecoration(
                      color: Hue.ink.withValues(alpha: .72),
                      borderRadius: BorderRadius.circular(24),
                    ),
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

/// The supplied background, or a photo the user picked in Gallery.
class Wallpaper extends ConsumerWidget {
  const Wallpaper({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider);
    final photo = p.wallpaper == 6 && p.wallpaperPhoto != null
        ? ref.watch(filesProvider).photo(p.wallpaperPhoto!)
        : null;
    if (photo == null || !photo.existsSync()) return const Backdrop();
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(photo.path),
          fit: BoxFit.cover,
          cacheWidth: 1300,
          errorBuilder: (_, _, _) => const Backdrop(),
        ),
        // Photos can be bright. The labels are white.
        ColoredBox(color: Hue.ink.withValues(alpha: .4)),
      ],
    );
  }
}

/// Keeps white text readable on the picture behind it.
const _edge = [Shadow(color: Hue.ink, blurRadius: 9), Shadow(color: Hue.ink, blurRadius: 3)];

/// Darkens the picture only where text stands on it.
class _Shade extends StatelessWidget {
  const _Shade();
  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xD9101012),
            Color(0x8C101012),
            Color(0x00101012),
            Color(0x00101012),
            Color(0x73101012),
          ],
          stops: [0, .2, .38, .55, 1],
        ),
      ),
    ),
  );
}

IconData _skyIcon(int code, {required bool night}) => switch (Weather.skyOf(code)) {
  Sky.clear => night ? Icons.nightlight_sharp : Icons.wb_sunny_sharp,
  Sky.partly => night ? Icons.nights_stay_sharp : Icons.wb_cloudy_sharp,
  Sky.cloud => Icons.cloud_sharp,
  Sky.fog => Icons.foggy,
  Sky.rain => Icons.water_drop_sharp,
  Sky.snow => Icons.ac_unit_sharp,
  Sky.storm => Icons.thunderstorm_sharp,
};

class _Sky extends ConsumerWidget {
  const _Sky({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wx = ref.watch(weatherProvider), p = ref.watch(prefsProvider), now = ref.watch(tickProvider);
    const l = Look.shell;
    int t(double c) => (p.celsius ? c : c * 9 / 5 + 32).round();
    final date = '${weekdays[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
    final big = compact ? 58.0 : 82.0;
    final show = wx != null && p.weather;
    Widget day(String name, double hi, double lo) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(name, style: l.body(14.5)),
        const SizedBox(width: 12),
        SizedBox(
          width: 34,
          child: Text('${t(hi)}°', textAlign: TextAlign.right, style: l.strong(16.5)),
        ),
        SizedBox(
          width: 34,
          child: Text('${t(lo)}°', textAlign: TextAlign.right, style: l.body(16.5, Hue.paper2)),
        ),
      ],
    );
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: () async {
        final problem = await ref.read(weatherServiceProvider).refresh(force: true);
        if (context.mounted) say(context, problem);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        child: LayoutBuilder(
          builder: (_, box) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: box.maxWidth,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(shadows: _edge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        show && now.difference(wx.at).inMinutes > 90
                            ? '$date, forecast from ${ago(wx.at, now)} ago'
                            : date,
                        style: l.strong(15.5),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // The pixel digits have some empty space on their left.
                          Transform.translate(
                            offset: Offset(-big * .07, 0),
                            child: Text(
                              show ? '${t(wx.temp)}' : clockText(now, h24: p.clock24),
                              maxLines: 1,
                              style: Type.state(big).copyWith(height: 1.1),
                            ),
                          ),
                          if (show) ...[
                            Padding(
                              padding: EdgeInsets.only(top: big * .1),
                              child: Text(p.celsius ? '°C' : '°F', style: Type.state(big * .3)),
                            ),
                            const Spacer(),
                            Padding(
                              padding: EdgeInsets.only(top: big * .16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  day('Today', wx.hi, wx.lo),
                                  const SizedBox(height: 5),
                                  day('Tomorrow', wx.hi2, wx.lo2),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (show)
                        Row(
                          children: [
                            Icon(
                              _skyIcon(wx.code, night: now.hour < 6 || now.hour > 19),
                              size: 23,
                              color: Hue.brass,
                              shadows: _edge,
                            ),
                            const SizedBox(width: 8),
                            Flexible(child: Text(Weather.words(wx.code), style: l.strong(18))),
                            const SizedBox(width: 8),
                            Text(wx.local ? 'near you' : 'in San Francisco', style: l.body(16)),
                          ],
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

/// The job you follow, with its poster and one mark for every step.
class _Tracked extends ConsumerWidget {
  const _Tracked(this.op, this.w);
  final Operation op;
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = w.currentStep(op), done = w.stepOf(op);
    const l = Look.shell;
    return Semantics(
      container: true,
      button: true,
      label: 'Tracked job: ${op.name}. Next: ${step?.text}',
      child: GestureDetector(
        onTap: () => context.push('/app/ops/${op.id}'),
        child: ExcludeSemantics(
          child: Container(
            height: 68,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Hue.ink.withValues(alpha: .88),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                SizedBox(width: 74, height: 68, child: Pic(Art.job(op.id), align: const Alignment(0, -.35))),
                const SizedBox(width: 13),
                Expanded(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(op.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.small(13)),
                        Text(
                          step?.text ?? 'Finishing',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: l.strong(15),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            for (var i = 0; i < op.steps.length; i++)
                              Expanded(
                                child: Container(
                                  height: 4,
                                  margin: EdgeInsets.only(right: i + 1 == op.steps.length ? 0 : 4),
                                  decoration: BoxDecoration(
                                    color: i < done ? Hue.flare : const Color(0xFF55565C),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 15),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Your newest photo and the next place to visit, next to each other.
class _Glances extends ConsumerWidget {
  const _Glances();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(photosProvider).firstOrNull;
    final seen = ref.watch(worldProvider.select((w) => w.visited));
    ref.watch(positionProvider);
    final here = ref.read(positionProvider.notifier).here;
    double far(Place p) => here == null ? 0 : metresBetween(here.lat, here.lon, p.lat, p.lon);
    final left = [
      for (final p in places)
        if (!p.fictional && !seen.containsKey(p.id)) p,
    ]..sort((a, b) => far(a).compareTo(far(b)));
    final next = left.firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          _Glance(
            photo == null ? 'Take a photo' : 'Newest photo',
            photo == null
                ? Pic(Art.place('tiles'))
                : Image.file(
                    ref.watch(filesProvider).of(photo),
                    fit: BoxFit.cover,
                    cacheWidth: 600,
                    errorBuilder: (_, _, _) => const ColoredBox(color: Hue.ink3),
                  ),
            photo == null ? '/app/cam' : '/app/roll/${photo.id}',
          ),
          const SizedBox(width: 10),
          if (next == null)
            _Glance('Every place found', Pic(Art.place('twinpeaks')), '/app/scout')
          else
            _Glance(next.name, Pic(Art.place(next.id)), '/app/atlas?place=${next.id}', away: far(next)),
        ],
      ),
    );
  }
}

class _Glance extends ConsumerWidget {
  const _Glance(this.name, this.picture, this.route, {this.away});
  final String name, route;
  final Widget picture;
  final double? away;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Expanded(
    child: Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        onTap: () {
          ref.tick();
          context.push(route);
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(child: picture),
              const Fade(color: Hue.ink, from: .35),
              Positioned(
                left: 12,
                right: 10,
                bottom: 9,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Look.shell.strong(15.5),
                      ),
                      if (away != null) Text(distanceText(away!), style: Look.shell.body(13)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
        AppIcon(id, size: 70, dim: !open),
        if (badge > 0 && !editing)
          Positioned(
            right: -2,
            top: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 21),
              height: 21,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(color: Hue.badge, borderRadius: BorderRadius.circular(11)),
              child: Text(
                '$badge',
                textScaler: TextScaler.noScaling,
                style: Type.strong(12.5, Hue.paper).copyWith(height: 1.1),
              ),
            ),
          ),
      ],
    );
    final tile = Column(
      children: [
        icon,
        const SizedBox(height: 3),
        Text(
          m.name,
          maxLines: 1,
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
          overflow: TextOverflow.ellipsis,
          style: Type.body(13.5, Hue.paper, 580).copyWith(shadows: _edge),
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
        feedback: AppIcon(id, size: 84),
        childWhenDragging: Opacity(opacity: .25, child: tile),
        child: Semantics(
          container: true,
          button: true,
          label: !editing
              ? '${m.name}${badge > 0 ? ', $badge new' : ''}'
              : m.core
              ? '${m.name}, part of the phone'
              : 'Remove ${m.name}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => openedFrom = d.globalPosition,
            onTap: () async {
              ref.tick();
              if (!editing) {
                await context.push('/app/$id');
              } else if (m.core) {
                say(context, '${m.name} is part of the phone');
              } else if (await confirm(
                context,
                'Remove ${m.name}?',
                'Your progress stays. You can add it back in App Shop at no cost.',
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
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Hue.paper),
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
