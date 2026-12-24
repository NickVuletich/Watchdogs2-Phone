import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../apps/registry.dart';
import '../core/content/catalogue.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../design/tokens.dart';
import 'frame.dart';
import 'home.dart';

/// Where the last app was opened from, so the wipe starts there.
Offset? wipeOrigin;

final routerProvider = Provider<GoRouter>((ref) {
  Page<void> page(GoRouterState s, Widget child, Color color) {
    final motion = ref.read(prefsProvider).motion;
    final origin = wipeOrigin;
    return CustomTransitionPage(
      key: s.pageKey,
      name: s.matchedLocation,
      child: child,
      transitionDuration: Duration(milliseconds: motion == MotionLevel.full ? 420 : 160),
      reverseTransitionDuration: Duration(milliseconds: motion == MotionLevel.full ? 300 : 120),
      transitionsBuilder: (context, a, _, child) =>
          motion != MotionLevel.full || MediaQuery.disableAnimationsOf(context)
          ? FadeTransition(
              opacity: motion == MotionLevel.off ? const AlwaysStoppedAnimation(1) : a,
              child: child,
            )
          : DotWipe(animation: a, color: color, origin: origin, child: child),
    );
  }

  Page<void> app(GoRouterState s) {
    final id = s.pathParameters['id']!;
    final m = appById[id];
    return page(
      s,
      KeyedSubtree(
        // A new link starts the app afresh, even when it is already open.
        key: ValueKey(s.uri.toString()),
        child: buildApp(id, s.pathParameters['sub'], s.uri.queryParameters),
      ),
      m?.color ?? Hue.flare,
    );
  }

  final router = GoRouter(
    initialLocation: '/',
    redirect: (_, s) {
      final parts = s.uri.pathSegments;
      if (parts.length < 2 || parts.first != 'app') return null;
      if (!appById.containsKey(parts[1])) return '/';
      // An app that is not installed or is paused opens its Depot page.
      if (!ref.read(worldProvider).canOpen(parts[1])) return '/app/depot/${parts[1]}';
      return null;
    },
    routes: [
      ShellRoute(
        builder: (_, s, child) => PhoneFrame(location: s.uri.path, child: child),
        routes: [
          GoRoute(path: '/', pageBuilder: (_, s) => page(s, const HomeScreen(), Hue.ink)),
          GoRoute(path: '/app/:id', pageBuilder: (_, s) => app(s)),
          GoRoute(path: '/app/:id/:sub', pageBuilder: (_, s) => app(s)),
        ],
      ),
    ],
    errorPageBuilder: (_, s) => page(s, const HomeScreen(), Hue.ink),
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Opens an internal link. Links are the only way apps reach each other.
void openLink(BuildContext context, String route) {
  HapticFeedback.selectionClick().ignore();
  context.push(route);
}

/// Dots of ink grow from [origin], cover the old screen, then shrink off the new one.
class DotWipe extends StatelessWidget {
  const DotWipe({super.key, required this.animation, required this.color, this.origin, required this.child});
  final Animation<double> animation;
  final Color color;
  final Offset? origin;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (_, child) {
      final v = animation.value;
      return Stack(
        fit: StackFit.expand,
        children: [
          Offstage(offstage: v < .5, child: child),
          if (v > 0 && v < 1) IgnorePointer(child: CustomPaint(painter: _WipePainter(v, color, origin))),
        ],
      );
    },
  );
}

class _WipePainter extends CustomPainter {
  _WipePainter(this.v, this.color, this.origin);
  final double v;
  final Color color;
  final Offset? origin;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 30.0;
    final o = origin ?? size.center(Offset.zero);
    final far = [
      o,
      Offset(size.width - o.dx, o.dy),
      Offset(o.dx, size.height - o.dy),
      Offset(size.width - o.dx, size.height - o.dy),
    ].map((e) => e.distance).reduce(math.max);
    final growing = v < .5;
    final t = growing ? v * 2 : (v - .5) * 2;
    final p = Paint()..color = color;
    canvas.clipRect(Offset.zero & size);
    var row = 0;
    for (var y = 0.0; y < size.height + cell; y += cell * .87, row++) {
      for (var x = row.isOdd ? cell / 2 : 0.0; x < size.width + cell; x += cell) {
        final d = (Offset(x, y) - o).distance / far;
        final local = ((t * 1.6 - d) / .6).clamp(0.0, 1.0);
        final r = (growing ? local : 1 - local) * cell * .62;
        if (r > .4) canvas.drawCircle(Offset(x, y), r, p);
      }
    }
  }

  @override
  bool shouldRepaint(_WipePainter old) => old.v != v;
}
