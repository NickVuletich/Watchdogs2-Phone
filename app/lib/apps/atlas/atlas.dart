import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/content/entities.dart';
import '../../core/content/operations.dart';
import '../../core/content/places.dart';
import '../../core/content/vehicles.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/alerts.dart';
import '../../core/services/game.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/rides.dart';
import '../../core/services/routes.dart';
import '../../design/city_map.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

typedef _Target = ({String id, String name, String kind, String note, Spot at, bool fictional, bool pin});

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
  double _covered = 0;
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
    if (move != null) _map.move(move);
  }

  Future<void> _savePin(Spot s, {String? id, String? name}) async {
    final c = TextEditingController(text: name);
    final text = await showInkSheet<String>(
      context,
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(id == null ? 'Name this pin' : 'Rename pin', style: Look.of(ctx).title(26)),
          const SizedBox(height: 14),
          TextField(
            controller: c,
            autofocus: true,
            maxLength: 40,
            style: Type.body(17),
            decoration: inkField(ctx, 'Good coffee'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          const SizedBox(height: 6),
          InkButton('Save', wide: true, onTap: () => Navigator.pop(ctx, c.text)),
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

  void _locate(Spot? here) {
    if (here != null) return _map.move(here, zoom: 14.8);
    say(context, ref.read(positionProvider).problem ?? 'Looking for your position');
  }

  Future<void> _search(BuildContext context, Spot? here) async {
    final id = await showInkSheet<String>(context, (_) => _Search(here));
    if (id == null || !mounted) return;
    final pin = ref.read(docsProvider('pins'))[id], p = placeById[id];
    _pick(
      id,
      move: p != null
          ? (lat: p.lat, lon: p.lon)
          : pin == null
          ? null
          : (lat: (pin['lat']! as num).toDouble(), lon: (pin['lon']! as num).toDouble()),
    );
  }

  Future<void> _layers(BuildContext context) => showInkSheet<void>(
    context,
    (c) => StatefulBuilder(
      builder: (c, redraw) => Consumer(
        builder: (c, ref, _) {
          final prefs = ref.watch(prefsProvider);
          Widget layer(String id, String name, PinShape? shape, IconData icon) => Row(
            children: [
              SizedBox(
                width: 40,
                child: shape == null
                    ? const Icon(Icons.photo_sharp, size: 24, color: Color(0xFF7A5A00))
                    : PlacePin(shape: shape, icon: icon, done: shape == PinShape.place),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkSwitch(
                  name,
                  value: !_off.contains(id),
                  onChanged: (on) {
                    setState(() => on ? _off.remove(id) : _off.add(id));
                    redraw(() {});
                  },
                ),
              ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Map layers', style: Look.of(c).title(26)),
              const SizedBox(height: 8),
              layer('landmarks', 'Landmarks', PinShape.place, Icons.account_balance_sharp),
              layer('story', 'Story', PinShape.story, Icons.bolt_sharp),
              layer('targets', 'Targets', PinShape.target, Icons.radar_sharp),
              layer('pins', 'Pins', PinShape.mine, Icons.push_pin_sharp),
              layer('photos', 'Photos', null, Icons.photo_sharp),
              const Heading('View', top: 14),
              InkSwitch(
                'Night colours',
                value: prefs.mapNight,
                onChanged: (on) => ref.read(prefsProvider.notifier).set('mapNight', on),
              ),
              InkSwitch(
                'Tilt the map',
                about: 'Shows the buildings from the side.',
                value: _tilted,
                onChanged: (on) {
                  setState(() => _tilted = on);
                  redraw(() {});
                  _map.tilt(on);
                },
              ),
              InkSwitch(
                'Use my real position',
                about: prefs.realPosition
                    ? 'Check in by being there.'
                    : 'Off: you walk a simulated city from here.',
                value: prefs.realPosition,
                onChanged: (_) => _mode(prefs.realPosition),
              ),
            ],
          );
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final night = ref.watch(prefsProvider.select((p) => p.mapNight));
    return Themed(
      look: night ? _nightLook : looks['atlas']!,
      child: Builder(builder: (context) => _page(context, night)),
    );
  }

  Widget _page(BuildContext context, bool night) {
    final l = Look.of(context);
    final w = ref.watch(worldProvider), pins = ref.watch(docsProvider('pins'));
    final pos = ref.watch(positionProvider), prefs = ref.watch(prefsProvider);
    final ride = prefs.realPosition ? null : ref.watch(rideProvider), desk = ref.read(rideDeskProvider);
    final moving = pos.travel != null || w.activeDelivery != null || ride != null;
    final now = moving ? ref.watch(tickProvider) : ref.read(clockProvider)();
    final fix = pos.fix, area = ref.watch(mapPackProvider).value?.area ?? cityArea;
    // A real position can be anywhere in the world, the map cannot.
    final away = prefs.realPosition && fix != null && !shows(area, (lat: fix.lat, lon: fix.lon));
    final here = prefs.realPosition
        ? (fix == null ? null : (lat: fix.lat, lon: fix.lon))
        : ride != null
        ? desk.whereIs(ride, now)
        : pos.simAt(now);
    final target = _target(pins);
    final op = operationById[w.tracked], step = op == null ? null : w.currentStep(op);
    final goal = placeById[step?.place];
    final way = _route && pos.travel == null && target != null && here != null && !away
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
    final line = night ? const Color(0xFF7DB2FF) : l.accent;

    final marks = <MapMark>[
      if (!_off.contains('photos'))
        for (final e in photos.entries)
          if (e.value['lat'] case final num lat)
            MapMark(
              (lat: lat.toDouble(), lon: (e.value['lon']! as num).toDouble()),
              (z) => z < 13.4 ? const SizedBox() : const _PhotoMark(),
              label: 'Photo',
              onTap: () => context.push('/app/roll/${e.key}'),
            ),
      if (!_off.contains('targets'))
        for (final e in entities)
          if (placeById[e.place] case final p? when p.id != _picked)
            MapMark(
              _beside(p, e),
              (z) => z < 13.2
                  ? const SizedBox()
                  : PlacePin(
                      shape: PinShape.target,
                      icon: Icons.radar_sharp,
                      done: w.nodes.containsKey(e.id),
                    ),
              title: w.scanned.contains(e.id) ? e.name : null,
              titleFrom: 14.8,
              label: w.scanned.contains(e.id) ? 'Target: ${e.name}' : 'Unknown target near ${p.name}',
              onTap: () => context.push('/app/ops/targets/${e.id}'),
            ),
      for (final p in places)
        if (p.id != _picked && (p.id == goal?.id || !_off.contains(p.fictional ? 'story' : 'landmarks')))
          MapMark(
            (lat: p.lat, lon: p.lon),
            (z) => PlacePin(
              shape: p.fictional ? PinShape.story : PinShape.place,
              icon: placeIcon(p),
              goal: p.id == goal?.id,
              done: w.visited.containsKey(p.id),
              far: z < 12.2,
            ),
            title: p.name,
            titleFrom: p.id == goal?.id ? 0 : 12.6,
            below: p.id == goal?.id ? 22 : 15,
            rank: p.id == goal?.id
                ? 8
                : p.fictional
                ? 3
                : 2,
            label: p.name,
            onTap: () => _pick(p.id, move: (lat: p.lat, lon: p.lon)),
          ),
      if (!_off.contains('pins'))
        for (final e in pins.entries)
          if (e.key != _picked)
            MapMark(
              (lat: (e.value['lat']! as num).toDouble(), lon: (e.value['lon']! as num).toDouble()),
              (z) => PlacePin(shape: PinShape.mine, far: z < 12.2),
              title: e.value['name']! as String,
              titleFrom: 12.6,
              rank: 4,
              label: e.value['name']! as String,
              onTap: () => _pick(e.key),
            ),
      if (dropWay != null)
        MapMark(
          dropWay.along(drop!.progress(now)),
          (_) => CarMark(drop.vehicle, color: const Color(0xFF55EDC0)),
          size: CarMark.box,
          label: 'Your delivery',
          onTap: () => context.push('/app/wheels'),
        ),
      if (ride != null)
        MapMark(
          here!,
          (_) => CarMark(ride.vehicle ?? loanCar),
          size: CarMark.box,
          label: 'Your ride',
          onTap: () => context.push('/app/driver'),
        )
      else if (here != null && !away)
        MapMark(
          here,
          (_) => HereMark(
            color: prefs.realPosition ? const Color(0xFF12924F) : line,
            course: prefs.realPosition && fix?.course != null ? fix!.course! - _map.turn : null,
          ),
          size: HereMark.box,
        ),
      if (target != null)
        MapMark(
          target.at,
          (_) => PickedPin(
            key: ValueKey(target.id),
            color: PlacePin.color(
              target.pin || target.id.isEmpty
                  ? PinShape.mine
                  : target.fictional
                  ? PinShape.story
                  : PinShape.place,
            ),
            place: placeById[target.id]?.id,
          ),
          size: PickedPin.box,
          align: Alignment.bottomCenter,
        ),
    ];

    final Widget foot;
    if (pos.travel != null) {
      foot = _TravelCard(pos.travel!, now);
    } else if (target != null) {
      foot = _Card(
        target,
        w: w,
        here: here,
        way: way,
        onClose: () => _pick(null),
        onRoute: () {
          setState(() => _route = !_route);
          // The card grows by a line first, then the free part is known.
          if (_route && here != null) {
            Timer(const Duration(milliseconds: 60), () {
              if (!mounted) return;
              final r = ref.read(routeProvider((from: here, to: target.at, drive: false)));
              _map.fit([here, target.at, ...?r?.points]);
            });
          }
        },
        onSave: () => _savePin(target.at),
        onRename: () => _savePin(target.at, id: target.id, name: target.name),
      );
    } else if (prefs.realPosition && here == null) {
      foot = _Bar(Icons.location_off_sharp, pos.problem ?? 'Looking for your position');
    } else if (away) {
      foot = _Bar(
        Icons.travel_explore_sharp,
        'You are outside this map',
        about:
            '${distanceText(metresBetween(here!.lat, here.lon, cityCentre.lat, cityCentre.lon))} from San Francisco',
        onTap: () => unawaited(_outside(context)),
      );
    } else if (prefs.realPosition && fix!.accuracy > 250) {
      foot = _Bar(
        Icons.blur_on_sharp,
        'Your position is only approximate',
        about: 'Within ${distanceText(fix.accuracy)}. Precise Location is a switch in the system settings.',
        onTap: Geolocator.openAppSettings,
      );
    } else if (goal != null && op != null) {
      foot = _Bar(
        Icons.star_sharp,
        step!.text,
        about: [
          op.name,
          if (here != null) distanceText(metresBetween(here.lat, here.lon, goal.lat, goal.lon)),
        ].join(', '),
        onTap: () => _pick(goal.id, move: (lat: goal.lat, lon: goal.lon)),
      );
    } else {
      foot = const _Bar(Icons.push_pin_sharp, 'Hold anywhere to drop a pin');
    }

    return ColoredBox(
      color: l.ground,
      child: Stack(
        children: [
          Positioned.fill(
            child: CityMap(
              controller: _map,
              night: night,
              padding: EdgeInsets.only(top: 70, bottom: _covered),
              centre: target?.at ?? (away ? null : here) ?? (lat: cityCentre.lat, lon: cityCentre.lon),
              zoom: target == null ? 12.7 : 14.6,
              marks: marks,
              lines: [
                if (dropWay != null)
                  MapLine(dropWay.after(drop!.progress(now)), const Color(0xFF0FA47A), width: 4),
                if (pos.travel case final t?) MapLine(t.route.after(t.at(now)), line, width: 6),
                if (ride != null) MapLine(desk.ahead(ride, now), const Color(0xFFF08A00), width: 6),
                if (way != null) MapLine(way.points, line, width: 6),
              ],
              onTap: (_) => _pick(null),
              onHold: (s) => _pick(null, loose: s),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 10,
            child: _SearchBar(
              onTap: () => _search(context, here),
              onLayers: () => _layers(context),
              hidden: _off.length,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: ListenableBuilder(
                    listenable: _map,
                    builder: (context, _) => Column(
                      children: [
                        if (_map.turn.abs() > 1)
                          _Round(
                            Icons.navigation_sharp,
                            'North up',
                            turn: -_map.turn,
                            onTap: () {
                              _map.north();
                              setState(() => _tilted = false);
                            },
                          ),
                        if (way != null)
                          _Round(Icons.route_sharp, 'Show the whole route', onTap: () => _map.fit(way.points))
                        else
                          _Round(Icons.zoom_out_map_sharp, 'Show the whole city', onTap: _map.fitAll),
                        _Round(
                          Icons.my_location_sharp,
                          'Centre on me',
                          onTap: () => away ? unawaited(_outside(context)) : _locate(here),
                        ),
                      ],
                    ),
                  ),
                ),
                Measured(
                  onHeight: (h) => setState(() => _covered = h),
                  child: AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    alignment: Alignment.bottomCenter,
                    curve: Curves.easeOutCubic,
                    child: foot,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What to do with a real position that this map does not show.
  Future<void> _outside(BuildContext context) => showInkSheet<void>(context, (sheet) {
    final l = Look.of(sheet);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('You are outside this map', style: l.title(30)),
        const SizedBox(height: 6),
        Text(
          'It covers San Francisco and works without a connection. You can walk the story city from here, or add a map file of your own area.',
          style: l.body(16),
        ),
        const SizedBox(height: 18),
        InkButton(
          'Walk the story city',
          icon: Icons.directions_walk_sharp,
          wide: true,
          onTap: () {
            Navigator.pop(sheet);
            unawaited(_mode(true));
          },
        ),
        const SizedBox(height: 10),
        InkButton(
          'Add a map of my area',
          icon: Icons.map_sharp,
          wide: true,
          quiet: true,
          onTap: () {
            Navigator.pop(sheet);
            unawaited(context.push('/app/settings/storage'));
          },
        ),
      ],
    );
  });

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

const _nightLook = Look(
  ground: Color(0xFF0E141D),
  surface: Color(0xFF212D3E),
  raised: Color(0xFF314058),
  line: Color(0xFF3A4A62),
  text: Color(0xFFF1F6FB),
  mute: Color(0xFFA0AEC2),
  accent: Color(0xFF7DB2FF),
  weight: 700,
  radius: 14,
  tabs: TabStyle.pill,
);

/// Targets stand around their place, so that each one can be tapped.
Spot _beside(Place p, Entity e) {
  final near = [
    for (final o in entities)
      if (o.place == e.place) o.id,
  ];
  final turn = near.indexOf(e.id) * 2 * math.pi / math.max(3, near.length) + .5;
  return (lat: p.lat + math.sin(turn) * .0021, lon: p.lon + math.cos(turn) * .0027);
}

const _lift = [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 4))];

class _PhotoMark extends StatelessWidget {
  const _PhotoMark();
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 28,
      height: 24,
      decoration: BoxDecoration(
        color: Hue.ink,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFFFFFFFF), width: 2),
        boxShadow: _lift,
      ),
      child: const Icon(Icons.photo_sharp, size: 14, color: Hue.brass),
    ),
  );
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap, required this.onLayers, required this.hidden});
  final VoidCallback onTap, onLayers;
  final int hidden;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Container(
      height: 52,
      decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(26), boxShadow: _lift),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              label: 'Search places',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      const SizedBox(width: 18),
                      Icon(Icons.search_sharp, color: l.mute, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Places, pins, story sites',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: l.body(16, l.mute),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 24, color: l.line),
          IconTap(
            Icons.layers_sharp,
            hidden == 0 ? 'Map layers' : 'Map layers, $hidden hidden',
            color: hidden == 0 ? l.text : l.accent,
            onTap: onLayers,
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round(this.icon, this.name, {required this.onTap, this.turn = 0});
  final IconData icon;
  final String name;
  final VoidCallback onTap;
  final double turn;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: DecoratedBox(
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: _lift),
      child: Transform.rotate(
        angle: turn * math.pi / 180,
        child: IconTap(icon, name, onTap: onTap, fill: Look.of(context).surface, size: 23),
      ),
    ),
  );
}

/// The slim line at the foot when nothing is chosen.
class _Bar extends StatelessWidget {
  const _Bar(this.icon, this.text, {this.about, this.onTap});
  final IconData icon;
  final String text;
  final String? about;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), boxShadow: _lift),
        child: Panel(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          onTap: onTap,
          child: Row(
            children: [
              Icon(icon, size: 22, color: onTap == null ? l.mute : l.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: onTap == null ? l.body(14.5, l.mute) : l.strong(15)),
                    if (about != null) Text(about!, style: l.small(13)),
                  ],
                ),
              ),
              if (onTap != null) Icon(Icons.arrow_forward_sharp, size: 20, color: l.mute),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every place and pin, nearest first.
class _Search extends ConsumerStatefulWidget {
  const _Search(this.here);
  final Spot? here;
  @override
  ConsumerState<_Search> createState() => _SearchState();
}

class _SearchState extends ConsumerState<_Search> {
  String _text = '';

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), here = widget.here, w = ref.watch(worldProvider);
    final pins = ref.watch(docsProvider('pins'));
    double far(double lat, double lon) => here == null ? 0 : metresBetween(here.lat, here.lon, lat, lon);
    final all = [
      for (final e in pins.entries)
        (
          id: e.key,
          name: e.value['name']! as String,
          about: 'Your pin',
          far: far((e.value['lat']! as num).toDouble(), (e.value['lon']! as num).toDouble()),
          place: null as Place?,
        ),
      for (final p in places)
        (
          id: p.id,
          name: p.name,
          about: p.fictional ? 'Story, ${p.kind.toLowerCase()}' : p.kind,
          far: far(p.lat, p.lon),
          place: p,
        ),
    ]..sort((a, b) => a.far.compareTo(b.far));
    final q = _text.trim().toLowerCase();
    final found = [
      for (final e in all)
        if (q.isEmpty || '${e.name} ${e.about}'.toLowerCase().contains(q)) e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          style: Type.body(17),
          textInputAction: TextInputAction.search,
          decoration: inkField(context, 'Search the city', prefix: const Icon(Icons.search_sharp)),
          onChanged: (v) => setState(() => _text = v),
        ),
        const SizedBox(height: 10),
        if (found.isEmpty) Empty('No match', 'Hold the map to drop a pin on a spot of your own.'),
        for (final e in found)
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: () => Navigator.pop(context, e.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 52,
                        child: e.place == null
                            ? ColoredBox(
                                color: PlacePin.color(PinShape.mine),
                                child: const Icon(Icons.push_pin_sharp, color: Hue.ink),
                              )
                            : Pic(Art.place(e.id)),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name, style: l.strong(16)),
                          Text(
                            w.visited.containsKey(e.id) ? '${e.about}, visited' : e.about,
                            style: l.small(13.5),
                          ),
                        ],
                      ),
                    ),
                    if (here != null) Text(distanceText(e.far), style: l.small(14)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The sheet at the foot of the map.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: Look.of(context).surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, -4))],
    ),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    child: child,
  );
}

class _TravelCard extends ConsumerWidget {
  const _TravelCard(this.t, this.now);
  final Travel t;
  final DateTime now;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), left = t.end.difference(now), p = t.at(now);
    final v = vehicleById[ref.watch(worldProvider).riding];
    return _Sheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(mmss(left.isNegative ? Duration.zero : left), style: l.title(36)),
                    const SizedBox(height: 4),
                    Text('To ${placeById[t.place]?.name ?? 'your pin'}', style: l.strong(16)),
                    Text(
                      '${distanceText(t.route.metres * (1 - p))} left, ${v == null ? 'on foot' : 'on the ${v.name}'}',
                      style: l.small(14),
                    ),
                  ],
                ),
              ),
              if (v != null)
                SizedBox(width: 132, height: 80, child: Pic(Art.car(v.id, 100), fit: BoxFit.contain)),
            ],
          ),
          const SizedBox(height: 14),
          Meter(p, height: 6, label: 'Way covered'),
          const SizedBox(height: 14),
          InkButton('Stop here', quiet: true, onTap: ref.read(positionProvider.notifier).cancelTravel),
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

  Future<void> _checkIn(BuildContext context, WidgetRef ref, Place place, {required bool sim}) async {
    final m = await ref.read(worldProvider.notifier).visit(place, sim: sim);
    if (context.mounted) say(context, m ?? 'Checked in at ${place.name}');
  }

  Future<void> _watch(BuildContext context, WidgetRef ref, {required bool on}) async {
    final docs = ref.read(docsProvider('arrivals').notifier), alerts = ref.read(alertsProvider);
    if (!on) {
      await docs.remove(t.id);
      return alerts.leavePlace(t.id);
    }
    final route = placeById.containsKey(t.id) ? '/app/atlas?place=${t.id}' : '/app/atlas';
    final ok = await alerts.watchPlace(t.id, t.name, t.at.lat, t.at.lon, route);
    if (ok) await docs.put(t.id, {'name': t.name});
    if (context.mounted) {
      say(
        context,
        ok ? 'One alert when you get there' : 'Allow notifications and location in the system settings',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final game = ref.read(worldProvider.notifier), pos = ref.read(positionProvider.notifier);
    final real = ref.watch(prefsProvider).realPosition;
    final d = here == null ? null : metresBetween(here!.lat, here!.lon, t.at.lat, t.at.lon);
    final op = operationById[w.tracked], step = op == null ? null : w.currentStep(op);
    final place = placeById[t.id], last = w.visited[t.id];
    final watched = ref.watch(docsProvider('arrivals')).containsKey(t.id);
    final near = d != null && d <= game.checkInRange;
    final here_ = [
      for (final e in entities)
        if (e.place == t.id && t.id.isNotEmpty) e,
    ];

    final Widget? main;
    if (real && place != null && !place.fictional) {
      main = InkButton(
        near ? 'Check in' : 'Get closer to check in',
        icon: Icons.check_sharp,
        wide: true,
        onTap: near ? () => _checkIn(context, ref, place, sim: false) : null,
      );
    } else if (ref.watch(rideProvider) != null) {
      main = InkButton(
        'Back to your ride',
        icon: Icons.local_taxi_sharp,
        wide: true,
        onTap: () => context.push('/app/driver'),
      );
    } else if (d != null && d > 40) {
      main = InkButton(
        'Travel, ${pos.secondsTo(t.at.lat, t.at.lon)} s',
        icon: Icons.two_wheeler_sharp,
        wide: true,
        onTap: () => pos.travelTo(t.at.lat, t.at.lon, place: place?.id),
      );
    } else if (place != null) {
      main = InkButton(
        'Check in',
        icon: Icons.check_sharp,
        wide: true,
        onTap: () => _checkIn(context, ref, place, sim: true),
      );
    } else {
      main = null;
    }

    return _Sheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (place != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 104,
                    height: 104,
                    child: Pic(Art.place(place.id), label: 'Picture of ${place.name}'),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: l.title(22)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        t.fictional ? 'Story, ${t.kind.toLowerCase()}' : t.kind,
                        if (d != null) distanceText(d),
                        if (last != null) 'visited ${agoText(last, game.now)}',
                      ].join(', '),
                      style: l.small(13.5),
                    ),
                    if (t.note.isNotEmpty) ...[const SizedBox(height: 6), Text(t.note, style: l.body(14.5))],
                  ],
                ),
              ),
              IconTap(Icons.close_sharp, 'Close', onTap: onClose, color: l.mute),
            ],
          ),
          if (step?.place == t.id && op != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Panel(
                color: Hue.brass,
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                onTap: () => context.push('/app/ops/${op.id}'),
                child: Row(
                  children: [
                    const Icon(Icons.star_sharp, size: 20, color: Hue.ink),
                    const SizedBox(width: 9),
                    Expanded(child: Text(step!.text, style: Type.strong(14.5, Hue.ink))),
                  ],
                ),
              ),
            ),
          if (here_.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in here_)
                    Semantics(
                      container: true,
                      button: true,
                      child: Material(
                        color: l.raised,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push('/app/ops/targets/${e.id}'),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.radar_sharp,
                                  size: 17,
                                  color: l.light ? PlacePin.color(PinShape.target) : const Color(0xFFFF8597),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    w.scanned.contains(e.id) ? e.name : 'Unknown target',
                                    style: l.strong(14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (way != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  Icon(Icons.directions_walk_sharp, size: 22, color: l.accent),
                  const SizedBox(width: 6),
                  Text('${(way!.metres / 78).ceil()} min', style: l.title(20)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${distanceText(way!.metres)} on foot', style: l.small(14.5))),
                  if (real)
                    InkButton(
                      'Turn by turn',
                      quiet: true,
                      onTap: () async {
                        // Hands over to the system's own maps app.
                        final ok = await launchUrl(
                          Uri.https('maps.apple.com', '/', {
                            'daddr': '${t.at.lat},${t.at.lon}',
                            'dirflg': 'w',
                          }),
                          mode: LaunchMode.externalApplication,
                        );
                        if (!ok && context.mounted) say(context, 'No maps app answered');
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          ?main,
          const SizedBox(height: 10),
          Row(
            children: [
              if (here != null)
                _Act(
                  Icons.route_sharp,
                  way == null ? 'Route' : 'Hide route',
                  on: way != null,
                  onTap: onRoute,
                ),
              if (w.canOpen('wheels') && w.activeDelivery == null)
                _Act(
                  Icons.directions_car_sharp,
                  'Send a car',
                  onTap: () => context.push(
                    '/app/wheels/send?lat=${t.at.lat}&lon=${t.at.lon}&dest=${t.id.isEmpty ? 'point' : t.id}',
                  ),
                ),
              if ((place == null ? t.pin : !place.fictional) && ref.watch(arrivalsHereProvider).value == true)
                _Act(
                  Icons.notifications_active_sharp,
                  watched ? 'Alert is on' : 'Alert me there',
                  on: watched,
                  onTap: () => _watch(context, ref, on: !watched),
                ),
              if (t.pin) ...[
                _Act(Icons.edit_sharp, 'Rename', onTap: onRename),
                _Act(
                  Icons.delete_sharp,
                  'Delete',
                  onTap: () async {
                    if (await confirm(context, 'Delete this pin?', '"${t.name}" goes away.', 'Delete')) {
                      await ref.read(docsProvider('pins').notifier).remove(t.id);
                      onClose();
                    }
                  },
                ),
              ] else if (place == null)
                _Act(Icons.push_pin_sharp, 'Save pin', onTap: onSave),
            ],
          ),
        ],
      ),
    );
  }
}

/// A secondary action: icon over its name.
class _Act extends ConsumerWidget {
  const _Act(this.icon, this.label, {required this.onTap, this.on = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), c = on ? l.accent : l.text;
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ref.tick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ExcludeSemantics(
              child: Column(
                children: [
                  Icon(icon, size: 23, color: c),
                  const SizedBox(height: 4),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Type.body(12.5, c, 560)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
