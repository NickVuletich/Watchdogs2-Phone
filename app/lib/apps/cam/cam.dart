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
import '../../core/services/camera.dart';
import '../../core/services/actions.dart';
import '../../core/services/files.dart';
import '../../core/services/motion.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/develop.dart';
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

enum _Way { loading, live, scene, denied }

/// The shape of the photo. The camera always takes the whole picture, and the
/// rest can be brought back in Gallery.
enum _Shape {
  classic('Photo', 3 / 4),
  square('Square', 1),
  tall('Tall', 9 / 16);

  const _Shape(this.label, this.aspect);
  final String label;
  final double aspect;
}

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
  var _shape = _Shape.classic;

  /// Brighter or darker than the camera thinks, in stops.
  double _bright = 0, _brightMin = 0, _brightMax = 0;

  /// The name of a filter that was just swiped to, and the last photo on its
  /// way into the corner.
  bool _named = false;
  Timer? _nameTimer;
  Offset? _dragged;
  (int, Uint8List)? _flying;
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
    _nameTimer?.cancel();
    _focusTimer?.cancel();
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
    await _open(math.max(0, _find(CameraLensDirection.back)));
  }

  /// The camera facing [way]. Phones have several on the back, and the plain
  /// one is not always the first.
  int _find(CameraLensDirection way, {CameraLensType type = CameraLensType.wide}) {
    final i = _cams.indexWhere((c) => c.lensDirection == way && c.lensType == type);
    return i >= 0 || type != CameraLensType.wide ? i : _cams.indexWhere((c) => c.lensDirection == way);
  }

  /// How much the open lens shows, compared with the plain one.
  double get _lensZoom => _cams.isNotEmpty && _cams[_cam].lensType == CameraLensType.ultraWide ? .5 : 1;

  /// Zooms to [z] as a person counts it, with the lens that is made for it.
  Future<void> _zoomTo(double z) async {
    ref.tick();
    final back = _cams[_cam].lensDirection == CameraLensDirection.back;
    final want = z < 1
        ? _find(CameraLensDirection.back, type: CameraLensType.ultraWide)
        : _find(_cams[_cam].lensDirection);
    if (back && want >= 0 && want != _cam) await _open(want);
    if (mounted) await _setZoom(z / _lensZoom);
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
      final (dark, bright) = (await c.getMinExposureOffset(), await c.getMaxExposureOffset());
      if (!mounted) return await c.dispose();
      setState(() {
        _c = c;
        _cam = i;
        _min = a;
        _max = math.min(b, 10);
        _zoom = 1.0.clamp(a, b);
        _bright = 0;
        _brightMin = math.max(dark, -2);
        _brightMax = math.min(bright, 2);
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
    final i = _find(want);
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
    _dimLater(p);
  }

  /// The focus mark stays while the light is being set, then goes.
  Timer? _focusTimer;
  void _dimLater(Offset? p) {
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _focus = null);
    });
  }

  Future<void> _setBright(double v) async {
    final b = v.clamp(_brightMin, _brightMax);
    if ((b * 4).truncate() != (_bright * 4).truncate()) ref.tick();
    setState(() => _bright = b);
    _dimLater(_focus);
    try {
      await _c?.setExposureOffset(b);
    } on CameraException {
      // The camera keeps the light it had.
    }
  }

  void _step(int by) {
    final i = (_lens.index + by) % Lens.values.length;
    ref.tick();
    _nameTimer?.cancel();
    setState(() {
      _lens = Lens.values[i];
      _named = true;
    });
    _nameTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _named = false);
    });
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
      final still = !mounted || MediaQuery.disableAnimationsOf(context);
      if (mounted) {
        setState(() {
          _blink = false;
          if (!still) _flying = ((_flying?.$1 ?? 0) + 1, bytes);
        });
      }
      await ref
          .read(photoServiceProvider)
          .add(
            bytes,
            _lens,
            scene: _way == _Way.scene,
            edit: Edit(crop: await _cropFor(bytes)),
          );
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

  /// The middle of the picture in the chosen shape. A photo taken with the
  /// phone on its side keeps the shape on its side too.
  Future<Rect> _cropFor(Uint8List bytes) async {
    if (_shape == _Shape.classic) return const Rect.fromLTWH(0, 0, 1, 1);
    final d = await ui.ImageDescriptor.encoded(await ui.ImmutableBuffer.fromUint8List(bytes));
    final own = d.width / d.height;
    d.dispose();
    final want = own > 1 ? 1 / _shape.aspect : _shape.aspect;
    final w = math.min(1.0, want / own), h = math.min(1.0, own / want);
    return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
  }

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
    final still = MediaQuery.disableAnimationsOf(context);
    return ColoredBox(
      color: l.ground,
      child: LayoutBuilder(
        builder: (context, box) {
          // Short phones have no room for a row of their own.
          final roomy = box.maxHeight > 640;
          return Stack(
            children: [
              _page(l, on, still, roomy),
              if (_flying case (final n, final bytes))
                Positioned.fill(
                  child: IgnorePointer(child: _Flight(bytes, _lens, _inks, _shape.aspect, key: ValueKey(n))),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _page(Look l, bool on, bool still, bool roomy) => Column(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _shape.aspect),
              duration: Duration(milliseconds: still ? 0 : 260),
              curve: Curves.easeOutCubic,
              builder: (_, a, child) => AspectRatio(aspectRatio: a, child: child),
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
      if (roomy)
        _Shapes(
          _shape,
          on
              ? (s) {
                  ref.tick();
                  setState(() => _shape = s);
                }
              : null,
        ),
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
  );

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
          onScaleStart: (_) {
            _pinch = _zoom;
            _dragged = Offset.zero;
          },
          onScaleUpdate: (d) {
            if (d.pointerCount > 1) {
              _dragged = null;
              if (_way == _Way.live) unawaited(_setZoom(_pinch * d.scale));
              return;
            }
            if (_dragged case final far?) {
              _dragged = far + d.focalPointDelta;
              // Up and down after a tap sets the light.
              if (_focus != null && _brightMax > _brightMin && far.dx.abs() < 24) {
                unawaited(_setBright(_bright - d.focalPointDelta.dy / 90));
              }
            }
          },
          onScaleEnd: (_) {
            final d = _dragged ?? Offset.zero;
            if (d.dx.abs() > 46 && d.dx.abs() > d.dy.abs() * 1.6) _step(d.dx < 0 ? 1 : -1);
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(child: view),
              if (_grid) const IgnorePointer(child: CustomPaint(painter: _GridPainter())),
              if (_grid) const IgnorePointer(child: _Level()),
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
              if (_focus case final f? when _brightMax > _brightMin)
                Positioned(
                  left: f.dx > box.maxWidth - 110 ? f.dx - 76 : f.dx + 46,
                  top: f.dy - 60,
                  child: IgnorePointer(child: _Sun(_bright, _brightMin, _brightMax, l.accent)),
                ),
              Positioned(left: 0, right: 0, top: 0, child: _tools(l)),
              IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _named ? 1 : 0,
                    duration: Duration(milliseconds: _named ? 80 : 320),
                    child: Text(
                      _lens.label,
                      style: l.title(44).copyWith(shadows: const [Shadow(blurRadius: 20)]),
                    ),
                  ),
                ),
              ),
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
    final now = _zoom * _lensZoom;
    final wide =
        _cams[_cam].lensDirection == CameraLensDirection.back &&
        _find(CameraLensDirection.back, type: CameraLensType.ultraWide) >= 0;
    final steps = [
      if (wide) .5,
      1.0,
      2.0,
      5.0,
    ].where((z) => z < 1 || _lensZoom < 1 || (z >= _min && z <= _max));
    final own = !steps.any((z) => (now - z).abs() < .05);
    return _Glass(
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final z in steps)
            Press(
              '${z < 1 ? '0.5' : z.round()} times',
              selected: (now - z).abs() < .05,
              onTap: _busy ? null : () => unawaited(_zoomTo(z)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 44,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (now - z).abs() < .05 ? l.text : const Color(0x00FFFFFF),
                ),
                child: Text(
                  z < 1 ? '.5x' : '${z.round()}x',
                  textScaler: TextScaler.noScaling,
                  style: l.strong(14, (now - z).abs() < .05 ? Hue.ink : l.text),
                ),
              ),
            ),
          if (own)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('${now.toStringAsFixed(1)}x', style: l.strong(14, l.accent)),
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

/// The words under the filters that choose the shape of the photo.
class _Shapes extends StatelessWidget {
  const _Shapes(this.value, this.onPick);
  final _Shape value;
  final ValueChanged<_Shape>? onPick;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final s in _Shape.values)
          Semantics(
            container: true,
            button: true,
            selected: s == value,
            label: '${s.label} shape',
            excludeSemantics: true,
            onTap: onPick == null ? null : () => onPick!(s),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onPick == null ? null : () => onPick!(s),
              child: Container(
                height: 46,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 140),
                  style: l.strong(15, s == value ? l.accent : l.mute),
                  child: Text(
                    s.label,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The photo that was just taken, on its way into the corner.
class _Flight extends StatelessWidget {
  const _Flight(this.bytes, this.lens, this.inks, this.aspect, {super.key});
  final Uint8List bytes;
  final Lens lens;
  final Inks inks;
  final double aspect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final from = Rect.fromCenter(
        center: Offset(box.maxWidth / 2, box.maxHeight * .36),
        width: box.maxWidth - 12,
        height: (box.maxWidth - 12) / aspect,
      );
      final to = Rect.fromLTWH(26, box.maxHeight - 16 - 68, 56, 56);
      final picture = Filtered(
        lens,
        inks,
        child: Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 600, gaplessPlayback: true),
      );
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 520),
        builder: (_, v, child) {
          if (v == 1) return const SizedBox();
          final k = Curves.easeInOutCubic.transform(v), r = Rect.lerp(from, to, k)!;
          return Stack(
            children: [
              Positioned.fromRect(
                rect: r,
                child: Opacity(
                  opacity: v < .8 ? 1 : (1 - v) * 5,
                  child: ClipRRect(borderRadius: BorderRadius.circular(14), child: child),
                ),
              ),
            ],
          );
        },
        child: picture,
      );
    },
  );
}

/// The light, as a sun on a short rail.
class _Sun extends StatelessWidget {
  const _Sun(this.v, this.min, this.max, this.color);
  final double v, min, max;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 30,
    height: 120,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Center(child: Container(width: 2, height: 120, color: color.withValues(alpha: .7))),
        Positioned(
          top: (1 - (v - min) / (max - min)) * 90,
          child: DecoratedBox(
            decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(Icons.wb_sunny_sharp, size: 24, color: color),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A line that lies still while the phone leans, and lights up when level.
class _Level extends ConsumerWidget {
  const _Level();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(gravityProvider).value, lean = g == null ? null : leanOf(g);
    if (lean == null || lean.abs() > .5) return const SizedBox();
    final straight = lean.abs() < .012;
    return Center(
      child: Transform.rotate(
        angle: straight ? 0 : lean,
        child: Container(
          width: 130,
          height: straight ? 3 : 2,
          color: straight ? Look.of(context).accent : Hue.paper,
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
