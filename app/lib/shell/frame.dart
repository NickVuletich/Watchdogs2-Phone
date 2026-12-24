import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/content/catalogue.dart';
import '../core/model/world.dart';
import '../core/services/device.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../design/icons.dart';
import '../design/look.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'centre.dart';
import 'drawer.dart';
import 'home.dart';

/// The two white rails and the progress strip. They never leave the screen.
class PhoneFrame extends ConsumerWidget {
  const PhoneFrame({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = location == '/';
    // Read here, because the scaffold hides the keyboard from everything inside.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: Hue.ink,
      resizeToAvoidBottomInset: true,
      body: Column(
        children: [
          const StatusRail(),
          const ProgressStrip(),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  // The rails and the scaffold already leave room for the system
                  // bars and the keyboard. Apps must not do it a second time.
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .removePadding(removeTop: true, removeBottom: true)
                        .removeViewInsets(removeBottom: true),
                    child: _PutAwayKeyboard(child: child),
                  ),
                ),
                if (!home)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 18,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      excludeFromSemantics: true,
                      onHorizontalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) > 200) goBack(context);
                      },
                    ),
                  ),
              ],
            ),
          ),
          // The keyboard replaces the rail.
          if (!typing) BottomRail(location: location),
        ],
      ),
    );
  }
}

/// A tap on an empty spot or a drag through the page puts the keyboard away.
class _PutAwayKeyboard extends StatelessWidget {
  const _PutAwayKeyboard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollStartNotification>(
    onNotification: (n) {
      final inField = n.context?.findAncestorWidgetOfExactType<EditableText>() != null;
      if (n.dragDetails != null && !inField) FocusManager.instance.primaryFocus?.unfocus();
      return false;
    },
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: child,
    ),
  );
}

void goBack(BuildContext context) => context.canPop() ? context.pop() : context.go('/');

class StatusRail extends ConsumerWidget {
  const StatusRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    final h24 = ref.watch(prefsProvider.select((p) => p.clock24));
    // Rebuild once a minute, not once a second.
    final time = ref.watch(tickProvider.select((t) => clockText(t, h24: h24)));
    final power = ref.watch(powerProvider).value;
    final link = ref.watch(linkProvider).value ?? Link.none;
    final unread = ref.watch(worldProvider.select((w) => w.unread));
    final level = power?.level;
    return Semantics(
      container: true,
      button: true,
      label: 'Notifications, $unread new',
      child: GestureDetector(
        onTap: () => showCentre(context),
        child: Container(
          color: Hue.paper,
          // Beside a camera cutout there is room on both sides, so use it.
          height: math.max(top, 32),
          padding: EdgeInsets.fromLTRB(top > 40 ? 24 : 14, top > 40 ? 12 : 0, top > 40 ? 24 : 14, 0),
          child: Row(
            children: [
              Expanded(
                child: unread == 0
                    ? const SizedBox()
                    : ExcludeSemantics(
                        child: Row(
                          children: [
                            const DecoratedBox(
                              decoration: BoxDecoration(shape: BoxShape.circle, color: Hue.badge),
                              child: Icon(Icons.add_sharp, size: 17, color: Hue.paper),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                top > 40 ? '${math.min(unread, 99)} new' : 'New content available',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Type.strong(14, Hue.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              Text(time, style: Type.strong(15, Hue.ink)),
              const SizedBox(width: 8),
              Icon(
                switch (link) {
                  Link.wifi => Icons.wifi_sharp,
                  Link.cell => Icons.signal_cellular_alt_sharp,
                  Link.wired || Link.other => Icons.lan_sharp,
                  Link.none => Icons.airplanemode_active_sharp,
                },
                size: 17,
                color: Hue.ink,
                semanticLabel: link == Link.none ? 'Offline' : 'Connected by ${link.name}',
              ),
              if (level != null) ...[
                const SizedBox(width: 8),
                CustomPaint(
                  size: const Size(25, 12),
                  painter: _BatteryPainter(level / 100, charging: power!.charging),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BatteryPainter extends CustomPainter {
  _BatteryPainter(this.v, {required this.charging});
  final double v;
  final bool charging;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = Hue.ink;
    c.drawRect(
      Rect.fromLTWH(.8, .8, s.width - 4, s.height - 1.6),
      Paint()
        ..color = Hue.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    c.drawRect(Rect.fromLTWH(s.width - 2.4, 3, 2.4, s.height - 6), p);
    c.drawRect(
      Rect.fromLTWH(2.6, 2.6, (s.width - 7.6) * v, s.height - 5.2),
      charging ? (Paint()..color = const Color(0xFF1E8A56)) : p,
    );
  }

  @override
  bool shouldRepaint(_BatteryPainter o) => o.v != v || o.charging != charging;
}

const stripHeight = 58.0;

/// Level, points and scrip. A new alert takes its place for a few seconds.
class ProgressStrip extends ConsumerStatefulWidget {
  const ProgressStrip({super.key});
  @override
  ConsumerState<ProgressStrip> createState() => _ProgressStripState();
}

class _ProgressStripState extends ConsumerState<ProgressStrip> {
  final _waiting = <Notice>[];
  Notice? _now;
  Timer? _timer;
  String? _last;

  @override
  void initState() {
    super.initState();
    _last = ref.read(worldProvider).notices.lastOrNull?.id;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _collect(World w) {
    final at = w.notices.indexWhere((n) => n.id == _last);
    final fresh = at < 0 && _last != null ? const <Notice>[] : w.notices.skip(at + 1);
    final prefs = ref.read(prefsProvider);
    for (final n in fresh) {
      if (n.quiet || !prefs.banners || !prefs.alertsFor(n.app)) continue;
      // Several levels at once are one piece of news.
      if (n.title.startsWith('Level ')) _waiting.removeWhere((o) => o.title.startsWith('Level '));
      _waiting.add(n);
    }
    // A long queue would still be talking minutes later. All of it stays in
    // the notification centre.
    if (_waiting.length > 4) _waiting.removeRange(0, _waiting.length - 4);
    _last = w.notices.lastOrNull?.id;
    if (_now == null) _next();
  }

  void _next() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _now = _waiting.isEmpty ? null : _waiting.removeAt(0));
    if (_now != null) {
      ref.thud();
      _timer = Timer(Duration(milliseconds: _waiting.isEmpty ? 3600 : 1900), _next);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(worldProvider, (_, w) => _collect(w));
    final n = _now;
    return MediaQuery.withClampedTextScaling(
      // The strip has a fixed height.
      maxScaleFactor: 1.08,
      child: SizedBox(
        height: stripHeight,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (c, a) =>
              SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: c),
          child: n == null ? const _Progress() : _Banner(n, key: ValueKey(n.id)),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.n, {super.key});
  final Notice n;

  @override
  Widget build(BuildContext context) {
    final app = appById[n.app], color = app?.color ?? Hue.brass, ink = Look.on(color);
    return Semantics(
      liveRegion: true,
      button: true,
      child: GestureDetector(
        onTap: () {
          if (n.route != null) context.push(n.route!);
        },
        child: Container(
          height: stripHeight,
          color: color,
          padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
          child: Row(
            children: [
              if (app != null)
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Hue.ink, borderRadius: BorderRadius.circular(11)),
                  child: AppIcon(app.id, size: 34),
                ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TypeOn(n.title, Type.strong(16, ink).copyWith(height: 1.15)),
                    if (n.body.isNotEmpty)
                      Text(
                        n.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body(13.5, ink).copyWith(height: 1.25),
                      ),
                  ],
                ),
              ),
              if (n.route != null) Icon(Icons.chevron_right_sharp, size: 24, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text that types itself in.
class TypeOn extends StatelessWidget {
  const TypeOn(this.text, this.style, {super.key, this.ms = 320});
  final String text;
  final TextStyle style;
  final int ms;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms),
    builder: (_, v, _) => Text(
      text.substring(0, (text.length * v).round()),
      maxLines: 1,
      semanticsLabel: text,
      overflow: TextOverflow.clip,
      style: style,
    ),
  );
}

class _Progress extends ConsumerWidget {
  const _Progress();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (level, signal, points, scrip) = ref.watch(
      worldProvider.select((w) => (w.level, w.signal, w.points, w.scrip)),
    );
    final from = World.signalFor(level), to = World.signalFor(level + 1);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // The status rail above already offers this as a button.
      excludeFromSemantics: true,
      onTap: () => showCentre(context),
      child: Container(
        color: Hue.ink,
        height: stripHeight,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 3),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite_sharp, size: 18, color: Hue.flare),
                      const SizedBox(width: 7),
                      ExcludeSemantics(
                        child: Text('${grouped(signal)}/${grouped(to)}', style: Type.state(14.5)),
                      ),
                      const Spacer(),
                      Text('Level $level', style: Type.strong(13)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Meter((signal - from) / (to - from), height: 6, label: 'Progress to next level'),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.payments_sharp, size: 16, color: Hue.paper2),
                      const SizedBox(width: 8),
                      Semantics(
                        label: '$scrip scrip',
                        excludeSemantics: true,
                        child: Text('§${grouped(scrip)}', style: Type.state(13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (points > 0) ...[
              const SizedBox(width: 12),
              Semantics(
                container: true,
                button: true,
                label: '$points research points',
                child: GestureDetector(
                  onTap: () => context.push('/app/research'),
                  child: ExcludeSemantics(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.fromLTRB(5, 0, 11, 0),
                      decoration: BoxDecoration(color: Hue.ink3, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          const AppIcon('research', size: 32),
                          const SizedBox(width: 5),
                          Text('+$points', style: Type.state(17)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BottomRail extends ConsumerWidget {
  const BottomRail({super.key, required this.location});
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final home = location == '/';
    final editing = ref.watch(editingProvider);
    Widget side(String label, IconData icon, VoidCallback onTap, {bool right = false}) => Expanded(
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ref.tick();
            onTap();
          },
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                if (!right) Icon(icon, size: home ? 25 : 21, color: Hue.ink),
                // The home screen keeps its rail clean.
                if (!home)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.strong(15, Hue.ink),
                      ),
                    ),
                  ),
                if (right) Icon(icon, size: home ? 25 : 21, color: Hue.ink),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      color: Hue.paper,
      // The home bar of an iPhone lies over the last few points.
      height: 44 + bottom * .4,
      padding: EdgeInsets.fromLTRB(18, 0, 18, bottom * .4),
      child: home
          ? Row(
              children: [
                side('Search', Icons.search_sharp, () => showDrawerSheet(context)),
                side(
                  editing ? 'Done' : 'Edit',
                  editing ? Icons.check_sharp : Icons.edit_sharp,
                  () => ref.read(editingProvider.notifier).set(!editing),
                  right: true,
                ),
              ],
            )
          : Row(
              children: [
                side('Back', Icons.arrow_back_sharp, () => goBack(context)),
                side('Home', Icons.apps_sharp, () => context.go('/'), right: true),
              ],
            ),
    );
  }
}
