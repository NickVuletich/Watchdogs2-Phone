import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/places.dart';
import '../../core/services/actions.dart';
import '../../core/services/files.dart';
import '../../core/services/game.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'feed.dart';

class ScoutApp extends ConsumerStatefulWidget {
  const ScoutApp({super.key, this.page, this.item, this.photo});

  /// 'feed' opens the feed. [item] is something in it.
  final String? page, item;

  /// A photo to post.
  final String? photo;
  @override
  ConsumerState<ScoutApp> createState() => _ScoutAppState();
}

const _orange = Color(0xFFFF7A2E);

class _ScoutAppState extends ConsumerState<ScoutApp> {
  late int _tab = widget.page == 'feed' ? 2 : 0;

  @override
  Widget build(BuildContext context) {
    if (widget.item case final item? when widget.page == 'feed') return FeedPage(item, photo: widget.photo);
    return AppPage(
      title: 'Photo Scout',
      actions: [
        if (_tab > 1)
          IconTap(Icons.edit_square, 'Write a post', onTap: () => context.push('/app/scout/feed/new'))
        else
          IconTap(Icons.photo_camera_sharp, 'Open Camera', onTap: () => context.push('/app/cam')),
      ],
      tabs: const ['Places', 'Challenges', 'Feed', 'You'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: switch (_tab) {
        0 => const _Places(),
        1 => const _Challenges(),
        _ => FeedList(key: ValueKey(_tab), mine: _tab == 3),
      },
    );
  }
}

/// The user's newest photo of every place.
Map<String, Photo> _shots(List<Photo> photos) {
  final out = <String, Photo>{};
  for (final p in photos) {
    if (p.place case final at?) out.putIfAbsent(at, () => p);
  }
  return out;
}

const _greyed = ColorFilter.matrix(<double>[
  .19, .43, .08, 0, 6, .19, .43, .08, 0, 6, .19, .43, .08, 0, 6, 0, 0, 0, 1, 0, //
]);

/// How a place looks: the user's own photo of it, otherwise a drawing that
/// gets its colour with the first visit.
class _View extends ConsumerWidget {
  const _View(this.p, {this.photo, this.seen = true});
  final Place p;
  final Photo? photo;
  final bool seen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawing = Pic(Art.place(p.id));
    if (photo case final own?) {
      return Image.file(
        ref.watch(filesProvider).of(own),
        fit: BoxFit.cover,
        cacheWidth: 900,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => drawing,
      );
    }
    return seen ? drawing : ColorFiltered(colorFilter: _greyed, child: drawing);
  }
}

class _Places extends ConsumerWidget {
  const _Places();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider);
    ref.watch(positionProvider);
    final real = ref.watch(prefsProvider).realPosition;
    final here = ref.read(positionProvider.notifier).here, game = ref.read(worldProvider.notifier);
    double far(Place p) => here == null ? 0 : metresBetween(here.lat, here.lon, p.lat, p.lon);
    final near = [...landmarks]..sort((a, b) => far(a).compareTo(far(b)));
    final seen = landmarks.where((p) => w.visited.containsKey(p.id)).length;
    final shots = _shots(ref.watch(photosProvider));
    final lead = near.firstWhere((p) => !w.visited.containsKey(p.id), orElse: () => near.first);
    final rest = [...near]..remove(lead);
    String away(Place p) => here == null ? '' : distanceText(far(p));

    Widget tile(Place p, double ratio) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AspectRatio(
        aspectRatio: ratio,
        child: _Tile(p, photo: shots[p.id], seen: w.visited.containsKey(p.id), away: away(p)),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: [
        _Lead(
          lead,
          here: here,
          metres: far(lead),
          photo: shots[lead.id],
          seen: w.visited.containsKey(lead.id),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$seen', style: l.title(46, l.accent)),
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 5),
                    child: Text('of ${landmarks.length} places found', style: l.strong(16)),
                  ),
                  const Spacer(),
                  if (!real) const Padding(padding: EdgeInsets.only(bottom: 6), child: SimTag()),
                ],
              ),
              const SizedBox(height: 6),
              _Film(seen, landmarks.length),
              const SizedBox(height: 10),
              Text(
                real
                    ? here == null
                          ? ref.read(positionProvider).problem ?? 'Looking for your position'
                          : far(near.first) > 100000
                          ? 'These places are in San Francisco, and you are not. Switch your real position off in Maps to walk there in the story.'
                          : 'Real visits pay three times as much. Check in from ${game.checkInRange.round()} m.'
                    : 'You are walking the story city. Switch on your real position in Maps to visit places for real.',
                style: l.small(14),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (_, box) {
            final n = math.max(2, box.maxWidth ~/ 260);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var col = 0; col < n; col++) ...[
                  if (col > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      children: [
                        // Tall and wide pictures take turns.
                        for (var i = col; i < rest.length; i += n)
                          tile(rest[i], const [.78, 1.22, 1.0][(i ~/ n + col * 2) % 3]),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// A strip of film with one frame for every place.
class _Film extends StatelessWidget {
  const _Film(this.done, this.of);
  final int done, of;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 26),
      painter: _FilmPainter(done, of, Look.of(context)),
    ),
  );
}

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.done, this.of, this.l);
  final int done, of;
  final Look l;

  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(3)),
      Paint()..color = l.raised,
    );
    final w = (s.width - 4) / of;
    for (var i = 0; i < of; i++) {
      c.drawRect(
        Rect.fromLTWH(2 + i * w + 1, 6, w - 2, s.height - 12),
        Paint()..color = i < done ? l.accent : l.ground,
      );
    }
    final hole = Paint()..color = l.ground;
    for (var x = 5.0; x < s.width - 4; x += 9) {
      c
        ..drawRect(Rect.fromLTWH(x, 1.6, 4, 2.6), hole)
        ..drawRect(Rect.fromLTWH(x, s.height - 4.2, 4, 2.6), hole);
    }
  }

  @override
  bool shouldRepaint(_FilmPainter o) => o.done != done;
}

/// The nearest place not visited yet, seen through a viewfinder.
class _Lead extends ConsumerWidget {
  const _Lead(this.p, {required this.here, required this.metres, required this.seen, this.photo});
  final Place p;
  final ({double lat, double lon})? here;
  final double metres;
  final bool seen;
  final Photo? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), game = ref.read(worldProvider.notifier);
    final real = ref.watch(prefsProvider).realPosition;
    final close = here != null && (real ? metres <= game.checkInRange : metres <= 40);
    // North is up; the arrow points where to walk.
    final turn = here == null
        ? 0.0
        : math.atan2((p.lon - here!.lon) * math.cos(p.lat * math.pi / 180), p.lat - here!.lat);
    void open() {
      ref.tick();
      context.push('/app/atlas?place=${p.id}');
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: open,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(l.radius),
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              SizedBox(
                height: 340,
                width: double.infinity,
                child: _View(p, photo: photo),
              ),
              Positioned.fill(child: Fade(color: l.ground, from: .45, strength: .95)),
              Positioned.fill(
                bottom: 116,
                child: IgnorePointer(child: CustomPaint(painter: _FinderPainter(l.accent))),
              ),
              if (here != null)
                Positioned(
                  right: 26,
                  top: 26,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                    decoration: BoxDecoration(color: _orange, borderRadius: BorderRadius.circular(l.radius)),
                    child: Row(
                      children: [
                        Transform.rotate(
                          angle: turn,
                          child: const Icon(Icons.navigation_sharp, size: 20, color: Hue.ink),
                        ),
                        const SizedBox(width: 5),
                        Text(distanceText(metres), style: l.title(18, Hue.ink)),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 190, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            seen ? p.kind : 'Next: ${p.kind.toLowerCase()}',
                            style: l.strong(14, l.accent),
                          ),
                          Semantics(
                            container: true,
                            button: true,
                            onTap: open,
                            child: Text(p.name, style: l.title(32)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    InkButton(
                      close ? 'Check in' : 'Go there',
                      icon: close ? Icons.check_sharp : Icons.near_me_sharp,
                      onTap: !close
                          ? open
                          : () async {
                              final m = await game.visit(p, sim: !real);
                              if (context.mounted) say(context, m ?? 'Checked in at ${p.name}');
                            },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Corner marks and a cross, like the finder of a camera.
class _FinderPainter extends CustomPainter {
  _FinderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final r = Rect.fromLTRB(16, 16, s.width - 16, s.height);
    const n = 26.0;
    for (final (o, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy + dy * n)
          ..lineTo(o.dx, o.dy)
          ..lineTo(o.dx + dx * n, o.dy),
        p,
      );
    }
    final m = r.center;
    c
      ..drawLine(m - const Offset(9, 0), m + const Offset(9, 0), p..strokeWidth = 2)
      ..drawLine(m - const Offset(0, 9), m + const Offset(0, 9), p);
  }

  @override
  bool shouldRepaint(_FinderPainter o) => o.color != color;
}

class _Tile extends ConsumerWidget {
  const _Tile(this.p, {required this.seen, required this.away, this.photo});
  final Place p;
  final Photo? photo;
  final bool seen;
  final String away;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      label: '${p.name}, ${p.kind}${away.isEmpty ? '' : ', $away'}${seen ? ', visited' : ''}',
      child: GestureDetector(
        onTap: () {
          ref.tick();
          context.push('/app/atlas?place=${p.id}');
        },
        child: ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(l.radius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _View(p, photo: photo, seen: seen),
                Fade(color: l.ground, from: .4),
                if (seen)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: l.accent),
                      child: Icon(
                        photo == null ? Icons.check_sharp : Icons.photo_camera_sharp,
                        size: 17,
                        color: Hue.ink,
                      ),
                    ),
                  ),
                Positioned(
                  left: 11,
                  right: 11,
                  bottom: 9,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35),
                        style: l.title(18),
                      ),
                      if (away.isNotEmpty)
                        Text(
                          away,
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35),
                          style: l.strong(13, _orange),
                        ),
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

/// The drawing on each challenge, until there is a photo.
const _samples = {
  'ch_first': 'cablecar', 'ch_dots': 'palace', 'ch_mono': 'pyramid', 'ch_duo': 'tiles', //
  'ch_view': 'coit',
  'ch_art': 'balmy',
  'ch_park': 'dolores',
  'ch_night': 'dragongate',
  'ch_dawn': 'oceanbeach',
};

class _Challenges extends ConsumerWidget {
  const _Challenges();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider), photos = ref.watch(photosProvider);
    final inks = Inks.all[ref.watch(prefsProvider).inks.clamp(0, Inks.all.length - 1)];
    final sorted = [
      ...challenges.where((c) => !w.challengesDone.contains(c.id)),
      ...challenges.where((c) => w.challengesDone.contains(c.id)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: [
        for (final c in sorted)
          () {
            final done = w.challengesDone.contains(c.id);
            final lens = Lens.values.where((x) => x.name == c.filter).firstOrNull ?? Lens.none;
            // The photo that did it, where that can be told from the photo.
            final own = done && c.filter != null
                ? photos.where((p) => p.lens == lens).lastOrNull
                : done && c.id == 'ch_first'
                ? photos.lastOrNull
                : null;
            final sample = Pic(Art.place(_samples[c.id] ?? 'ferry'));
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                container: true,
                button: !done,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: done
                      ? null
                      : () {
                          ref.tick();
                          context.push('/app/cam${c.filter == null ? '' : '?lens=${c.filter}'}');
                        },
                  child: Container(
                    color: done ? l.surface : l.text,
                    padding: const EdgeInsets.fromLTRB(9, 9, 9, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // A print with a white edge.
                        SizedBox(
                          height: done ? 120 : 190,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (own != null)
                                Image.file(
                                  ref.watch(filesProvider).of(own),
                                  fit: BoxFit.cover,
                                  cacheWidth: 900,
                                  errorBuilder: (_, _, _) => sample,
                                )
                              else if (done || lens == Lens.none)
                                sample
                              else
                                ClipRect(child: Filtered(lens, inks, coarse: .8, child: sample)),
                              if (done)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: l.accent),
                                    child: const Icon(
                                      Icons.check_sharp,
                                      size: 30,
                                      color: Hue.ink,
                                      semanticLabel: 'Done',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            const SizedBox(width: 5),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.name, style: l.title(25, done ? l.text : Hue.ink)),
                                  Text(c.about, style: l.body(15, done ? l.mute : const Color(0xFF4A5040))),
                                  const SizedBox(height: 3),
                                  Text(
                                    '+${c.signal} signal${c.scrip > 0 ? ', +${c.scrip} scrip' : ''}',
                                    style: l.strong(13.5, done ? l.accent : const Color(0xFFB23E00)),
                                  ),
                                ],
                              ),
                            ),
                            if (!done)
                              Container(
                                width: 54,
                                height: 54,
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: _orange),
                                child: const Icon(Icons.photo_camera_sharp, size: 27, color: Hue.ink),
                              ),
                            const SizedBox(width: 5),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}
