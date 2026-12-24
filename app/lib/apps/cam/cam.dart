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

import '../../core/services/files.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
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
  int _cam = 0, _count = 0, _scene = 0;
  double _zoom = 1, _min = 1, _max = 1, _pinch = 1;
  FlashMode _flash = FlashMode.off;
  bool _grid = false, _busy = false, _blink = false;

  /// The system's permission question also pauses and resumes the app, so
  /// opening must not start a second time while one attempt is running.
  bool _opening = false;
  int _timer = 0;
  Offset? _focus;
  final _sceneKey = GlobalKey();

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
    if (_way == _Way.scene) return setState(() => _scene = (_scene + 1) % 6);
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

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Hue.ink,
    child: Column(
      children: [
        SizedBox(
          height: 50,
          child: Row(
            children: [
              const SizedBox(width: 4),
              IconTap(
                switch (_flash) {
                  FlashMode.off => Icons.flash_off_sharp,
                  FlashMode.auto => Icons.flash_auto_sharp,
                  FlashMode.always => Icons.flash_on_sharp,
                  FlashMode.torch => Icons.flashlight_on_sharp,
                },
                'Flash: ${_flash.name}',
                color: _flash == FlashMode.off ? Hue.paper : Hue.brass,
                onTap: _way == _Way.live
                    ? () => _setFlash(FlashMode.values[(_flash.index + 1) % FlashMode.values.length])
                    : null,
              ),
              IconTap(
                _timer == 0 ? Icons.timer_off_sharp : Icons.timer_sharp,
                _timer == 0 ? 'Timer off' : 'Timer $_timer seconds',
                color: _timer == 0 ? Hue.paper : Hue.brass,
                onTap: () => setState(
                  () => _timer = switch (_timer) {
                    0 => 3,
                    3 => 10,
                    _ => 0,
                  },
                ),
              ),
              if (_timer > 0) Text('$_timer s', style: Type.state(13, Hue.brass)),
              const Spacer(),
              if (_way == _Way.scene) const Tag('TEST SCENE', color: Hue.dusk),
              IconTap(
                Icons.grid_3x3_sharp,
                'Grid',
                color: _grid ? Hue.brass : Hue.paper,
                onTap: () => setState(() => _grid = !_grid),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(aspectRatio: 3 / 4, child: _finder()),
          ),
        ),
        LensStrip(
          value: _lens,
          onPick: (l) {
            ref.tick();
            setState(() => _lens = l);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
          child: Row(
            children: [
              const _Last(),
              Expanded(
                child: Center(
                  child: _Shutter(
                    busy: _busy,
                    onTap: _way == _Way.live || _way == _Way.scene ? _shoot : null,
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                height: 58,
                child: IconTap(
                  _way == _Way.scene ? Icons.style_sharp : Icons.cameraswitch_sharp,
                  _way == _Way.scene ? 'Next test scene' : 'Switch camera',
                  size: 28,
                  onTap: _busy ? null : _flip,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _finder() {
    if (_way == _Way.denied) {
      return Empty(
        'The camera is not allowed',
        'Cam needs it to take photos. They stay on this phone.',
        action: 'Open settings',
        onAction: Geolocator.openAppSettings,
      );
    }
    if (_way == _Way.loading) return const ColoredBox(color: Hue.ink2);
    final inks = Inks.all[ref.watch(prefsProvider).inks.clamp(0, Inks.all.length - 1)];
    return LayoutBuilder(
      builder: (context, box) {
        final c = _c;
        Widget view = _way == _Way.scene || c == null
            ? RepaintBoundary(key: _sceneKey, child: TestScene(_scene))
            : ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: c.value.previewSize!.height,
                    height: c.value.previewSize!.width,
                    child: CameraPreview(c),
                  ),
                ),
              );
        final shader = _lens.shader(inks, box.maxWidth * MediaQuery.devicePixelRatioOf(context));
        if (shader != null) view = ImageFiltered(imageFilter: ui.ImageFilter.shader(shader), child: view);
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
                  left: f.dx - 32,
                  top: f.dy - 32,
                  child: IgnorePointer(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(border: Border.all(color: Hue.brass, width: 2)),
                    ),
                  ),
                ),
              if (_blink) const ColoredBox(color: Hue.ink),
              if (_count > 0)
                Center(
                  child: Text(
                    '$_count',
                    style: Type.display(120).copyWith(shadows: const [Shadow(blurRadius: 12)]),
                  ),
                ),
              if (_way == _Way.live && _max > _min)
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final z in [1.0, 2.0, 5.0])
                        if (z >= _min && z <= _max)
                          GestureDetector(
                            onTap: () => unawaited(_setZoom(z)),
                            child: Container(
                              width: 46,
                              height: 38,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              alignment: Alignment.center,
                              color: (_zoom - z).abs() < .05 ? Hue.paper : Hue.ink.withValues(alpha: .7),
                              child: Text(
                                '${z.round()}x',
                                style: Type.state(13, (_zoom - z).abs() < .05 ? Hue.ink : Hue.paper),
                              ),
                            ),
                          ),
                      if (![1.0, 2.0, 5.0].any((z) => (_zoom - z).abs() < .05))
                        Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          alignment: Alignment.center,
                          color: Hue.brass,
                          child: Text('${_zoom.toStringAsFixed(1)}x', style: Type.state(13, Hue.ink)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null && !busy,
    label: 'Take photo',
    child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 82,
        height: 82,
        child: CustomPaint(painter: _ShutterPainter(busy, onTap != null)),
      ),
    ),
  );
}

class _ShutterPainter extends CustomPainter {
  _ShutterPainter(this.busy, this.on);
  final bool busy, on;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    for (var i = 0; i < 28; i++) {
      final a = i * math.pi / 14;
      c.drawCircle(
        m + Offset(math.cos(a), math.sin(a)) * 38,
        2.4,
        Paint()..color = on ? Hue.paper : Hue.line,
      );
    }
    c.drawCircle(m + const Offset(3, 3), busy ? 22 : 29, Paint()..color = Hue.flare);
    c.drawCircle(m, busy ? 22 : 29, Paint()..color = on ? Hue.paper : Hue.line);
  }

  @override
  bool shouldRepaint(_ShutterPainter o) => o.busy != busy || o.on != on;
}

class _Last extends ConsumerWidget {
  const _Last();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(photosProvider).firstOrNull;
    return Semantics(
      container: true,
      button: true,
      label: 'Open Roll',
      child: GestureDetector(
        onTap: () => context.push(p == null ? '/app/roll' : '/app/roll/${p.id}'),
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: Hue.ink3,
            border: Border.all(color: Hue.paper, width: 2),
          ),
          child: p == null
              ? const Icon(Icons.photo_library_sharp, color: Hue.mute)
              : Image.file(
                  ref.watch(filesProvider).of(p),
                  fit: BoxFit.cover,
                  cacheWidth: 180,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image_sharp, color: Hue.mute),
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

/// Something to photograph where there is no camera, such as a simulator.
class TestScene extends StatelessWidget {
  const TestScene(this.n, {super.key});
  final int n;
  @override
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _ScenePainter(n)));
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.n);
  final int n;
  @override
  void paint(Canvas c, Size s) {
    final r = math.Random(n * 91 + 4);
    const skies = [
      [Color(0xFFFFC27A), Color(0xFFE8638C), Color(0xFF3C2A66)],
      [Color(0xFFBFE6F2), Color(0xFF6FB3D9), Color(0xFF2B5C8A)],
      [Color(0xFF2B3A67), Color(0xFF14213D), Color(0xFF05070F)],
    ];
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: skies[n % 3],
        ).createShader(Offset.zero & s),
    );
    c.drawCircle(
      Offset(s.width * (.25 + r.nextDouble() * .5), s.height * .3),
      s.width * .11,
      Paint()..color = const Color(0xFFFFF3D0),
    );
    for (var row = 0; row < 3; row++) {
      final base = Color.lerp(const Color(0xFF6B5B7B), const Color(0xFF17151F), row / 2)!;
      var x = -10.0;
      while (x < s.width) {
        final w = s.width * (.09 + r.nextDouble() * .11),
            h = s.height * (.5 - row * .1) * (.5 + r.nextDouble() * .5);
        final top = s.height * (.86 + row * .06) - h;
        c.drawRect(Rect.fromLTWH(x, top, w, s.height), Paint()..color = base);
        for (var wy = top + 8; wy < s.height; wy += 13) {
          for (var wx = x + 5; wx < x + w - 6; wx += 10) {
            if (r.nextDouble() < .3) {
              c.drawRect(
                Rect.fromLTWH(wx, wy, 4, 6),
                Paint()..color = const Color(0xFFFFD98A).withValues(alpha: .4 + row * .3),
              );
            }
          }
        }
        x += w + 2;
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) => o.n != n;
}
