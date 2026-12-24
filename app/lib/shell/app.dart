import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/actions.dart';
import '../core/services/alerts.dart';
import '../core/services/game.dart';
import '../core/services/position.dart';
import '../core/services/prefs.dart';
import '../core/services/weather.dart';
import '../design/tokens.dart';
import 'intro.dart';
import 'router.dart';

class PhoneApp extends ConsumerStatefulWidget {
  const PhoneApp({super.key});
  @override
  ConsumerState<PhoneApp> createState() => _PhoneAppState();
}

class _PhoneAppState extends ConsumerState<PhoneApp> with WidgetsBindingObserver {
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final alerts = ref.read(alertsProvider)..onOpen = (route) => ref.read(routerProvider).go(route);
    Future.microtask(() async {
      if (!mounted) return;
      alerts.listen();
      await ref.read(worldProvider.notifier).startIfNew();
      if (mounted) await _resume();
      if (mounted) await alerts.resume();
    });
    // Deliveries finish even if nobody is looking at Wheels.
    _settle = Timer.periodic(const Duration(seconds: 1), (_) {
      final g = ref.read(worldProvider.notifier), d = g.world.activeDelivery;
      if (d != null && !d.arrives.isAfter(g.now)) unawaited(g.settleDeliveries());
    });
  }

  Future<void> _resume() async {
    await ref.read(worldProvider.notifier).settleDeliveries();
    if (!mounted) return;
    unawaited(ref.read(alertsProvider).tidy());
    unawaited(ref.read(weatherServiceProvider).refresh());
    if (ref.read(prefsProvider).realPosition) unawaited(ref.read(positionProvider.notifier).startReal());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) unawaited(_resume());
    // Location stops in the background. Nothing here needs it there.
    if (s == AppLifecycleState.paused) unawaited(ref.read(positionProvider.notifier).stopReal());
  }

  @override
  void dispose() {
    _settle?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(prefsProvider.select((p) => p.realPosition), (_, on) {
      final pos = ref.read(positionProvider.notifier);
      unawaited(on ? pos.startReal() : pos.stopReal());
    });
    final off = ref.watch(prefsProvider.select((p) => p.motion)) == MotionLevel.off;
    final ready = ref.watch(prefsProvider.select((p) => p.intro));
    return MaterialApp.router(
      title: 'Halftone',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: inkTheme(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return AnnotatedRegion(
          value: SystemUiOverlayStyle.dark,
          child: MediaQuery(
            data: mq.copyWith(
              disableAnimations: off || mq.disableAnimations,
              // Large text is followed up to the size the layouts can hold.
              textScaler: mq.textScaler.clamp(minScaleFactor: .9, maxScaleFactor: 1.35),
            ),
            // Its own overlay, because this sits outside the router's.
            child: ready ? child! : Overlay.wrap(child: const Intro()),
          ),
        );
      },
    );
  }
}

ThemeData inkTheme() => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: Hue.ink,
  canvasColor: Hue.ink,
  fontFamily: 'Archivo',
  splashFactory: InkRipple.splashFactory,
  colorScheme: const ColorScheme.dark(
    primary: Hue.flare,
    onPrimary: Hue.ink,
    secondary: Hue.tide,
    surface: Hue.ink2,
    onSurface: Hue.paper,
    error: Hue.alert,
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: Hue.flare,
    selectionColor: Hue.flare.withValues(alpha: .35),
    selectionHandleColor: Hue.flare,
  ),
  sliderTheme: const SliderThemeData(
    trackHeight: 6,
    activeTrackColor: Hue.flare,
    inactiveTrackColor: Hue.line,
    thumbColor: Hue.paper,
    overlayColor: Color(0x22FF6A3D),
    trackShape: RectangularSliderTrackShape(),
  ),
);

/// Shown when the saved data cannot be opened. Nothing is deleted.
class BootProblem extends StatelessWidget {
  const BootProblem(this.detail, {super.key});
  final String detail;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: inkTheme(),
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('The saved data did not open', style: Type.display(28)),
              const SizedBox(height: 12),
              Text(
                'Nothing was deleted. Close the app and open it again. If this keeps happening, the phone may be out of storage.',
                style: Type.body(16, Hue.mute),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: SingleChildScrollView(child: Text(detail, style: Type.state(11, Hue.mute))),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
