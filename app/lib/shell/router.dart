import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../apps/registry.dart';
import '../core/content/catalogue.dart';
import '../core/services/game.dart';
import '../core/services/prefs.dart';
import '../design/look.dart';
import 'frame.dart';
import 'home.dart';

/// Where the last app was opened from, so it grows from there.
Offset? openedFrom;

final routerProvider = Provider<GoRouter>((ref) {
  Page<void> page(GoRouterState s, Widget child) {
    final motion = ref.read(prefsProvider).motion;
    final origin = openedFrom;
    return CustomTransitionPage(
      key: s.pageKey,
      name: s.matchedLocation,
      child: child,
      transitionDuration: Duration(milliseconds: motion == MotionLevel.full ? 240 : 160),
      reverseTransitionDuration: Duration(milliseconds: motion == MotionLevel.full ? 200 : 120),
      transitionsBuilder: (context, a, _, child) =>
          motion != MotionLevel.full || MediaQuery.disableAnimationsOf(context)
          ? FadeTransition(
              opacity: motion == MotionLevel.off ? const AlwaysStoppedAnimation(1) : a,
              child: child,
            )
          : OpenFrom(animation: a, origin: origin, child: child),
    );
  }

  Page<void> app(GoRouterState s) {
    final id = s.pathParameters['id']!;
    return page(
      s,
      KeyedSubtree(
        // A new link starts the app afresh, even when it is already open.
        key: ValueKey(s.uri.toString()),
        child: Themed(
          look: looks[id] ?? Look.shell,
          child: buildApp(id, s.pathParameters['sub'], s.pathParameters['item'], s.uri.queryParameters),
        ),
      ),
    );
  }

  final router = GoRouter(
    initialLocation: '/',
    redirect: (_, s) {
      final parts = s.uri.pathSegments;
      if (parts.length < 2 || parts.first != 'app') return null;
      if (movedLink(s.uri) case final to?) return to;
      if (!appById.containsKey(parts[1])) return '/';
      // An app that is not installed or is paused opens its page in App Shop.
      if (!ref.read(worldProvider).canOpen(parts[1])) return '/app/depot/${parts[1]}';
      return null;
    },
    routes: [
      ShellRoute(
        builder: (_, s, child) => PhoneFrame(location: s.uri.path, child: child),
        routes: [
          GoRoute(path: '/', pageBuilder: (_, s) => page(s, const HomeScreen())),
          GoRoute(path: '/app/:id', pageBuilder: (_, s) => app(s)),
          GoRoute(path: '/app/:id/:sub', pageBuilder: (_, s) => app(s)),
          GoRoute(path: '/app/:id/:sub/:item', pageBuilder: (_, s) => app(s)),
        ],
      ),
    ],
    errorPageBuilder: (_, s) => page(s, const HomeScreen()),
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Opens an internal link. Links are the only way apps reach each other.
void openLink(BuildContext context, String route) {
  HapticFeedback.selectionClick().ignore();
  context.push(route);
}

/// The app grows out of the icon it was opened from.
class OpenFrom extends StatelessWidget {
  const OpenFrom({super.key, required this.animation, this.origin, required this.child});
  final Animation<double> animation;
  final Offset? origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), o = origin ?? size.center(Offset.zero);
    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: .82, end: 1.0).animate(curve),
        alignment: Alignment(o.dx / size.width * 2 - 1, o.dy / size.height * 2 - 1),
        child: child,
      ),
    );
  }
}
