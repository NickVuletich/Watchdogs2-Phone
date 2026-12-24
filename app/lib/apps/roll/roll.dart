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
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';

class RollApp extends ConsumerStatefulWidget {
  const RollApp({super.key, this.photo});
  final String? photo;
  @override
  ConsumerState<RollApp> createState() => _RollAppState();
}

class _RollAppState extends ConsumerState<RollApp> {
  int _tab = 0;
  bool _busy = false;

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

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), all = ref.watch(photosProvider);
    final start = all.indexWhere((p) => p.id == widget.photo);
    if (start >= 0) return Themed(look: _dark, child: _Viewer(start));
    final shown = switch (_tab) {
      1 => all.where((p) => p.favourite).toList(),
      2 => all.where((p) => p.lens != Lens.none).toList(),
      _ => all,
    };
    // One row of the album: a day's title, or up to three photos.
    final rows = <Widget>[];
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
        rows.add(_Tiles(day.sublist(i, i + take), way: take < 3 ? 0 : turn++ % 3));
        i += take;
      }
    }
    return AppPage(
      title: 'Gallery',
      actions: [
        IconTap(Icons.add_photo_alternate_sharp, 'Add from this phone', onTap: _busy ? null : _import),
        IconTap(Icons.photo_camera_sharp, 'Open Camera', onTap: () => context.push('/app/cam')),
      ],
      tabs: ['All ${all.length}', 'Favourites', 'Printed'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: shown.isEmpty
          ? Column(
              children: [
                const SizedBox(height: 34),
                SizedBox(height: 180, width: 240, child: CustomPaint(painter: _FramesPainter(l))),
                Expanded(
                  child: Empty(
                    all.isEmpty ? 'No photos yet' : 'Nothing here yet',
                    all.isEmpty
                        ? 'Photos you take in Camera are kept here, on this phone only.'
                        : 'Mark a favourite or add a print filter to see it here.',
                    action: all.isEmpty ? 'Take a photo' : null,
                    onAction: () => context.push('/app/cam'),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: rows.length,
              itemBuilder: (_, i) => rows[i],
            ),
    );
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
  const _Tiles(this.photos, {required this.way});
  final List<Photo> photos;
  final int way;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(3, 0, 3, 3),
    child: LayoutBuilder(
      builder: (context, box) {
        const gap = 3.0;
        final w = box.maxWidth;
        if (photos.length == 1) return SizedBox(height: w * .75, child: _Tile(photos.first));
        if (photos.length == 2 || way == 2) {
          final n = photos.length, side = (w - gap * (n - 1)) / n;
          return SizedBox(
            height: side * 1.2,
            child: Row(
              children: [
                for (final (i, p) in photos.indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(child: _Tile(p)),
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
              Expanded(child: _Tile(photos[1])),
              const SizedBox(height: gap),
              Expanded(child: _Tile(photos[2])),
            ],
          ),
        );
        final one = SizedBox(width: big, child: _Tile(photos[0]));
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
  const _Tile(this.p);
  final Photo p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Photo from ${dayText(p.at)}${p.favourite ? ', favourite' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => context.push('/app/roll/${p.id}'),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: l.raised,
              child: Image.file(
                ref.watch(filesProvider).of(p),
                fit: BoxFit.cover,
                cacheWidth: 800,
                errorBuilder: (_, _, _) => Icon(Icons.broken_image_sharp, color: l.mute),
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
  bool _printing = false, _zoomed = false, _filters = false, _bare = false, _before = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _lens(Photo p, Lens l) async {
    if (_printing || p.lens == l) return;
    setState(() => _printing = true);
    ref.tick();
    try {
      await ref.read(photoServiceProvider).relens(p, l);
    } on Object {
      if (mounted) say(context, 'The filter could not be applied');
    }
    if (mounted) setState(() => _printing = false);
  }

  Future<void> _export(Photo p) async {
    try {
      if (!await Gal.requestPermission()) {
        if (mounted) say(context, 'Photos are not allowed. You can change that in the system settings');
        return;
      }
      await Gal.putImage(ref.read(filesProvider).of(p).path);
      if (mounted) say(context, 'Saved to your photo library');
    } on Object {
      if (mounted) say(context, 'The photo library did not accept it');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final all = ref.watch(photosProvider), files = ref.watch(filesProvider);
    if (all.isEmpty) return const Empty('No photos yet', 'Photos you take in Camera are kept here.');
    final i = _at.clamp(0, all.length - 1), p = all[i], t = p.at.toLocal();
    final place = placeById[p.place], prefs = ref.watch(prefsProvider);
    final inks = Inks.all[prefs.inks.clamp(0, Inks.all.length - 1)];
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
                PageView.builder(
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
                    onHold: all[n].lens == Lens.none ? null : (on) => setState(() => _before = on),
                    child: Image.file(
                      _before && n == i ? files.photo(all[n].raw) : files.of(all[n]),
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          const Empty('This file is gone', 'It may have been removed outside the app.'),
                    ),
                  ),
                ),
                if (_filters && p.lens != Lens.none && !_bare)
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
                          child: Text(
                            _before ? 'Without the filter' : 'Hold the photo to compare',
                            style: l.strong(13.5),
                          ),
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
                      if (_filters)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: LensStrip(
                            value: p.lens,
                            busy: _printing,
                            inks: inks,
                            sample: (_) => Image.file(
                              files.photo(p.raw),
                              fit: BoxFit.cover,
                              cacheWidth: 200,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => ColoredBox(color: l.raised),
                            ),
                            onPick: (x) => _lens(p, x),
                          ),
                        ),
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

  List<Widget> _actions(Photo p, bool last) => [
    _Do(Icons.auto_awesome_sharp, 'Filter', () => setState(() => _filters = !_filters), on: _filters),
    _Do(Icons.campaign_sharp, 'Post', () => context.push('/app/scout/feed/new?photo=${p.id}')),
    _Do(Icons.wallpaper_sharp, 'Wallpaper', () async {
      final set = ref.read(prefsProvider.notifier).set;
      await set('wallpaperPhoto', p.file);
      await set('wallpaper', 6);
      if (mounted) say(context, 'On your home screen');
    }),
    _Do(Icons.save_alt_sharp, 'Export', () => _export(p)),
    _Do(Icons.ios_share_sharp, 'Share', () async {
      final box = context.findRenderObject()! as RenderBox;
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(ref.read(filesProvider).of(p).path)],
            sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
          ),
        );
      } on Object {
        if (mounted) say(context, 'Sharing is not available here');
      }
    }),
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
  const _Zoom({super.key, required this.child, required this.onZoom, required this.onTap, this.onHold});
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
          if (d.pointerCount > 1) widget.onZoom(true);
        },
        onInteractionEnd: (_) => widget.onZoom(_view.value.getMaxScaleOnAxis() > 1.02),
        child: Center(child: widget.child),
      ),
    );
  }
}

class _Do extends StatelessWidget {
  const _Do(this.icon, this.label, this.onTap, {this.on = false});
  final IconData icon;
  final String label;
  final FutureOr<void> Function() onTap;
  final bool on;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: on,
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
                  Container(
                    width: 44,
                    height: 32,
                    decoration: BoxDecoration(
                      color: on ? l.text : const Color(0x00000000),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, size: 23, color: on ? l.ground : l.text),
                  ),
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
