import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:battery_plus/battery_plus.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'frame_stats.dart';

const ink = Color(0xFF0C0D10);
const paper = Color(0xFFF1EFE8);
const flare = Color(0xFFFF6A3D);
const tide = Color(0xFF3FD9C4);

/// Opens one test at launch: --dart-define=TEST=shader|map|arrival|camera
const autoTest = String.fromEnvironment('TEST');

void log(String m) => debugPrint('P0 $m');

final notifications = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final install = await InstallRecord.touch();
  log('install launches=${install.launches} first=${install.first}');
  runApp(Phase0App(install: install));
}

/// Question 1: does data survive a reinstall over the top?
class InstallRecord {
  InstallRecord(this.first, this.launches);
  final String first;
  final int launches;

  static Future<InstallRecord> touch() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/install.json');
    var first = DateTime.now().toIso8601String();
    var launches = 0;
    if (await file.exists()) {
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      first = j['first'] as String;
      launches = j['launches'] as int;
    }
    launches++;
    await file.writeAsString(
      jsonEncode({'first': first, 'launches': launches}),
      flush: true,
    );
    return InstallRecord(first, launches);
  }
}

class Phase0App extends StatelessWidget {
  const Phase0App({super.key, required this.install});
  final InstallRecord install;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: ink),
    home: switch (autoTest) {
      'shader' => const ShaderTest(),
      'map' => const MapTest(),
      'arrival' => const ArrivalTest(),
      'camera' => const CameraTest(),
      _ => Menu(install: install),
    },
  );
}

class Menu extends StatelessWidget {
  const Menu({super.key, required this.install});
  final InstallRecord install;

  @override
  Widget build(BuildContext context) {
    Widget item(String title, String sub, Widget Function() page) => ListTile(
      title: Text(title, style: const TextStyle(color: paper, fontSize: 20)),
      subtitle: Text(sub, style: const TextStyle(color: Color(0xFF9A9CA5))),
      trailing: const Icon(Icons.chevron_right, color: flare),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => page())),
    );
    const mode = kReleaseMode
        ? 'release'
        : kProfileMode
        ? 'profile'
        : 'debug (speeds not valid)';
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const ListTile(
              title: Text(
                'Phase 0 tests',
                style: TextStyle(
                  color: flare,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ListTile(
              title: const Text('1. Install', style: TextStyle(color: paper)),
              subtitle: Text(
                'Opened ${install.launches} times\n'
                'First opened ${install.first.split('.').first}\nBuild: $mode',
              ),
            ),
            item(
              '2. Halftone speed',
              'Swipe pages, read the frame rate',
              () => const ShaderTest(),
            ),
            item(
              '3. Offline map',
              'San Francisco from a file, network off',
              () => const MapTest(),
            ),
            item(
              '4. Arrival',
              'Walk away and back with the screen locked',
              () => const ArrivalTest(),
            ),
            item(
              '6. Camera filter',
              'Live halftone on the camera',
              () => const CameraTest(),
            ),
          ],
        ),
      ),
    );
  }
}

class StatsBar extends StatelessWidget {
  const StatsBar(this.stats, {super.key});
  final FrameStats stats;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: paper,
    padding: const EdgeInsets.all(10),
    child: ListenableBuilder(
      listenable: stats,
      builder: (_, _) => Text(
        '${stats.fps.toStringAsFixed(0)} fps   '
        'draw ${stats.raster50.toStringAsFixed(1)} / ${stats.raster99.toStringAsFixed(1)} ms   '
        'over budget ${(stats.over120 * 100).toStringAsFixed(1)}%',
        style: const TextStyle(
          color: ink,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

/// Shared page frame: test on top, live frame statistics underneath.
class TestPage extends StatefulWidget {
  const TestPage({super.key, required this.name, required this.child});
  final String name;
  final Widget child;
  @override
  State<TestPage> createState() => _TestPageState();
}

class _TestPageState extends State<TestPage> {
  final stats = FrameStats();
  late final Timer _warm, _report;

  @override
  void initState() {
    super.initState();
    _warm = Timer(const Duration(seconds: 2), stats.reset);
    _report = Timer.periodic(
      const Duration(seconds: 6),
      (_) => log('${widget.name} ${stats.line}'),
    );
  }

  @override
  void dispose() {
    _warm.cancel();
    _report.cancel();
    stats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              if (Navigator.of(context).canPop())
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back, color: paper),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  widget.name,
                  style: const TextStyle(color: paper, fontSize: 18),
                ),
              ),
            ],
          ),
          Expanded(child: widget.child),
          StatsBar(stats),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- Question 2

class ShaderTest extends StatefulWidget {
  const ShaderTest({super.key});
  @override
  State<ShaderTest> createState() => _ShaderTestState();
}

class _ShaderTestState extends State<ShaderTest>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);
    ui.FragmentProgram.fromAsset('shaders/halftone.frag').then((p) {
      if (!mounted) return;
      setState(() => _shader = p.fragmentShader());
      _ticker.start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TestPage(
    name: 'halftone',
    child: Stack(
      children: [
        if (_shader != null)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: HalftonePainter(_shader!, _time)),
            ),
          ),
        PageView.builder(
          itemCount: 6,
          itemBuilder: (_, page) => GridView.count(
            crossAxisCount: 4,
            padding: const EdgeInsets.fromLTRB(20, 120, 20, 20),
            mainAxisSpacing: 22,
            crossAxisSpacing: 22,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < 16; i++)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: [flare, tide, paper, ink][(i + page) % 4],
                    borderRadius: BorderRadius.circular(i.isEven ? 16 : 40),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 8),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class HalftonePainter extends CustomPainter {
  HalftonePainter(this.shader, this.time) : super(repaint: time);
  final ui.FragmentShader shader;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time.value)
      ..setFloat(3, 9);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(HalftonePainter old) => old.shader != shader;
}

// ---------------------------------------------------------------- Question 3

/// Our own dark map style, reading only from a file on the phone.
Map<String, Object> buildMapStyle(String path) {
  Map<String, Object> line(String id, String kind, String color, List<num> w) =>
      {
        'id': id,
        'type': 'line',
        'source': 'pack',
        'source-layer': 'roads',
        'filter': [
          '==',
          ['get', 'kind'],
          kind,
        ],
        'layout': {'line-cap': 'round', 'line-join': 'round'},
        'paint': {
          'line-color': color,
          'line-width': [
            'interpolate', ['exponential', 1.6], ['zoom'],
            11, w[0], 16, w[1], //
          ],
        },
      };
  Map<String, Object> fill(String id, String layer, String color) => {
    'id': id,
    'type': 'fill',
    'source': 'pack',
    'source-layer': layer,
    'paint': {'fill-color': color},
  };
  return {
    'version': 8,
    'glyphs': 'asset://assets/glyphs/{fontstack}/{range}.pbf',
    'sources': {
      'pack': {
        'type': 'vector',
        'url': 'pmtiles://file://$path',
        'attribution': '© OpenStreetMap',
      },
    },
    'layers': [
      {
        'id': 'bg',
        'type': 'background',
        'paint': {'background-color': '#0C0D10'},
      },
      fill('earth', 'earth', '#1B1D23'),
      {
        ...fill('park', 'landuse', '#1C3A36'),
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            ['park', 'nature_reserve', 'forest', 'wood', 'golf_course'],
          ],
        ],
      },
      fill('water', 'water', '#0A2A2C'),
      {...fill('buildings', 'buildings', '#2A2D35'), 'minzoom': 14},
      line('minor', 'minor_road', '#4A4D57', [0.3, 5]),
      line('major', 'major_road', '#F1EFE8', [0.8, 9]),
      line('highway', 'highway', '#FF6A3D', [1.6, 13]),
      {
        'id': 'places',
        'type': 'symbol',
        'source': 'pack',
        'source-layer': 'places',
        'layout': {
          'text-field': ['get', 'name'],
          'text-font': ['Noto Sans Regular'],
          'text-size': 14,
        },
        'paint': {
          'text-color': '#F1EFE8',
          'text-halo-color': '#0C0D10',
          'text-halo-width': 2,
        },
      },
    ],
  };
}

class MapTest extends StatefulWidget {
  const MapTest({super.key});
  @override
  State<MapTest> createState() => _MapTestState();
}

class _MapTestState extends State<MapTest> {
  String? _style;

  @override
  void initState() {
    super.initState();
    MapLibreNetwork.offline = true;
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/sf.pmtiles');
    if (!await file.exists()) {
      final data = await rootBundle.load('assets/sf.pmtiles');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }
    if (mounted) setState(() => _style = jsonEncode(buildMapStyle(file.path)));
  }

  @override
  void dispose() {
    MapLibreNetwork.offline = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TestPage(
    name: 'offline map',
    child: _style == null
        ? const Center(child: CircularProgressIndicator())
        : MapLibreMap(
            options: MapOptions(
              style: MapStyle.json(_style!),
              initCamera: const CameraUpdate.position(
                center: Geographic(lon: -122.42, lat: 37.775),
                zoom: 12.5,
              ),
            ),
            onStyleLoaded: (_) => log('map style loaded'),
            onIdle: (_) => log('map idle: everything drawn'),
            onError: (e) => log('map error $e'),
          ),
  );
}

// ---------------------------------------------------------------- Question 4

class ArrivalTest extends StatefulWidget {
  const ArrivalTest({super.key});
  @override
  State<ArrivalTest> createState() => _ArrivalTestState();
}

class _ArrivalTestState extends State<ArrivalTest> {
  static const leaveAt = 100.0, arriveAt = 50.0;
  StreamSubscription<Position>? _sub;
  Position? _home;
  bool _away = false;
  int _fixes = 0;
  double _distance = 0;
  final _lines = <String>[];
  File? _file;

  Future<void> _note(String m) async {
    final battery = await Battery().batteryLevel.catchError((_) => -1);
    final line =
        '${DateTime.now().toIso8601String().substring(11, 19)}  '
        '$m  battery $battery%';
    log('arrival $line');
    await _file?.writeAsString('$line\n', mode: FileMode.append, flush: true);
    if (mounted) setState(() => _lines.insert(0, line));
  }

  Future<void> _start() async {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      return _note('No location permission');
    }
    await notifications.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(),
      ),
    );
    // Kept out of the log: only distances are recorded, never coordinates.
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/arrival.log');
    _home = null;
    _away = false;
    _fixes = 0;
    _sub = Geolocator.getPositionStream(
      locationSettings: AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 10,
        activityType: ActivityType.fitness,
        showBackgroundLocationIndicator: true,
      ),
    ).listen(_onFix, onError: (Object e) => _note('Location error: $e'));
    await _note('Started');
  }

  void _onFix(Position pos) {
    _fixes++;
    if (_home == null) {
      if (pos.accuracy > 30) return;
      _home = pos;
      unawaited(_note('Start point set, accuracy ${pos.accuracy.round()} m'));
      return;
    }
    _distance = Geolocator.distanceBetween(
      _home!.latitude,
      _home!.longitude,
      pos.latitude,
      pos.longitude,
    );
    final state = WidgetsBinding.instance.lifecycleState?.name;
    if (!_away && _distance > leaveAt) {
      _away = true;
      unawaited(_note('LEFT at ${_distance.round()} m, app $state'));
    } else if (_away && _distance < arriveAt) {
      _away = false;
      unawaited(_note('ARRIVED at ${_distance.round()} m, app $state'));
      unawaited(
        notifications.show(
          id: 1,
          title: 'Arrived',
          body: 'Back within ${_distance.round()} m of the start point',
        ),
      );
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _stop() async {
    await _sub?.cancel();
    _sub = null;
    await _note('Stopped after $_fixes fixes');
  }

  @override
  void initState() {
    super.initState();
    if (autoTest == 'arrival') unawaited(_start());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TestPage(
    name: 'arrival',
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Press start outdoors, lock the phone, walk more than '
          '100 m away, then come back. You should get an alert.',
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _sub == null ? _start : _stop,
          child: Text(_sub == null ? 'Start' : 'Stop'),
        ),
        const SizedBox(height: 12),
        Text('Distance ${_distance.round()} m, $_fixes fixes'),
        const Divider(),
        for (final l in _lines) Text(l),
      ],
    ),
  );
}

// ---------------------------------------------------------------- Question 6

class CameraTest extends StatefulWidget {
  const CameraTest({super.key});
  @override
  State<CameraTest> createState() => _CameraTestState();
}

class _CameraTestState extends State<CameraTest> {
  CameraController? _camera;
  ui.FragmentShader? _shader;
  bool _filter = true;
  String _status = 'Starting';

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    final program = await ui.FragmentProgram.fromAsset('shaders/lens.frag');
    // Floats 0 and 1 are the size, set by the engine. Float 2 is the dot size.
    _shader = program.fragmentShader()..setFloat(2, 14);
    try {
      final all = await availableCameras();
      if (all.isEmpty) {
        _status = 'No camera here: filtering a moving test pattern';
      } else {
        final c = CameraController(
          all.first,
          ResolutionPreset.high,
          enableAudio: false,
          fps: 60,
        );
        await c.initialize();
        _camera = c;
        _status = 'Camera ${c.value.previewSize}';
      }
    } on Object catch (e) {
      _status = 'Camera failed: $e';
    }
    log('camera $_status');
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _camera?.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = _camera != null
        ? Center(child: CameraPreview(_camera!))
        : const TestPattern();
    return TestPage(
      name: 'camera filter',
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('Halftone filter'),
            subtitle: Text(_status),
            value: _filter,
            onChanged: (v) => setState(() => _filter = v),
          ),
          Expanded(
            child: _shader == null
                ? const SizedBox()
                : ClipRect(
                    child: ImageFiltered(
                      enabled: _filter,
                      imageFilter: ui.ImageFilter.shader(_shader!),
                      child: source,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class TestPattern extends StatefulWidget {
  const TestPattern({super.key});
  @override
  State<TestPattern> createState() => _TestPatternState();
}

class _TestPatternState extends State<TestPattern>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: SweepGradient(
          colors: const [Colors.black, Colors.white, Colors.black],
          transform: GradientRotation(_c.value * 6.283),
        ),
      ),
      child: const SizedBox.expand(),
    ),
  );
}
