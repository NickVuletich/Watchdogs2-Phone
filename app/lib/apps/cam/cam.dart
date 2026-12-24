import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/places.dart';
import '../../core/services/actions.dart';
import '../../core/services/files.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

/// Finds the cameras. Replaced in tests.
final camerasProvider = Provider<Future<List<CameraDescription>> Function()>((_) => availableCameras);

enum _Way { loading, live, scene, denied }

class CamApp extends ConsumerStatefulWidget {
  const CamApp({super.key, this.lens});
  final String? lens;
  @override
  ConsumerState<CamApp> createState() => _CamAppState();
}

class _CamAppState extends ConsumerState<CamApp> with WidgetsBindingObserver {
  late Lens _lens = Lens.values.firstWhere((l) => l.name == widget.lens, orElse: () => Lens.none);
  _Way _way = _Way.loading;
  List<CameraDescription> _cams = const [];
  CameraController? _c;
  int _cam = 0, _count = 0;

  /// Which place the simulated camera looks at. Starts where you stand.
  late int _scene = _nearest();
  double _zoom = 1, _min = 1, _max = 1, _pinch = 1;
  FlashMode _flash = FlashMode.off;
  bool _grid = false, _busy = false, _blink = false;

  /// The system's permission question also pauses and resumes the app, so
  /// opening must not start a second time while one attempt is running.
  bool _opening = false;
  int _timer = 0;
  Offset? _focus;
  final _sceneKey = GlobalKey();

  int _nearest() {
    final here = ref.read(positionProvider.notifier).here;
    if (here == null) return 0;
    double far(Place p) => metresBetween(here.lat, here.lon, p.lat, p.lon);
    var best = 0;
    for (var i = 1; i < places.length; i++) {
      if (far(places[i]) < far(places[best])) best = i;
    }
    return best;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_c?.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // iOS takes the camera away in the background.
    if (s == AppLifecycleState.inactive) {
      final c = _c;
      _c = null;
      if (c != null) {
        setState(() => _way = _Way.loading);
        unawaited(c.dispose());
      }
    } else if (s == AppLifecycleState.resumed && _c == null && !_opening && _way != _Way.scene) {
      unawaited(_open(_cam));
    }
  }

  Future<void> _start() async {
    try {
      _cams = await ref.read(camerasProvider)();
    } on Object {
      _cams = const [];
    }
    if (!mounted) return;
    if (_cams.isEmpty) return setState(() => _way = _Way.scene);
    final back = _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
    await _open(math.max(0, back));
  }

  Future<void> _open(int i) async {
    if (_opening) return;
    if (_cams.isEmpty) return _start();
    _opening = true;
    final old = _c;
    setState(() {
      _c = null;
      _way = _Way.loading;
    });
    await old?.dispose();
    // No sound is recorded, so the microphone is never asked for.
    final c = CameraController(_cams[i], ResolutionPreset.max, enableAudio: false);
    try {
      await c.initialize();
      final (a, b) = (await c.getMinZoomLevel(), await c.getMaxZoomLevel());
      if (!mounted) return await c.dispose();
      setState(() {
        _c = c;
        _cam = i;
        _min = a;
        _max = math.min(b, 10);
        _zoom = 1.0.clamp(a, b);
        _way = _Way.live;
      });
      await _setFlash(_flash);
    } on CameraException catch (e) {
      await c.dispose();
      if (mounted) setState(() => _way = e.code.contains('ccess') ? _Way.denied : _Way.scene);
    } finally {
      _opening = false;
    }
  }

  Future<void> _flip() async {
    if (_way == _Way.scene) return setState(() => _scene = (_scene + 1) % places.length);
    final want = _cams[_cam].lensDirection == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final i = _cams.indexWhere((c) => c.lensDirection == want);
    if (i < 0) return say(context, 'This device has one camera');
    await _open(i);
  }

  Future<void> _setFlash(FlashMode m) async {
    _flash = m;
    try {
      await _c?.setFlashMode(m);
    } on CameraException {
      _flash = FlashMode.off;
    }
    if (mounted) setState(() {});
  }

  Future<void> _setZoom(double z) async {
    setState(() => _zoom = z.clamp(_min, _max));
    try {
      await _c?.setZoomLevel(_zoom);
    } on CameraException {
      // Out of range for this lens; the next step will be fine.
    }
  }

  Future<void> _focusAt(Offset p, Size box) async {
    setState(() => _focus = p);
    final q = Offset(p.dx / box.width, p.dy / box.height);
    try {
      await _c?.setFocusPoint(q);
      await _c?.setExposurePoint(q);
    } on CameraException {
      // Front cameras often have fixed focus.
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted && _focus == p) setState(() => _focus = null);
  }

  Future<void> _shoot() async {
    if (_busy || (_way != _Way.live && _way != _Way.scene)) return;
    setState(() => _busy = true);
    for (_count = _timer; _count > 0; _count--) {
      if (!mounted) return;
      setState(() {});
      ref.tick();
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    ref.thud();
    setState(() => _blink = true);
    try {
      final Uint8List bytes;
      if (_way == _Way.live && _c != null) {
        bytes = await (await _c!.takePicture()).readAsBytes();
      } else {
        final b = _sceneKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage(pixelRatio: 3);
        bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        image.dispose();
      }
      if (mounted) setState(() => _blink = false);
      await ref.read(photoServiceProvider).add(bytes, _lens, scene: _way == _Way.scene);
    } on Object {
      if (mounted) say(context, 'That photo was not saved. Check the free space on this phone');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _blink = false;
        });
      }
    }
  }

  Inks get _inks => Inks.all[ref.watch(prefsProvider).inks.clamp(0, Inks.all.length - 1)];

  /// What the camera sees, without a filter.
  Widget _view() {
    final c = _c;
    if (_way == _Way.scene || c == null) return Pic(Art.place(places[_scene].id));
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: c.value.previewSize!.height,
          height: c.value.previewSize!.width,
          child: CameraPreview(c),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), on = _way == _Way.live || _way == _Way.scene;
    return ColoredBox(
      color: l.ground,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: ClipRRect(borderRadius: BorderRadius.circular(l.radius), child: _finder()),
                ),
              ),
            ),
          ),
          if (on)
            LensStrip(
              value: _lens,
              inks: _inks,
              sample: (_) => _view(),
              onPick: (l) {
                ref.tick();
                setState(() => _lens = l);
              },
            )
          else
            const SizedBox(height: 82),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 4, 26, 16),
            child: Row(
              children: [
                const _Last(),
                Expanded(
                  child: Center(
                    child: _Shutter(busy: _busy, onTap: on ? _shoot : null),
                  ),
                ),
                IconTap(
                  _way == _Way.scene ? Icons.style_sharp : Icons.cameraswitch_sharp,
                  _way == _Way.scene ? 'Next test scene' : 'Switch camera',
                  size: 28,
                  fill: l.raised,
                  onTap: _busy ? null : _flip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _finder() {
    final l = Look.of(context);
    if (_way == _Way.denied) {
      return ColoredBox(
        color: l.surface,
        child: Empty(
          'The camera is not allowed',
          'Camera needs it to take photos. They stay on this phone.',
          action: 'Open settings',
          onAction: Geolocator.openAppSettings,
        ),
      );
    }
    if (_way == _Way.loading) return ColoredBox(color: l.surface);
    return LayoutBuilder(
      builder: (context, box) {
        Widget view = AnimatedSwitcher(
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 240),
          child: KeyedSubtree(key: ValueKey('$_way$_scene$_cam'), child: _view()),
        );
        if (_way == _Way.scene) view = RepaintBoundary(key: _sceneKey, child: view);
        view = Filtered(_lens, _inks, child: view);
        return GestureDetector(
          onTapUp: (d) => unawaited(_focusAt(d.localPosition, box.biggest)),
          onScaleStart: (_) => _pinch = _zoom,
          onScaleUpdate: (d) {
            if (d.pointerCount > 1 && _way == _Way.live) unawaited(_setZoom(_pinch * d.scale));
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(child: view),
              if (_grid) const IgnorePointer(child: CustomPaint(painter: _GridPainter())),
              if (_focus case final f?)
                Positioned(
                  left: f.dx - 36,
                  top: f.dy - 36,
                  child: IgnorePointer(
                    child: TweenAnimationBuilder(
                      key: ValueKey(f),
                      tween: Tween(begin: 1.5, end: 1.0),
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: l.accent, width: 2),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(left: 0, right: 0, top: 0, child: _tools(l)),
              if (_blink) const ColoredBox(color: Colors.black),
              if (_count > 0)
                Center(
                  child: TweenAnimationBuilder(
                    key: ValueKey(_count),
                    tween: Tween(begin: 1.35, end: 1.0),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Text(
                      '$_count',
                      style: l.title(150).copyWith(shadows: const [Shadow(blurRadius: 24)]),
                    ),
                  ),
                ),
              if (_way == _Way.live && _max > _min)
                Positioned(bottom: 12, left: 0, right: 0, child: Center(child: _zooms(l))),
              if (_way == _Way.scene)
                Positioned(
                  bottom: 12,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: Semantics(
                      container: true,
                      child: _Glass(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Text(
                          'Simulated camera, ${places[_scene].name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: l.strong(13.5),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _tools(Look l) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
    child: Row(
      children: [
        _Glass(
          child: IconTap(
            switch (_flash) {
              FlashMode.off => Icons.flash_off_sharp,
              FlashMode.auto => Icons.flash_auto_sharp,
              FlashMode.always => Icons.flash_on_sharp,
              FlashMode.torch => Icons.flashlight_on_sharp,
            },
            'Flash: ${_flash.name}',
            color: _flash == FlashMode.off ? l.text : l.accent,
            onTap: _way == _Way.live
                ? () => _setFlash(FlashMode.values[(_flash.index + 1) % FlashMode.values.length])
                : null,
          ),
        ),
        const Spacer(),
        _Glass(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTap(
                Icons.timer_sharp,
                _timer == 0 ? 'Timer off' : 'Timer $_timer seconds',
                color: _timer == 0 ? l.text : l.accent,
                onTap: () => setState(
                  () => _timer = switch (_timer) {
                    0 => 3,
                    3 => 10,
                    _ => 0,
                  },
                ),
              ),
              if (_timer > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ExcludeSemantics(child: Text('$_timer s', style: l.strong(14, l.accent))),
                ),
              IconTap(
                Icons.grid_3x3_sharp,
                'Grid',
                color: _grid ? l.accent : l.text,
                onTap: () => setState(() => _grid = !_grid),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _zooms(Look l) {
    final own = ![1.0, 2.0, 5.0].any((z) => (_zoom - z).abs() < .05);
    return _Glass(
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final z in [1.0, 2.0, 5.0])
            if (z >= _min && z <= _max)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(_setZoom(z)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 44,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (_zoom - z).abs() < .05 ? l.text : const Color(0x00FFFFFF),
                  ),
                  child: Text(
                    '${z.round()}x',
                    textScaler: TextScaler.noScaling,
                    style: l.strong(14, (_zoom - z).abs() < .05 ? Hue.ink : l.text),
                  ),
                ),
              ),
          if (own)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('${_zoom.toStringAsFixed(1)}x', style: l.strong(14, l.accent)),
            ),
        ],
      ),
    );
  }
}

/// A dark, see-through plate for controls on the picture.
class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(26)),
    child: Padding(padding: padding, child: child),
  );
}

class _Shutter extends StatefulWidget {
  const _Shutter({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback? onTap;
  @override
  State<_Shutter> createState() => _ShutterState();
}

class _ShutterState extends State<_Shutter> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), on = widget.onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: on && !widget.busy,
      label: 'Take photo',
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: Container(
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: on ? l.accent : l.line, width: 5),
          ),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 110),
            scale: _down || widget.busy ? .78 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: on ? l.text : l.line),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _Last extends ConsumerWidget {
  const _Last();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), p = ref.watch(photosProvider).firstOrNull;
    return Semantics(
      container: true,
      button: true,
      label: 'Open Gallery',
      child: GestureDetector(
        onTap: () => context.push(p == null ? '/app/roll' : '/app/roll/${p.id}'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox.square(
            dimension: 56,
            child: ColoredBox(
              color: l.raised,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: p == null
                    ? Icon(Icons.photo_library_sharp, color: l.mute)
                    : Image.file(
                        ref.watch(filesProvider).of(p),
                        key: ValueKey(p.file),
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                        cacheWidth: 180,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => Icon(Icons.broken_image_sharp, color: l.mute),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Hue.paper.withValues(alpha: .55)
      ..strokeWidth = 1;
    for (final k in const [1 / 3, 2 / 3]) {
      c.drawLine(Offset(s.width * k, 0), Offset(s.width * k, s.height), p);
      c.drawLine(Offset(0, s.height * k), Offset(s.width, s.height * k), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => false;
}
