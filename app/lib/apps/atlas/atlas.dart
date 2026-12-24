import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/vehicles.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/routes.dart';
import '../../design/city_map.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

typedef _Target = ({String id, String name, String kind, String note, Spot at, bool fictional, bool pin});

String distanceText(double m) =>
    m < 1000 ? '${(m / 10).round() * 10} m' : '${(m / 1000).toStringAsFixed(1)} km';

class AtlasApp extends ConsumerStatefulWidget {
  const AtlasApp({super.key, this.place, this.lat, this.lon});
  final String? place;
  final double? lat, lon;
  @override
  ConsumerState<AtlasApp> createState() => _AtlasAppState();
}

class _AtlasAppState extends ConsumerState<AtlasApp> {
  final _map = CityMapController();
  String? _picked;
  Spot? _loose;
  bool _route = false, _tilted = false;
  final _off = <String>{};

  @override
  void initState() {
    super.initState();
    _picked = widget.place;
    if (widget.lat != null && widget.lon != null) _loose = (lat: widget.lat!, lon: widget.lon!);
  }

  _Target? _target(Map<String, Map<String, Object?>> pins) {
    if (placeById[_picked] case final p?) {
      return (
        id: p.id,
        name: p.name,
        kind: p.kind,
        note: p.note,
        at: (lat: p.lat, lon: p.lon),
        fictional: p.fictional,
        pin: false,
      );
    }
    if (pins[_picked] case final p?) {
      return (
        id: _picked!,
        name: p['name']! as String,
        kind: 'Your pin',
        note: '',
        at: (lat: (p['lat']! as num).toDouble(), lon: (p['lon']! as num).toDouble()),
        fictional: false,
        pin: true,
      );
    }
    if (_loose case final s?) {
      return (
        id: '',
        name: 'Dropped point',
        kind: '${s.lat.toStringAsFixed(5)}, ${s.lon.toStringAsFixed(5)}',
        note: '',
        at: s,
        fictional: false,
        pin: false,
      );
    }
    return null;
  }

  void _pick(String? id, {Spot? move, Spot? loose}) {
    ref.tick();
    setState(() {
      _picked = id;
      _loose = loose;
      _route = false;
    });
    if (move != null) _map.move((lat: move.lat - .004, lon: move.lon));
  }

  Future<void> _savePin(Spot s, {String? id, String? name}) async {
    final c = TextEditingController(text: name);
    final text = await showInkSheet<String>(
      context,
      color: Hue.rose,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(id == null ? 'Name this pin' : 'Rename pin', style: Type.display(24)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            maxLength: 40,
            style: Type.body(17),
            decoration: inkField('Good coffee'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          InkButton('Save', color: Hue.rose, wide: true, onTap: () => Navigator.pop(ctx, c.text)),
        ],
      ),
    );
    if (text == null || !mounted) return;
    final key = id ?? Game.newId();
    await ref.read(docsProvider('pins').notifier).put(key, {
      'name': text.trim().isEmpty ? 'Pin' : text.trim(),
      'lat': s.lat,
      'lon': s.lon,
    });
    _pick(key);
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), pins = ref.watch(docsProvider('pins'));
    final pos = ref.watch(positionProvider), prefs = ref.watch(prefsProvider);
    final moving = pos.travel != null || w.activeDelivery != null;
    final now = moving ? ref.watch(tickProvider) : ref.read(clockProvider)();
    final here = prefs.realPosition
        ? (pos.fix == null ? null : (lat: pos.fix!.lat, lon: pos.fix!.lon))
        : pos.simAt(now);
    final target = _target(pins);
    final op = operationById[w.tracked], stepPlace = op == null ? null : w.currentStep(op)?.place;
    final way = _route && pos.travel == null && target != null && here != null
        ? ref.watch(routeProvider((from: here, to: target.at, drive: false)))
        : null;
    final drop = w.activeDelivery;
    final dropWay = drop == null
        ? null
        : ref.watch(
            routeProvider((
              from: (lat: depot.lat, lon: depot.lon),
              to: (lat: drop.lat, lon: drop.lon),
              drive: true,
            )),
          );
    final photos = ref.watch(docsProvider('photos'));

    final marks = <MapMark>[
      if (!_off.contains('photos'))
        for (final e in photos.entries)
          if (e.value['lat'] case final num lat)
            MapMark(
              (lat: lat.toDouble(), lon: (e.value['lon']! as num).toDouble()),
              (_) => const Icon(Icons.photo_sharp, size: 18, color: Hue.brass),
              size: const Size(30, 30),
              label: 'Photo',
              onTap: () => context.push('/app/roll/${e.key}'),
            ),
      for (final p in places)
        if (p.id != _picked && !_off.contains(p.fictional ? 'story' : 'landmarks'))
          MapMark(
            (lat: p.lat, lon: p.lon),
            (z) => PlacePin(
              p.name,
              icon: placeIcon(p),
              color: p.id == stepPlace
                  ? Hue.flare
                  : p.fictional
                  ? Hue.dusk
                  : Hue.tide,
              done: w.visited.containsKey(p.id) || p.id == stepPlace,
              named: z > 14 || p.id == stepPlace,
            ),
            size: PlacePin.box,
            label: p.name,
            onTap: () => _pick(p.id, move: (lat: p.lat, lon: p.lon)),
          ),
      if (!_off.contains('pins'))
        for (final e in pins.entries)
          if (e.key != _picked)
            MapMark(
              (lat: (e.value['lat']! as num).toDouble(), lon: (e.value['lon']! as num).toDouble()),
              (z) => PlacePin(e.value['name']! as String, color: Hue.rose, named: z > 13, done: true),
              size: PlacePin.box,
              label: e.value['name']! as String,
              onTap: () => _pick(e.key),
            ),
      if (target != null)
        MapMark(
          target.at,
          (_) => PlacePin(
            target.name,
            big: true,
            done: true,
            color: target.pin
                ? Hue.rose
                : target.fictional
                ? Hue.dusk
                : Hue.tide,
            icon: placeById[target.id] == null ? null : placeIcon(placeById[target.id]!),
          ),
          size: PlacePin.box,
        ),
      if (dropWay != null)
        MapMark(
          dropWay.along(drop!.progress(now)),
          (_) => Container(
            decoration: BoxDecoration(
              color: Hue.brass,
              border: Border.all(color: Hue.ink, width: 3),
            ),
            child: const Icon(Icons.local_shipping_sharp, size: 22, color: Hue.ink),
          ),
          size: const Size(38, 34),
          label: 'Your delivery',
          onTap: () => context.push('/app/wheels'),
        ),
      if (here != null)
        MapMark(
          here,
          (_) => CustomPaint(painter: _HerePainter(prefs.realPosition)),
          size: const Size(40, 40),
        ),
    ];

    return ColoredBox(
      color: Hue.ink,
      child: Stack(
        children: [
          Positioned.fill(
            child: CityMap(
              controller: _map,
              centre: target?.at ?? here ?? (lat: cityCentre.lat, lon: cityCentre.lon),
              zoom: target == null ? 12.6 : 14.2,
              marks: marks,
              lines: [
                if (dropWay != null) MapLine(dropWay.after(drop!.progress(now)), Hue.brass, width: 4),
                if (pos.travel case final t?) MapLine(t.route.after(t.at(now)), Hue.tide),
                if (way != null) MapLine(way.points, Hue.paper, width: 6),
              ],
              onTap: (_) => _pick(null),
              onHold: (s) => _pick(null, loose: s),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  for (final (id, label, color) in const [
                    ('landmarks', 'Landmarks', Hue.tide),
                    ('story', 'Story', Hue.dusk),
                    ('pins', 'Pins', Hue.rose),
                    ('photos', 'Photos', Hue.brass),
                  ])
                    _Chip(
                      label,
                      color,
                      on: !_off.contains(id),
                      onTap: () => setState(() => _off.contains(id) ? _off.remove(id) : _off.add(id)),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: 62,
            child: Column(
              children: [
                _Tool(
                  Icons.my_location_sharp,
                  'Centre on me',
                  on: false,
                  onTap: () {
                    if (here != null) return _map.move(here, zoom: 14.5);
                    say(context, pos.problem ?? 'Looking for your position');
                  },
                ),
                _Tool(
                  Icons.view_in_ar_sharp,
                  'Tilt the map',
                  on: _tilted,
                  onTap: () {
                    setState(() => _tilted = !_tilted);
                    _map.tilt(_tilted);
                  },
                ),
                _Tool(
                  prefs.realPosition ? Icons.satellite_alt_sharp : Icons.directions_walk_sharp,
                  prefs.realPosition ? 'Using real position' : 'Using simulated position',
                  on: prefs.realPosition,
                  onTap: () => _mode(prefs.realPosition),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: pos.travel != null
                ? _TravelCard(pos.travel!, now)
                : target == null
                ? _Hint(
                    real: prefs.realPosition,
                    problem: prefs.realPosition && here == null
                        ? pos.problem ?? 'Looking for your position'
                        : null,
                  )
                : _Card(
                    target,
                    w: w,
                    here: here,
                    way: way,
                    onClose: () => _pick(null),
                    onRoute: () {
                      setState(() => _route = !_route);
                      if (_route && here != null) _map.fit([here, target.at]);
                    },
                    onSave: () => _savePin(target.at),
                    onRename: () => _savePin(target.at, id: target.id, name: target.name),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _mode(bool real) async {
    final prefs = ref.read(prefsProvider.notifier);
    if (real) {
      await prefs.set('realPosition', false);
      if (mounted) say(context, 'Walking the story city again');
      return;
    }
    await prefs.set('realPosition', true);
    final ok = await ref.read(positionProvider.notifier).startReal();
    if (!mounted) return;
    if (ok) {
      say(context, 'Using this phone\'s position');
    } else {
      final why = ref.read(positionProvider).problem;
      await prefs.set('realPosition', false);
      if (mounted) say(context, why);
    }
  }
}

class _HerePainter extends CustomPainter {
  _HerePainter(this.real);
  final bool real;
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      c.drawCircle(m + Offset(math.cos(a), math.sin(a)) * 16, 1.8, Paint()..color = Hue.paper);
    }
    c.drawCircle(m + const Offset(2, 2), 9, Paint()..color = Hue.ink);
    c.drawCircle(m, 9, Paint()..color = Hue.paper);
    c.drawCircle(m, 5.5, Paint()..color = real ? Hue.leaf : Hue.flare);
  }

  @override
  bool shouldRepaint(_HerePainter o) => o.real != real;
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.color, {required this.on, required this.onTap});
  final String label;
  final Color color;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    toggled: on,
    enabled: true,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: on ? color : Hue.ink,
            border: Border.all(color: color, width: 2),
          ),
          child: Text(label, style: Type.strong(13.5, on ? Hue.ink : color)),
        ),
      ),
    ),
  );
}

class _Tool extends StatelessWidget {
  const _Tool(this.icon, this.name, {required this.on, required this.onTap});
  final IconData icon;
  final String name;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ColoredBox(
      color: on ? Hue.paper : Hue.ink,
      child: IconTap(icon, name, onTap: onTap, color: on ? Hue.ink : Hue.paper, size: 23),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.real, this.problem});
  final bool real;
  final String? problem;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          color: Hue.ink,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            problem ?? 'Hold anywhere to drop a pin',
            textAlign: TextAlign.center,
            style: Type.body(14, problem == null ? Hue.mute : Hue.brass),
          ),
        ),
      ),
    ),
  );
}

class _TravelCard extends ConsumerWidget {
  const _TravelCard(this.t, this.now);
  final Travel t;
  final DateTime now;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = t.end.difference(now);
    final v = vehicleById[ref.watch(worldProvider).riding];
    return Container(
      decoration: const BoxDecoration(
        color: Hue.ink2,
        border: Border(top: BorderSide(color: Hue.tide, width: 5)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'To ${placeById[t.place]?.name ?? 'your pin'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.display(20),
                ),
              ),
              const SimTag(),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${v == null ? 'On foot' : 'On the ${v.name}'}, ${distanceText(t.route.metres * (1 - t.at(now)))} left, ${mmss(left.isNegative ? Duration.zero : left)}',
            style: Type.body(14.5, Hue.mute),
          ),
          const SizedBox(height: 10),
          Meter(t.at(now), color: Hue.tide, height: 14),
          const SizedBox(height: 14),
          InkButton(
            'Stop here',
            quiet: true,
            color: Hue.line,
            onTap: ref.read(positionProvider.notifier).cancelTravel,
          ),
        ],
      ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card(
    this.t, {
    required this.w,
    required this.here,
    required this.way,
    required this.onClose,
    required this.onRoute,
    required this.onSave,
    required this.onRename,
  });
  final _Target t;
  final World w;
  final Spot? here;
  final StreetRoute? way;
  final VoidCallback onClose, onRoute, onSave, onRename;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.read(worldProvider.notifier), pos = ref.read(positionProvider.notifier);
    final real = ref.watch(prefsProvider).realPosition;
    final d = here == null ? null : metresBetween(here!.lat, here!.lon, t.at.lat, t.at.lon);
    final op = operationById[w.tracked], step = op == null ? null : w.currentStep(op);
    final place = placeById[t.id];
    final near = d != null && d <= game.checkInRange;
    final color = t.pin
        ? Hue.rose
        : t.fictional
        ? Hue.dusk
        : Hue.tide;
    final last = w.visited[t.id];
    return Container(
      decoration: BoxDecoration(
        color: Hue.ink2,
        border: Border(top: BorderSide(color: color, width: 5)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Type.display(22)),
              ),
              if (t.fictional) const SimTag(),
              IconTap(Icons.close_sharp, 'Close', onTap: onClose),
            ],
          ),
          Text(
            [
              t.kind,
              if (d != null) '${distanceText(d)} away',
              if (last != null) 'visited ${ago(last, game.now)} ago',
            ].join(', '),
            style: Type.body(14, Hue.mute),
          ),
          if (t.note.isNotEmpty) ...[const SizedBox(height: 6), Text(t.note, style: Type.body(15))],
          if (step?.place == t.id && op != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => context.push('/app/ops/${op.id}'),
              child: Text('Job: ${step!.text}', style: Type.strong(14.5, Hue.flare)),
            ),
          ],
          if (way != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.directions_walk_sharp, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${distanceText(way!.metres)} on foot, ${(way!.metres / 78).ceil()} min',
                    style: Type.strong(15),
                  ),
                ),
                if (real)
                  InkButton(
                    'Turn by turn',
                    quiet: true,
                    color: Hue.tide,
                    onTap: () async {
                      // Hands over to the system's own maps app.
                      final ok = await launchUrl(
                        Uri.https('maps.apple.com', '/', {'daddr': '${t.at.lat},${t.at.lon}', 'dirflg': 'w'}),
                        mode: LaunchMode.externalApplication,
                      );
                      if (!ok && context.mounted) say(context, 'No maps app answered');
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                if (real && place != null && !place.fictional)
                  _gap(
                    InkButton(
                      near ? 'Check in' : 'Get closer to check in',
                      icon: Icons.check_sharp,
                      color: color,
                      onTap: near
                          ? () async {
                              final m = await game.visit(place, sim: false);
                              if (context.mounted) say(context, m ?? 'Checked in at ${place.name}');
                            }
                          : null,
                    ),
                  )
                else if (d != null && d > 40)
                  _gap(
                    InkButton(
                      'Travel, ${pos.secondsTo(t.at.lat, t.at.lon)} s',
                      icon: Icons.two_wheeler_sharp,
                      color: color,
                      onTap: () => pos.travelTo(t.at.lat, t.at.lon, place: place?.id),
                    ),
                  )
                else if (place != null)
                  _gap(
                    InkButton(
                      'Check in',
                      icon: Icons.check_sharp,
                      color: color,
                      onTap: () async {
                        final m = await game.visit(place, sim: true);
                        if (context.mounted) say(context, m ?? 'Checked in at ${place.name}');
                      },
                    ),
                  ),
                if (here != null)
                  _gap(
                    InkButton(
                      way == null ? 'Route' : 'Hide route',
                      icon: Icons.route_sharp,
                      quiet: true,
                      color: Hue.line,
                      onTap: onRoute,
                    ),
                  ),
                if (w.canOpen('wheels') && w.activeDelivery == null)
                  _gap(
                    InkButton(
                      'Send a vehicle',
                      icon: Icons.local_shipping_sharp,
                      quiet: true,
                      color: Hue.line,
                      onTap: () => context.push(
                        '/app/wheels/send?lat=${t.at.lat}&lon=${t.at.lon}&dest=${t.id.isEmpty ? 'point' : t.id}',
                      ),
                    ),
                  ),
                if (t.pin) ...[
                  _gap(InkButton('Rename', quiet: true, color: Hue.line, onTap: onRename)),
                  _gap(
                    InkButton(
                      'Delete',
                      quiet: true,
                      color: Hue.line,
                      onTap: () async {
                        if (await confirm(context, 'Delete this pin?', '"${t.name}" goes away.', 'Delete')) {
                          await ref.read(docsProvider('pins').notifier).remove(t.id);
                          onClose();
                        }
                      },
                    ),
                  ),
                ] else if (place == null)
                  _gap(InkButton('Save pin', quiet: true, color: Hue.line, onTap: onSave)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gap(Widget w) => Padding(padding: const EdgeInsets.only(right: 8), child: w);
}
