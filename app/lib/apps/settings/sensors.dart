import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/services/device.dart';
import '../../core/services/game.dart';
import '../../core/services/net.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'group.dart';

const _amber = Color(0xFF9A6700), _go = Color(0xFF17885A), _stop = Color(0xFFC4202F);

typedef Vec = ({double x, double y, double z});

const _rate = Duration(milliseconds: 50);

/// Only phones have these sensors. On a computer the plugin would throw.
Stream<T> _real<T>(Stream<T> Function() open) =>
    Platform.isIOS || Platform.isAndroid ? open() : Stream.error(UnsupportedError('no sensor'));

/// Readings as the hardware gives them. Replaced in tests.
final accelProvider = StreamProvider.autoDispose<Vec>(
  (_) => _real(() => accelerometerEventStream(samplingPeriod: _rate)).map((e) => (x: e.x, y: e.y, z: e.z)),
);
final spinProvider = StreamProvider.autoDispose<Vec>(
  (_) => _real(() => gyroscopeEventStream(samplingPeriod: _rate)).map((e) => (x: e.x, y: e.y, z: e.z)),
);
final magnetProvider = StreamProvider.autoDispose<Vec>(
  (_) => _real(() => magnetometerEventStream(samplingPeriod: _rate)).map((e) => (x: e.x, y: e.y, z: e.z)),
);
final pressureProvider = StreamProvider.autoDispose<double>(
  (_) => _real(() => barometerEventStream()).map((e) => e.pressure),
);

/// Degrees from magnetic north to the top edge of the phone, however it is
/// held. [a] points away from the ground, [m] along the magnetic field.
double heading(Vec a, Vec m) {
  // East is at right angles to both; north is then at right angles to east.
  final ex = m.y * a.z - m.z * a.y, ey = m.z * a.x - m.x * a.z, ez = m.x * a.y - m.y * a.x;
  final ny = a.z * ex - a.x * ez;
  final el = math.sqrt(ex * ex + ey * ey + ez * ez), al = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
  if (el < 1e-6 || al < 1e-6) return 0;
  final deg = math.atan2(ey / el, ny / (el * al)) * 180 / math.pi;
  return (deg + 360) % 360;
}

String compassPoint(double deg) => const [
  'North',
  'Northeast',
  'East',
  'Southeast',
  'South',
  'Southwest',
  'West',
  'Northwest',
][(deg / 45).round() % 8];

/// Height above sea level for a pressure in hPa, in the standard atmosphere.
double altitudeOf(double hPa, [double sea = 1013.25]) =>
    44330 * (1 - math.pow(hPa / sea, 1 / 5.255).toDouble());

class SensorsPage extends ConsumerStatefulWidget {
  const SensorsPage({super.key});
  @override
  ConsumerState<SensorsPage> createState() => _SensorsPageState();
}

class _SensorsPageState extends ConsumerState<SensorsPage> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Sensors',
    compact: true,
    tabs: const ['Compass', 'Level', 'Motion', 'Phone', 'Network'],
    tab: _tab,
    onTab: (i) => setState(() => _tab = i),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        switch (_tab) {
          0 => const _Compass(),
          1 => const _Level(),
          2 => const _Motion(),
          3 => const _Phone(),
          _ => const _Network(),
        },
      ],
    ),
  );
}

/// Shows [child] once a sensor answers, or says that there is none.
class _Sensor<T> extends StatelessWidget {
  const _Sensor(this.v, this.name, this.child);
  final AsyncValue<T> v;
  final String name;
  final Widget Function(T v) child;
  @override
  Widget build(BuildContext context) {
    // A failed sensor is tried again in the background, so look at the error
    // and not only at the state.
    if (v.hasValue && !v.hasError) return child(v.requireValue);
    return _none(
      context,
      v.hasError ? 'This device has no $name.' : 'Waiting for the $name. Simulators and computers have none.',
    );
  }

  Widget _none(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    child: Text(t, textAlign: TextAlign.center, style: Look.of(context).small(16)),
  );
}

class _Compass extends ConsumerStatefulWidget {
  const _Compass();
  @override
  ConsumerState<_Compass> createState() => _CompassState();
}

class _CompassState extends ConsumerState<_Compass> {
  double _sin = 0, _cos = 1;

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(magnetProvider), a = ref.watch(accelProvider).value;
    final fix = ref.watch(positionProvider).fix, real = ref.watch(prefsProvider).realPosition;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sensor(m, 'compass', (v) {
          final h = heading(a ?? (x: 0, y: 0, z: 9.8), v) * math.pi / 180;
          // Averages the direction, not the number, so 359 and 1 meet at 0.
          _sin += (math.sin(h) - _sin) * .15;
          _cos += (math.cos(h) - _cos) * .15;
          final deg = (math.atan2(_sin, _cos) * 180 / math.pi + 360) % 360;
          final field = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
          return Column(
            children: [
              _Dial(CustomPaint(painter: _RosePainter(deg))),
              const SizedBox(height: 10),
              Text('${deg.round() % 360}°', style: Look.of(context).title(56)),
              Text(compassPoint(deg), style: Look.of(context).strong(19, _go)),
              const SizedBox(height: 14),
              Fact('Magnetic field', '${field.round()} µT'),
              if (field > 100 || field < 15)
                Text(
                  'Something magnetic is close. Move away, or draw a figure eight with the phone.',
                  style: Look.of(context).strong(14.5, _amber),
                ),
              const Fact('North', 'magnetic, not true'),
            ],
          );
        }),
        const Heading('Position'),
        if (real && fix != null) ...[
          Fact('Latitude', fix.lat.toStringAsFixed(5)),
          Fact('Longitude', fix.lon.toStringAsFixed(5)),
          Fact('Within', '${fix.accuracy.round()} m'),
        ] else ...[
          Text(
            real ? 'Looking for your position.' : 'Your real position is off.',
            style: Look.of(context).small(15),
          ),
          if (!real) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: InkButton(
                'Privacy settings',
                quiet: true,
                onTap: () => context.push('/app/settings/privacy'),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// The round black face of an instrument.
class _Dial extends StatelessWidget {
  const _Dial(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.all(7),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFF9AA8B2)],
        ),
        boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipOval(
          child: ColoredBox(color: Hue.ink, child: child),
        ),
      ),
    ),
  );
}

class _RosePainter extends CustomPainter {
  _RosePainter(this.deg);
  final double deg;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 14;
    c
      ..save()
      ..translate(m.dx, m.dy)
      ..rotate(-deg * math.pi / 180);
    for (var i = 0; i < 72; i++) {
      final a = i * math.pi / 36, big = i % 9 == 0;
      final way = Offset(math.sin(a), -math.cos(a));
      c.drawLine(
        way * r,
        way * (r - (big ? 16 : 9)),
        Paint()
          ..color = i == 0 ? Hue.flare : (big ? Hue.paper : Hue.line)
          ..strokeWidth = big ? 3.5 : 2,
      );
    }
    for (final (i, l) in const ['N', 'E', 'S', 'W'].indexed) {
      final a = i * math.pi / 2, at = Offset(math.sin(a), -math.cos(a)) * (r - 34);
      final t = TextPainter(
        text: TextSpan(text: l, style: Type.display(26, i == 0 ? Hue.flare : Hue.paper)),
        textDirection: TextDirection.ltr,
      )..layout();
      c
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(deg * math.pi / 180);
      t.paint(c, Offset(-t.width / 2, -t.height / 2));
      c.restore();
      t.dispose();
    }
    Path half(double y) => Path()
      ..moveTo(-15, 0)
      ..lineTo(0, y)
      ..lineTo(15, 0)
      ..close();
    c
      ..drawPath(half(-r + 66), Paint()..color = Hue.flare)
      ..drawPath(half(r - 66), Paint()..color = Hue.paper)
      ..restore()
      ..drawCircle(m, 5, Paint()..color = Hue.ink)
      ..drawRect(Rect.fromLTWH(m.dx - 2, 0, 4, 13), Paint()..color = Hue.paper);
  }

  @override
  bool shouldRepaint(_RosePainter o) => (o.deg - deg).abs() > .1;
}

class _Level extends ConsumerWidget {
  const _Level();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _Sensor(ref.watch(accelProvider), 'motion sensor', (a) {
        final g = math.max(.1, math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z));
        final flat = a.z.abs() > g * .7;
        final roll = flat
            ? math.asin((a.x / g).clamp(-1.0, 1.0)) * 180 / math.pi
            : math.atan2(a.x, a.y.abs()) * 180 / math.pi;
        final pitch = flat ? math.asin((a.y / g).clamp(-1.0, 1.0)) * 180 / math.pi : 0.0;
        final off = math.sqrt(roll * roll + pitch * pitch), even = off < .6;
        return Column(
          children: [
            _Dial(
              CustomPaint(
                painter: _LevelPainter(roll, pitch, flat: flat, even: even),
              ),
            ),
            const SizedBox(height: 12),
            Text('${off.toStringAsFixed(1)}°', style: Look.of(context).title(60, even ? _go : null)),
            Text(even ? 'Level' : 'Off level', style: Look.of(context).strong(19, even ? _go : null)),
            const SizedBox(height: 8),
            Text(
              flat ? 'Lying down: checks the surface.' : 'Upright: checks an edge.',
              style: Look.of(context).small(14.5),
            ),
          ],
        );
      });
}

class _LevelPainter extends CustomPainter {
  _LevelPainter(this.roll, this.pitch, {required this.flat, required this.even});
  final double roll, pitch;
  final bool flat, even;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 10, ink = Paint()..color = even ? Hue.leaf : Hue.flare;
    if (flat) {
      for (final k in const [1.0, .66, .3]) {
        c.drawCircle(
          m,
          r * k,
          Paint()
            ..color = Hue.line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      // The bubble floats to the high side.
      var d = Offset(roll, -pitch) / 20;
      if (d.distance > 1) d = d / d.distance;
      c.drawCircle(m + d * (r - 38), 36, ink);
    } else {
      c
        ..save()
        ..translate(m.dx, m.dy)
        ..rotate(roll * math.pi / 180)
        ..clipRect(Rect.fromLTWH(-s.width, 0, s.width * 2, s.width));
      c.drawRect(Rect.fromLTWH(-s.width, 0, s.width * 2, s.width), ink);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_LevelPainter o) => o.roll != roll || o.pitch != pitch || o.flat != flat;
}

class _Motion extends ConsumerStatefulWidget {
  const _Motion();
  @override
  ConsumerState<_Motion> createState() => _MotionState();
}

class _MotionState extends ConsumerState<_Motion> {
  final _a = <Vec>[], _g = <Vec>[];
  double _peak = 0;

  @override
  Widget build(BuildContext context) {
    void keep(List<Vec> l, Vec v) {
      l.add(v);
      if (l.length > 120) l.removeAt(0);
    }

    ref.listen(accelProvider, (_, v) {
      if (v.value case final e?) {
        keep(_a, e);
        _peak = math.max(_peak, math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z) / 9.81);
      }
    });
    ref.listen(spinProvider, (_, v) {
      if (v.value case final e?) keep(_g, e);
    });
    final p = ref.watch(pressureProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Acceleration', top: 0),
        _Sensor(
          ref.watch(accelProvider),
          'motion sensor',
          (_) => Column(
            children: [
              SizedBox(
                height: 150,
                width: double.infinity,
                child: CustomPaint(painter: _TracePainter([..._a], 20)),
              ),
              Fact('Peak', '${_peak.toStringAsFixed(2)} g'),
            ],
          ),
        ),
        const Heading('Rotation'),
        _Sensor(
          ref.watch(spinProvider),
          'gyroscope',
          (_) => SizedBox(
            height: 150,
            width: double.infinity,
            child: CustomPaint(painter: _TracePainter([..._g], 8)),
          ),
        ),
        const Heading('Air pressure'),
        _Sensor(
          p,
          'barometer',
          (v) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${v.toStringAsFixed(1)} hPa', style: Look.of(context).title(34)),
              Fact('Height, roughly', '${altitudeOf(v).round()} m'),
              Text(
                'Weather moves this by up to 200 m. Differences between floors are accurate.',
                style: Look.of(context).small(13.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.v, this.top);
  final List<Vec> v;
  final double top;
  @override
  void paint(Canvas c, Size s) {
    c
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)))
      ..drawRect(Offset.zero & s, Paint()..color = Hue.ink)
      ..drawLine(Offset(0, s.height / 2), Offset(s.width, s.height / 2), Paint()..color = Hue.line);
    for (final (of, color) in [
      ((Vec e) => e.x, Hue.flare),
      ((Vec e) => e.y, Hue.leaf),
      ((Vec e) => e.z, Hue.dusk),
    ]) {
      final path = Path();
      for (final (i, e) in v.indexed) {
        final y = s.height / 2 * (1 - (of(e) / top).clamp(-1.0, 1.0));
        i == 0 ? path.moveTo(0, y) : path.lineTo(i * s.width / 119, y);
      }
      c.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
  }

  @override
  bool shouldRepaint(_TracePainter o) => true;
}

final _factsProvider = FutureProvider.autoDispose<List<(String, String)>>((_) async {
  final d = DeviceInfoPlugin();
  String gb(num bytes) => '${(bytes / 1e9).toStringAsFixed(1)} GB';
  try {
    if (Platform.isIOS) {
      final i = await d.iosInfo;
      return [
        ('Model', i.modelName),
        ('System', '${i.systemName} ${i.systemVersion}'),
        ('Memory', '${(i.physicalRamSize / 1024).toStringAsFixed(1)} GB'),
        ('Free space', '${gb(i.freeDiskSize)} of ${gb(i.totalDiskSize)}'),
        ('Kernel', i.utsname.release),
        ('Hardware', i.isPhysicalDevice ? 'real' : 'simulator'),
      ];
    }
    if (Platform.isAndroid) {
      final a = await d.androidInfo;
      return [
        ('Model', '${a.manufacturer} ${a.model}'),
        ('System', 'Android ${a.version.release}, API ${a.version.sdkInt}'),
        ('Security update', a.version.securityPatch ?? 'unknown'),
        ('Free space', '${gb(a.freeDiskSize)} of ${gb(a.totalDiskSize)}'),
        ('Hardware', a.isPhysicalDevice ? 'real' : 'emulator'),
      ];
    }
    if (Platform.isMacOS) {
      final m = await d.macOsInfo;
      return [
        ('Model', m.modelName),
        ('System', 'macOS ${m.majorVersion}.${m.minorVersion}.${m.patchVersion}'),
        ('Memory', gb(m.memorySize)),
      ];
    }
  } on Object {
    // Falls through to the short list.
  }
  return [('System', Platform.operatingSystemVersion)];
});

class _Phone extends ConsumerWidget {
  const _Phone();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(powerProvider).value;
    final view = View.of(context), size = view.physicalSize;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(p?.level == null ? 'No reading' : '${p!.level}%', style: Look.of(context).title(56)),
        const SizedBox(height: 6),
        Meter(
          (p?.level ?? 0) / 100,
          height: 18,
          color: (p?.level ?? 100) <= 20 ? _stop : _go,
          label: 'Battery',
        ),
        const SizedBox(height: 6),
        Text(
          p?.level == null
              ? 'This device does not report a battery.'
              : (p!.charging ? 'Charging' : 'On battery'),
          style: Look.of(context).small(15),
        ),
        const SizedBox(height: 20),
        Group(title: 'About this device', [
          for (final (k, v) in ref.watch(_factsProvider).value ?? const <(String, String)>[]) Fact(k, v),
          Fact('Processor cores', '${Platform.numberOfProcessors}'),
          Fact(
            'Screen',
            '${size.width.round()} x ${size.height.round()}, ${view.display.refreshRate.round()} Hz',
          ),
        ]),
      ],
    );
  }
}

typedef Wire = ({String name, String address, bool six});

/// Addresses this device has on its own networks.
final wiresProvider = FutureProvider.autoDispose<List<Wire>>((_) async {
  try {
    final all = await NetworkInterface.list(includeLinkLocal: false);
    return [
      for (final i in all)
        for (final a in i.addresses)
          (name: i.name, address: a.address, six: a.type == InternetAddressType.IPv6),
    ];
  } on Object {
    return const [];
  }
});

class _Network extends ConsumerStatefulWidget {
  const _Network();
  @override
  ConsumerState<_Network> createState() => _NetworkState();
}

class _NetworkState extends ConsumerState<_Network> {
  List<int> _times = const [];
  bool _busy = false;
  String? _problem;

  Future<void> _measure() async {
    setState(() {
      _busy = true;
      _times = const [];
      _problem = null;
    });
    try {
      for (var i = 0; i < 4; i++) {
        final w = Stopwatch()..start();
        await ref
            .read(netProvider.notifier)
            .send(
              Uri.https('api.open-meteo.com', '/v1/forecast', {
                'latitude': '37.8',
                'longitude': '-122.4',
                'current': 'temperature_2m',
              }),
              why: 'Connection test',
            );
        if (!mounted) return;
        setState(() => _times = [..._times, w.elapsedMilliseconds]);
      }
    } on NetException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final link = ref.watch(linkProvider).value, wires = ref.watch(wiresProvider).value ?? const [];
    final log = ref.watch(netProvider), now = ref.read(clockProvider)();
    final mid = _times.isEmpty ? null : ([..._times]..sort())[_times.length ~/ 2];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(switch (link) {
          Link.wifi => 'Wi-Fi',
          Link.cell => 'Mobile data',
          Link.wired => 'Cable',
          Link.none => 'Offline',
          Link.other => 'Connected',
          null => 'Checking',
        }, style: Look.of(context).title(44, link == Link.none ? _stop : null)),
        const SizedBox(height: 4),
        Text(
          'This is about your own phone. It never scans other devices.',
          style: Look.of(context).small(14.5),
        ),
        const Heading('Response time'),
        if (mid != null) Text('$mid ms', style: Look.of(context).title(38, mid < 400 ? _go : _amber)),
        if (_times.isNotEmpty)
          Text(
            'A full secure request to a weather server: ${_times.join(', ')} ms.',
            style: Look.of(context).small(14),
          ),
        if (_problem != null) Text(_problem!, style: Look.of(context).strong(15, _amber)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: InkButton(_busy ? 'Measuring' : 'Measure', onTap: _busy ? null : _measure),
        ),
        const SizedBox(height: 26),
        Group(title: 'Addresses of this phone', [
          if (wires.isEmpty) const Fact('None', ''),
          for (final w in wires) Fact('${w.name}, IPv${w.six ? 6 : 4}', w.address),
        ]),
        Group(title: 'Requests by this app', [
          if (log.isEmpty) const Fact('None since you opened it', ''),
          for (final e in log.take(8)) Fact(e.why, '${e.result}, ${ago(e.at, now)}'),
        ]),
        const Heading('The other network', top: 0),
        Text(
          'Looking for the city grid? That one is fiction, and lives in Operations.',
          style: Look.of(context).body(15),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: InkButton('Open Targets', quiet: true, onTap: () => context.push('/app/ops/targets')),
        ),
      ],
    );
  }
}
