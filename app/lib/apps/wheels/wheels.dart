import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/places.dart';
import '../../core/content/vehicles.dart';
import '../../core/model/events.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/routes.dart';
import '../../design/city_map.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'turntable.dart';

typedef _Dest = ({String id, String name, double lat, double lon});

String _placeName(WidgetRef ref, String id) => id == 'here'
    ? 'you'
    : placeById[id]?.name ?? ref.read(docsProvider('pins'))[id]?['name'] as String? ?? 'a dropped point';

class WheelsApp extends ConsumerStatefulWidget {
  const WheelsApp({super.key, this.vehicle, this.dest, this.lat, this.lon});

  /// A vehicle id, or 'send' with a destination.
  final String? vehicle;
  final String? dest;
  final double? lat, lon;
  @override
  ConsumerState<WheelsApp> createState() => _WheelsAppState();
}

class _WheelsAppState extends ConsumerState<WheelsApp> {
  late int _tab = widget.vehicle == 'send' ? 1 : 0;
  String _kind = 'All';

  @override
  Widget build(BuildContext context) {
    final one = vehicleById[widget.vehicle];
    if (one != null) return _VehiclePage(one);
    final l = Look.of(context), w = ref.watch(worldProvider), d = w.activeDelivery;
    final sending = widget.vehicle == 'send' && widget.lat != null && widget.lon != null
        ? (
            id: widget.dest ?? 'point',
            name: _placeName(ref, widget.dest ?? ''),
            lat: widget.lat!,
            lon: widget.lon!,
          )
        : null;
    final list = [
      for (final v in vehicles)
        if (_kind == 'All' || (_kind == 'Saved' ? w.favourites.contains(v.id) : v.kind == _kind)) v,
    ];
    return AppPage(
      title: 'Car Delivery',
      sim: true,
      tabs: ['Showroom', 'Garage ${w.garage.length}', 'Deliveries'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: Column(
        children: [
          if (d != null && _tab != 2) _Strip(d, onTap: () => setState(() => _tab = 2)),
          Expanded(
            child: switch (_tab) {
              0 => ListView(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 30),
                children: [
                  _Kinds(value: _kind, onPick: (k) => setState(() => _kind = k)),
                  const SizedBox(height: 8),
                  if (list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Empty('Nothing saved', 'Use the star on a vehicle to keep it here.'),
                    ),
                  for (final v in list) _Bay(v, w),
                ],
              ),
              1 => ListView(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 30),
                children: [
                  if (sending != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                      child: Text('Choose what to send to ${sending.name}', style: l.title(19, l.accent)),
                    ),
                  for (final v in vehicles)
                    if (w.garage.contains(v.id)) _Bay(v, w, sendTo: sending),
                ],
              ),
              _ => _Deliveries(w, d),
            },
          ),
        ],
      ),
    );
  }
}

/// The categories as leaning panels, each with a vehicle in it.
class _Kinds extends ConsumerWidget {
  const _Kinds({required this.value, required this.onPick});
  final String value;
  final ValueChanged<String> onPick;

  static const _sample = {
    'All': ('bleed', 90),
    'Two wheels': ('courier', 130),
    'City': ('margin', 130),
    'Work': ('platen', 130),
    'Fast': ('kerning', 130),
    'Saved': ('', 0),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          for (final k in ['All', ...vehicleKinds, 'Saved'])
            Semantics(
              container: true,
              button: true,
              selected: k == value,
              label: k,
              onTap: () => onPick(k),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  ref.tick();
                  onPick(k);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 122,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: ShapeDecoration(
                    color: k == value ? l.accent : l.surface,
                    shape: const SlantBorder(16),
                  ),
                  child: ClipPath(
                    clipper: const ShapeBorderClipper(shape: SlantBorder(16)),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 14,
                          right: 4,
                          top: 9,
                          height: 50,
                          child: k == 'Saved'
                              ? Icon(Icons.star_sharp, size: 38, color: k == value ? Hue.ink : l.mute)
                              : k == value
                              ? Pic(Art.car(_sample[k]!.$1, _sample[k]!.$2), fit: BoxFit.contain)
                              : ColorFiltered(
                                  colorFilter: greyPaint,
                                  child: Pic(Art.car(_sample[k]!.$1, _sample[k]!.$2), fit: BoxFit.contain),
                                ),
                        ),
                        Positioned(
                          left: 12,
                          right: 16,
                          bottom: 9,
                          child: Text(
                            k,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                            style: l.strong(14, k == value ? Hue.ink : l.text),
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
    );
  }
}

/// One vehicle in its bay: a leaning light panel with the vehicle parked half
/// outside it. Locked ones stand in the dark.
class _Bay extends ConsumerWidget {
  const _Bay(this.v, this.w, {this.sendTo});
  final Vehicle v;
  final World w;
  final _Dest? sendTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final mine = w.garage.contains(v.id), locked = !mine && w.level < v.level;
    final Widget car = Pic(Art.car(v.id), fit: BoxFit.contain, align: Alignment.bottomRight);
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: () {
          ref.tick();
          sendTo == null ? context.push('/app/wheels/${v.id}') : _confirmSend(context, ref, v, sendTo!);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 0, 0),
          child: SizedBox(
            height: 176,
            child: Stack(
              children: [
                Positioned(
                  left: 118,
                  right: -30,
                  top: 0,
                  bottom: 30,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const SlantBorder(46),
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: locked
                            ? [l.surface, l.ground]
                            : [v.color.withValues(alpha: .62), v.color.withValues(alpha: .10)],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 4,
                  width: 262,
                  height: 138,
                  child: locked ? ColorFiltered(colorFilter: greyPaint, child: car) : car,
                ),
                Positioned(
                  left: 0,
                  top: 6,
                  width: 176,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v.name,
                        maxLines: 1,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                        style: l
                            .title(25, locked ? l.mute : l.text)
                            .copyWith(shadows: [Shadow(color: l.ground, blurRadius: 8)]),
                      ),
                      const SizedBox(height: 3),
                      Text('${v.maker}, ${v.kind.toLowerCase()}', maxLines: 1, style: l.small(13)),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 8,
                  child: Row(
                    children: [
                      if (locked) ...[
                        Icon(Icons.lock_sharp, size: 16, color: l.mute),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        w.riding == v.id
                            ? 'In use'
                            : mine
                            ? 'Yours'
                            : locked
                            ? 'Level ${v.level}'
                            : '§${grouped(w.priceOf(v))}',
                        style: l.title(17, locked ? l.mute : l.accent),
                      ),
                      if (w.favourites.contains(v.id)) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.star_sharp, color: l.text, size: 17, semanticLabel: 'Saved'),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VehiclePage extends ConsumerWidget {
  const _VehiclePage(this.v);
  final Vehicle v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final mine = w.garage.contains(v.id), block = game.buyBlock(v), price = w.priceOf(v);
    final saved = w.favourites.contains(v.id);
    final here = ref.read(positionProvider.notifier).here;
    final soon = here == null ? null : game.quote(v, here.lat, here.lon);
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 10, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.maker, style: l.strong(15, l.accent)),
                      const SizedBox(height: 2),
                      Semantics(header: true, child: Text(v.name, style: l.title(40))),
                    ],
                  ),
                ),
                IconTap(
                  saved ? Icons.star_sharp : Icons.star_border_sharp,
                  saved ? 'Remove from saved' : 'Save',
                  color: saved ? l.accent : l.text,
                  size: 27,
                  onTap: () => game.perform(Draft(Ev.vehicleFavourite, {'vehicle': v.id, 'on': !saved})),
                ),
              ],
            ),
          ),
          SizedBox(height: 244, child: Turntable(v)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (label, value) in [('Speed', v.speed), ('Range', v.range), ('Quiet', v.quiet)])
                      Expanded(child: _Gauge(label, value)),
                  ],
                ),
                const SizedBox(height: 20),
                Text(v.about, style: l.body(17)),
                const SizedBox(height: 18),
                Fact('Class', v.kind),
                Fact('Top speed in Maps', '${(v.metresPerSecond * 3.6).round()} km/h'),
                if (soon != null) Fact('Delivered to you in', mmss(Duration(seconds: soon.seconds))),
                const SizedBox(height: 22),
                if (mine) ...[
                  InkButton(
                    'Send it somewhere',
                    icon: Icons.local_shipping_sharp,
                    wide: true,
                    onTap: w.activeDelivery != null ? null : () => _choose(context, ref, v),
                  ),
                  const SizedBox(height: 10),
                  InkButton(
                    w.riding == v.id ? 'In use now' : 'Use this one',
                    quiet: true,
                    wide: true,
                    onTap: w.riding == v.id
                        ? null
                        : () => game.perform(Draft(Ev.vehicleEquipped, {'vehicle': v.id})),
                  ),
                  if (w.activeDelivery != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text('One delivery at a time.', style: l.small(14)),
                    ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: Text('§${grouped(price)}', style: l.title(32))),
                      if (price < v.price)
                        Text(
                          '§${grouped(v.price)}',
                          semanticsLabel: 'Was ${v.price} scrip',
                          style: l.body(16, l.mute).copyWith(decoration: TextDecoration.lineThrough),
                        ),
                    ],
                  ),
                  if (block != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(block, style: l.body(15, l.mute)),
                    ),
                  const SizedBox(height: 14),
                  HoldButton(
                    'Buy the ${v.name}',
                    onDone: block != null
                        ? null
                        : () async {
                            final no = await game.buy(v);
                            if (context.mounted) say(context, no ?? 'The ${v.name} is in your garage');
                          },
                  ),
                  const SizedBox(height: 10),
                  Text('Scrip is play money. Nothing here can be bought for real.', style: l.small(13.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A value as ten leaning bars that rise like a rev counter.
class _Gauge extends StatelessWidget {
  const _Gauge(this.label, this.value);
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      label: '$label, $value of 100',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: l.title(26)),
          const SizedBox(height: 6),
          TweenAnimationBuilder(
            tween: Tween(begin: 0.0, end: value / 100),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => CustomPaint(size: const Size(96, 24), painter: _GaugePainter(v, l)),
          ),
          const SizedBox(height: 7),
          Text(label, style: l.small(14)),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.v, this.l);
  final double v;
  final Look l;
  @override
  void paint(Canvas c, Size s) {
    const n = 10;
    final w = s.width / n;
    for (var i = 0; i < n; i++) {
      final on = (v * n - i).clamp(0.0, 1.0), h = s.height * (.36 + .64 * i / (n - 1));
      c.drawPath(
        SlantBorder(3).getOuterPath(Rect.fromLTRB(i * w, s.height - h, i * w + w - 2, s.height)),
        Paint()..color = Color.lerp(l.raised, l.accent, on)!,
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.v != v;
}

/// Pick a destination, then confirm time and fee.
Future<void> _choose(BuildContext context, WidgetRef ref, Vehicle v) async {
  final pins = ref.read(docsProvider('pins'));
  final here = ref.read(positionProvider.notifier).here;
  final all = <_Dest>[
    if (here != null) (id: 'here', name: 'Where I am', lat: here.lat, lon: here.lon),
    for (final e in pins.entries)
      (
        id: e.key,
        name: e.value['name']! as String,
        lat: (e.value['lat']! as num).toDouble(),
        lon: (e.value['lon']! as num).toDouble(),
      ),
    for (final p in places)
      if (p.id != depot.id) (id: p.id, name: p.name, lat: p.lat, lon: p.lon),
  ];
  final game = ref.read(worldProvider.notifier);
  final to = await showInkSheet<_Dest>(context, (c) {
    final l = Look.of(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Send the ${v.name} to', style: l.title(23)),
        const SizedBox(height: 10),
        for (final d in all)
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: () => Navigator.pop(c, d),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    ClipPath(
                      clipper: const ShapeBorderClipper(shape: SlantBorder(9)),
                      child: SizedBox(
                        width: 72,
                        height: 48,
                        child: placeById.containsKey(d.id)
                            ? Pic(Art.place(d.id))
                            : ColoredBox(
                                color: d.id == 'here' ? l.accent : l.raised,
                                child: Icon(
                                  d.id == 'here' ? Icons.my_location_sharp : Icons.push_pin_sharp,
                                  color: d.id == 'here' ? Hue.ink : l.text,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(d.name, style: l.strong(15.5))),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          mmss(Duration(seconds: game.quote(v, d.lat, d.lon).seconds)),
                          style: l.strong(15, l.accent),
                        ),
                        Text('§${game.quote(v, d.lat, d.lon).fee}', style: l.small(13)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  });
  if (to != null && context.mounted) await _confirmSend(context, ref, v, to);
}

const _mint = Color(0xFF55EDC0);

Future<void> _confirmSend(BuildContext context, WidgetRef ref, Vehicle v, _Dest to) async {
  final game = ref.read(worldProvider.notifier), q = game.quote(v, to.lat, to.lon);
  final block = game.deliveryBlock(v, to.lat, to.lon);
  final yes = await showInkSheet<bool>(context, (c) {
    final l = Look.of(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.name, style: l.title(28)),
                  Text(to.id == 'here' ? 'To you' : 'To ${to.name}', style: l.body(16, l.mute)),
                ],
              ),
            ),
            SizedBox(width: 160, height: 84, child: Pic(Art.car(v.id), fit: BoxFit.contain)),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 220,
          child: _RouteMap(start: (lat: depot.lat, lon: depot.lon), end: (lat: to.lat, lon: to.lon)),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _Number(mmss(Duration(seconds: q.seconds)), 'until it arrives')),
            Expanded(child: _Number(distanceText(q.metres), 'from the press')),
            Expanded(child: _Number('§${q.fee}', 'delivery fee')),
          ],
        ),
        if (block != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(block, style: l.strong(14.5, const Color(0xFFFF9A8F))),
          ),
        const SizedBox(height: 18),
        HoldButton('Send it', onDone: block == null ? () => Navigator.pop(c, true) : null),
      ],
    );
  });
  if (yes != true) return;
  final no = await game.requestDelivery(v, dest: to.id, lat: to.lat, lon: to.lon);
  if (!context.mounted) return;
  if (no != null) return say(context, no);
  ref.thud();
  context.go('/app/wheels');
}

class _Number extends StatelessWidget {
  const _Number(this.value, this.about);
  final String value, about;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(child: Text(value, style: l.title(22))),
        const SizedBox(height: 2),
        Text(about, style: l.small(13)),
      ],
    );
  }
}

/// The way of a delivery on the night map, with the vehicle on it if it is
/// under way.
class _RouteMap extends ConsumerWidget {
  const _RouteMap({required this.start, required this.end, this.live});
  final Spot start, end;
  final (Delivery, double)? live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final way = ref.watch(routeProvider((from: start, to: end, drive: true)));
    return CityMap(
      night: true,
      centre: end,
      still: true,
      fit: [start, end, ...?way?.points],
      lines: [
        if (way != null) MapLine(way.points, live == null ? _mint : const Color(0xFF3B5A66), width: 5),
        if (way != null && live != null) MapLine(way.after(live!.$2), _mint, width: 5),
      ],
      marks: [
        MapMark(start, (_) => const PlacePin(shape: PinShape.place, icon: Icons.garage_sharp, done: true)),
        MapMark(end, (_) => const PlacePin(shape: PinShape.place, icon: Icons.flag_sharp, goal: true)),
        if (way != null && live != null)
          MapMark(
            way.along(live!.$2),
            (_) => CarMark(live!.$1.vehicle, color: _mint),
            size: CarMark.box,
            label: 'Your delivery',
          ),
      ],
    );
  }
}

/// Shown above the showroom while something is on its way.
class _Strip extends ConsumerWidget {
  const _Strip(this.d, {required this.onTap});
  final Delivery d;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), now = ref.watch(tickProvider), left = d.arrives.difference(now);
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          decoration: ShapeDecoration(color: l.accent, shape: const SlantBorder(12)),
          padding: const EdgeInsets.fromLTRB(26, 8, 20, 8),
          child: Row(
            children: [
              Text(mmss(left.isNegative ? Duration.zero : left), style: l.title(22, Hue.ink)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '${vehicleById[d.vehicle]!.name} to ${_placeName(ref, d.dest)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: l.strong(14.5, Hue.ink),
                ),
              ),
              const Icon(Icons.map_sharp, color: Hue.ink, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _Deliveries extends ConsumerWidget {
  const _Deliveries(this.w, this.live);
  final World w;
  final Delivery? live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    if (w.deliveries.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: 20),
          SizedBox(
            height: 150,
            width: 300,
            child: ColorFiltered(
              colorFilter: greyPaint,
              child: Pic(Art.car('ream'), fit: BoxFit.contain),
            ),
          ),
          const Expanded(
            child: Empty('No deliveries yet', 'Send a vehicle somewhere and you can follow it here.'),
          ),
        ],
      );
    }
    final past = [
      for (final d in w.deliveries.reversed)
        if (!d.active) d,
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        if (live != null) _Live(live!),
        if (past.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _Number('${past.where((d) => d.arrived).length}', 'delivered')),
                Expanded(
                  child: _Number(
                    '§${grouped(w.deliveries.where((d) => !d.cancelled).fold(0, (s, d) => s + d.fee))}',
                    'spent on fees',
                  ),
                ),
              ],
            ),
          ),
        for (final d in past)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 48,
                  child: d.cancelled
                      ? ColorFiltered(
                          colorFilter: greyPaint,
                          child: Pic(Art.car(d.vehicle), fit: BoxFit.contain),
                        )
                      : Pic(Art.car(d.vehicle), fit: BoxFit.contain),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(vehicleById[d.vehicle]!.name, style: l.strong(16)),
                      Text('To ${_placeName(ref, d.dest)}', style: l.small(14)),
                    ],
                  ),
                ),
                Text(
                  d.cancelled ? 'Cancelled' : '§${d.fee}',
                  style: l.strong(15, d.cancelled ? l.mute : l.accent),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The delivery under way, on a live map.
class _Live extends ConsumerWidget {
  const _Live(this.d);
  final Delivery d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final now = ref.watch(tickProvider), game = ref.read(worldProvider.notifier);
    final v = vehicleById[d.vehicle]!, left = d.arrives.difference(now), p = d.progress(now);
    final steps = ['Loaded', 'On the road', 'Around the corner', 'Delivered'];
    final step = p < .08
        ? 0
        : p < .8
        ? 1
        : p < 1
        ? 2
        : 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: math.min(330, MediaQuery.sizeOf(context).height * .38),
          child: _RouteMap(
            start: (lat: depot.lat, lon: depot.lon),
            end: (lat: d.lat, lon: d.lon),
            live: (d, p),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(mmss(left.isNegative ? Duration.zero : left), style: l.title(44, l.accent)),
                        const SizedBox(height: 4),
                        Text('${v.name} to ${_placeName(ref, d.dest)}', style: l.strong(16)),
                      ],
                    ),
                  ),
                  SizedBox(width: 158, height: 84, child: Pic(Art.car(v.id, 100), fit: BoxFit.contain)),
                ],
              ),
              const SizedBox(height: 18),
              Semantics(
                label: steps[step],
                value: '${(p * 100).round()}%',
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, s) in steps.indexed)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 10,
                              margin: const EdgeInsets.only(right: 1),
                              decoration: ShapeDecoration(
                                color: i <= step ? l.accent : l.raised,
                                shape: const SlantBorder(5),
                              ),
                            ),
                            const SizedBox(height: 7),
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(s, style: l.small(13, i == step ? l.text : l.mute)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              InkButton(
                'Turn it around',
                quiet: true,
                wide: true,
                onTap: () async {
                  if (await confirm(
                    context,
                    'Turn it around?',
                    'You get the §${d.fee} fee back.',
                    'Cancel delivery',
                  )) {
                    if (d.active) await game.cancelDelivery(d);
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
