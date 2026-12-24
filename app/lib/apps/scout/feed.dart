import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/people.dart';
import '../../core/model/events.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/files.dart';
import '../../core/services/game.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

/// A post on the feed, by someone fictional or by the user.
@immutable
class Entry {
  const Entry(this.id, this.author, this.text, this.at, this.likes, {this.photo});
  final String id, text;

  /// Null means the user.
  final Person? author;
  final DateTime at;
  final int likes;
  final String? photo;
}

/// Everything that has been posted by [now], newest first.
List<Entry> feed(World w, DateTime now) {
  final out = <Entry>[];
  var old = 0;
  for (final p in posts) {
    final DateTime? at;
    if (p.when != null) {
      at = p.when!(w)?.add(const Duration(seconds: 40));
    } else if (p.after != null) {
      at = w.opsDone[p.after]?.add(const Duration(seconds: 25));
    } else {
      at = w.started.subtract(Duration(minutes: 14 + 97 * old++));
    }
    if (at == null || at.isAfter(now)) continue;
    // Likes pile up over the first hours.
    final age = now.difference(at).inSeconds / 60;
    out.add(
      Entry(
        p.id,
        personById[p.author],
        p.text,
        at,
        (p.likes * (1 - math.exp(-(age + 4) / 45))).round() + (w.liked.contains(p.id) ? 1 : 0),
      ),
    );
  }
  for (final p in w.userPosts) {
    out.add(Entry(p.id, null, p.text, p.at, p.likes(now), photo: p.photo));
  }
  return out..sort((a, b) => b.at.compareTo(a.at));
}

/// Comments under a post of the user. They arrive over a few minutes.
List<({Person who, String text, DateTime at})> commentsOn(UserPost p, DateTime now) {
  final fits = [
    for (final c in comments)
      if (c.$3 == (p.photo != null) || !c.$3) c,
  ];
  // The same post always gets the same comments. String.hashCode may differ
  // between versions of Dart, so this adds the characters up instead.
  var h = p.id.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0xffffff);
  final n = math.min(4, 1 + p.reach ~/ 25);
  final out = <({Person who, String text, DateTime at})>[];
  final seen = <String>{};
  for (var i = 0; i < 12 && out.length < n; i++) {
    final c = fits[h % fits.length];
    h = (h * 137 + 41) & 0xffffff;
    if (!seen.add(c.$1)) continue;
    final at = p.at.add(Duration(seconds: 30 + 70 * out.length + h % 40));
    out.add((who: personById[c.$1]!, text: c.$2, at: at));
  }
  return [
    for (final c in out)
      if (!c.at.isAfter(now)) c,
  ];
}

/// Pictures of the city's own posts.
final _pictures = <String, AssetImage>{
  'p1': Art.place('sim_tower'), 'p2': Art.place('fortpoint'), 'p5': Art.place('twinpeaks'), //
  'p6': Art.place('dolores'), 'p7': Art.place('sim_press'), 'p8': Art.job('op_wake'),
  'p10': Art.job('op_wave'), 'p11': Art.place('sim_relay'), 'p12': Art.job('op_anselm'),
  'p13': Art.job('op_halo'), 'e_drop': Art.place('sim_garage'), 'e_nodes': Art.job('op_swarm'),
  'e_walk': Art.place('landsend'),
};

const _ranks = [
  (0, 'Unlisted'),
  (100, 'Neighbourhood name'),
  (500, 'Known in the Mission'),
  (2000, 'Loud'),
  (5000, 'Impossible to ignore'),
  (10000, 'Front page'),
];

/// The page behind a link into the feed: 'new', a person or an own post.
class FeedPage extends ConsumerWidget {
  const FeedPage(this.item, {super.key, this.photo});
  final String item;
  final String? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (item == 'new') return _Compose(photo);
    if (personById[item] case final p?) return _Profile(p);
    final post = ref.watch(worldProvider).userPosts.where((p) => p.id == item).firstOrNull;
    if (post != null) return _One(post);
    return const AppPage(
      title: 'Feed',
      sim: true,
      compact: true,
      child: Empty('This post is gone', 'The feed has newer ones.'),
    );
  }
}

/// What the city says. [mine] shows the user's own page instead.
class FeedList extends ConsumerStatefulWidget {
  const FeedList({super.key, this.mine = false});
  final bool mine;
  @override
  ConsumerState<FeedList> createState() => _FeedListState();
}

class _FeedListState extends ConsumerState<FeedList> {
  bool _followed = false;

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    final shown = [
      for (final e in feed(w, now))
        if (widget.mine
            ? e.author == null
            : !_followed || e.author == null || w.following.contains(e.author!.id))
          e,
    ];
    final l = Look.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        if (widget.mine)
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _Me())
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (on, label) in const [(false, 'Whole city'), (true, 'Following')])
                  Semantics(
                    container: true,
                    button: true,
                    selected: _followed == on,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        ref.tick();
                        setState(() => _followed = on);
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(0, 12, 20, 12),
                        child: Text(label, style: l.strong(15.5, _followed == on ? l.accent : l.mute)),
                      ),
                    ),
                  ),
                const SimTag(),
              ],
            ),
          ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text('You have not posted yet. The city is listening.', style: l.body(16, l.mute)),
          ),
        for (final e in shown) _Card(e, now),
      ],
    );
  }
}

class _Me extends ConsumerWidget {
  const _Me();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), p = ref.watch(prefsProvider);
    final i = _ranks.lastIndexWhere((r) => w.reach >= r.$1);
    final next = i + 1 < _ranks.length ? _ranks[i + 1] : null, l = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Portrait(p.name, l.accent, id: 'you', size: 96),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: l.title(28)),
                    Text('@${p.handle}', style: l.small(14)),
                    const SizedBox(height: 4),
                    Text(_ranks[i].$2, style: l.strong(15, l.accent)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (label, n) in [
                ('Reach', w.reach),
                ('Posts', w.userPosts.length),
                ('Following', w.following.length),
              ])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(grouped(n), style: l.title(34)),
                      Text(label, style: l.small(13.5)),
                    ],
                  ),
                ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 14),
            Meter((w.reach - _ranks[i].$1) / (next.$1 - _ranks[i].$1), label: 'Progress to ${next.$2}'),
            const SizedBox(height: 6),
            Text('${grouped(next.$1 - w.reach)} more reach: ${next.$2}', style: l.small(14)),
          ],
        ],
      ),
    );
  }
}

/// A photo from Gallery.
class _Picture extends ConsumerWidget {
  const _Picture(this.photo);
  final String photo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(photosProvider).where((p) => p.id == photo).firstOrNull;
    if (p == null) {
      return ColoredBox(
        color: Look.of(context).raised,
        child: Center(child: Text('This photo was deleted', style: Look.of(context).small(14))),
      );
    }
    return Image.file(
      ref.watch(filesProvider).of(p),
      fit: BoxFit.cover,
      cacheWidth: 1000,
      gaplessPlayback: true,
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card(this.e, this.now);
  final Entry e;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), me = ref.watch(prefsProvider);
    final a = e.author, liked = w.liked.contains(e.id);
    final mine = a == null ? w.userPosts.where((p) => p.id == e.id).firstOrNull : null;
    final said = mine == null ? 0 : commentsOn(mine, now).length;
    final l = Look.of(context), art = _pictures[e.id];
    final picture = e.photo != null
        ? _Picture(e.photo!)
        : art == null
        ? null
        : Pic(art, align: const Alignment(0, -.4));
    void like() => ref.read(worldProvider.notifier).perform(Draft(Ev.liked, {'post': e.id, 'on': !liked}));
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: l.raised)),
      ),
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push('/app/scout/feed/${a?.id ?? e.id}'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: Row(
                  children: [
                    Portrait(a?.name ?? me.name, a?.color ?? l.accent, id: a?.id ?? 'you', size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a?.name ?? me.name, style: l.strong(16)),
                          Text('@${a?.handle ?? me.handle}', style: l.small(13)),
                        ],
                      ),
                    ),
                    Text(ago(e.at, now), style: l.small(13)),
                  ],
                ),
              ),
            ),
          ),
          if (picture != null)
            GestureDetector(
              // Two taps on a picture like it.
              onDoubleTap: a == null || liked
                  ? null
                  : () {
                      ref.thud();
                      like();
                    },
              child: AspectRatio(aspectRatio: 1.12, child: picture),
            ),
          if (e.text.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(20, picture == null ? 2 : 12, 20, 0),
              child: Text(e.text, style: picture == null ? l.title(25).copyWith(height: 1.15) : l.body(16.5)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 0, 20, 0),
            child: Row(
              children: [
                if (a != null)
                  IconTap(
                    liked ? Icons.favorite_sharp : Icons.favorite_border_sharp,
                    liked ? 'Unlike' : 'Like',
                    color: liked ? _love : l.text,
                    onTap: like,
                  )
                else
                  const SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(Icons.favorite_sharp, color: _love, semanticLabel: 'Likes'),
                  ),
                Text(grouped(e.likes), style: l.strong(15)),
                if (mine != null) ...[
                  const SizedBox(width: 8),
                  IconTap(
                    Icons.mode_comment_outlined,
                    '$said comments',
                    size: 22,
                    onTap: () => context.push('/app/scout/feed/${e.id}'),
                  ),
                  Text('$said', style: l.strong(15)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _love = Color(0xFFFF6A5C);

class _One extends ConsumerWidget {
  const _One(this.p);
  final UserPost p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    final e = feed(w, now).firstWhere((e) => e.id == p.id), said = commentsOn(p, now), l = Look.of(context);
    return AppPage(
      title: 'Your post',
      sim: true,
      compact: true,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _Card(e, now),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('This post brought ${grouped(p.reach)} new followers.', style: l.strong(15, l.accent)),
                const Heading('Comments'),
                if (said.isEmpty) Text('Nobody yet. Give it a minute.', style: l.body(15.5, l.mute)),
                for (final c in said)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Portrait(c.who.name, c.who.color, id: c.who.id, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.who.name, style: l.strong(14.5)),
                              Text(c.text, style: l.body(16)),
                            ],
                          ),
                        ),
                        Text(ago(c.at, now), style: l.small(13)),
                      ],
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

class _Profile extends ConsumerWidget {
  const _Profile(this.p);
  final Person p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider), on = w.following.contains(p.id);
    final theirs = feed(w, now).where((e) => e.author?.id == p.id).toList();
    final l = Look.of(context), ink = Look.on(p.color);
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Container(
            height: 230,
            color: p.color,
            child: Stack(
              children: [
                Positioned(
                  right: -6,
                  bottom: 0,
                  width: 214,
                  height: 214,
                  child: Pic(Art.person(p.id), align: Alignment.bottomCenter),
                ),
                Positioned(
                  left: 20,
                  bottom: 18,
                  width: 190,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: Text(p.name, style: l.title(38, ink))),
                      Text('@${p.handle}', style: l.strong(14.5, ink)),
                    ],
                  ),
                ),
                const Positioned(left: 20, top: 16, child: _InkTag()),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.bio, style: l.body(17)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    InkButton(
                      on ? 'Following' : 'Follow',
                      icon: on ? Icons.check_sharp : Icons.add_sharp,
                      quiet: on,
                      onTap: () => ref
                          .read(worldProvider.notifier)
                          .perform(Draft(Ev.followed, {'person': p.id, 'on': !on})),
                    ),
                    if (p.crew)
                      InkButton(
                        'Message',
                        icon: Icons.chat_sharp,
                        quiet: true,
                        onTap: () => context.push('/app/crew/${p.id}'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          for (final e in theirs) _Card(e, now),
        ],
      ),
    );
  }
}

/// Reads on any colour.
class _InkTag extends StatelessWidget {
  const _InkTag();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: Hue.ink, borderRadius: BorderRadius.circular(6)),
    child: Text('Simulated', style: Type.strong(12, Hue.paper)),
  );
}

class _Compose extends ConsumerStatefulWidget {
  const _Compose(this.photo);
  final String? photo;
  @override
  ConsumerState<_Compose> createState() => _ComposeState();
}

class _ComposeState extends ConsumerState<_Compose> {
  final _text = TextEditingController();
  late String? _photo = widget.photo;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final all = ref.read(photosProvider);
    if (all.isEmpty) return say(context, 'There are no photos yet. Take one in Camera first');
    final id = await showInkSheet<String>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('From Gallery', style: Look.of(c).title(28)),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final p in all.take(30))
                Semantics(
                  container: true,
                  button: true,
                  label: 'Choose photo',
                  child: GestureDetector(onTap: () => Navigator.pop(c, p.id), child: _Picture(p.id)),
                ),
            ],
          ),
        ],
      ),
    );
    if (id != null && mounted) setState(() => _photo = id);
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    ref.slam();
    await ref.read(worldProvider.notifier).post(_text.text.trim(), photo: _photo);
    if (mounted) context.go('/app/scout/feed');
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'New post',
    sim: true,
    compact: true,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        TextField(
          controller: _text,
          autofocus: _photo == null,
          minLines: 3,
          maxLines: 7,
          maxLength: 240,
          textCapitalization: TextCapitalization.sentences,
          style: Look.of(context).body(21),
          decoration: inkField(context, 'What does the city need to hear?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (_photo != null)
          Stack(
            children: [
              AspectRatio(aspectRatio: 1.35, child: _Picture(_photo!)),
              Positioned(
                right: 6,
                top: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Look.of(context).ground),
                  child: Semantics(
                    container: true,
                    child: IconTap(
                      Icons.close_sharp,
                      'Remove photo',
                      onTap: () => setState(() => _photo = null),
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          InkButton('Add a photo', icon: Icons.photo_sharp, quiet: true, wide: true, onTap: _pick),
        const SizedBox(height: 22),
        InkButton(
          'Post',
          icon: Icons.campaign_sharp,
          wide: true,
          onTap: _busy || (_text.text.trim().isEmpty && _photo == null) ? null : _send,
        ),
        const SizedBox(height: 14),
        Text(
          'This feed is fiction. Posts stay on your phone and no real person sees them. Photos reach further than words, and so does waiting an hour between posts.',
          style: Look.of(context).small(14),
        ),
      ],
    ),
  );
}
