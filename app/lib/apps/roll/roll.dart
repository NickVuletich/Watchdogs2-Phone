import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/content/places.dart';
import '../../core/services/files.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'editor.dart';

class RollApp extends ConsumerStatefulWidget {
  const RollApp({super.key, this.photo});
  final String? photo;
  @override
  ConsumerState<RollApp> createState() => _RollAppState();
}

class _RollAppState extends ConsumerState<RollApp> {
  int _tab = 0;
  bool _busy = false;
  _Album? _album;

  /// Photos picked by hand. Null while nothing is being picked.
  Set<String>? _picked;

  Future<void> _import() async {
    setState(() => _busy = true);
    var n = 0;
    try {
      for (final f in await FilePicker.pickFiles(type: FileType.image)) {
        if (f.path == null) continue;
        await ref
            .read(photoServiceProvider)
            .add(await File(f.path!).readAsBytes(), Lens.none, imported: true);
        n++;
      }
    } on Object {
      if (mounted) say(context, 'That picture could not be read');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (n > 0) say(context, n == 1 ? 'One picture added' : '$n pictures added');
  }

  void _stopPicking() => setState(() => _picked = null);

  void _pick(Photo p) {
    ref.tick();
    setState(() {
      final now = {...?_picked};
      now.contains(p.id) ? now.remove(p.id) : now.add(p.id);
      _picked = now.isEmpty ? null : now;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), all = ref.watch(photosProvider);
    final start = all.indexWhere((p) => p.id == widget.photo);
    if (start >= 0) return Themed(look: _dark, child: _Viewer(start));
    final album = _album;
    final shown = switch (_tab) {
      1 when album != null => all.where(album.holds).toList(),
      2 => all.where((p) => p.favourite).toList(),
      _ => all,
    };
    final picked = _picked;
    return PopScope(
      canPop: picked == null && (album == null || _tab != 1),
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        setState(() => picked != null ? _picked = null : _album = null);
      },
      child: Stack(
        children: [
          AppPage(
            title: 'Gallery',
            actions: [
              if (_busy)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.6, color: l.mute),
                  ),
                )
              else
                IconTap(Icons.add_photo_alternate_sharp, 'Add from this phone', onTap: _import),
              IconTap(Icons.photo_camera_sharp, 'Open Camera', onTap: () => context.push('/app/cam')),
            ],
            tabs: ['All ${all.length}', 'Albums', 'Favourites'],
            tab: _tab,
            onTab: (i) => setState(() {
              _tab = i;
              _album = null;
              _picked = null;
            }),
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 200),
              layoutBuilder: (now, old) =>
                  Stack(alignment: Alignment.topCenter, fit: StackFit.expand, children: [...old, ?now]),
              child: KeyedSubtree(key: ValueKey((_tab, album?.name)), child: _body(l, all, shown, album)),
            ),
          ),
          if (picked != null) Positioned(left: 0, right: 0, bottom: 0, child: _PickBar(this, picked)),
        ],
      ),
    );
  }

  Widget _body(Look l, List<Photo> all, List<Photo> shown, _Album? album) {
    if (all.isNotEmpty && _tab == 1 && album == null) {
      return _Albums(all, (a) => setState(() => _album = a));
    }
    if (shown.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: 34),
          SizedBox(height: 180, width: 240, child: CustomPaint(painter: _FramesPainter(l))),
          Expanded(
            child: Empty(
              all.isEmpty ? 'No photos yet' : 'Nothing here yet',
              all.isEmpty
                  ? 'Photos you take in Camera are kept here, on this phone only.'
                  : 'Tap the star on a photo to keep it here.',
              action: all.isEmpty ? 'Take a photo' : null,
              onAction: () => context.push('/app/cam'),
            ),
          ),
        ],
      );
    }
    // One row of the album: a day's title, or up to three photos.
    final rows = <Widget>[
      if (album != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
          child: Row(
            children: [
              IconTap(Icons.arrow_back_sharp, 'All albums', onTap: () => setState(() => _album = null)),
              Expanded(child: Text(album.name, style: l.title(23))),
              Text('${shown.length}', style: l.small(15)),
            ],
          ),
        ),
    ];
    final days = <String, List<Photo>>{};
    for (final p in shown) {
      (days[dayText(p.at.toLocal())] ??= []).add(p);
    }
    for (final MapEntry(:key, value: day) in days.entries) {
      rows.add(_Day(key, day));
      var i = 0, turn = 0;
      while (i < day.length) {
        final left = day.length - i;
        final take = left == 2 || left == 4 ? 2 : math.min(left, 3);
        rows.add(_Tiles(day.sublist(i, i + take), way: take < 3 ? 0 : turn++ % 3, of: this));
        i += take;
      }
    }
    return ListView.builder(
      padding: EdgeInsets.only(bottom: _picked == null ? 24 : 110),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }
}

/// Photos that belong together. Made from what is known about them.
class _Album {
  const _Album(this.name, this.holds);
  final String name;
  final bool Function(Photo) holds;
}

class _Albums extends ConsumerWidget {
  const _Albums(this.all, this.onOpen);
  final List<Photo> all;
  final ValueChanged<_Album> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), files = ref.watch(filesProvider);
    final albums = [
      _Album('Edited', (p) => p.edited),
      _Album('Added from this phone', (p) => p.imported),
      for (final id in {for (final p in all) ?p.place})
        if (placeById[id] case final place?) _Album(place.name, (p) => p.place == id),
    ].where((a) => all.any(a.holds)).toList();
    if (albums.isEmpty) {
      return const Empty(
        'No albums yet',
        'Albums appear by themselves, from the places and the edits of your photos.',
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final cols = math.max(2, box.maxWidth ~/ 220), w = (box.maxWidth - 40 - 14 * (cols - 1)) / cols;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Wrap(
            spacing: 14,
            runSpacing: 20,
            children: [
              for (final a in albums)
                Builder(
                  builder: (context) {
                    final inside = all.where(a.holds).toList();
                    return Semantics(
                      container: true,
                      button: true,
                      label: '${a.name}, ${inside.length} photos',
                      excludeSemantics: true,
                      onTap: () => onOpen(a),
                      child: GestureDetector(
                        onTap: () {
                          ref.tick();
                          onOpen(a);
                        },
                        child: SizedBox(
                          width: w,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // The newest photo on top of a small pile.
                              SizedBox(
                                height: w,
                                child: Stack(
                                  children: [
                                    if (inside.length > 1)
                                      Positioned.fill(
                                        child: Transform.rotate(
                                          angle: .045,
                                          child: _print(l, files.of(inside[1]), .82),
                                        ),
                                      ),
                                    Positioned.fill(
                                      child: Transform.rotate(
                                        angle: inside.length > 1 ? -.02 : 0,
                                        child: _print(l, files.of(inside.first), .9),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(a.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: l.strong(16)),
                              Text(
                                inside.length == 1 ? '1 photo' : '${inside.length} photos',
                                style: l.small(13.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _print(Look l, File f, double k) => FractionallySizedBox(
    widthFactor: k,
    heightFactor: k,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: l.surface,
        boxShadow: const [BoxShadow(color: Color(0x38000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Image.file(
          f,
          fit: BoxFit.cover,
          cacheWidth: 500,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => ColoredBox(color: l.raised),
        ),
      ),
    ),
  );
}

/// What can be done with several photos at once.
class _PickBar extends ConsumerWidget {
  const _PickBar(this.page, this.ids);
  final _RollAppState page;
  final Set<String> ids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final photos = ref.watch(photosProvider).where((p) => ids.contains(p.id)).toList();
    final done = page._stopPicking;
    return Themed(
      look: _dark,
      child: Material(
        color: const Color(0xFF17171A),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconTap(Icons.close_sharp, 'Stop picking', color: Colors.white, onTap: done),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        photos.length == 1 ? '1 photo picked' : '${photos.length} photos picked',
                        style: l.strong(15.5, Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  _Do(Icons.star_sharp, 'Favourite', () async {
                    for (final p in photos.where((p) => !p.favourite)) {
                      await ref.read(photoServiceProvider).favourite(p);
                    }
                    done();
                  }),
                  _Do(Icons.ios_share_sharp, 'Share', () => shareFiles(context, ref, photos)),
                  _Do(Icons.save_alt_sharp, 'Save', () async {
                    await saveToLibrary(context, ref, photos);
                    done();
                  }),
                  _Do(Icons.delete_sharp, 'Delete', () async {
                    final n = photos.length;
                    if (!await confirm(
                      context,
                      n == 1 ? 'Delete this photo?' : 'Delete $n photos?',
                      'They are only stored here. They cannot be brought back.',
                      'Delete',
                    )) {
                      return;
                    }
                    for (final p in photos) {
                      await ref.read(photoServiceProvider).remove(p);
                    }
                    done();
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> saveToLibrary(BuildContext context, WidgetRef ref, List<Photo> photos) async {
  try {
    if (!await Gal.requestPermission()) {
      if (context.mounted) say(context, 'Photos are not allowed. You can change that in the system settings');
      return;
    }
    for (final p in photos) {
      await Gal.putImage(ref.read(filesProvider).of(p).path);
    }
    if (context.mounted) {
      say(
        context,
        photos.length == 1 ? 'Saved to your photo library' : '${photos.length} photos saved to your library',
      );
    }
  } on Object {
    if (context.mounted) say(context, 'The photo library did not accept it');
  }
}

Future<void> shareFiles(BuildContext context, WidgetRef ref, List<Photo> photos) async {
  final box = context.findRenderObject()! as RenderBox;
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [for (final p in photos) XFile(ref.read(filesProvider).of(p).path)],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
      ),
    );
  } on Object {
    if (context.mounted) say(context, 'Sharing is not available here');
  }
}

const _dark = Look(
  ground: Color(0xFF0B0B0B),
  surface: Color(0xFF1A1A1A),
  raised: Color(0xFF2E2E2E),
  line: Color(0xFF454545),
  text: Color(0xFFFFFFFF),
  mute: Color(0xFFB8B5AF),
  accent: Color(0xFFFFFFFF),
  width: 88,
  weight: 620,
  radius: 10,
);

/// Empty frames, waiting for photos.
class _FramesPainter extends CustomPainter {
  _FramesPainter(this.l);
  final Look l;
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()
      ..color = l.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final (r, on) in [
      (Rect.fromLTWH(0, 30, s.width * .56, s.height - 30), true),
      (Rect.fromLTWH(s.width * .6, 0, s.width * .4, s.height * .56), false),
      (Rect.fromLTWH(s.width * .6, s.height * .56 + 9, s.width * .4, s.height * .44 - 9), false),
    ]) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(10));
      c
        ..drawRRect(rr, Paint()..color = on ? l.raised : l.surface)
        ..drawRRect(rr, line);
      if (!on) continue;
      c
        ..drawCircle(r.topRight + const Offset(-34, 34), 13, Paint()..color = l.line)
        ..drawPath(
          Path()
            ..moveTo(r.left + 10, r.bottom - 12)
            ..lineTo(r.left + r.width * .4, r.top + r.height * .45)
            ..lineTo(r.left + r.width * .62, r.top + r.height * .7)
            ..lineTo(r.left + r.width * .75, r.top + r.height * .56)
            ..lineTo(r.right - 10, r.bottom - 12)
            ..close(),
          Paint()..color = l.line,
        );
    }
  }

  @override
  bool shouldRepaint(_FramesPainter o) => false;
}

class _Day extends StatelessWidget {
  const _Day(this.day, this.photos);
  final String day;
  final List<Photo> photos;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final where = {for (final p in photos) ?placeById[p.place]?.name}.take(2).join(' and ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(day, style: l.title(23))),
          if (where.isNotEmpty) Text('Near $where', style: l.small(14)),
        ],
      ),
    );
  }
}

/// Up to three photos in one row. [way] says where the large one is.
class _Tiles extends StatelessWidget {
  const _Tiles(this.photos, {required this.way, required this.of});
  final List<Photo> photos;
  final _RollAppState of;
  final int way;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(3, 0, 3, 3),
    child: LayoutBuilder(
      builder: (context, box) {
        const gap = 3.0;
        final w = box.maxWidth;
        if (photos.length == 1) return SizedBox(height: w * .75, child: _Tile(photos.first, of));
        if (photos.length == 2 || way == 2) {
          final n = photos.length, side = (w - gap * (n - 1)) / n;
          return SizedBox(
            height: side * 1.2,
            child: Row(
              children: [
                for (final (i, p) in photos.indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(child: _Tile(p, of)),
                ],
              ],
            ),
          );
        }
        final small = (w - 2 * gap) / 3, big = small * 2 + gap;
        final pair = SizedBox(
          width: small,
          child: Column(
            children: [
              Expanded(child: _Tile(photos[1], of)),
              const SizedBox(height: gap),
              Expanded(child: _Tile(photos[2], of)),
            ],
          ),
        );
        final one = SizedBox(width: big, child: _Tile(photos[0], of));
        return SizedBox(
          height: big,
          child: Row(
            children: way == 0
                ? [one, const SizedBox(width: gap), pair]
                : [pair, const SizedBox(width: gap), one],
          ),
        );
      },
    ),
  );
}

class _Tile extends ConsumerWidget {
  const _Tile(this.p, this.page);
  final Photo p;
  final _RollAppState page;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), picking = page._picked, on = picking?.contains(p.id) ?? false;
    void open() => picking == null ? context.push('/app/roll/${p.id}') : page._pick(p);
    return Semantics(
      container: true,
      button: true,
      selected: picking == null ? null : on,
      onTap: open,
      onLongPress: () => page._pick(p),
      label: 'Photo from ${dayText(p.at)}${p.favourite ? ', favourite' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: open,
        onLongPress: () => page._pick(p),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: l.raised,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 140),
                padding: EdgeInsets.all(on ? 9 : 0),
                child: Image.file(
                  ref.watch(filesProvider).of(p),
                  fit: BoxFit.cover,
                  cacheWidth: 800,
                  frameBuilder: (_, child, frame, now) => now
                      ? child
                      : AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: const Duration(milliseconds: 180),
                          child: child,
                        ),
                  errorBuilder: (_, _, _) => Icon(Icons.broken_image_sharp, color: l.mute),
                ),
              ),
            ),
            if (picking != null)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? l.accent : const Color(0x66000000),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: on ? Icon(Icons.check_sharp, size: 16, color: Look.on(l.accent)) : null,
                ),
              ),
            if (p.favourite)
              const Positioned(
                right: 8,
                bottom: 8,
                child: Icon(
                  Icons.star_sharp,
                  size: 20,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 6)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Viewer extends ConsumerStatefulWidget {
  const _Viewer(this.start);
  final int start;
  @override
  ConsumerState<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<_Viewer> {
  late final _pages = PageController(initialPage: widget.start);
  late int _at = widget.start;
  double _pull = 0;
  bool _zoomed = false, _editing = false, _bare = false, _before = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final all = ref.watch(photosProvider), files = ref.watch(filesProvider);
    if (all.isEmpty) return const Empty('No photos yet', 'Photos you take in Camera are kept here.');
    final i = _at.clamp(0, all.length - 1), p = all[i], t = p.at.toLocal();
    final place = placeById[p.place], prefs = ref.watch(prefsProvider);
    if (_editing) return Editor(p, key: ValueKey(p.id), onClose: () => setState(() => _editing = false));
    final quick = Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 200);
    return ColoredBox(
      color: l.ground,
      child: Column(
        children: [
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            child: _bare
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                place == null ? dayText(t) : place.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: l.title(21),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if (place != null) dayText(t),
                                  clockText(t, h24: prefs.clock24),
                                  if (p.scene || p.simPlace) 'simulated',
                                ].join(', '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: l.small(13.5),
                              ),
                            ],
                          ),
                        ),
                        Text('${i + 1} of ${all.length}', style: l.small(14)),
                        IconTap(Icons.info_outlined, 'Details', onTap: () => _details(p)),
                        IconTap(
                          p.favourite ? Icons.star_sharp : Icons.star_border_sharp,
                          p.favourite ? 'Remove from favourites' : 'Favourite',
                          onTap: () => ref.read(photoServiceProvider).favourite(p),
                        ),
                      ],
                    ),
                  ),
          ),
          Expanded(
            child: Stack(
              children: [
                AnimatedContainer(
                  // Follows the finger, and springs back when let go early.
                  duration: _pull == 0 ? quick : Duration.zero,
                  curve: Curves.easeOutCubic,
                  transformAlignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..translateByDouble(0, _pull, 0, 1)
                    ..scaleByDouble(1 - _pull / 1600, 1 - _pull / 1600, 1, 1),
                  child: PageView.builder(
                    controller: _pages,
                    physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                    itemCount: all.length,
                    onPageChanged: (n) => setState(() {
                      _at = n;
                      _zoomed = false;
                    }),
                    itemBuilder: (_, n) => _Zoom(
                      key: ValueKey(all[n].id),
                      onZoom: (z) {
                        if (z != _zoomed) setState(() => _zoomed = z);
                      },
                      onTap: () => setState(() => _bare = !_bare),
                      onPull: (dy) => setState(() => _pull = math.max(0, _pull + dy)),
                      onLetGo: (speed) {
                        final close = _pull > 110 || (_pull > 24 && speed > 700);
                        if (close && context.canPop()) {
                          ref.tick();
                          return context.pop();
                        }
                        setState(() => _pull = 0);
                      },
                      onHold: !all[n].edited ? null : (on) => setState(() => _before = on),
                      child: Image(
                        // Sharp when zoomed in, a third of the memory of a full camera picture.
                        image: ResizeImage(
                          FileImage(_before && n == i ? files.photo(all[n].raw) : files.of(all[n])),
                          width: 2400,
                          height: 2400,
                          policy: ResizeImagePolicy.fit,
                        ),
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) =>
                            const Empty('This file is gone', 'It may have been removed outside the app.'),
                      ),
                    ),
                  ),
                ),
                if (_before)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xA6000000),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('Before your changes', style: l.strong(13.5)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _bare
                ? const SizedBox(width: double.infinity)
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                        child: Row(children: _actions(p, all.length == 1)),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _details(Photo p) => showInkSheet<void>(context, (c) {
    final place = placeById[p.place], t = p.at.toLocal(), f = ref.read(filesProvider).of(p);
    final l = Look.of(c), bytes = f.existsSync() ? f.lengthSync() : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Details', style: l.title(25)),
        const SizedBox(height: 12),
        Fact('Taken', '${dayText(t)}, ${clockText(t, h24: ref.read(prefsProvider).clock24)}'),
        Fact(
          'Place',
          place == null
              ? (p.lat == null ? 'Not known' : '${p.lat!.toStringAsFixed(4)}, ${p.lon!.toStringAsFixed(4)}')
              : 'Near ${place.name}${p.simPlace ? ', simulated' : ''}',
        ),
        Fact(
          'Camera',
          p.imported
              ? 'Added from this phone'
              : p.scene
              ? 'Simulated'
              : 'This phone',
        ),
        Fact('Filter', p.lens.label),
        Fact('Changes', p.edit.plain ? 'None' : 'Edited, the original is kept'),
        Fact('Size', bytes == 0 ? 'File is gone' : '${(bytes / 1048576).toStringAsFixed(1)} MB'),
        if (place != null || p.lat != null) ...[
          const SizedBox(height: 14),
          InkButton(
            'Show on the map',
            icon: Icons.map_sharp,
            wide: true,
            onTap: () {
              Navigator.pop(c);
              context.push(
                place != null ? '/app/atlas?place=${place.id}' : '/app/atlas?lat=${p.lat}&lon=${p.lon}',
              );
            },
          ),
        ],
      ],
    );
  });

  List<Widget> _actions(Photo p, bool last) => [
    _Do(Icons.tune_sharp, 'Edit', () => setState(() => _editing = true)),
    _Do(Icons.campaign_sharp, 'Post', () => context.push('/app/scout/feed/new?photo=${p.id}')),
    _Do(Icons.wallpaper_sharp, 'Wallpaper', () async {
      final set = ref.read(prefsProvider.notifier).set;
      await set('wallpaperPhoto', p.file);
      await set('wallpaper', 6);
      if (mounted) say(context, 'On your home screen');
    }),
    _Do(Icons.save_alt_sharp, 'Save', () => saveToLibrary(context, ref, [p])),
    _Do(Icons.ios_share_sharp, 'Share', () => shareFiles(context, ref, [p])),
    _Do(Icons.delete_sharp, 'Delete', () async {
      if (!await confirm(
        context,
        'Delete this photo?',
        'It is only stored here. It cannot be brought back.',
        'Delete',
      )) {
        return;
      }
      await ref.read(photoServiceProvider).remove(p);
      if (last && mounted) context.go('/app/roll');
    }),
  ];
}

/// One photo: pinch or double tap to look closer, tap to hide the controls.
class _Zoom extends StatefulWidget {
  const _Zoom({
    super.key,
    required this.child,
    required this.onZoom,
    required this.onTap,
    required this.onPull,
    required this.onLetGo,
    this.onHold,
  });

  /// One finger moving down while the photo fits the screen.
  final ValueChanged<double> onPull, onLetGo;
  final Widget child;
  final ValueChanged<bool> onZoom;
  final VoidCallback onTap;
  final ValueChanged<bool>? onHold;
  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(() => _view.value = _path!.transform(Curves.easeOutCubic.transform(_fly.value)));
  Matrix4Tween? _path;

  @override
  void dispose() {
    _fly.dispose();
    _view.dispose();
    super.dispose();
  }

  void _double(Offset at) {
    final near = _view.value.getMaxScaleOnAxis() > 1.05;
    const z = 2.6;
    final to = near
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(at.dx * (1 - z), at.dy * (1 - z), 0, 1)
            ..scaleByDouble(z, z, z, 1));
    widget.onZoom(!near);
    if (MediaQuery.disableAnimationsOf(context)) {
      _view.value = to;
      return;
    }
    _path = Matrix4Tween(begin: _view.value, end: to);
    unawaited(_fly.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) {
    var at = Offset.zero;
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => at = d.localPosition,
      onDoubleTap: () => _double(at),
      onLongPressStart: widget.onHold == null ? null : (_) => widget.onHold!(true),
      onLongPressEnd: widget.onHold == null ? null : (_) => widget.onHold!(false),
      child: InteractiveViewer(
        transformationController: _view,
        maxScale: 6,
        onInteractionUpdate: (d) {
          if (d.pointerCount > 1) return widget.onZoom(true);
          if (_view.value.getMaxScaleOnAxis() <= 1.02) widget.onPull(d.focalPointDelta.dy);
        },
        onInteractionEnd: (d) {
          final near = _view.value.getMaxScaleOnAxis() > 1.02;
          widget.onZoom(near);
          if (!near) widget.onLetGo(d.velocity.pixelsPerSecond.dy);
        },
        child: Center(child: widget.child),
      ),
    );
  }
}

class _Do extends StatelessWidget {
  const _Do(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final FutureOr<void> Function() onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(),
          child: ExcludeSemantics(
            child: SizedBox(
              height: 60,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(height: 32, child: Icon(icon, size: 23, color: l.text)),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                    style: l.small(12, l.text),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
