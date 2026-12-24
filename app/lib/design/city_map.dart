import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'package:material_ui/material_ui.dart';

import '../core/content/places.dart';
import '../core/services/files.dart';
import '../core/services/prefs.dart';
import '../core/services/routes.dart';
import 'map_style.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Something standing on the map.
class MapMark {
  const MapMark(
    this.at,
    this.build, {
    this.size = const Size(44, 44),
    this.align = Alignment.center,
    this.onTap,
    this.label = '',
  });
  final Spot at;
  final Widget Function(double zoom) build;
  final Size size;

  /// Which point of the widget stands on the spot.
  final Alignment align;
  final VoidCallback? onTap;
  final String label;
}

class MapLine {
  const MapLine(this.points, this.color, {this.width = 5, this.dots = false});
  final List<Spot> points;
  final Color color;
  final double width;
  final bool dots;
}

/// Moves the map from outside.
class CityMapController {
  _CityMapState? _map;
  void move(Spot to, {double? zoom}) => _map?._move(to, zoom);
  void fit(List<Spot> all, {EdgeInsets margin = const EdgeInsets.fromLTRB(50, 90, 50, 300)}) =>
      _map?._fit(all, margin);
  void tilt(bool on) => _map?._tilt(on);
}

/// Copies the bundled map out of the app once, because the map engine reads
/// it from disk. Null when that fails; then the plain map is used.
final mapPackProvider = FutureProvider<String?>((ref) async {
  if (CityMap.plain) return null;
  try {
    final dir = ref.watch(filesProvider).packs;
    final mine = File('${dir.path}/mine.pmtiles');
    if (ref.watch(prefsProvider.select((p) => p.ownMap)) && mine.existsSync()) return mine.path;
    final file = File('${dir.path}/sf-1.pmtiles');
    if (!file.existsSync()) {
      final data = await rootBundle.load('assets/map/sf.pmtiles');
      final part = File('${file.path}.part');
      await part.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
      await part.rename(file.path);
    }
    return file.path;
  } on Object {
    return null;
  }
});

/// The offline city map used by Atlas, Wheels and Scout.
class CityMap extends ConsumerStatefulWidget {
  const CityMap({
    super.key,
    required this.centre,
    this.zoom = 13,
    this.marks = const [],
    this.lines = const [],
    this.onTap,
    this.onHold,
    this.controller,
    this.still = false,
    this.fit,
  });
  final Spot centre;
  final double zoom;
  final List<MapMark> marks;
  final List<MapLine> lines;
  final void Function(Spot)? onTap, onHold;
  final CityMapController? controller;

  /// No gestures. For small maps inside a list.
  final bool still;

  /// Shows all of these at first.
  final List<Spot>? fit;

  /// Forces the map drawn in Dart. Used in tests, which have no map engine.
  static bool plain = false;

  @override
  ConsumerState<CityMap> createState() => _CityMapState();
}

class _CityMapState extends ConsumerState<CityMap> {
  MapController? _real;

  // Camera of the plain map.
  late Spot _at = widget.centre;
  late double _zoom = widget.zoom;
  double _zoomStart = 0;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    widget.controller?._map = this;
    // Nothing on this map may use a server.
    MapLibreNetwork.offline = true;
  }

  @override
  void didUpdateWidget(CityMap old) {
    super.didUpdateWidget(old);
    widget.controller?._map = this;
  }

  @override
  void dispose() {
    if (widget.controller?._map == this) widget.controller?._map = null;
    super.dispose();
  }

  static Geographic _geo(Spot s) => Geographic(lon: s.lon, lat: s.lat);

  static Offset _world(Spot s, double zoom) {
    final k = 512 * math.pow(2, zoom), y = math.sin(s.lat * math.pi / 180);
    return Offset((s.lon + 180) / 360 * k, (.5 - math.log((1 + y) / (1 - y)) / (4 * math.pi)) * k);
  }

  static Spot _spot(Offset w, double zoom) {
    final k = 512 * math.pow(2, zoom), n = math.pi * (1 - 2 * w.dy / k);
    return (lat: math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi, lon: w.dx / k * 360 - 180);
  }

  void _move(Spot to, double? zoom) {
    if (_real case final c?) {
      unawaited(c.animateCamera(CameraUpdate.position(center: _geo(to), zoom: zoom)));
    } else {
      setState(() {
        _at = to;
        _zoom = zoom ?? _zoom;
      });
    }
  }

  void _fit(List<Spot> all, EdgeInsets margin) {
    if (all.isEmpty) return;
    if (_real case final c?) {
      unawaited(
        c.animateCamera(CameraUpdate.points([for (final s in all) _geo(s)], margin: margin, maxZoom: 15.5)),
      );
      return;
    }
    if (_size.isEmpty) return;
    final box = margin.deflateSize(_size);
    var r = Rect.fromCenter(center: _world(all.first, 0), width: 0, height: 0);
    for (final s in all.skip(1)) {
      final o = _world(s, 0);
      r = r.expandToInclude(Rect.fromCenter(center: o, width: 0, height: 0));
    }
    final z = math.min(
      math.log(math.max(40, box.width) / math.max(1e-9, r.width)) / math.ln2,
      math.log(math.max(40, box.height) / math.max(1e-9, r.height)) / math.ln2,
    );
    setState(() {
      _zoom = z.clamp(10, 15.5);
      final shift = Offset((margin.left - margin.right) / 2, (margin.top - margin.bottom) / 2);
      _at = _spot(_world(_spot(r.center, 0), _zoom) - shift, _zoom);
    });
  }

  void _tilt(bool on) {
    if (_real case final c?) {
      unawaited(c.animateCamera(CameraUpdate.position(pitch: on ? 55 : 0, bearing: on ? -20 : 0)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pack = ref.watch(mapPackProvider);
    if (pack.isLoading) {
      return const ColoredBox(
        color: Hue.ink,
        child: Center(child: SizedBox(width: 140, child: Meter(.4))),
      );
    }
    final path = pack.value;
    if (path == null) return _plain();
    return Stack(
      children: [
        Positioned.fill(
          child: MapLibreMap(
            options: MapOptions(
              style: MapStyle.json(jsonEncode(mapStyle(path))),
              loadColor: Hue.ink,
              minZoom: 9,
              maxZoom: 18,
              initCamera: widget.fit == null
                  ? CameraUpdate.position(center: _geo(widget.centre), zoom: widget.zoom)
                  : CameraUpdate.points(
                      [for (final s in widget.fit!) _geo(s)],
                      margin: const EdgeInsets.all(36),
                      maxZoom: 15,
                    ),
              gestures: widget.still ? const MapGestures.none() : const MapGestures(),
            ),
            onMapCreated: (c) => _real = c,
            onError: (e) => debugPrint('map: $e'),
            onClick: (e) => widget.onTap?.call((lat: e.point.lat, lon: e.point.lon)),
            onLongClick: (e) => widget.onHold?.call((lat: e.point.lat, lon: e.point.lon)),
            children: [_Overlay(widget.marks, widget.lines)],
          ),
        ),
        const _Credit(),
      ],
    );
  }

  Widget _plain() => LayoutBuilder(
    builder: (context, box) {
      final first = _size.isEmpty;
      _size = box.biggest;
      if (first && widget.fit != null) _fitNow(widget.fit!);
      final origin = _world(_at, _zoom) - _size.center(Offset.zero);
      Offset project(Spot s) => _world(s, _zoom) - origin;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Screen readers use the pins, which are buttons.
        excludeFromSemantics: true,
        onTapUp: (d) => widget.onTap?.call(_spot(d.localPosition + origin, _zoom)),
        onLongPressStart: (d) => widget.onHold?.call(_spot(d.localPosition + origin, _zoom)),
        onScaleStart: widget.still ? null : (_) => _zoomStart = _zoom,
        onScaleUpdate: widget.still
            ? null
            : (d) => setState(() {
                _zoom = (_zoomStart + math.log(d.scale) / math.ln2).clamp(10, 18);
                _at = _spot(_world(_at, _zoom) - d.focalPointDelta, _zoom);
              }),
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _PlainPainter(ref.watch(streetsProvider).value, _at, _zoom, project)),
              _Things(widget.marks, widget.lines, project, _zoom),
              const _Credit(),
            ],
          ),
        ),
      );
    },
  );

  void _fitNow(List<Spot> all) {
    var r = Rect.fromCenter(center: _world(all.first, 0), width: 0, height: 0);
    for (final s in all) {
      r = r.expandToInclude(Rect.fromCenter(center: _world(s, 0), width: 0, height: 0));
    }
    _zoom = math
        .min(
          math.log((_size.width - 72) / math.max(1e-9, r.width)) / math.ln2,
          math.log((_size.height - 72) / math.max(1e-9, r.height)) / math.ln2,
        )
        .clamp(10, 15);
    _at = _spot(r.center, 0);
  }
}

class _Credit extends StatelessWidget {
  const _Credit();
  @override
  Widget build(BuildContext context) => Positioned(
    left: 6,
    bottom: 4,
    child: IgnorePointer(
      child: ColoredBox(
        color: Hue.ink.withValues(alpha: .7),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('© OpenStreetMap', style: Type.body(10, Hue.mute)),
        ),
      ),
    ),
  );
}

/// Marks and lines on the real map. Follows the camera every frame.
class _Overlay extends StatelessWidget {
  const _Overlay(this.marks, this.lines);
  final List<MapMark> marks;
  final List<MapLine> lines;

  @override
  Widget build(BuildContext context) {
    final c = MapController.maybeOf(context), camera = CameraPosition.maybeOf(context);
    if (c == null || camera == null) return const SizedBox();
    return _Things(marks, lines, (s) => c.toScreenLocation(Geographic(lon: s.lon, lat: s.lat)), camera.zoom);
  }
}

class _Things extends StatelessWidget {
  const _Things(this.marks, this.lines, this.project, this.zoom);
  final List<MapMark> marks;
  final List<MapLine> lines;
  final Offset Function(Spot) project;
  final double zoom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final view = (Offset.zero & box.biggest).inflate(70);
      return Stack(
        children: [
          if (lines.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LinePainter([
                    for (final l in lines) (l, [for (final p in l.points) project(p)]),
                  ]),
                ),
              ),
            ),
          for (final m in marks)
            if (project(m.at) case final o when view.contains(o))
              Positioned(
                left: o.dx - m.size.width / 2 * (m.align.x + 1),
                top: o.dy - m.size.height / 2 * (m.align.y + 1),
                width: m.size.width,
                height: m.size.height,
                child: m.onTap == null
                    ? IgnorePointer(child: m.build(zoom))
                    : Semantics(
                        container: true,
                        button: true,
                        label: m.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: m.onTap,
                          child: ExcludeSemantics(child: m.build(zoom)),
                        ),
                      ),
              ),
        ],
      );
    },
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.lines);
  final List<(MapLine, List<Offset>)> lines;

  @override
  void paint(Canvas c, Size s) {
    for (final (l, pts) in lines) {
      if (pts.length < 2) continue;
      final path = Path()..addPolygon(pts, false);
      Paint line(Color col, double w) => Paint()
        ..color = col
        ..strokeWidth = w
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      if (l.dots) {
        final p = Paint()..color = l.color;
        for (final m in path.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += l.width * 2) {
            final at = m.getTangentForOffset(d)?.position;
            if (at != null) c.drawCircle(at, l.width / 2, p);
          }
        }
      } else {
        c.drawPath(path, line(Hue.ink, l.width + 4));
        c.drawPath(path, line(l.color, l.width));
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => true;
}

/// Streets straight from the route graph. The fallback map.
class _PlainPainter extends CustomPainter {
  _PlainPainter(this.streets, this.at, this.zoom, this.project);
  final Streets? streets;
  final Spot at;
  final double zoom;
  final Offset Function(Spot) project;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF1B1D23));
    if (streets == null) return;
    final view = (Offset.zero & s).inflate(40);
    final paths = [for (var i = 0; i < 4; i++) Path()];
    for (final l in streets!.lines) {
      if (l.kind == 0 && zoom < 15 || l.kind == 1 && zoom < 12.6) continue;
      final a = project(l.points.first);
      if (!view.contains(a) && !view.contains(project(l.points.last))) continue;
      paths[l.kind].moveTo(a.dx, a.dy);
      for (final p in l.points.skip(1)) {
        final o = project(p);
        paths[l.kind].lineTo(o.dx, o.dy);
      }
    }
    final grow = math.pow(1.5, zoom - 13).toDouble();
    const colors = [Color(0xFF34373F), Color(0xFF4A4D57), Color(0xFFB9B7B0), Hue.flare];
    for (var i = 0; i < 4; i++) {
      c.drawPath(
        paths[i],
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = const [.6, .9, 1.5, 2.6][i] * grow,
      );
    }
  }

  @override
  bool shouldRepaint(_PlainPainter o) => o.at != at || o.zoom != zoom || o.streets != streets;
}

/// Pin for a place. Shows its name when the map is close enough.
class PlacePin extends StatelessWidget {
  const PlacePin(
    this.name, {
    super.key,
    required this.color,
    this.icon,
    this.big = false,
    this.named = false,
    this.done = false,
  });
  final String name;
  final Color color;
  final IconData? icon;
  final bool big, named, done;

  static const box = Size(130, 62);

  @override
  Widget build(BuildContext context) {
    final r = big ? 30.0 : 22.0;
    return Column(
      children: [
        SizedBox(height: 31 - r / 2),
        Container(
          width: r,
          height: r,
          decoration: BoxDecoration(
            color: done ? color : Hue.ink,
            border: Border.all(color: big ? Hue.paper : color, width: big ? 3 : 2.4),
            boxShadow: [if (big) BoxShadow(color: color, offset: const Offset(3, 3))],
          ),
          child: Icon(icon ?? Icons.place_sharp, size: r * .6, color: done ? Hue.ink : color),
        ),
        if (named || big)
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.12),
            style: Type.body(
              11,
              Hue.paper,
              640,
            ).copyWith(backgroundColor: Hue.ink.withValues(alpha: .8), height: 1.25),
          ),
      ],
    );
  }
}

IconData placeIcon(Place p) => p.fictional
    ? Icons.bolt_sharp
    : switch (p.kind) {
        'Viewpoint' => Icons.landscape_sharp,
        'Park' || 'Garden' => Icons.park_sharp,
        'Museum' => Icons.museum_sharp,
        'Street art' => Icons.brush_sharp,
        'Street' => Icons.signpost_sharp,
        _ => Icons.star_sharp,
      };
