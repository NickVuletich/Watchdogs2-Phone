import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/places.dart';
import '../../core/content/riders.dart';
import '../../core/content/vehicles.dart';
import '../../core/model/ride.dart';
import '../../core/model/world.dart';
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

/// Simulated driving jobs. No real passenger, car or payment is involved.
class DriverApp extends ConsumerStatefulWidget {
  const DriverApp({super.key, this.page});
  final String? page;
  @override
  ConsumerState<DriverApp> createState() => _DriverAppState();
}

class _DriverAppState extends ConsumerState<DriverApp> {
  late int _tab = widget.page == 'history' ? 1 : 0;

  /// The ride that has just ended, until its receipt is closed.
  ({RideJob job, RideResult result})? _receipt;

  @override
  Widget build(BuildContext context) {
    // Loads the streets early, so the first ride follows them.
    ref.watch(streetsProvider);
    final ride = ref.watch(rideProvider), w = ref.watch(worldProvider);
    if (_receipt case final r?) {
      return _Receipt(r.job, r.result, onClose: () => setState(() => _receipt = null));
    }
    if (ride != null) {
      return _Drive(
        ride,
        onFinish: () async {
          // The ride is gone once it is paid, and its page with it.
          final result = await ref.read(rideDeskProvider).finish();
          if (result != null && mounted) setState(() => _receipt = (job: ride.job, result: result));
        },
      );
    }
    final l = Look.of(context), rating = w.driverRating;
    return AppPage(
      title: 'Driver',
      sim: true,
      compact: true,
      actions: [
        if (rating != null) ...[
          Icon(Icons.star_sharp, size: 21, color: l.accent),
          const SizedBox(width: 4),
          Semantics(
            label: 'Your rating is ${rating.toStringAsFixed(1)}',
            excludeSemantics: true,
            child: Text(rating.toStringAsFixed(1), style: l.title(21)),
          ),
          const SizedBox(width: 10),
        ],
      ],
      tabs: ['Passengers', 'History ${w.rides.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 0 ? const _Offers() : _History(w),
    );
  }
}

const _navy = Color(0xFF111C3A), _amber = Color(0xFFFFB31A), _stop = Color(0xFFD42B2B);

/// Everyone who waits, on the map and in a row. The chosen one shows where
/// they stand, where they go and what they pay.
class _Offers extends ConsumerStatefulWidget {
  const _Offers();
  @override
  ConsumerState<_Offers> createState() => _OffersState();
}

class _OffersState extends ConsumerState<_Offers> {
  final _map = CityMapController();
  String? _id, _framed;

  void _frame(RideJob j, Spot here) {
    final key = '${j.id}${ref.read(streetsProvider).hasValue}';
    if (_framed == key) return;
    _framed = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final desk = ref.read(rideDeskProvider);
      final a = (lat: j.from.lat, lon: j.from.lon), b = (lat: j.to.lat, lon: j.to.lon);
      _map.fit([here, a, b, ...desk.way(a, b).points]);
    });
  }

  void _step(List<RideJob> jobs, int by) {
    final i = jobs.indexWhere((j) => j.id == _id);
    ref.tick();
    setState(() => _id = jobs[(math.max(0, i) + by) % jobs.length].id);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    ref.watch(streetsProvider);
    final jobs = rideOffers(w, now), car = rideVehicle(w);
    final here = ref.watch(positionProvider).simAt(now);
    final wait = 'New faces in ${mmss(nextOffers(now).difference(now))}';
    if (jobs.isEmpty) return Empty('Everyone is on their way', '$wait.');
    final j = jobs.firstWhere((j) => j.id == _id, orElse: () => jobs.first);
    _id = j.id;
    final desk = ref.read(rideDeskProvider);
    final a = (lat: j.from.lat, lon: j.from.lon), b = (lat: j.to.lat, lon: j.to.lon);
    final way = desk.way(a, b), first = desk.way(here, a);
    _frame(j, here);
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: math.max(200, box.maxHeight - 330),
            child: CityMap(
              controller: _map,
              centre: a,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              fit: [here, a, b],
              lines: [
                MapLine(first.points, const Color(0xFF7F8AA8), width: 4),
                MapLine(way.points, _navy, width: 6),
                for (final (p, q) in j.busy) MapLine(way.between(p, q), _stop, width: 6),
              ],
              marks: [
                MapMark(
                  here,
                  (_) => CarMark(car?.id ?? loanCar),
                  size: const Size(48, 48),
                  label: 'Your car',
                ),
                for (final o in jobs)
                  if (o.id != j.id)
                    MapMark(
                      (lat: o.from.lat, lon: o.from.lon),
                      (_) => Portrait(o.rider.name, o.rider.color, id: o.rider.id, size: 34),
                      label: o.rider.name,
                      onTap: () => setState(() => _id = o.id),
                    ),
                MapMark(b, (_) => const PlacePin(shape: PinShape.place, icon: Icons.flag_sharp, done: true)),
                MapMark(
                  a,
                  (_) => _Standing(j.rider),
                  size: const Size(64, 76),
                  align: Alignment.bottomCenter,
                  label: j.from.name,
                ),
              ],
            ),
          ),
          SizedBox(
            height: 86,
            child: Row(
              children: [
                for (final o in jobs)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: o.id == j.id,
                      label: '${o.rider.name}, ${o.fare} scrip',
                      onTap: () => setState(() => _id = o.id),
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          ref.tick();
                          setState(() => _id = o.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          color: o.id == j.id ? l.surface : l.ground,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 180),
                                opacity: o.id == j.id ? 1 : .55,
                                child: Portrait(
                                  o.rider.name,
                                  o.rider.color,
                                  id: o.rider.id,
                                  size: 54,
                                  frame: Frame.diamond,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '§${o.fare}',
                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                                style: l.strong(14, o.id == j.id ? l.text : l.mute),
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
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 200) _step(jobs, v < 0 ? 1 : -1);
            },
            child: Container(
              color: l.surface,
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(j.rider.name, style: l.title(25)),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(_moodIcon(j.rider.mood), size: 18, color: l.mute),
                                const SizedBox(width: 6),
                                Flexible(child: Text(j.rider.mood.label, style: l.body(15, l.mute))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Text('§${j.fare}', style: l.title(34)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Leg(j, toPickup: first.metres, trip: way.metres),
                  const SizedBox(height: 16),
                  InkButton(
                    'Take ${j.rider.name.split(' ').first}',
                    icon: Icons.local_taxi_sharp,
                    wide: true,
                    onTap: () async {
                      ref.thud();
                      final no = await desk.take(j);
                      if (context.mounted) say(context, no);
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${car == null ? 'Loan car, your ${vehicleById[w.riding]?.name ?? 'scooter'} has one seat' : 'You drive the ${car.name}'}. $wait.',
                    textAlign: TextAlign.center,
                    style: l.small(13.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

IconData _moodIcon(Mood m) => switch (m) {
  Mood.hurry => Icons.timer_sharp,
  Mood.smooth => Icons.waves_sharp,
  Mood.easy => Icons.sentiment_satisfied_sharp,
};

/// The passenger on the map, standing on their spot.
class _Standing extends StatelessWidget {
  const _Standing(this.r);
  final Rider r;
  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      const Positioned(
        bottom: 0,
        child: SizedBox.square(
          dimension: 22,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: _navy,
              shape: BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(11))),
            ),
          ),
        ),
      ),
      Container(
        width: 64,
        height: 64,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _navy,
          boxShadow: [BoxShadow(color: Color(0x44000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        padding: const EdgeInsets.all(4),
        child: Portrait(r.name, r.color, id: r.id, size: 56),
      ),
    ],
  );
}

/// Pickup and destination on one line, with the distances between them.
class _Leg extends StatelessWidget {
  const _Leg(this.j, {required this.toPickup, required this.trip});
  final RideJob j;
  final double toPickup, trip;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    Widget row(Widget mark, String name, String about) => Row(
      children: [
        SizedBox(width: 22, child: Center(child: mark)),
        const SizedBox(width: 10),
        Expanded(child: Text(name, style: l.strong(16))),
        const SizedBox(width: 8),
        Text(about, style: l.small(14)),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(
          Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: l.text, width: 3),
            ),
          ),
          j.from.name,
          '${distanceText(toPickup)} away',
        ),
        Padding(
          padding: const EdgeInsets.only(left: 10, top: 3, bottom: 3),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(width: 2.5, height: 16, color: l.line),
          ),
        ),
        row(const Icon(Icons.flag_sharp, size: 20), j.to.name, '${distanceText(trip)} ride'),
      ],
    );
  }
}

/// The map with the car, and the controls over its foot.
class _Drive extends ConsumerStatefulWidget {
  const _Drive(this.ride, {required this.onFinish});
  final Ride ride;
  final Future<void> Function() onFinish;
  @override
  ConsumerState<_Drive> createState() => _DriveState();
}

class _DriveState extends ConsumerState<_Drive> {
  final _map = CityMapController();
  Timer? _timer;
  int _stops = 0;
  bool _busy = false;
  double _covered = 0;

  @override
  void initState() {
    super.initState();
    _stops = widget.ride.hardStops(_now);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _step());
  }

  @override
  void didUpdateWidget(_Drive old) {
    super.didUpdateWidget(old);
    // The second half of the trip is somewhere else on the map.
    if (old.ride.aboard != widget.ride.aboard) _reframe();
  }

  /// Shows the rest of the way, once the map has its new size.
  void _reframe() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _map.fit(ref.read(rideDeskProvider).ahead(widget.ride, _now));
  });

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  void _step() {
    if (!mounted) return;
    final stops = widget.ride.hardStops(_now);
    if (stops > _stops) {
      ref.slam();
      say(context, 'Hard braking. The street is full here');
    }
    _stops = stops;
    setState(() {});
  }

  Future<void> _do(Future<void> Function() what) async {
    if (_busy) return;
    _busy = true;
    ref.thud();
    await what();
    _busy = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final r = widget.ride, now = _now, desk = ref.read(rideDeskProvider);
    ref.watch(streetsProvider);
    final car = desk.whereIs(r, now), ahead = desk.ahead(r, now);
    final goal = r.aboard ? r.job.to : r.job.from, p = r.aboard ? r.progress(now) : 0.0;
    final trip = desk.way((lat: r.job.from.lat, lon: r.job.from.lon), (lat: r.job.to.lat, lon: r.job.to.lon));
    final left = StreetRoute(ahead).metres;
    return ColoredBox(
      color: l.ground,
      child: Stack(
        children: [
          Positioned.fill(
            child: CityMap(
              controller: _map,
              centre: car,
              fit: ahead,
              padding: EdgeInsets.only(top: 86, bottom: _covered),
              marks: [
                MapMark(car, (_) => CarMark(r.vehicle ?? loanCar), size: CarMark.box, label: 'Your car'),
                MapMark(
                  (lat: goal.lat, lon: goal.lon),
                  (_) => r.aboard
                      ? const PickedPin(color: _amber, icon: Icons.flag_sharp)
                      : _Standing(r.job.rider),
                  size: r.aboard ? PickedPin.box : const Size(64, 76),
                  align: Alignment.bottomCenter,
                  label: goal.name,
                ),
              ],
              lines: [
                MapLine(ahead, _navy, width: 7),
                if (r.aboard)
                  for (final (a, b) in r.job.busy)
                    if (b > p) MapLine(trip.between(math.max(a, p), b), _stop, width: 7),
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 10,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 14, offset: Offset(0, 5))],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            r.aboard ? 'Drive to ${goal.name}' : 'Pick up at ${goal.name}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: l.title(19, Colors.white),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          left < 30 ? 'You are there. Simulated' : '${distanceText(left)} left. Simulated',
                          style: l.small(13.5, const Color(0xFFB9C3DD)),
                        ),
                      ],
                    ),
                  ),
                  IconTap(
                    Icons.close_sharp,
                    'Give up this ride',
                    color: Colors.white,
                    onTap: () async {
                      if (await confirm(
                        context,
                        'Give up this ride?',
                        '${r.job.rider.name} finds another car. You are not paid.',
                        'Give it up',
                      )) {
                        await desk.cancel();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Measured(
              onHeight: (h) {
                setState(() => _covered = h);
                _reframe();
              },
              child: r.aboard
                  ? _Riding(
                      r,
                      now,
                      onPace: (p) => _do(() => desk.pace(p)),
                      onAnswer: (i) => _do(() => desk.answer(i)),
                      onFinish: () => _do(widget.onFinish),
                    )
                  : _ToPickup(r, now, onBoard: () => _do(desk.board)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The controls sit in a sheet that scrolls on small screens.
class _Deck extends StatelessWidget {
  const _Deck(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .54),
    decoration: BoxDecoration(
      color: Look.of(context).surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      boxShadow: const [BoxShadow(color: Color(0x33111C3A), blurRadius: 22, offset: Offset(0, -5))],
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    ),
  );
}

/// What the passenger says, in a bubble beside their face.
class _Says extends StatelessWidget {
  const _Says(this.who, this.text, {this.quote = true});
  final Rider who;
  final String text;
  final bool quote;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Portrait(who.name, who.color, id: who.id, size: 62, frame: Frame.diamond),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(15, 11, 15, 12),
            decoration: BoxDecoration(
              color: l.raised,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
            ),
            child: Text(quote ? '"$text"' : text, style: quote ? l.body(16) : l.body(15.5, l.mute)),
          ),
        ),
      ],
    );
  }
}

class _ToPickup extends StatelessWidget {
  const _ToPickup(this.r, this.now, {required this.onBoard});
  final Ride r;
  final DateTime now;
  final VoidCallback onBoard;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final p = r.toPickup(now), who = r.job.rider, there = p >= 1, first = who.name.split(' ').first;
    return _Deck([
      if (there) ...[
        _Says(who, who.hello),
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(_moodIcon(who.mood), size: 22, color: l.mute),
            const SizedBox(width: 10),
            Expanded(child: Text(who.mood.advice, style: l.strong(15.5))),
          ],
        ),
        const SizedBox(height: 16),
        InkButton('Start the ride', icon: Icons.play_arrow_sharp, wide: true, onTap: onBoard),
      ] else ...[
        Row(
          children: [
            Portrait(who.name, who.color, id: who.id, size: 68, frame: Frame.diamond),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(who.name, style: l.title(23)),
                  const SizedBox(height: 2),
                  Text('$first sees you coming', style: l.body(15, l.mute)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${((1 - p) * r.pickup).ceil()}', style: l.title(38)),
                Text('seconds', style: l.small(13)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Meter(p, height: 8, label: 'Way to the passenger'),
      ],
    ]);
  }
}

class _Riding extends ConsumerWidget {
  const _Riding(this.r, this.now, {required this.onPace, required this.onAnswer, required this.onFinish});
  final Ride r;
  final DateTime now;
  final ValueChanged<Pace> onPace;
  final ValueChanged<int> onAnswer;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final p = r.progress(now), who = r.job.rider, there = p >= 1, first = who.name.split(' ').first;
    final next = r.job.busy.where((z) => z.$1 > p).firstOrNull;
    final jam = r.inTraffic(p);
    // Seconds until the next busy street at this pace.
    final wait = next == null ? null : ((next.$1 - p) * r.length / r.pace.speed).ceil();
    final warn = !there && (jam || (wait ?? 99) <= 6);
    return _Deck([
      Row(
        children: [
          Expanded(
            child: Text(
              there
                  ? 'You have arrived'
                  : jam
                  ? 'Busy street. Do not drive fast here'
                  : wait == null
                  ? 'The street is free'
                  : wait <= 6
                  ? 'Busy street in $wait s'
                  : 'The street is free for $wait s',
              style: l.title(19, warn ? _stop : null),
            ),
          ),
          if (!there) ...[
            const SizedBox(width: 10),
            Text('${((1 - p) * r.length / r.pace.speed).ceil()} s', style: l.title(19, l.mute)),
          ],
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        label: 'Way to ${r.job.to.name}',
        value: '${(p * 100).round()}%',
        child: SizedBox(height: 34, child: CustomPaint(painter: _RoadPainter(p, r.job.busy, l))),
      ),
      const SizedBox(height: 14),
      if (there)
        InkButton('Let $first out', icon: Icons.flag_sharp, wide: true, onTap: onFinish)
      else ...[
        _Pedal(r.pace, onPace: onPace),
        const SizedBox(height: 14),
        _Says(
          who,
          r.answer != null
              ? r.answer == who.right
                    ? '$first smiles.'
                    : '$first looks out of the window.'
              : p < .38
              ? who.mood.advice
              : who.asks,
          quote: r.answer == null && p >= .38,
        ),
        if (r.answer == null && p >= .38) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              for (final (i, a) in who.answers.indexed) InkButton(a, quiet: true, onTap: () => onAnswer(i)),
            ],
          ),
        ],
      ],
    ]);
  }
}

/// Three paces on one lever.
class _Pedal extends StatelessWidget {
  const _Pedal(this.pace, {required this.onPace});
  final Pace pace;
  final ValueChanged<Pace> onPace;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), n = Pace.values.length;
    return Container(
      height: 62,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(31)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment(-1 + 2 * pace.index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              child: DecoratedBox(
                decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(26)),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (final q in Pace.values)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: pace == q,
                      label: '${q.label} pace',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onPace(q),
                        child: ExcludeSemantics(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i <= q.index; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 2),
                                  child: Container(
                                    width: 4,
                                    height: 9.0 + i * 4,
                                    color: pace == q ? _navy : const Color(0xFF7F8AA8),
                                  ),
                                ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  q.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                                  style: l.strong(16, pace == q ? _navy : Colors.white),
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
        ],
      ),
    );
  }
}

/// The whole ride as a road seen from above, with cars where it is busy.
class _RoadPainter extends CustomPainter {
  _RoadPainter(this.p, this.busy, this.l);
  final double p;
  final List<(double, double)> busy;
  final Look l;

  @override
  void paint(Canvas c, Size s) {
    const h = 20.0;
    final mid = s.height / 2;
    final road = RRect.fromLTRBR(0, mid - h / 2, s.width, mid + h / 2, const Radius.circular(h / 2));
    c
      ..drawRRect(road, Paint()..color = l.raised)
      ..save()
      ..clipRRect(road);
    if (p > 0) c.drawRect(Rect.fromLTRB(0, 0, p * s.width, s.height), Paint()..color = _amber);
    final dash = Paint()
      ..color = l.mute.withValues(alpha: .45)
      ..strokeWidth = 1.6;
    for (var x = p * s.width + 14; x < s.width; x += 14) {
      c.drawLine(Offset(x, mid), Offset(x + 7, mid), dash);
    }
    for (final (a, b) in busy) {
      if (b <= p) continue;
      final from = math.max(a, p) * s.width, to = b * s.width;
      c.drawRect(Rect.fromLTRB(from, 0, to, s.height), Paint()..color = _stop.withValues(alpha: .22));
      final car = Paint()..color = _stop;
      var k = 0;
      for (var x = a * s.width + 3; x < to - 9; x += 7, k++) {
        if (x < from) continue;
        c.drawRRect(
          RRect.fromLTRBR(
            x,
            mid + (k.isEven ? -7.5 : 2),
            x + 10,
            mid + (k.isEven ? -2 : 7.5),
            const Radius.circular(2),
          ),
          car,
        );
      }
    }
    c.restore();
    final at = Offset((p * s.width).clamp(16.0, s.width - 16), mid);
    c
      ..drawCircle(at, 16, Paint()..color = _navy)
      ..drawPath(
        Path()
          ..moveTo(at.dx - 5, at.dy - 7)
          ..lineTo(at.dx + 8, at.dy)
          ..lineTo(at.dx - 5, at.dy + 7)
          ..lineTo(at.dx - 2, at.dy)
          ..close(),
        Paint()..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_RoadPainter o) => o.p != p;
}

class _Stars extends StatelessWidget {
  const _Stars(this.n, {this.size = 18, this.play = false});
  final int n;
  final double size;

  /// They pop in one after the other.
  final bool play;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      label: '$n of 5 stars',
      child: TweenAnimationBuilder(
        tween: Tween(begin: play && !MediaQuery.disableAnimationsOf(context) ? 0.0 : 5.0, end: 5.0),
        duration: const Duration(milliseconds: 1400),
        builder: (_, v, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 5; i++)
              Transform.scale(
                scale: i < n ? Curves.easeOutBack.transform((v - i).clamp(0.0, 1.0)) : 1,
                child: Icon(Icons.star_sharp, size: size, color: i < n ? const Color(0xFFF59E00) : l.line),
              ),
          ],
        ),
      ),
    );
  }
}

/// The end of a ride: a paper slip with what they noticed and what they paid.
class _Receipt extends StatelessWidget {
  const _Receipt(this.job, this.result, {required this.onClose});
  final RideJob job;
  final RideResult result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), bonus = result.pay - job.fare - result.tip;
    Widget sum(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(name, style: l.body(16, l.mute))),
          Text(value, style: l.strong(16)),
        ],
      ),
    );
    return ColoredBox(
      color: _navy,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              children: [
                Semantics(header: true, child: Text('Ride finished', style: l.title(30, Colors.white))),
                const SizedBox(height: 18),
                ClipPath(
                  clipper: const _Torn(),
                  child: Container(
                    color: l.surface,
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Portrait(
                            job.rider.name,
                            job.rider.color,
                            id: job.rider.id,
                            size: 112,
                            frame: Frame.diamond,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(job.rider.name, textAlign: TextAlign.center, style: l.title(24)),
                        const SizedBox(height: 10),
                        Center(child: _Stars(result.stars, size: 38, play: true)),
                        const SizedBox(height: 20),
                        Text('What they noticed', style: l.strong(16)),
                        const SizedBox(height: 4),
                        for (final (good, text) in result.notes)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  good ? Icons.thumb_up_sharp : Icons.thumb_down_sharp,
                                  size: 19,
                                  color: good ? const Color(0xFF14804A) : _stop,
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(text, style: l.body(16))),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        SizedBox(height: 2, child: CustomPaint(painter: _DashPainter(l.line))),
                        const SizedBox(height: 14),
                        sum('Fare', '§${job.fare}'),
                        sum('Tip', '§${result.tip}'),
                        if (bonus != 0) sum('Research bonus', '§$bonus'),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: Text('Simulated money', style: l.small(14))),
                            Text('§${result.pay}', style: l.title(38)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
            child: Column(
              children: [
                InkButton('Next passenger', wide: true, onTap: onClose),
                TextButton(
                  onPressed: () => context.push('/app/atlas?place=${job.to.id}'),
                  child: Text('See ${job.to.name} on the map', style: l.strong(15.5, Colors.white)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var x = 0.0; x < s.width; x += 10) {
      c.drawLine(Offset(x, 1), Offset(math.min(x + 5, s.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => false;
}

/// A slip torn off along its foot.
class _Torn extends CustomClipper<Path> {
  const _Torn();
  @override
  Path getClip(Size s) {
    final p = Path()
      ..moveTo(0, 12)
      ..quadraticBezierTo(0, 0, 12, 0)
      ..lineTo(s.width - 12, 0)
      ..quadraticBezierTo(s.width, 0, s.width, 12)
      ..lineTo(s.width, s.height - 9);
    final n = (s.width / 16).round(), w = s.width / n;
    for (var i = n - 1; i >= 0; i--) {
      p
        ..lineTo((i + .5) * w, s.height)
        ..lineTo(i * w, s.height - 9);
    }
    return p..close();
  }

  @override
  bool shouldReclip(_Torn o) => false;
}

class _History extends ConsumerWidget {
  const _History(this.w);
  final World w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    if (w.rides.isEmpty) {
      return const Empty('No rides yet', 'Every passenger you drive is listed here, with their rating.');
    }
    final now = ref.read(clockProvider)();
    final counts = [for (var s = 5; s > 0; s--) w.rides.where((r) => r.stars == s).length];
    final most = counts.reduce(math.max);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        Container(
          decoration: BoxDecoration(color: _navy, borderRadius: BorderRadius.circular(l.radius)),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.driverRating!.toStringAsFixed(1), style: l.title(56, _amber)),
                      Text('your rating', style: l.small(14, const Color(0xFFB9C3DD))),
                    ],
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      children: [
                        for (final (i, n) in counts.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2.5),
                            child: Semantics(
                              label: '${5 - i} stars, $n rides',
                              excludeSemantics: true,
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 16,
                                    child: Text(
                                      '${5 - i}',
                                      textScaler: TextScaler.noScaling,
                                      style: l.small(12.5, const Color(0xFFB9C3DD)),
                                    ),
                                  ),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: math.max(.02, n / most),
                                        child: Container(
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: n == 0 ? const Color(0xFF33416B) : _amber,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${grouped(w.rides.length)} ride${w.rides.length == 1 ? '' : 's'}, §${grouped(w.rides.fold(0, (s, r) => s + r.pay))} earned',
                style: l.strong(16, Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final r in w.rides.reversed.take(60))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Portrait(
                  riderById[r.rider]?.name ?? '?',
                  riderById[r.rider]?.color ?? Hue.mute,
                  id: r.rider,
                  size: 52,
                  frame: Frame.diamond,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(riderById[r.rider]?.name ?? 'Passenger', style: l.strong(16)),
                      Text('To ${placeById[r.to]?.name ?? 'somewhere'}', style: l.body(14, l.mute)),
                      Text(agoText(r.at, now), style: l.small(13)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('§${r.pay}', style: l.title(18)),
                    const SizedBox(height: 3),
                    _Stars(r.stars, size: 15),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
