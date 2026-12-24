import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/audio.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

Inks _inksOf(Track t) => Inks.all[t.album.codeUnits.fold(t.artist.length, (a, b) => a + b) % 4];

class Cover extends StatelessWidget {
  const Cover(this.t, {super.key, this.cell = 4, this.animate = false});
  final Track t;
  final double cell;
  final bool animate;
  @override
  Widget build(BuildContext context) {
    final art = Poster(seed: t.art, inks: _inksOf(t), cell: cell, animate: animate);
    return t.cover == null
        ? art
        : Image.file(File(t.cover!), fit: BoxFit.cover, errorBuilder: (_, _, _) => art);
  }
}

class DeckApp extends ConsumerStatefulWidget {
  const DeckApp({super.key, this.page});
  final String? page;
  @override
  ConsumerState<DeckApp> createState() => _DeckAppState();
}

class _DeckAppState extends ConsumerState<DeckApp> {
  int _tab = 0;
  bool _adding = false;

  Future<void> _import() async {
    setState(() => _adding = true);
    var ok = 0, bad = 0;
    try {
      final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: MusicFiles.kinds);
      for (final f in picked) {
        if (f.path != null && await ref.read(musicFilesProvider).add(File(f.path!), name: f.name)) {
          ok++;
        } else {
          bad++;
        }
      }
    } on Object {
      bad++;
    }
    if (!mounted) return;
    setState(() => _adding = false);
    if (ok + bad > 0) {
      say(context, bad == 0 ? '$ok added' : '$ok added, $bad could not be read');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.page == 'now') return const _NowPage();
    final lists = ref.watch(docsProvider('playlists'));
    if (lists.containsKey(widget.page)) return _ListPage(widget.page!);
    final tracks = ref.watch(libraryProvider);
    return AppPage(
      title: 'Deck',
      color: Hue.flare,
      actions: [IconTap(Icons.library_add_sharp, 'Add audio files', onTap: _adding ? null : _import)],
      tabs: ['Tracks ${tracks.length}', 'Playlists ${lists.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: Column(
        children: [
          Expanded(
            child: _tab == 0
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 6, 24),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 10, bottom: 12),
                        child: Row(
                          children: [
                            InkButton(
                              'Play all',
                              icon: Icons.play_arrow_sharp,
                              onTap: () =>
                                  ref.read(playerProvider.notifier).playAll([for (final t in tracks) t.id]),
                            ),
                            const SizedBox(width: 10),
                            InkButton(
                              'Shuffle',
                              icon: Icons.shuffle_sharp,
                              quiet: true,
                              color: Hue.line,
                              onTap: () {
                                final p = ref.read(playerProvider.notifier);
                                if (!ref.read(playerProvider).shuffle) p.shuffle();
                                final ids = [for (final t in tracks) t.id];
                                p.playAll(ids, from: ids[math.Random().nextInt(ids.length)]);
                              },
                            ),
                          ],
                        ),
                      ),
                      for (final t in tracks)
                        TrackRow(
                          t,
                          onTap: () => ref.read(playerProvider.notifier).playAll([
                            for (final t in tracks) t.id,
                          ], from: t.id),
                          onMore: () => _more(context, ref, t),
                        ),
                    ],
                  )
                : lists.isEmpty
                ? Empty(
                    'No playlists',
                    'Put tracks together in your own order.',
                    action: 'New playlist',
                    onAction: () => _newList(context, ref),
                  )
                : ListView(
                    padding: Gap.page,
                    children: [
                      for (final e in lists.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Panel(
                            padding: EdgeInsets.zero,
                            onTap: () => context.push('/app/deck/${e.key}'),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 68,
                                  height: 68,
                                  child: Poster(
                                    seed: e.key.hashCode & 0xff,
                                    inks: Inks.all[e.key.hashCode % 4],
                                    cell: 3.6,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(child: Text(e.value['name']! as String, style: Type.display(18))),
                                Text(
                                  '${(e.value['tracks'] as List?)?.length ?? 0}',
                                  style: Type.state(14, Hue.mute),
                                ),
                                const SizedBox(width: 16),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      InkButton('New playlist', icon: Icons.add_sharp, onTap: () => _newList(context, ref)),
                    ],
                  ),
          ),
          const NowBar(),
        ],
      ),
    );
  }
}

Future<String?> _newList(BuildContext context, WidgetRef ref, {String? withTrack}) async {
  final c = TextEditingController();
  final name = await showInkSheet<String>(
    context,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('New playlist', style: Type.display(24)),
        const SizedBox(height: 14),
        TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          style: Type.body(17),
          decoration: inkField('Name'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        InkButton('Create', wide: true, onTap: () => Navigator.pop(ctx, c.text)),
      ],
    ),
  );
  if (name == null) return null;
  final id = Game.newId();
  await ref.read(docsProvider('playlists').notifier).put(id, {
    'name': name.trim().isEmpty ? 'Untitled' : name.trim(),
    'tracks': [?withTrack],
  });
  return id;
}

Future<void> _more(BuildContext context, WidgetRef ref, Track t) async {
  final lists = ref.read(docsProvider('playlists'));
  await showInkSheet<void>(
    context,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.title, style: Type.display(22)),
        Text([t.artist, if (t.album.isNotEmpty) t.album].join(', '), style: Type.body(14, Hue.mute)),
        const Heading('Add to'),
        for (final e in lists.entries)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 13),
            onTap: () async {
              Navigator.pop(c);
              final had = (e.value['tracks'] as List? ?? const []).cast<String>();
              if (had.contains(t.id)) return say(context, 'Already in ${e.value['name']}');
              await ref.read(docsProvider('playlists').notifier).put(e.key, {
                ...e.value,
                'tracks': [...had, t.id],
              });
              if (context.mounted) say(context, 'Added to ${e.value['name']}');
            },
            child: Text(e.value['name']! as String, style: Type.body(16)),
          ),
        const SizedBox(height: 8),
        InkButton(
          'New playlist',
          icon: Icons.add_sharp,
          quiet: true,
          onTap: () async {
            Navigator.pop(c);
            await _newList(context, ref, withTrack: t.id);
          },
        ),
        if (!t.bundled) ...[
          const SizedBox(height: 18),
          HoldButton(
            'Remove from this phone',
            color: Hue.alert,
            onDone: () async {
              Navigator.pop(c);
              await ref.read(musicFilesProvider).remove(t.id);
            },
          ),
        ],
      ],
    ),
  );
}

class TrackRow extends ConsumerWidget {
  const TrackRow(
    this.t, {
    super.key,
    required this.onTap,
    this.onMore,
    this.moreIcon = Icons.more_horiz_sharp,
  });
  final Track t;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final IconData moreIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerProvider.select((p) => p.id == t.id));
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(width: 52, height: 52, child: Cover(t, cell: 3.2)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.strong(16, now ? Hue.flare : Hue.paper),
                    ),
                    Text(
                      t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body(13.5, Hue.mute),
                    ),
                  ],
                ),
              ),
              if (t.length != null) Text(mmss(t.length!), style: Type.state(12, Hue.mute)),
              if (onMore != null)
                IconTap(moreIcon, 'More for ${t.title}', onTap: onMore, color: Hue.mute, size: 21)
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListPage extends ConsumerWidget {
  const _ListPage(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(docsProvider('playlists'))[id];
    if (doc == null) return const Empty('This playlist is gone', 'Go back to see the others.');
    final byId = {for (final t in ref.watch(libraryProvider)) t.id: t};
    final ids = (doc['tracks'] as List? ?? const []).cast<String>().where(byId.containsKey).toList();
    final docs = ref.read(docsProvider('playlists').notifier);
    return AppPage(
      title: doc['name']! as String,
      color: Hue.flare,
      actions: [
        IconTap(
          Icons.delete_sharp,
          'Delete playlist',
          color: Hue.mute,
          onTap: () async {
            if (await confirm(
              context,
              'Delete "${doc['name']}"?',
              'The tracks stay in your library.',
              'Delete',
            )) {
              if (context.mounted) context.go('/app/deck');
              await docs.remove(id);
            }
          },
        ),
      ],
      child: Column(
        children: [
          Expanded(
            child: ids.isEmpty
                ? const Empty('No tracks yet', 'Use the three dots next to a track to add it here.')
                : ReorderableListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 6, 24),
                    header: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          InkButton(
                            'Play',
                            icon: Icons.play_arrow_sharp,
                            onTap: () => ref.read(playerProvider.notifier).playAll(ids),
                          ),
                          const SizedBox(width: 12),
                          Text('Hold a track to move it', style: Type.body(13.5, Hue.mute)),
                        ],
                      ),
                    ),
                    onReorderItem: (a, b) {
                      final next = [...ids];
                      next.insert(b, next.removeAt(a));
                      docs.put(id, {...doc, 'tracks': next});
                    },
                    children: [
                      for (final t in ids)
                        TrackRow(
                          byId[t]!,
                          key: ValueKey(t),
                          onTap: () => ref.read(playerProvider.notifier).playAll(ids, from: t),
                          moreIcon: Icons.close_sharp,
                          onMore: () => docs.put(id, {
                            ...doc,
                            'tracks': [...ids]..remove(t),
                          }),
                        ),
                    ],
                  ),
          ),
          const NowBar(),
        ],
      ),
    );
  }
}

class NowBar extends ConsumerWidget {
  const NowBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(nowProvider), p = ref.watch(playerProvider);
    if (t == null) return const SizedBox();
    final at = ref.watch(playheadProvider), all = t.length ?? Duration.zero;
    return Semantics(
      container: true,
      button: true,
      label: 'Now playing',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.push('/app/deck/now'),
        child: Column(
          children: [
            Container(
              height: 4,
              alignment: Alignment.centerLeft,
              color: Hue.line,
              child: FractionallySizedBox(
                widthFactor: all == Duration.zero
                    ? 0
                    : (at.inMilliseconds / all.inMilliseconds).clamp(0.0, 1.0),
                child: const ColoredBox(color: Hue.flare, child: SizedBox.expand()),
              ),
            ),
            Container(
              color: Hue.ink3,
              height: 64,
              child: Row(
                children: [
                  SizedBox(width: 64, height: 64, child: Cover(t)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Type.strong(15.5)),
                        Text(
                          p.problem ?? t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Type.body(13, p.problem == null ? Hue.mute : Hue.alert),
                        ),
                      ],
                    ),
                  ),
                  IconTap(
                    p.on ? Icons.pause_sharp : Icons.play_arrow_sharp,
                    p.on ? 'Pause' : 'Play',
                    size: 30,
                    onTap: ref.read(playerProvider.notifier).toggle,
                  ),
                  IconTap(
                    Icons.skip_next_sharp,
                    'Next',
                    size: 28,
                    onTap: ref.read(playerProvider.notifier).next,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NowPage extends ConsumerWidget {
  const _NowPage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(nowProvider), p = ref.watch(playerProvider), play = ref.read(playerProvider.notifier);
    if (t == null) {
      return Empty(
        'Nothing playing',
        'Choose a track in Deck.',
        action: 'Open Deck',
        onAction: () => context.go('/app/deck'),
      );
    }
    final byId = {for (final t in ref.watch(libraryProvider)) t.id: t};
    return ColoredBox(
      color: Hue.ink,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          AspectRatio(aspectRatio: 1.12, child: Cover(t, cell: 7, animate: p.on && canMove(context, ref))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Misprint(t.title, size: 34, a: _inksOf(t).a, lines: 1),
                const SizedBox(height: 4),
                Text(
                  [t.artist, if (t.album.isNotEmpty) t.album].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.body(16, Hue.mute),
                ),
                if (p.problem != null) Text(p.problem!, style: Type.strong(14, Hue.alert)),
                const SizedBox(height: 16),
                _Seek(t, _inksOf(t).a),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconTap(
                      Icons.shuffle_sharp,
                      p.shuffle ? 'Shuffle on' : 'Shuffle off',
                      color: p.shuffle ? Hue.flare : Hue.mute,
                      onTap: play.shuffle,
                    ),
                    IconTap(Icons.skip_previous_sharp, 'Previous', size: 38, onTap: play.previous),
                    Semantics(
                      container: true,
                      button: true,
                      label: p.on ? 'Pause' : 'Play',
                      child: GestureDetector(
                        onTap: () {
                          ref.thud();
                          play.toggle();
                        },
                        child: Container(
                          width: 78,
                          height: 70,
                          decoration: BoxDecoration(
                            color: Hue.paper,
                            boxShadow: [BoxShadow(color: _inksOf(t).a, offset: const Offset(4, 4))],
                          ),
                          child: Icon(
                            p.on ? Icons.pause_sharp : Icons.play_arrow_sharp,
                            size: 44,
                            color: Hue.ink,
                          ),
                        ),
                      ),
                    ),
                    IconTap(Icons.skip_next_sharp, 'Next', size: 38, onTap: play.next),
                    IconTap(
                      p.again == Again.one ? Icons.repeat_one_sharp : Icons.repeat_sharp,
                      'Repeat ${p.again.name}',
                      color: p.again == Again.off ? Hue.mute : Hue.flare,
                      onTap: play.repeat,
                    ),
                  ],
                ),
                const Heading('Up next'),
                if (p.at + 1 >= p.queue.length)
                  Text(
                    p.again == Again.off ? 'This is the last one.' : 'Then it starts again.',
                    style: Type.body(14.5, Hue.mute),
                  ),
                for (var i = p.at + 1; i < p.queue.length; i++)
                  if (byId[p.queue[i]] case final n?) TrackRow(n, onTap: () => play.jump(i)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The track's real loudness as columns of dots. Drag to move.
class _Seek extends ConsumerWidget {
  const _Seek(this.t, this.color);
  final Track t;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = ref.watch(playheadProvider), all = t.length ?? Duration.zero;
    final v = all == Duration.zero ? 0.0 : (at.inMilliseconds / all.inMilliseconds).clamp(0.0, 1.0);
    void go(double x, double w) {
      if (all > Duration.zero) ref.read(playerProvider.notifier).seek(all * (x / w).clamp(0.0, 1.0));
    }

    return Column(
      children: [
        LayoutBuilder(
          builder: (_, box) => Semantics(
            slider: true,
            label: 'Position',
            value: '${mmss(at)} of ${mmss(all)}',
            increasedValue: mmss(at + const Duration(seconds: 10)),
            decreasedValue: mmss(at),
            onIncrease: () => go(v * box.maxWidth + box.maxWidth * .1, box.maxWidth),
            onDecrease: () => go(v * box.maxWidth - box.maxWidth * .1, box.maxWidth),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => go(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => go(d.localPosition.dx, box.maxWidth),
              child: CustomPaint(size: Size(box.maxWidth, 64), painter: _WavePainter(t.wave, v, color)),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(mmss(at), style: Type.state(13)),
            const Spacer(),
            Text(mmss(all), style: Type.state(13, Hue.mute)),
          ],
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.wave, this.v, this.color);
  final List<int>? wave;
  final double v;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final n = (s.width / 7).floor(), on = Paint()..color = color, off = Paint()..color = Hue.line;
    for (var i = 0; i < n; i++) {
      final w = wave, level = w == null ? .22 : w[i * w.length ~/ n] / 99;
      final played = i / n < v, dots = math.max(1, (level * 7).round());
      for (var d = 0; d < dots; d++) {
        final y = s.height / 2 + (d - (dots - 1) / 2) * 7.6;
        c.drawCircle(Offset(i * 7 + 3.5, y), played ? 3.1 : 2.2, played ? on : off);
      }
    }
    c.drawRect(Rect.fromLTWH(v * s.width - 1.5, 0, 3, s.height), Paint()..color = Hue.paper);
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.v != v || o.wave != wave;
}
