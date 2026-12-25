import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'package:material_ui/material_ui.dart';

import '../core/content/places.dart';
import '../core/services/files.dart';
import '../core/services/prefs.dart';
import '../core/services/routes.dart';
import 'look.dart';
import 'map_style.dart';
import 'pictures.dart';
import 'tokens.dart';

/// Something standing on the map.
class MapMark {
  const MapMark(
    this.at,
    this.build, {
    this.size = const Size(44, 44),
    this.align = Alignment.center,
    this.onTap,
    this.label = '',
    this.title,
    this.titleFrom = 13.6,
    this.below = 16,
    this.rank = 0,
  });
  final Spot at;
  final Widget Function(double zoom) build;
  final Size size;

  /// Which point of the widget stands on the spot.
  final Alignment align;
  final VoidCallback? onTap;

  /// For screen readers.
  final String label;

  /// Written under the mark from zoom [titleFrom], [below] points under the
  /// spot, unless a mark of higher [rank] needs the space.
  final String? title;
  final double titleFrom, below;
  final int rank;
}

class MapLine {
  const MapLine(this.points, this.color, {this.width = 5, this.dots = false});
  final List<Spot> points;
  final Color color;
  final double width;
  final bool dots;
}

/// Moves the map from outside. Everything lands in the part of the map that no
/// card or button covers.
class CityMapController extends ChangeNotifier {
  _CityMapState? _map;
  double _turn = 0;

  /// How far the map is turned away from north, in degrees.
  double get turn => _turn;
  void _turned(double v) {
    if ((v - _turn).abs() < .5) return;
    _turn = v;
    notifyListeners();
  }

  void move(Spot to, {double? zoom}) => _map?._move(to, zoom);
  void fit(List<Spot> all) => _map?._fit(all);

  /// The whole map file.
  void fitAll() => _map?._fitAll();
  void zoomBy(double by) => _map?._zoomBy(by);
  void tilt(bool on) => _map?._tilt(on);
  void north() => _map?._north();
}

/// The bundled map covers this.
const cityArea = (west: -122.52, south: 37.70, east: -122.35, north: 37.84);

typedef MapPack = ({String path, MapArea area});

/// Whether a map of [a] shows [s].
bool shows(MapArea a, Spot s) => s.lat >= a.south && s.lat <= a.north && s.lon >= a.west && s.lon <= a.east;

/// Reads the covered area from the start of a PMTiles file.
MapArea? packArea(ByteData d) {
  if (d.lengthInBytes < 118 || d.getUint8(0) != 0x50 || d.getUint8(1) != 0x4D) return null;
  double deg(int at) => d.getInt32(at, Endian.little) / 1e7;
  final a = (west: deg(102), south: deg(106), east: deg(110), north: deg(114));
  return a.east - a.west < .001 || a.north - a.south < .001 ? null : a;
}

/// Copies the bundled map out of the app once, because the map engine reads
/// it from disk. Null when that fails; then the plain map is used.
final mapPackProvider = FutureProvider<MapPack?>((ref) async {
  if (CityMap.plain) return null;
  try {
    final dir = ref.watch(filesProvider).packs;
    final mine = File('${dir.path}/mine.pmtiles');
    if (ref.watch(prefsProvider.select((p) => p.ownMap)) && mine.existsSync()) {
      final f = await mine.open(), head = await f.read(127);
      await f.close();
      return (
        path: mine.path,
        area: packArea(ByteData.sublistView(head)) ?? (west: -180.0, south: -85.0, east: 180.0, north: 85.0),
      );
    }
    final file = File('${dir.path}/sf-1.pmtiles');
    if (!file.existsSync()) {
      final data = await rootBundle.load('assets/map/sf.pmtiles');
      final part = File('${file.path}.part');
      await part.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
      await part.rename(file.path);
    }
    return (path: file.path, area: cityArea);
  } on Object {
    return null;
  }
});

/// The offline city map used by Maps, Car Delivery and Driver.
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
    this.night,
    this.padding = EdgeInsets.zero,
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

  /// Dark colours. Follows the app's [Look] when null.
  final bool? night;

  /// The part covered by cards and buttons.
  final EdgeInsets padding;

  /// Forces the map drawn in Dart. Used in tests, which have no map engine.
  static bool plain = false;

  @override
  ConsumerState<CityMap> createState() => _CityMapState();
}

class _CityMapState extends ConsumerState<CityMap> {
  MapController? _real;
  MapArea _area = cityArea;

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
    // The streets of a route arrive a moment after its ends.
    if (widget.still && widget.fit != null && widget.fit!.length != old.fit?.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fit(widget.fit!);
      });
    }
  }

  @override
  void dispose() {
    if (widget.controller?._map == this) widget.controller?._map = null;
    super.dispose();
  }

  /// Where the marks are now. The map itself takes every touch, so a pinch can
  /// begin on a mark, and hands taps on.
  List<(Rect, VoidCallback)> _hits = const [];

  void _tap(Spot s, Offset at) {
    final under = [
      for (final h in _hits)
        if (h.$1.contains(at)) h,
    ]..sort((a, b) => (a.$1.center - at).distance.compareTo((b.$1.center - at).distance));
    under.isEmpty ? widget.onTap?.call(s) : under.first.$2();
  }

  /// Room for a pin and its name at the edge.
  EdgeInsets get _around {
    if (widget.still) return const EdgeInsets.all(34);
    final box = context.findRenderObject() as RenderBox?;
    final h = (box?.hasSize ?? false ? box!.size.height : 600) - widget.padding.vertical;
    return EdgeInsets.fromLTRB(48, (h * .3).clamp(12, 88), 48, (h * .14).clamp(10, 40));
  }

  static const _least = 10.0, _most = 18.5;

  static Geographic _geo(Spot s) => Geographic(lon: s.lon, lat: s.lat);

  static Offset _world(Spot s, double zoom) {
    final k = 512 * math.pow(2, zoom), y = math.sin(s.lat * math.pi / 180);
    return Offset((s.lon + 180) / 360 * k, (.5 - math.log((1 + y) / (1 - y)) / (4 * math.pi)) * k);
  }

  static Spot _spot(Offset w, double zoom) {
    final k = 512 * math.pow(2, zoom), n = math.pi * (1 - 2 * w.dy / k);
    return (lat: math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi, lon: w.dx / k * 360 - 180);
  }

  /// How far the camera may go. Cards cover the lower part of the screen, so
  /// the south has some room to come up from behind them.
  GeoBox get _limits {
    final w = _area.east - _area.west, h = _area.north - _area.south;
    return GeoBox(
      west: _area.west - w * .16,
      south: _area.south - h * .42,
      east: _area.east + w * .16,
      north: _area.north + h * .16,
    );
  }

  void _move(Spot to, double? zoom) {
    if (_real case final c?) {
      unawaited(c.animateCamera(CameraUpdate.position(center: _geo(to), zoom: zoom)));
    } else {
      setState(() {
        _zoom = zoom ?? _zoom;
        _at = _hold(to);
      });
    }
  }

  void _zoomBy(double by) {
    if (_real case final c?) {
      final z = (c.getCamera().zoom + by).clamp(_least, _most);
      unawaited(c.animateCamera(CameraUpdate.position(zoom: z)));
    } else {
      setState(() => _zoom = (_zoom + by).clamp(_least, _most));
    }
  }

  void _fitAll() => _fit([
    (lat: _area.south + .012, lon: _area.west + .006),
    (lat: _area.north - .022, lon: _area.east - .024),
  ]);

  /// Brings [all] into the free part of the map. A single spot has no size to
  /// fit, so it gets a close look instead.
  CameraUpdate _show(List<Spot> all) {
    final lats = [for (final s in all) s.lat], lons = [for (final s in all) s.lon];
    final tall = lats.reduce(math.max) - lats.reduce(math.min);
    final wide = lons.reduce(math.max) - lons.reduce(math.min);
    return tall < .0004 && wide < .0004
        ? CameraUpdate.position(center: _geo(all.last), zoom: 15.6)
        : CameraUpdate.points([for (final s in all) _geo(s)], margin: _around, maxZoom: 15.6);
  }

  void _fit(List<Spot> all) {
    if (all.isEmpty) return;
    if (_real case final c?) {
      unawaited(c.animateCamera(_show(all)));
      return;
    }
    if (_size.isEmpty) return;
    setState(() => _fitNow(all));
  }

  void _tilt(bool on) {
    if (_real case final c?) {
      final z = c.getCamera().zoom;
      unawaited(
        c.animateCamera(
          // Buildings only show from close by.
          CameraUpdate.position(pitch: on ? 55 : 0, bearing: on ? -20 : 0, zoom: on ? math.max(z, 15.4) : z),
        ),
      );
    }
  }

  void _north() {
    if (_real case final c?) unawaited(c.animateCamera(const CameraUpdate.position(bearing: 0)));
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.night ?? !Look.of(context).light, ink = night ? MapInk.night : MapInk.day;
    final pack = ref.watch(mapPackProvider);
    if (pack.isLoading) return ColoredBox(color: MapInk.color(ink.water), child: const SizedBox.expand());
    final value = pack.value;
    if (value == null) return _plain(ink, night);
    _area = value.area;
    return Stack(
      children: [
        Positioned.fill(
          child: MapLibreMap(
            options: MapOptions(
              style: MapStyle.json(jsonEncode(mapStyle(value.path, ink, _area))),
              loadColor: MapInk.color(ink.water),
              // No further out than the whole city.
              minZoom: widget.still
                  ? _least
                  : math.max(
                      _least,
                      math.log(
                            (MediaQuery.sizeOf(context).width - 60) * 360 / 512 / (_area.east - _area.west),
                          ) /
                          math.ln2,
                    ),
              maxZoom: _most,
              maxBounds: widget.still ? null : _limits,
              padding: widget.padding,
              initCamera: widget.fit == null
                  ? CameraUpdate.position(center: _geo(widget.centre), zoom: widget.zoom)
                  : _show(widget.fit!),
              gestures: widget.still ? const MapGestures.none() : const MapGestures(),
            ),
            onMapCreated: (c) {
              _real = c;
              // The limits come after the first camera, and can push it away.
              if (widget.fit case final f? when !widget.still) unawaited(c.moveCamera(_show(f)));
            },
            onError: (e) => debugPrint('map: $e'),
            onClick: (e) => _tap((
              lat: e.point.lat,
              lon: e.point.lon,
            ), _real?.toScreenLocation(e.point) ?? const Offset(-1, -1)),
            onLongClick: (e) => widget.onHold?.call((lat: e.point.lat, lon: e.point.lon)),
            onCameraMoveEnd: (_) => widget.controller?._turned(_real?.getCamera().bearing ?? 0),
            children: [_Overlay(widget.marks, widget.lines, night, (h) => _hits = h)],
          ),
        ),
        _Credit(night, widget.padding.bottom),
      ],
    );
  }

  /// Middle of the part of the plain map that nothing covers.
  Offset get _mid {
    final p = widget.padding;
    return Offset((_size.width + p.left - p.right) / 2, (_size.height + p.top - p.bottom) / 2);
  }

  /// Keeps the plain map on the city.
  Spot _hold(Spot s) =>
      (lat: s.lat.clamp(_area.south, _area.north), lon: s.lon.clamp(_area.west, _area.east));

  Widget _plain(MapInk ink, bool night) => LayoutBuilder(
    builder: (context, box) {
      final first = _size.isEmpty;
      _size = box.biggest;
      if (first && widget.fit != null) _fitNow(widget.fit!);
      final origin = _world(_at, _zoom) - _mid;
      Offset project(Spot s) => _world(s, _zoom) - origin;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Screen readers use the pins, which are buttons.
        excludeFromSemantics: true,
        onTapUp: (d) => _tap(_spot(d.localPosition + origin, _zoom), d.localPosition),
        onLongPressStart: (d) => widget.onHold?.call(_spot(d.localPosition + origin, _zoom)),
        onScaleStart: widget.still ? null : (_) => _zoomStart = _zoom,
        onScaleUpdate: widget.still
            ? null
            : (d) => setState(() {
                // The point under the fingers stays under them.
                final under = _spot(d.localFocalPoint - d.focalPointDelta + origin, _zoom);
                _zoom = (_zoomStart + math.log(d.scale) / math.ln2).clamp(_least, _most);
                _at = _hold(_spot(_world(under, _zoom) - d.localFocalPoint + _mid, _zoom));
              }),
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _PlainPainter(ref.watch(streetsProvider).value, _at, _zoom, project, ink)),
              _Things(widget.marks, widget.lines, project, _zoom, night, (h) => _hits = h),
              _Credit(night, widget.padding.bottom),
            ],
          ),
        ),
      );
    },
  );

  void _fitNow(List<Spot> all) {
    final margin = widget.padding + _around, box = margin.deflateSize(_size);
    var r = Rect.fromCenter(center: _world(all.first, 0), width: 0, height: 0);
    for (final s in all) {
      r = r.expandToInclude(Rect.fromCenter(center: _world(s, 0), width: 0, height: 0));
    }
    _zoom = math
        .min(
          math.log(math.max(40, box.width) / math.max(1e-9, r.width)) / math.ln2,
          math.log(math.max(40, box.height) / math.max(1e-9, r.height)) / math.ln2,
        )
        .clamp(_least, 15.5);
    _at = _spot(r.center, 0);
  }
}

class _Credit extends StatelessWidget {
  const _Credit(this.night, this.up);
  final bool night;
  final double up;
  @override
  Widget build(BuildContext context) => Positioned(
    left: 10,
    bottom: 5 + up,
    child: IgnorePointer(
      child: Text(
        '© OpenStreetMap',
        style: Type.body(10, night ? const Color(0xFF93A3BA) : const Color(0xFF5B616C)),
      ),
    ),
  );
}

/// Marks and lines on the real map. Follows the camera every frame.
class _Overlay extends StatelessWidget {
  const _Overlay(this.marks, this.lines, this.night, this.onSeen);
  final List<MapMark> marks;
  final List<MapLine> lines;
  final bool night;
  final ValueChanged<List<(Rect, VoidCallback)>> onSeen;

  @override
  Widget build(BuildContext context) {
    final c = MapController.maybeOf(context), camera = CameraPosition.maybeOf(context);
    if (c == null || camera == null) return const SizedBox();
    return _Things(
      marks,
      lines,
      (s) => c.toScreenLocation(Geographic(lon: s.lon, lat: s.lat)),
      camera.zoom,
      night,
      onSeen,
    );
  }
}

class _Things extends StatelessWidget {
  const _Things(this.marks, this.lines, this.project, this.zoom, this.night, this.onSeen);
  final List<MapMark> marks;
  final List<MapLine> lines;
  final Offset Function(Spot) project;
  final double zoom;
  final bool night;
  final ValueChanged<List<(Rect, VoidCallback)>> onSeen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final view = (Offset.zero & box.biggest).inflate(70);
      final seen = [
        for (final m in marks)
          if (project(m.at) case final o when view.contains(o)) (m, o),
      ];
      Rect place(MapMark m, Offset o) => Rect.fromLTWH(
        o.dx - m.size.width / 2 * (m.align.x + 1),
        o.dy - m.size.height / 2 * (m.align.y + 1),
        m.size.width,
        m.size.height,
      );
      onSeen([
        for (final (m, o) in seen)
          if (m.onTap case final f?) (place(m, o), f),
      ]);
      // Names, most important first. A name that would touch another stays off.
      final taken = <Rect>[
        for (final (m, o) in seen)
          if (m.title != null) Rect.fromCenter(center: o, width: 26, height: 26),
      ];
      final names = <(String, Rect)>[];
      final byRank = [
        for (final s in seen)
          if (s.$1.title != null && zoom >= s.$1.titleFrom) s,
      ]..sort((a, b) => b.$1.rank.compareTo(a.$1.rank));
      for (final (m, o) in byRank) {
        final w = math.min(150, m.title!.length * 6.7 + 14).toDouble();
        final r = Rect.fromLTWH(o.dx - w / 2, o.dy + m.below, w, 17);
        if (m.rank < 9 && taken.any(r.overlaps)) continue;
        taken.add(r);
        names.add((m.title!, r));
      }
      return Stack(
        children: [
          if (lines.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LinePainter([
                    for (final l in lines) (l, [for (final p in l.points) project(p)]),
                  ], night),
                ),
              ),
            ),
          for (final (text, r) in names)
            Positioned.fromRect(
              rect: r,
              child: IgnorePointer(child: ExcludeSemantics(child: _Name(text, night))),
            ),
          for (final (m, o) in seen)
            Positioned.fromRect(
              rect: place(m, o),
              child: _Untouched(
                child: m.onTap == null
                    ? ExcludeSemantics(child: m.build(zoom))
                    : Semantics(
                        container: true,
                        button: true,
                        label: m.label,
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

/// Lets touches through to the map, but keeps its button for screen readers.
class _Untouched extends SingleChildRenderObjectWidget {
  const _Untouched({required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderUntouched();
}

class _RenderUntouched extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}

/// The name of a mark, with an outline so that it reads on any street.
class _Name extends StatelessWidget {
  const _Name(this.text, this.night);
  final String text;
  final bool night;

  @override
  Widget build(BuildContext context) {
    final style = Type.body(12, night ? const Color(0xFFF1F6FB) : const Color(0xFF14181F), 650);
    Text line(TextStyle s) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      textAlign: TextAlign.center,
      textScaler: TextScaler.noScaling,
      style: s,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        line(
          TextStyle(
            fontFamily: style.fontFamily,
            fontVariations: style.fontVariations,
            fontSize: style.fontSize,
            height: style.height,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.4
              ..strokeJoin = StrokeJoin.round
              ..color = night ? const Color(0xFF0B1018) : const Color(0xFFFFFFFF),
          ),
        ),
        line(style),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.lines, this.night);
  final List<(MapLine, List<Offset>)> lines;
  final bool night;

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
        c.drawPath(path, line(night ? const Color(0xFF0B1018) : const Color(0xFFFFFFFF), l.width + 4));
        c.drawPath(path, line(l.color, l.width));
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => true;
}

/// Streets straight from the route graph. The fallback map.
class _PlainPainter extends CustomPainter {
  _PlainPainter(this.streets, this.at, this.zoom, this.project, this.ink);
  final Streets? streets;
  final Spot at;
  final double zoom;
  final Offset Function(Spot) project;
  final MapInk ink;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = MapInk.color(ink.earth));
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
    final fills = [ink.path, ink.minor, ink.major, ink.highway];
    final edges = [ink.path, ink.minorEdge, ink.majorEdge, ink.highwayEdge];
    const widths = [.6, 1.1, 2.2, 3.4];
    for (var pass = 0; pass < 2; pass++) {
      for (var i = pass == 0 ? 1 : 0; i < 4; i++) {
        c.drawPath(
          paths[i],
          Paint()
            ..color = MapInk.color(pass == 0 ? edges[i] : fills[i])
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = widths[i] * grow + (pass == 0 ? 1.4 : 0),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PlainPainter o) => o.at != at || o.zoom != zoom || o.streets != streets || o.ink != ink;
}

enum PinShape { place, story, target, mine }

/// A mark on the map: round for real places, a bolt tile for the story, a
/// diamond for targets, a drop for your own pins.
class PlacePin extends StatelessWidget {
  const PlacePin({
    super.key,
    required this.shape,
    this.icon,
    this.done = false,
    this.goal = false,
    this.far = false,
  });
  final PinShape shape;
  final IconData? icon;

  /// Visited, or linked.
  final bool done;

  /// The next step of the tracked job is here.
  final bool goal;

  /// Seen from far away: a dot.
  final bool far;

  static Color color(PinShape s) => switch (s) {
    PinShape.place => const Color(0xFF0F8F86),
    PinShape.story => const Color(0xFF5A3FD6),
    PinShape.target => const Color(0xFFE0284A),
    PinShape.mine => const Color(0xFFF08A00),
  };

  @override
  Widget build(BuildContext context) {
    final c = color(shape);
    const white = Color(0xFFFFFFFF);
    const shadow = [BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 2))];
    if (goal) {
      return Center(
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Hue.brass,
            border: Border.all(color: Hue.ink, width: 3),
            boxShadow: shadow,
          ),
          child: const Icon(Icons.star_sharp, size: 23, color: Hue.ink),
        ),
      );
    }
    if (far) {
      return Center(
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: white, width: 2),
            boxShadow: shadow,
          ),
        ),
      );
    }
    final body = switch (shape) {
      PinShape.target => ShapeDecoration(
        color: done ? white : c,
        shadows: shadow,
        shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: done ? c : white, width: 2),
        ),
      ),
      PinShape.story => ShapeDecoration(
        color: c,
        shadows: shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: white, width: 2),
        ),
      ),
      _ => ShapeDecoration(
        color: done || shape == PinShape.mine ? c : white,
        shadows: shadow,
        shape: CircleBorder(side: BorderSide(color: done || shape == PinShape.mine ? white : c, width: 2)),
      ),
    };
    final solid = switch (shape) {
      PinShape.target => !done,
      PinShape.story || PinShape.mine => true,
      PinShape.place => done,
    };
    return Center(
      child: Container(
        width: 26,
        height: 26,
        decoration: body,
        child: Icon(icon ?? Icons.push_pin_sharp, size: 14.5, color: solid ? white : c),
      ),
    );
  }
}

/// The chosen place: its picture in a drop that points at the spot.
class PickedPin extends StatelessWidget {
  const PickedPin({super.key, required this.color, this.place, this.icon});
  final Color color;
  final String? place;
  final IconData? icon;

  static const box = Size(66, 80);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.bottomCenter, child: child),
    child: CustomPaint(
      painter: _DropPainter(color),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 7, 7, 21),
        child: ClipOval(
          child: place == null
              ? ColoredBox(
                  color: const Color(0xFFFFFFFF),
                  child: Icon(icon ?? Icons.push_pin_sharp, color: color, size: 27),
                )
              : Pic(Art.place(place!)),
        ),
      ),
    ),
  );
}

class _DropPainter extends CustomPainter {
  _DropPainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2 - 2, m = Offset(s.width / 2, r + 2);
    final path = Path()
      ..addOval(Rect.fromCircle(center: m, radius: r))
      ..addPath(
        Path()
          ..moveTo(m.dx - 11, m.dy + r - 4)
          ..lineTo(m.dx, s.height)
          ..lineTo(m.dx + 11, m.dy + r - 4)
          ..close(),
        Offset.zero,
      );
    c
      ..drawShadow(path, const Color(0xFF000000), 5, false)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DropPainter o) => o.color != color;
}

/// You, with a soft ring.
class HereMark extends StatelessWidget {
  const HereMark({super.key, this.color = const Color(0xFF1463E0), this.course});
  final Color color;

  /// Where you are heading, in degrees from the top of the screen.
  final double? course;
  static const box = Size(46, 46);
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _HerePainter(color, course));
}

class _HerePainter extends CustomPainter {
  _HerePainter(this.color, this.course);
  final Color color;
  final double? course;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    c
      ..drawCircle(m, 22, Paint()..color = color.withValues(alpha: .20))
      ..drawCircle(m, 10.5, Paint()..color = const Color(0xFFFFFFFF))
      ..drawCircle(m, 7.5, Paint()..color = color);
    if (course case final deg?) {
      c
        ..save()
        ..translate(m.dx, m.dy)
        ..rotate(deg * math.pi / 180)
        ..drawPath(
          Path()
            ..addPolygon(const [Offset(0, -22), Offset(7.5, -12), Offset(0, -14.5), Offset(-7.5, -12)], true),
          Paint()..color = color,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_HerePainter o) => o.color != color || o.course != course;
}

IconData placeIcon(Place p) => p.fictional
    ? Icons.bolt_sharp
    : switch (p.kind) {
        'Viewpoint' => Icons.landscape_sharp,
        'Park' || 'Garden' => Icons.park_sharp,
        'Museum' => Icons.museum_sharp,
        'Street art' => Icons.brush_sharp,
        'Street' => Icons.signpost_sharp,
        'Beach' => Icons.waves_sharp,
        'Trail' => Icons.hiking_sharp,
        _ => Icons.account_balance_sharp,
      };

/// A vehicle on the move, on any map. Shows the real model.
class CarMark extends StatelessWidget {
  const CarMark(this.vehicle, {super.key, this.color = const Color(0xFFFFB31A), this.flip = false});
  final String vehicle;
  final Color color;

  /// Drives to the left.
  final bool flip;

  static const box = Size(62, 62);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: Border.all(color: const Color(0xFFFFFFFF), width: 3),
      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: Transform.flip(
        flipX: flip,
        child: Pic(Art.car(vehicle, 120), fit: BoxFit.contain),
      ),
    ),
  );
}

/// Tells how tall a card is, so the map can keep clear of it.
class Measured extends StatefulWidget {
  const Measured({super.key, required this.onHeight, required this.child});
  final ValueChanged<double> onHeight;
  final Widget child;
  @override
  State<Measured> createState() => _MeasuredState();
}

class _MeasuredState extends State<Measured> {
  double _last = -1;
  void _look() {
    if (!mounted) return;
    final h = context.size?.height ?? 0;
    if ((h - _last).abs() < 1) return;
    _last = h;
    widget.onHeight(h);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _look());
        return false;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}
