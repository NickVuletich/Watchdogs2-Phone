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
import '../../design/art.dart';
import '../../design/city_map.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'art.dart';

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
    final w = ref.watch(worldProvider), d = w.activeDelivery;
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
      title: 'Wheels',
      color: Hue.brass,
      sim: true,
      tabs: ['Showroom', 'Garage ${w.garage.length}', 'Drops'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: Column(
        children: [
          if (d != null) _Live(d),
          Expanded(
            child: switch (_tab) {
              0 => ListView(
                padding: Gap.page,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final k in ['All', ...vehicleKinds, 'Saved'])
                          Semantics(
                            container: true,
                            button: true,
                            selected: k == _kind,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _kind = k),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(0, 4, 16, 14),
                                child: Text(k, style: Type.strong(15, k == _kind ? Hue.brass : Hue.mute)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (list.isEmpty)
                    const Empty('Nothing saved', 'Use the star on a vehicle to keep it here.'),
                  for (final v in list) _Row(v, w),
                ],
              ),
              1 => ListView(
                padding: Gap.page,
                children: [
                  if (sending != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Choose what to send to ${sending.name}',
                        style: Type.strong(16, Hue.brass),
                      ),
                    ),
                  for (final v in vehicles)
                    if (w.garage.contains(v.id)) _Row(v, w, sendTo: sending),
                ],
              ),
              _ =>
                w.deliveries.isEmpty
                    ? const Empty('No drops yet', 'Send a vehicle somewhere and it is listed here.')
                    : ListView(
                        padding: Gap.page,
                        children: [
                          Fact('Delivered', '${w.deliveries.where((d) => d.arrived).length}'),
                          Fact(
                            'Spent on fees',
                            '§${grouped(w.deliveries.where((d) => !d.cancelled).fold(0, (s, d) => s + d.fee))}',
                          ),
                          const SizedBox(height: 10),
                          for (final d in w.deliveries.reversed)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Panel(
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 74,
                                      child: VehicleArt(vehicleById[d.vehicle]!, dim: d.cancelled),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(vehicleById[d.vehicle]!.name, style: Type.strong(15.5)),
                                          Text(
                                            'To ${_placeName(ref, d.dest)}',
                                            style: Type.body(13.5, Hue.mute),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      d.cancelled
                                          ? 'cancelled'
                                          : d.arrived
                                          ? '§${d.fee}'
                                          : 'on its way',
                                      style: Type.state(12, d.cancelled ? Hue.mute : Hue.brass),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
            },
          ),
        ],
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.v, this.w, {this.sendTo});
  final Vehicle v;
  final World w;
  final _Dest? sendTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = w.garage.contains(v.id), locked = !mine && w.level < v.level;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        onTap: () =>
            sendTo == null ? context.push('/app/wheels/${v.id}') : _confirmSend(context, ref, v, sendTo!),
        child: Row(
          children: [
            SizedBox(width: 128, child: VehicleArt(v, dim: locked)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.name, style: Type.display(19, locked ? Hue.mute : Hue.paper)),
                  Text('${v.maker}, ${v.kind.toLowerCase()}', style: Type.body(13, Hue.mute)),
                  const SizedBox(height: 6),
                  if (w.riding == v.id)
                    const Tag('IN USE', color: Hue.brass, solid: true)
                  else if (mine)
                    const Tag('YOURS', color: Hue.brass)
                  else
                    Text(
                      locked ? 'Level ${v.level}' : '§${grouped(w.priceOf(v))}',
                      style: Type.state(14, locked ? Hue.mute : Hue.brass),
                    ),
                ],
              ),
            ),
            if (w.favourites.contains(v.id)) const Icon(Icons.star_sharp, color: Hue.brass, size: 18),
          ],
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
    final w = ref.watch(worldProvider), game = ref.read(worldProvider.notifier);
    final mine = w.garage.contains(v.id), block = game.buyBlock(v), price = w.priceOf(v);
    final saved = w.favourites.contains(v.id);
    return ColoredBox(
      color: Hue.ink,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 270,
            child: Poster(
              seed: v.id.length * 7 + v.level,
              scene: 5,
              inks: Inks('', Color.lerp(v.color, Hue.ink, .35)!, Color.lerp(Hue.dusk, Hue.ink, .45)!),
              cell: 6,
              animate: canMove(context, ref),
              child: Padding(padding: const EdgeInsets.fromLTRB(28, 64, 28, 0), child: VehicleArt(v)),
            ),
          ),
          Padding(
            padding: Gap.page,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Misprint(v.name, size: 36, a: v.color)),
                    IconTap(
                      saved ? Icons.star_sharp : Icons.star_border_sharp,
                      saved ? 'Remove from saved' : 'Save',
                      color: Hue.brass,
                      size: 28,
                      onTap: () => game.perform(Draft(Ev.vehicleFavourite, {'vehicle': v.id, 'on': !saved})),
                    ),
                  ],
                ),
                Text('${v.maker}, ${v.kind.toLowerCase()}', style: Type.body(15, Hue.mute)),
                const SizedBox(height: 10),
                Text(v.about, style: Type.body(16)),
                const SizedBox(height: 18),
                for (final (label, value) in [('Speed', v.speed), ('Range', v.range), ('Quiet', v.quiet)])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        SizedBox(width: 64, child: Text(label, style: Type.strong(14.5))),
                        Expanded(
                          child: Meter(value / 100, color: v.color, height: 14, label: label),
                        ),
                        SizedBox(
                          width: 40,
                          child: Text('$value', textAlign: TextAlign.right, style: Type.state(14)),
                        ),
                      ],
                    ),
                  ),
                Text(
                  'Speed sets how quickly you travel in Atlas and how soon it is delivered.',
                  style: Type.body(13, Hue.mute),
                ),
                const SizedBox(height: 22),
                if (mine) ...[
                  InkButton(
                    'Send it somewhere',
                    icon: Icons.local_shipping_sharp,
                    color: v.color,
                    wide: true,
                    onTap: w.activeDelivery != null ? null : () => _choose(context, ref, v),
                  ),
                  const SizedBox(height: 10),
                  InkButton(
                    w.riding == v.id ? 'In use now' : 'Use this one',
                    quiet: true,
                    color: Hue.line,
                    wide: true,
                    onTap: w.riding == v.id
                        ? null
                        : () => game.perform(Draft(Ev.vehicleEquipped, {'vehicle': v.id})),
                  ),
                  if (w.activeDelivery != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text('One delivery at a time.', style: Type.body(14, Hue.mute)),
                    ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(child: Text('§${grouped(price)}', style: Type.display(28, Hue.brass))),
                      if (price < v.price)
                        Text('was §${grouped(v.price)}', style: Type.state(13, Hue.mute))
                      else
                        const SimTag(),
                    ],
                  ),
                  if (block != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(block, style: Type.body(14.5, Hue.mute)),
                    ),
                  const SizedBox(height: 12),
                  HoldButton(
                    'Buy the ${v.name}',
                    color: Hue.brass,
                    onDone: block != null
                        ? null
                        : () async {
                            final no = await game.buy(v);
                            if (context.mounted) say(context, no ?? 'The ${v.name} is in your garage');
                          },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scrip is play money. Nothing here can be bought for real.',
                    style: Type.body(13, Hue.mute),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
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
  final to = await showInkSheet<_Dest>(
    context,
    color: Hue.brass,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Send the ${v.name} to', style: Type.display(24)),
        const SizedBox(height: 12),
        for (final d in all)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 13),
            onTap: () => Navigator.pop(c, d),
            child: Row(
              children: [
                Expanded(child: Text(d.name, style: Type.body(16))),
                Text(
                  '${mmss(Duration(seconds: game.quote(v, d.lat, d.lon).seconds))}  §${game.quote(v, d.lat, d.lon).fee}',
                  style: Type.state(13, Hue.brass),
                ),
              ],
            ),
          ),
      ],
    ),
  );
  if (to != null && context.mounted) await _confirmSend(context, ref, v, to);
}

Future<void> _confirmSend(BuildContext context, WidgetRef ref, Vehicle v, _Dest to) async {
  final game = ref.read(worldProvider.notifier), q = game.quote(v, to.lat, to.lon);
  final block = game.deliveryBlock(v, to.lat, to.lon);
  final yes = await showInkSheet<bool>(
    context,
    color: Hue.brass,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${v.name} to ${to.id == 'here' ? 'you' : to.name}', style: Type.display(23)),
            ),
            const SimTag(),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: Consumer(
            builder: (_, ref, _) {
              final start = (lat: depot.lat, lon: depot.lon), end = (lat: to.lat, lon: to.lon);
              final way = ref.watch(routeProvider((from: start, to: end, drive: true)));
              return CityMap(
                centre: end,
                still: true,
                fit: [start, end],
                lines: [if (way != null) MapLine(way.points, Hue.brass)],
                marks: [
                  MapMark(
                    end,
                    (_) => PlacePin(to.name, color: Hue.brass, big: true, done: true),
                    size: PlacePin.box,
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Fact('Arrives in', mmss(Duration(seconds: q.seconds))),
        Fact('Fee', '§${q.fee}', color: Hue.brass),
        if (block != null) Text(block, style: Type.body(14.5, Hue.alert)),
        const SizedBox(height: 14),
        HoldButton('Send it', color: Hue.brass, onDone: block == null ? () => Navigator.pop(c, true) : null),
      ],
    ),
  );
  if (yes != true) return;
  final no = await game.requestDelivery(v, dest: to.id, lat: to.lat, lon: to.lon);
  if (!context.mounted) return;
  if (no != null) return say(context, no);
  ref.thud();
  context.go('/app/wheels');
}

/// The delivery under way, on a live map.
class _Live extends ConsumerWidget {
  const _Live(this.d);
  final Delivery d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(tickProvider), game = ref.read(worldProvider.notifier);
    final v = vehicleById[d.vehicle]!;
    final start = (lat: depot.lat, lon: depot.lon), end = (lat: d.lat, lon: d.lon);
    final way = ref.watch(routeProvider((from: start, to: end, drive: true)));
    final left = d.arrives.difference(now), p = d.progress(now);
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: CityMap(
            centre: end,
            still: true,
            fit: [start, end],
            onTap: (_) => context.push('/app/atlas'),
            lines: [if (way != null) MapLine(way.after(p), Hue.brass)],
            marks: [
              MapMark(
                end,
                (_) =>
                    PlacePin(d.dest == 'here' ? 'You' : _placeName(ref, d.dest), color: Hue.paper, big: true),
                size: PlacePin.box,
              ),
              if (way != null)
                MapMark(
                  way.along(p),
                  (_) => Container(
                    color: Hue.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: VehicleArt(v),
                  ),
                  size: const Size(66, 30),
                ),
            ],
          ),
        ),
        Container(
          color: Hue.brass,
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Text(mmss(left.isNegative ? Duration.zero : left), style: Type.display(26, Hue.ink)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '${v.name} to ${_placeName(ref, d.dest)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Type.strong(14.5, Hue.ink),
                ),
              ),
              TextButton(
                onPressed: () async {
                  if (await confirm(
                    context,
                    'Turn it around?',
                    'You get the §${d.fee} fee back.',
                    'Cancel delivery',
                  )) {
                    if (d.active) await game.cancelDelivery(d);
                  }
                },
                child: Text('Cancel', style: Type.strong(14, Hue.ink)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
