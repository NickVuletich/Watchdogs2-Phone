import 'dart:io';
import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/audio.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../core/services/shelf.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'finder.dart';
import 'sleeve.dart';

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
    final page = widget.page ?? '';
    if (page == 'now') return const _NowPage();
    if (page == 'find') return const FinderPage();
    final lists = ref.watch(docsProvider('playlists'));
    if (lists.containsKey(page)) return _ListPage(page);
    final tracks = ref.watch(libraryProvider);
    if (page.startsWith('al-') || page.startsWith('ar-')) {
      final of = tracks.where((t) => t.id == page.substring(3)).firstOrNull;
      if (of != null) return _RecordPage(of, artist: page.startsWith('ar-'));
    }
    return AppPage(
      title: 'Music',
      actions: [IconTap(Icons.library_add_sharp, 'Add audio files', onTap: _adding ? null : _import)],
      tabs: ['Library', 'Playlists ${lists.length}'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      backdrop: Glow(tintOf(ref.watch(nowProvider))),
      child: Column(
        children: [
          Expanded(child: _tab == 0 ? _Library(tracks) : _Playlists(lists, tracks)),
          const NowBar(),
        ],
      ),
    );
  }
}

/// Coloured light from the top of the page.
class Glow extends StatelessWidget {
  const Glow(this.color, {super.key, this.reach = .62});
  final Color color;
  final double reach;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, reach],
        colors: [
          Color.alphaBlend(color.withValues(alpha: .6), Look.of(context).ground),
          Look.of(context).ground,
        ],
      ),
    ),
  );
}

/// The first track of every group, in the order of [tracks].
List<Track> _firsts(List<Track> tracks, String Function(Track) key) {
  final seen = <String>{};
  return [
    for (final t in tracks)
      if (key(t).isNotEmpty && seen.add(key(t))) t,
  ];
}

void _shuffle(WidgetRef ref, List<String> ids) {
  if (ids.isEmpty) return;
  final p = ref.read(playerProvider.notifier);
  if (!ref.read(playerProvider).shuffle) p.shuffle();
  unawaited(p.playAll(ids, from: ids[math.Random().nextInt(ids.length)]));
}

/// Play and shuffle, side by side.
class _PlayPair extends ConsumerWidget {
  const _PlayPair(this.ids, {this.label = 'Play all'});
  final List<String> ids;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      Expanded(
        child: InkButton(
          label,
          icon: Icons.play_arrow_sharp,
          wide: true,
          onTap: ids.isEmpty ? null : () => ref.read(playerProvider.notifier).playAll(ids),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: InkButton(
          'Shuffle',
          icon: Icons.shuffle_sharp,
          quiet: true,
          wide: true,
          onTap: ids.isEmpty ? null : () => _shuffle(ref, ids),
        ),
      ),
    ],
  );
}

class _Library extends ConsumerStatefulWidget {
  const _Library(this.tracks);
  final List<Track> tracks;
  @override
  ConsumerState<_Library> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<_Library> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final tracks = q.isEmpty
        ? widget.tracks
        : [
            for (final t in widget.tracks)
              if ('${t.title} ${t.artist} ${t.album}'.toLowerCase().contains(q)) t,
          ];
    final l = Look.of(context), ids = [for (final t in tracks) t.id];
    // A large library shows its first records here, and search finds the rest.
    final albums = _firsts(tracks, (t) => t.album).take(24).toList();
    final artists = _firsts(tracks, (t) => t.artist).take(24).toList();
    const side = EdgeInsets.symmetric(horizontal: 20);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.tracks.length > 12)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: TextField(
                    style: l.body(16.5),
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    decoration: inkField(
                      context,
                      'Song, artist or album',
                      prefix: Icon(Icons.search_sharp, color: l.mute),
                    ),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                ),
              if (tracks.isEmpty)
                Padding(
                  padding: side,
                  child: Text('Nothing by that name.', style: l.body(16, l.mute)),
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 8, 6, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, a) in albums.indexed)
                      _Card(
                        width: i == 0 ? 216 : 176,
                        picture: Sleeve(a, radius: 10),
                        title: a.album,
                        about: a.artist,
                        onTap: () => context.push('/app/deck/al-${a.id}'),
                      ),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: _PlayPair(ids)),
              if (q.isEmpty) ...[
                const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 0), child: _FinderDoor()),
                const Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 0), child: _ShelfDoor()),
              ],
              if (artists.isNotEmpty) const Padding(padding: side, child: Heading('Artists')),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 0, 6, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final a in artists)
                      Semantics(
                        container: true,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => context.push('/app/deck/ar-${a.id}'),
                          child: Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: SizedBox(
                              width: 104,
                              child: Column(
                                children: [
                                  ArtistFace(a, size: 104),
                                  const SizedBox(height: 8),
                                  Text(
                                    a.artist,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: l.strong(14).copyWith(height: 1.15),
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
              Padding(
                padding: side,
                child: Heading('Tracks', trailing: Text('${tracks.length}', style: l.title(21, l.mute))),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 24),
          sliver: SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (_, i) => TrackRow(
              tracks[i],
              onTap: () => ref.read(playerProvider.notifier).playAll(ids, from: tracks[i].id),
              onMore: () => _more(context, ref, tracks[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// A sleeve with its name below.
class _Card extends ConsumerWidget {
  const _Card({
    required this.width,
    required this.picture,
    required this.title,
    required this.about,
    required this.onTap,
  });
  final double width;
  final Widget picture;
  final String title, about;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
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
          padding: const EdgeInsets.only(right: 14),
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
                  ),
                  child: SizedBox.square(dimension: width, child: picture),
                ),
                const SizedBox(height: 10),
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.title(20)),
                Text(about, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.small(13.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FinderDoor extends ConsumerWidget {
  const _FinderDoor();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: () => context.push('/app/deck/find'),
      child: Row(
        children: [
          CustomPaint(size: const Size(46, 46), painter: EarPainter(const [], false, l.accent, l.line)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Song Finder', style: l.title(20)),
                Text('Names the music playing near you', style: l.small(13.5)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_sharp, color: l.mute),
        ],
      ),
    );
  }
}

/// Brings in the music library of the phone, where there is one.
class _ShelfDoor extends ConsumerWidget {
  const _ShelfDoor();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(shelfHereProvider).value != true) return const SizedBox();
    final l = Look.of(context), on = ref.watch(prefsProvider.select((p) => p.shelf));
    final n = ref.watch(shelfProvider).length;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: () async {
        final shelf = ref.read(shelfProvider.notifier);
        if (on) {
          if (await confirm(
            context,
            'Take your library out?',
            'The songs leave this page. Nothing on your phone is deleted.',
            'Take it out',
          )) {
            await shelf.disconnect();
          }
          return;
        }
        final ok = await shelf.connect();
        ok ? ref.well() : ref.wrong();
        if (!ok && context.mounted) say(context, 'Not allowed. You can change that in the system settings');
      },
      child: Row(
        children: [
          SizedBox.square(
            dimension: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(color: l.accent, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.library_music_sharp, size: 26, color: Look.on(l.accent)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your music library', style: l.title(20)),
                Text(
                  !on
                      ? 'Play the songs on this phone here'
                      : n == 0
                      ? 'Connected. No songs on this phone yet'
                      : n == 1
                      ? 'Connected, one song'
                      : 'Connected, $n songs',
                  style: l.small(13.5),
                ),
              ],
            ),
          ),
          Icon(on ? Icons.check_sharp : Icons.chevron_right_sharp, color: on ? l.accent : l.mute),
        ],
      ),
    );
  }
}

class _Playlists extends ConsumerWidget {
  const _Playlists(this.lists, this.tracks);
  final Map<String, Map<String, Object?>> lists;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lists.isEmpty) {
      return Empty(
        'No playlists',
        'Put tracks together in your own order.',
        action: 'New playlist',
        onAction: () => _newList(context, ref),
      );
    }
    final byId = {for (final t in tracks) t.id: t};
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 6, 24),
      children: [
        LayoutBuilder(
          builder: (_, box) => Wrap(
            runSpacing: 20,
            children: [
              for (final e in lists.entries)
                () {
                  final own = [for (final id in (e.value['tracks'] as List? ?? const [])) ?byId[id]];
                  return _Card(
                    width: (box.maxWidth - 28.5) / 2,
                    picture: Mosaic(own, radius: 10),
                    title: e.value['name']! as String,
                    about: own.length == 1 ? '1 track' : '${own.length} tracks',
                    onTap: () => context.push('/app/deck/${e.key}'),
                  );
                }(),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: InkButton('New playlist', icon: Icons.add_sharp, onTap: () => _newList(context, ref)),
        ),
      ],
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
        Text('New playlist', style: Look.of(ctx).title(28)),
        const SizedBox(height: 14),
        TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          style: Type.body(17),
          decoration: inkField(context, 'Name'),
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
        Row(
          children: [
            SizedBox.square(dimension: 68, child: Sleeve(t)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, style: Look.of(c).title(25)),
                  Text([t.artist, if (t.album.isNotEmpty) t.album].join(', '), style: Look.of(c).small(14)),
                ],
              ),
            ),
          ],
        ),
        const Heading('Add to a playlist', top: 22),
        for (final e in lists.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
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
              child: Text(e.value['name']! as String, style: Look.of(c).strong(16)),
            ),
          ),
        const SizedBox(height: 8),
        InkButton(
          'New playlist',
          icon: Icons.add_sharp,
          quiet: true,
          wide: true,
          onTap: () async {
            Navigator.pop(c);
            await _newList(context, ref, withTrack: t.id);
          },
        ),
        if (t.file != null) ...[
          const SizedBox(height: 18),
          HoldButton(
            'Remove from this phone',
            color: Hue.badge,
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
    this.number,
  });
  final Track t;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final IconData moreIcon;

  /// On the page of an album every sleeve is the same, so the place on it
  /// is shown instead.
  final int? number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), now = ref.watch(playerProvider.select((p) => p.id == t.id));
    final beat = now ? Beat(t, ref.watch(playheadProvider), l.accent) : null;
    return Semantics(
      container: true,
      button: true,
      selected: now,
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
              if (number != null)
                SizedBox(
                  width: 34,
                  height: 48,
                  child: Center(child: beat ?? Text('$number', style: l.title(20, l.mute))),
                )
              else
                SizedBox.square(
                  dimension: 54,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Sleeve(t, radius: 6),
                      if (beat != null)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: Hue.ink.withValues(alpha: .66),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Center(child: beat),
                        ),
                    ],
                  ),
                ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: l.strong(16, now ? l.accent : l.text),
                    ),
                    Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.small(13.5)),
                  ],
                ),
              ),
              if (t.length != null) Text(mmss(t.length!), style: l.small(13)),
              if (onMore != null)
                IconTap(moreIcon, 'More for ${t.title}', onTap: onMore, color: l.mute, size: 21)
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// An album, or everything by an artist.
class _RecordPage extends ConsumerWidget {
  const _RecordPage(this.of, {required this.artist});
  final Track of;
  final bool artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), all = ref.watch(libraryProvider);
    final tracks = [
      for (final t in all)
        if (artist ? t.artist == of.artist : t.album == of.album && t.artist == of.artist) t,
    ];
    final ids = [for (final t in tracks) t.id];
    final long = tracks.fold(Duration.zero, (d, t) => d + (t.length ?? Duration.zero));
    return ColoredBox(
      color: l.ground,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: Glow(tintOf(of))),
                ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 8, 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Column(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: artist ? BoxShape.circle : BoxShape.rectangle,
                              boxShadow: const [
                                BoxShadow(color: Color(0x80000000), blurRadius: 34, offset: Offset(0, 14)),
                              ],
                            ),
                            child: artist
                                ? ArtistFace(of, size: 210)
                                : SizedBox.square(dimension: 226, child: Sleeve(of, radius: 10)),
                          ),
                          const SizedBox(height: 18),
                          Semantics(
                            header: true,
                            child: Text(
                              artist ? of.artist : of.album,
                              textAlign: TextAlign.center,
                              style: l.title(38),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (!artist) of.artist,
                              tracks.length == 1 ? '1 track' : '${tracks.length} tracks',
                              if (long > Duration.zero) mmss(long),
                            ].join(', '),
                            textAlign: TextAlign.center,
                            style: l.body(15, l.mute),
                          ),
                          const SizedBox(height: 18),
                          _PlayPair(ids, label: 'Play'),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    for (final (i, t) in tracks.indexed)
                      TrackRow(
                        t,
                        number: artist ? null : i + 1,
                        onTap: () => ref.read(playerProvider.notifier).playAll(ids, from: t.id),
                        onMore: () => _more(context, ref, t),
                      ),
                  ],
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

class _ListPage extends ConsumerWidget {
  const _ListPage(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(docsProvider('playlists'))[id];
    if (doc == null) return const Empty('This playlist is gone', 'Go back to see the others.');
    final l = Look.of(context), byId = {for (final t in ref.watch(libraryProvider)) t.id: t};
    final ids = (doc['tracks'] as List? ?? const []).cast<String>().where(byId.containsKey).toList();
    final docs = ref.read(docsProvider('playlists').notifier);
    final own = [for (final t in ids) byId[t]!];
    return ColoredBox(
      color: l.ground,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: Glow(tintOf(own.firstOrNull))),
                ReorderableListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 8, 24),
                  header: Padding(
                    padding: const EdgeInsets.only(right: 12, bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            SizedBox.square(dimension: 118, child: Mosaic(own, radius: 10)),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(header: true, child: PageTitle(doc['name']! as String, size: 32)),
                                  const SizedBox(height: 4),
                                  Text(
                                    ids.length == 1 ? '1 track' : '${ids.length} tracks',
                                    style: l.small(15),
                                  ),
                                ],
                              ),
                            ),
                            IconTap(
                              Icons.delete_sharp,
                              'Delete playlist',
                              color: l.mute,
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
                        ),
                        const SizedBox(height: 18),
                        if (ids.isEmpty)
                          Text(
                            'No tracks yet. Use the three dots next to a track to add it here.',
                            style: l.body(15.5, l.mute),
                          )
                        else ...[
                          _PlayPair(ids, label: 'Play'),
                          const SizedBox(height: 12),
                          Text('Hold a track to move it', textAlign: TextAlign.center, style: l.small(13.5)),
                        ],
                      ],
                    ),
                  ),
                  proxyDecorator: (child, _, _) => Material(color: l.raised, child: child),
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
              ],
            ),
          ),
          const NowBar(),
        ],
      ),
    );
  }
}

/// What is playing, at the foot of every page of Music.
class NowBar extends ConsumerWidget {
  const NowBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(nowProvider), p = ref.watch(playerProvider), l = Look.of(context);
    if (t == null) return const SizedBox();
    final at = ref.watch(playheadProvider), all = t.length ?? Duration.zero;
    final v = all == Duration.zero ? 0.0 : (at.inMilliseconds / all.inMilliseconds).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      child: Semantics(
        container: true,
        button: true,
        label: 'Now playing',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/app/deck/now'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: Color.alphaBlend(tintOf(t).withValues(alpha: .55), l.raised),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 4, 6),
                    child: Row(
                      children: [
                        SizedBox.square(dimension: 48, child: Sleeve(t, radius: 8)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: l.strong(15.5),
                              ),
                              Text(
                                p.problem ?? t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: l.small(13, l.text.withValues(alpha: .82)),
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
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: v,
                      child: Container(height: 3, color: l.text),
                    ),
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

/// The player before the first song: three records to start with.
class _Silence extends ConsumerWidget {
  const _Silence();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), all = ref.watch(libraryProvider);
    if (all.isEmpty) {
      return Empty(
        'No music yet',
        'Add songs in Music.',
        action: 'Open Music',
        onAction: () => context.go('/app/deck'),
      );
    }
    final top = _firsts(all, (t) => t.album.isEmpty ? t.id : t.album).take(3).toList();
    void play(String id) {
      ref.tick();
      unawaited(ref.read(playerProvider.notifier).playAll([for (final t in all) t.id], from: id));
    }

    return ColoredBox(
      color: l.ground,
      child: Stack(
        children: [
          Positioned.fill(child: Glow(tintOf(top.first), reach: .95)),
          LayoutBuilder(
            builder: (_, box) {
              final side = math.min(box.maxWidth * .58, box.maxHeight * .4);
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                  child: Column(
                    children: [
                      SizedBox(
                        width: box.maxWidth - 48,
                        height: side * 1.12,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            for (final (i, t) in top.indexed.toList().reversed)
                              Transform.translate(
                                offset: Offset(const [0.0, -.36, .36][i] * side, i == 0 ? 0 : side * .05),
                                child: Transform.rotate(
                                  angle: const [0.0, -.1, .1][i],
                                  child: Press(
                                    'Play ${t.title}, ${t.artist}',
                                    onTap: () => play(t.id),
                                    child: Container(
                                      width: i == 0 ? side : side * .84,
                                      height: i == 0 ? side : side * .84,
                                      decoration: const BoxDecoration(
                                        boxShadow: [
                                          BoxShadow(
                                            color: Color(0x80000000),
                                            blurRadius: 30,
                                            offset: Offset(0, 14),
                                          ),
                                        ],
                                      ),
                                      child: Sleeve(t, radius: 14),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      Text('Nothing playing', textAlign: TextAlign.center, style: l.title(32)),
                      const SizedBox(height: 4),
                      Text(
                        'Tap a record, or start from the top.',
                        textAlign: TextAlign.center,
                        style: l.body(16, l.text.withValues(alpha: .8)),
                      ),
                      const SizedBox(height: 20),
                      InkButton(
                        'Play all ${all.length} songs',
                        icon: Icons.play_arrow_sharp,
                        wide: true,
                        onTap: () => play(all.first.id),
                      ),
                      const SizedBox(height: 10),
                      InkButton(
                        'Open Music',
                        icon: Icons.library_music_sharp,
                        wide: true,
                        quiet: true,
                        onTap: () => context.go('/app/deck'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NowPage extends ConsumerWidget {
  const _NowPage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(nowProvider), p = ref.watch(playerProvider), play = ref.read(playerProvider.notifier);
    if (t == null) return const _Silence();
    final l = Look.of(context), byId = {for (final t in ref.watch(libraryProvider)) t.id: t};
    final tint = tintOf(t), still = MediaQuery.disableAnimationsOf(context);
    return ColoredBox(
      color: l.ground,
      child: Stack(
        children: [
          Positioned.fill(child: Glow(tint, reach: .95)),
          LayoutBuilder(
            builder: (_, box) => ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
              children: [
                // Swipe the sleeve to change the track.
                GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v.abs() < 200) return;
                    ref.tick();
                    v < 0 ? play.next() : play.previous();
                  },
                  child: Center(
                    child: AnimatedScale(
                      duration: still ? Duration.zero : const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      scale: p.on ? 1 : .9,
                      child: Container(
                        width: math.min(box.maxWidth - 48, math.max(180, box.maxHeight * .48)),
                        height: math.min(box.maxWidth - 48, math.max(180, box.maxHeight * .48)),
                        decoration: const BoxDecoration(
                          boxShadow: [
                            BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 18)),
                          ],
                        ),
                        child: AnimatedSwitcher(
                          duration: still ? Duration.zero : const Duration(milliseconds: 260),
                          child: Sleeve(t, key: ValueKey(t.id), radius: 14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PageTitle(t.title, size: 32, lines: 1),
                          const SizedBox(height: 2),
                          Text(
                            [t.artist, if (t.album.isNotEmpty) t.album].join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: l.body(16, l.text.withValues(alpha: .8)),
                          ),
                        ],
                      ),
                    ),
                    IconTap(
                      Icons.playlist_add_sharp,
                      'Add to a playlist',
                      size: 28,
                      onTap: () => _more(context, ref, t),
                    ),
                  ],
                ),
                if (p.problem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(p.problem!, style: l.strong(14, Hue.brass)),
                  ),
                const SizedBox(height: 12),
                _Seek(t),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconTap(
                      Icons.shuffle_sharp,
                      p.shuffle ? 'Shuffle on' : 'Shuffle off',
                      fill: p.shuffle ? l.text : null,
                      onTap: play.shuffle,
                    ),
                    IconTap(Icons.skip_previous_sharp, 'Previous', size: 40, onTap: play.previous),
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
                          width: 74,
                          height: 74,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: l.text),
                          child: Icon(
                            p.on ? Icons.pause_sharp : Icons.play_arrow_sharp,
                            size: 44,
                            color: l.ground,
                          ),
                        ),
                      ),
                    ),
                    IconTap(Icons.skip_next_sharp, 'Next', size: 40, onTap: play.next),
                    IconTap(
                      p.again == Again.one ? Icons.repeat_one_sharp : Icons.repeat_sharp,
                      'Repeat ${p.again.name}',
                      fill: p.again == Again.off ? null : l.text,
                      onTap: play.repeat,
                    ),
                  ],
                ),
                const Heading('Up next'),
                if (p.at + 1 >= p.queue.length)
                  Text(
                    p.again == Again.off ? 'This is the last one.' : 'Then it starts again.',
                    style: l.body(14.5, l.mute),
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

/// The track's real loudness as bars. Drag to move.
class _Seek extends ConsumerWidget {
  const _Seek(this.t);
  final Track t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), at = ref.watch(playheadProvider), all = t.length ?? Duration.zero;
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
              child: CustomPaint(
                size: Size(box.maxWidth, 58),
                painter: _WavePainter(t.wave, v, l.text, l.text.withValues(alpha: .28)),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Text(mmss(at), style: l.strong(13)),
            const Spacer(),
            Text(mmss(all), style: l.strong(13, l.text.withValues(alpha: .7))),
          ],
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.wave, this.v, this.on, this.off);
  final List<int>? wave;
  final double v;
  final Color on, off;

  @override
  void paint(Canvas c, Size s) {
    // Without loudness, as for the user's own files, a plain bar and a knob.
    if (wave == null) {
      final y = s.height / 2, p = Paint()..strokeCap = StrokeCap.round;
      c
        ..drawLine(
          Offset(3, y),
          Offset(s.width - 3, y),
          p
            ..color = off
            ..strokeWidth = 6,
        )
        ..drawLine(Offset(3, y), Offset(math.max(3, v * s.width - 3), y), p..color = on)
        ..drawCircle(Offset((v * s.width).clamp(9, s.width - 9), y), 9, Paint()..color = on);
      return;
    }
    final n = (s.width / 5.5).floor(), step = s.width / n;
    for (var i = 0; i < n; i++) {
      final h = math.max(4.0, wave![i * wave!.length ~/ n] / 99 * s.height * .92);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, (s.height - h) / 2, 3.2, h),
          const Radius.circular(2),
        ),
        Paint()..color = i / n < v ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.v != v || o.wave != wave;
}
