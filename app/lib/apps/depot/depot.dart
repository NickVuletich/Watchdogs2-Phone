import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/catalogue.dart';
import '../../core/model/events.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/icons.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

class DepotApp extends ConsumerStatefulWidget {
  const DepotApp({super.key, this.app});
  final String? app;
  @override
  ConsumerState<DepotApp> createState() => _DepotAppState();
}

class _DepotAppState extends ConsumerState<DepotApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    if (appById[widget.app] case final a?) return _Detail(a);
    final w = ref.watch(worldProvider);
    return AppPage(
      title: 'App Shop',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            label: 'You have ${grouped(w.scrip)} scrip',
            excludeSemantics: true,
            child: Tag('§${grouped(w.scrip)}', color: Look.of(context).accent),
          ),
        ),
      ],
      tabs: ['Shop', 'On this phone ${w.installed.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 0 ? const _Shop() : const _Mine(),
    );
  }
}

class _Shop extends ConsumerWidget {
  const _Shop();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), g = ref.read(worldProvider.notifier);
    final missing = catalogue.where((a) => !w.isInstalled(a.id)).toList();
    // Something to get, or else a different app every day.
    final day = ref.read(clockProvider)().difference(DateTime(2026)).inDays;
    final star =
        missing.where((a) => g.installBlock(a) == null).firstOrNull ??
        missing.firstOrNull ??
        catalogue.where((a) => a.id != 'depot').elementAt(day % (catalogue.length - 1));
    final groups = <String, List<AppManifest>>{};
    for (final a in catalogue) {
      (groups[a.category] ??= []).add(a);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _Feature(star, have: w.isInstalled(star.id)),
        for (final e in groups.entries) ...[
          Heading(e.key),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final (i, a) in e.value.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, indent: 76, color: Look.of(context).raised),
                  _Row(a),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The colours of the app itself, so its page in the shop looks like it.
Look _of(AppManifest a) => looks[a.id] ?? Look.shell;

/// A window of the shop: one app, with its own screen in it.
class _Feature extends ConsumerWidget {
  const _Feature(this.a, {required this.have});
  final AppManifest a;
  final bool have;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = _of(a);
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        onTap: () {
          ref.tick();
          context.push('/app/depot/${a.id}');
        },
        child: Container(
          height: 330,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(l.accent.withValues(alpha: l.light ? .1 : .3), l.surface),
                Color.alphaBlend(l.accent.withValues(alpha: l.light ? .5 : .12), l.ground),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -44,
                top: 40,
                width: 214,
                height: 400,
                child: Transform.rotate(angle: .13, child: _Screen(a, 1)),
              ),
              Positioned(
                left: 20,
                top: 20,
                bottom: 20,
                width: 166,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(a.id, size: 68),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.name,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                            style: l.title(l.width > 105 ? 29 : 35),
                          ),
                          const SizedBox(height: 6),
                          Flexible(
                            child: Text(
                              a.about,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                              style: l.body(14.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _Price(a, look: l),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A screen of an app in a small phone.
class _Screen extends StatelessWidget {
  const _Screen(this.a, this.n);
  final AppManifest a;
  final int n;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Hue.ink,
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 22, offset: Offset(0, 10))],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Pic(Art.screen(a.id, n), align: Alignment.topCenter),
    ),
  );
}

/// What it costs, or that it can be opened. Works as a button.
class _Price extends ConsumerWidget {
  const _Price(this.a, {this.look});
  final AppManifest a;
  final Look? look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), l = look ?? Look.of(context);
    final has = w.isInstalled(a.id), paused = w.paused.contains(a.id);
    final short = !has && w.level < a.level;
    final free = a.price == 0 || w.count('paid:${a.id}') > 0;
    final text = paused
        ? 'Paused'
        : has
        ? 'Open'
        : short
        ? 'Level ${a.level}'
        : free
        ? 'Get'
        : '§${a.price}';
    final strong = !has && !short;
    return Semantics(
      container: true,
      button: true,
      label: '$text, ${a.name}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          has && !paused && a.id != 'depot' ? context.go('/app/${a.id}') : context.push('/app/depot/${a.id}');
        },
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Container(
              constraints: const BoxConstraints(minWidth: 72, minHeight: 34),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                // On the coloured window only a full contrast is easy to see.
                color: strong ? l.accent : (look == null ? l.raised : l.text),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: Type.strong(
                  14.5,
                  strong ? Look.on(l.accent) : (look == null ? l.text : Look.on(l.text)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.a);
  final AppManifest a;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), paused = ref.watch(worldProvider).paused.contains(a.id);
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/depot/${a.id}');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              AppIcon(a.id, size: 62, dim: paused),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: l.title(18)),
                    const SizedBox(height: 1),
                    Text(
                      a.about,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: l.small(13.5).copyWith(height: 1.25),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _Price(a),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is installed, with a switch where an app can be paused.
class _Mine extends ConsumerWidget {
  const _Mine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider), g = ref.read(worldProvider.notifier);
    final mine = catalogue.where((a) => w.isInstalled(a.id)).toList();
    final yours = mine.where((a) => !a.core).toList(), fixed = mine.where((a) => a.core).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Text(
          'Paused apps keep their data and leave the home screen. Open an app\'s page to remove it.',
          style: l.body(15, l.mute),
        ),
        if (yours.isNotEmpty) ...[
          const Heading('Yours', top: 20),
          for (final a in yours)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: Row(
                  children: [
                    Semantics(
                      container: true,
                      button: true,
                      label: 'Page of ${a.name}',
                      child: GestureDetector(
                        onTap: () => context.push('/app/depot/${a.id}'),
                        child: AppIcon(a.id, size: 52, dim: w.paused.contains(a.id)),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: InkSwitch(
                        a.name,
                        about: w.paused.contains(a.id) ? 'Paused' : 'In use',
                        value: !w.paused.contains(a.id),
                        onChanged: (on) => g.perform(Draft(Ev.moduleToggled, {'app': a.id, 'on': on})),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const Heading('Part of the phone'),
        Panel(
          child: Wrap(
            runSpacing: 16,
            children: [
              for (final a in fixed)
                FractionallySizedBox(
                  widthFactor: 1 / 3,
                  child: Semantics(
                    container: true,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        ref.tick();
                        context.push('/app/depot/${a.id}');
                      },
                      child: Column(
                        children: [
                          AppIcon(a.id, size: 56),
                          const SizedBox(height: 6),
                          Text(a.name, textAlign: TextAlign.center, style: l.strong(13.5)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail(this.a);
  final AppManifest a;
  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> with SingleTickerProviderStateMixin {
  late final AnimationController _get = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void dispose() {
    _get.dispose();
    super.dispose();
  }

  Future<void> _install() async {
    ref.thud();
    final g = ref.read(worldProvider.notifier);
    final no = g.installBlock(widget.a);
    if (no != null) return say(context, no);
    // The app is already inside this one, so the wait is only for show.
    if (canMove(context, ref)) await _get.forward(from: 0);
    final problem = await g.install(widget.a);
    if (!mounted) return;
    _get.reset();
    problem == null ? ref.slam() : say(context, problem);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a, w = ref.watch(worldProvider), g = ref.read(worldProvider.notifier);
    final l = Look.of(context), own = _of(a);
    final has = w.isInstalled(a.id), paused = w.paused.contains(a.id);
    final paid = w.count('paid:${a.id}') > 0, block = has ? null : g.installBlock(a);
    const side = EdgeInsets.symmetric(horizontal: 20);
    return ColoredBox(
      color: l.ground,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.alphaBlend(own.accent.withValues(alpha: .34), l.ground), l.ground],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _get,
                    builder: (_, child) => CustomPaint(
                      foregroundPainter: _get.isAnimating ? _RingPainter(_get.value, l.accent) : null,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Transform.scale(scale: _get.isAnimating ? .62 : 1, child: child),
                      ),
                    ),
                    child: AppIcon(a.id, size: 112, dim: paused),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(a.name, style: l.title(32))),
                        const SizedBox(height: 4),
                        Text(a.maker, style: l.strong(15.5, l.accent)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!has)
                    AnimatedBuilder(
                      animation: _get,
                      builder: (_, _) => InkButton(
                        _get.isAnimating
                            ? 'Installing, ${(_get.value * 100).round()}%'
                            : a.price == 0 || paid
                            ? 'Install'
                            : 'Install for §${a.price}',
                        icon: Icons.download_sharp,
                        wide: true,
                        onTap: block != null || _get.isAnimating ? null : _install,
                      ),
                    )
                  else if (paused)
                    InkButton(
                      'Resume',
                      icon: Icons.play_arrow_sharp,
                      wide: true,
                      onTap: () => g.perform(Draft(Ev.moduleToggled, {'app': a.id, 'on': true})),
                    )
                  else if (a.id != 'depot')
                    InkButton(
                      'Open',
                      icon: Icons.arrow_forward_sharp,
                      wide: true,
                      onTap: () => context.go('/app/${a.id}'),
                    ),
                  if (block != null) ...[
                    const SizedBox(height: 10),
                    Text(block, style: l.strong(15)),
                    Text('Jobs in Operations pay scrip and signal.', style: l.small(14)),
                  ],
                  const SizedBox(height: 18),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        for (final (i, (icon, top, under)) in [
                          (
                            a.reality == Reality.real ? Icons.verified_sharp : Icons.theater_comedy_sharp,
                            switch (a.reality) {
                              Reality.real => 'Real',
                              Reality.simulated => 'Simulated',
                              Reality.mixed => 'Both',
                            },
                            a.reality == Reality.mixed ? 'real and simulated' : 'kind',
                          ),
                          (Icons.category_sharp, a.category, 'shelf'),
                          (Icons.sell_sharp, a.price == 0 ? 'Free' : '§${a.price}', 'price'),
                        ].indexed) ...[
                          if (i > 0) VerticalDivider(width: 1, thickness: 1, color: l.line),
                          Expanded(
                            child: Column(
                              children: [
                                Icon(icon, size: 22, color: l.accent),
                                const SizedBox(height: 4),
                                Text(top, textAlign: TextAlign.center, style: l.strong(15)),
                                Text(under, textAlign: TextAlign.center, style: l.small(12.5)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 26),
              child: Row(
                children: [
                  for (final n in const [1, 2])
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Semantics(
                        image: true,
                        label: 'Screen $n of ${a.name}',
                        child: SizedBox(width: 206, height: 352, child: _Screen(a, n)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: side,
              child: Text(a.about, style: l.body(17.5)),
            ),
            const Padding(padding: side, child: Heading('Good to know')),
            Padding(
              padding: side,
              child: Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    for (final (icon, name, text) in [
                      (Icons.wifi_off_sharp, 'Connection', a.offline),
                      (
                        Icons.back_hand_sharp,
                        'May ask for',
                        a.needs.isEmpty ? 'Nothing' : a.needs.join('\n'),
                      ),
                      if (a.level > 1) (Icons.trending_up_sharp, 'Needs', 'Level ${a.level}'),
                      if (a.price > 0) (Icons.sell_sharp, 'Price', '§${a.price}, simulated money'),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: MergeSemantics(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, size: 22, color: l.accent),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: l.small(13)),
                                    Text(text, style: l.body(15.5)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (has && !a.core)
              Padding(
                padding: side,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Heading('Manage'),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkSwitch(
                            'Use this app',
                            about: 'Paused apps keep their data and leave the home screen.',
                            value: !paused,
                            onChanged: (on) => g.perform(Draft(Ev.moduleToggled, {'app': a.id, 'on': on})),
                          ),
                          const SizedBox(height: 10),
                          HoldButton(
                            'Remove',
                            color: Hue.badge,
                            onDone: () => g.perform(Draft(Ev.moduleRemoved, {'app': a.id})),
                          ),
                          const SizedBox(height: 8),
                          Text('Your progress stays. Installing it again is free.', style: l.small(13.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (a.core)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Text('Part of the phone, so it cannot be removed.', style: l.small(14)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Closes around the icon while the app installs.
class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromCircle(center: s.center(Offset.zero), radius: s.shortestSide / 2 - 6);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    c
      ..drawArc(r, 0, math.pi * 2, false, p..color = color.withValues(alpha: .18))
      ..drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}
