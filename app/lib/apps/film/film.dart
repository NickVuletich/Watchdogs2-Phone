import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/tracks.dart';
import '../../core/services/files.dart';
import '../../core/services/game.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'editor.dart';
import 'plan.dart';

final filmsProvider = Provider<List<Film>>(
  (ref) =>
      [for (final e in ref.watch(docsProvider('films')).entries) Film.of(e.key, e.value)]
        ..sort((a, b) => b.at.compareTo(a.at)),
);

/// Photos become a film.
class FilmApp extends ConsumerWidget {
  const FilmApp({super.key, this.film});
  final String? film;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = film == null ? null : ref.watch(filmsProvider).where((f) => f.id == film).firstOrNull;
    return f == null ? const _Shelf() : EditorPage(key: ValueKey(f.id), film: f);
  }
}

class _Shelf extends ConsumerWidget {
  const _Shelf();

  Future<void> _new(BuildContext context, WidgetRef ref) async {
    final ids = await pickShots(context, ref);
    if (ids == null || ids.isEmpty || !context.mounted) return;
    final now = ref.read(clockProvider)(), id = Game.newId();
    // Half a film already: a style, a title and a credit to change or remove.
    final f = styles.first.on(
      Film(
        id: id,
        at: now,
        title: dayText(now),
        credit: ref.read(prefsProvider).name,
        shots: [for (final p in ids) Shot(p)],
      ),
    );
    await ref.read(docsProvider('films').notifier).put(id, f.toJson());
    if (context.mounted) unawaited(context.push('/app/film/$id'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), films = ref.watch(filmsProvider), photos = ref.watch(photosProvider);
    return AppPage(
      title: 'Director',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Clapper(
            onTap: photos.isEmpty ? null : () => unawaited(_new(context, ref)),
            title: photos.isEmpty ? 'No photos yet' : 'New film',
            about: photos.isEmpty
                ? 'A film is cut from your photos in Gallery.'
                : 'Pick photos in the order you want to see them.',
          ),
          if (photos.isEmpty) ...[
            const SizedBox(height: 16),
            InkButton(
              'Open Camera',
              icon: Icons.camera_alt_sharp,
              wide: true,
              onTap: () => context.go('/app/cam'),
            ),
            const SizedBox(height: 10),
            InkButton('Add photos in Gallery', wide: true, quiet: true, onTap: () => context.go('/app/roll')),
          ],
          if (films.isNotEmpty) const Heading('Your films'),
          for (final f in films)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Semantics(
                container: true,
                button: true,
                label: 'Open ${f.title.isEmpty ? 'film' : f.title}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push('/app/film/${f.id}'),
                  child: Row(
                    children: [
                      SizedBox(
                        height: 116,
                        width: 150,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: f.shape.aspect,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: switch (photos
                                  .where((p) => p.id == f.shots.firstOrNull?.photo)
                                  .firstOrNull) {
                                final p? => Image.file(
                                  ref.read(filesProvider).of(p),
                                  fit: BoxFit.cover,
                                  cacheWidth: 400,
                                  excludeFromSemantics: true,
                                ),
                                null => ColoredBox(color: l.raised),
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.title.isEmpty ? 'Without a title' : f.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: l.title(27),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${f.shots.length} shot${f.shots.length == 1 ? '' : 's'}, '
                              '${mmss(Duration(milliseconds: (f.seconds * 1000).round()))}',
                              style: l.small(15),
                            ),
                            const SizedBox(height: 7),
                            Tag(f.made ? 'Video ready' : 'Not saved yet', color: f.made ? l.accent : l.mute),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A clapperboard that closes when it is tapped.
class Clapper extends ConsumerStatefulWidget {
  const Clapper({super.key, required this.title, required this.about, this.onTap});
  final String title, about;
  final VoidCallback? onTap;
  @override
  ConsumerState<Clapper> createState() => _ClapperState();
}

class _ClapperState extends ConsumerState<Clapper> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _clap() async {
    if (canMove(context, ref)) {
      await _c.animateTo(1, curve: Curves.easeInCubic);
      ref.slam();
      unawaited(_c.animateBack(0, duration: const Duration(milliseconds: 500), curve: Curves.easeOut));
    }
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: widget.onTap != null,
      label: '${widget.title}. ${widget.about}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap == null ? null : () => unawaited(_clap()),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => CustomPaint(painter: _BoardPainter(1 - _c.value), child: child),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 104, 22, 22),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: l.title(44, const Color(0xFFFFFBF2))),
                      const SizedBox(height: 6),
                      Text(widget.about, style: l.body(15.5, const Color(0xFFE4D8C2))),
                    ],
                  ),
                ),
                if (widget.onTap != null) ...[
                  const SizedBox(width: 12),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: l.accent),
                    child: const Icon(Icons.add_sharp, size: 34, color: Color(0xFFFFFFFF)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.open);
  final double open;

  @override
  void paint(Canvas c, Size s) {
    const ink = Color(0xFF1C1713), paper = Color(0xFFFFFBF2), bar = 34.0, top = 46.0;
    void stick(Rect r, double lean) {
      c
        ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = ink)
        ..save()
        ..clipRRect(RRect.fromRectAndRadius(r.deflate(3), const Radius.circular(3)));
      final w = s.width / 7;
      for (var x = -1; x < 9; x += 2) {
        c.drawPath(
          Path()..addPolygon([
            Offset(r.left + x * w, r.bottom),
            Offset(r.left + (x + 1) * w, r.bottom),
            Offset(r.left + (x + 1) * w + lean, r.top),
            Offset(r.left + x * w + lean, r.top),
          ], true),
          Paint()..color = paper,
        );
      }
      c.restore();
    }

    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(0, top, s.width, s.height), const Radius.circular(10)),
      Paint()..color = ink,
    );
    stick(Rect.fromLTWH(0, top, s.width, bar), -22);
    c
      ..save()
      ..translate(8, top)
      ..rotate(-.105 * open)
      ..translate(-8, -top);
    stick(Rect.fromLTWH(0, top - bar, s.width, bar), 22);
    c
      ..restore()
      ..drawCircle(const Offset(16, top), 5, Paint()..color = const Color(0xFFD8322A));
  }

  @override
  bool shouldRepaint(_BoardPainter o) => o.open != open;
}

/// Photos in the order they are tapped.
Future<List<String>?> pickShots(BuildContext context, WidgetRef ref, {int most = 24}) {
  final all = ref.read(photosProvider), files = ref.read(filesProvider);
  final picked = <String>[];
  return showInkSheet<List<String>>(
    context,
    (c) => StatefulBuilder(
      builder: (c, set) {
        final l = Look.of(c);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Which photos?', style: l.title(27)),
            const SizedBox(height: 4),
            Text('In the order you tap them, $most at most.', style: l.small(15)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130,
                mainAxisSpacing: 5,
                crossAxisSpacing: 5,
              ),
              itemCount: math.min(all.length, 90),
              itemBuilder: (_, i) {
                final p = all[i], n = picked.indexOf(p.id);
                return Semantics(
                  container: true,
                  button: true,
                  selected: n >= 0,
                  label: 'Photo ${i + 1}${n >= 0 ? ', number ${n + 1}' : ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () {
                      if (n < 0 && picked.length >= most) return ref.wrong();
                      ref.tick();
                      set(() => n >= 0 ? picked.removeAt(n) : picked.add(p.id));
                    },
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedPadding(
                          duration: const Duration(milliseconds: 120),
                          padding: EdgeInsets.all(n >= 0 ? 7 : 0),
                          child: Image.file(files.of(p), fit: BoxFit.cover, cacheWidth: 300),
                        ),
                        if (n >= 0)
                          DecoratedBox(
                            decoration: BoxDecoration(border: Border.all(color: l.accent, width: 4)),
                          ),
                        if (n >= 0)
                          Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 32,
                              height: 32,
                              color: l.accent,
                              alignment: Alignment.center,
                              child: Text('${n + 1}', style: l.title(20, const Color(0xFFFFFFFF))),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            InkButton(
              picked.isEmpty ? 'Tap a photo' : 'Use ${picked.length} photo${picked.length == 1 ? '' : 's'}',
              wide: true,
              onTap: picked.isEmpty ? null : () => Navigator.pop(c, [...picked]),
            ),
          ],
        );
      },
    ),
  );
}

String trackName(String? id) => bundledTracks.where((b) => b.id == id).firstOrNull?.title ?? 'No music';
