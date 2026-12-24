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
import '../../design/art.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

/// A post on the feed, by someone fictional or by the user.
@immutable
class Entry {
  const Entry(this.id, this.author, this.text, this.at, this.likes, {this.art = 0, this.photo});
  final String id, text;

  /// Null means the user.
  final Person? author;
  final DateTime at;
  final int likes, art;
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
        art: p.art,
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

const _ranks = [
  (0, 'Unlisted'),
  (100, 'Neighbourhood name'),
  (500, 'Known in the Mission'),
  (2000, 'Loud'),
  (5000, 'Impossible to ignore'),
  (10000, 'Front page'),
];

class ChorusApp extends ConsumerStatefulWidget {
  const ChorusApp({super.key, this.page, this.photo});
  final String? page, photo;
  @override
  ConsumerState<ChorusApp> createState() => _ChorusAppState();
}

class _ChorusAppState extends ConsumerState<ChorusApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    if (page == 'new') return _Compose(widget.photo);
    if (personById[page] case final p?) return _Profile(p);
    final w = ref.watch(worldProvider);
    if (w.userPosts.where((p) => p.id == page).firstOrNull case final p?) return _One(p);
    final now = ref.watch(tickProvider), all = feed(w, now);
    final shown = switch (_tab) {
      1 => all.where((e) => e.author == null || w.following.contains(e.author!.id)).toList(),
      2 => all.where((e) => e.author == null).toList(),
      _ => all,
    };
    return AppPage(
      title: 'Chorus',
      color: Hue.flare,
      sim: true,
      actions: [IconTap(Icons.edit_square, 'Write a post', onTap: () => context.push('/app/chorus/new'))],
      tabs: const ['City', 'Following', 'You'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: ListView(
        padding: Gap.page,
        children: [
          if (_tab == 2) const _Me(),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(
                _tab == 2
                    ? 'You have not posted yet. The city is listening.'
                    : 'Follow someone to see them here.',
                style: Type.body(15, Hue.mute),
              ),
            ),
          for (final e in shown) _Card(e, now),
        ],
      ),
    );
  }
}

class _Me extends ConsumerWidget {
  const _Me();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), p = ref.watch(prefsProvider);
    final i = _ranks.lastIndexWhere((r) => w.reach >= r.$1);
    final next = i + 1 < _ranks.length ? _ranks[i + 1] : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(p.name, Hue.flare, size: 74),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: Type.display(24)),
                    Text('@${p.handle}', style: Type.body(14, Hue.mute)),
                    const SizedBox(height: 4),
                    Text(_ranks[i].$2, style: Type.strong(14, Hue.flare)),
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
                      Text(grouped(n), style: Type.display(26)),
                      Text(label, style: Type.body(13, Hue.mute)),
                    ],
                  ),
                ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 14),
            Meter((w.reach - _ranks[i].$1) / (next.$1 - _ranks[i].$1), label: 'Progress to ${next.$2}'),
            const SizedBox(height: 6),
            Text('${grouped(next.$1 - w.reach)} more reach: ${next.$2}', style: Type.body(13.5, Hue.mute)),
          ],
        ],
      ),
    );
  }
}

/// A photo from Roll, or generated artwork.
class _Picture extends ConsumerWidget {
  const _Picture({this.photo, this.art = 0});
  final String? photo;
  final int art;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (photo == null) return Poster(seed: art, inks: Inks.all[art ~/ 5 % 4], cell: 4.6);
    final p = ref.watch(photosProvider).where((p) => p.id == photo).firstOrNull;
    if (p == null) {
      return ColoredBox(
        color: Hue.ink3,
        child: Center(child: Text('This photo was deleted', style: Type.body(14, Hue.mute))),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      color: Hue.ink2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push('/app/chorus/${a?.id ?? e.id}'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 14, 10),
                child: Row(
                  children: [
                    Avatar(a?.name ?? me.name, a?.color ?? Hue.flare, size: 40),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a?.name ?? me.name, style: Type.strong(15.5)),
                          Text('@${a?.handle ?? me.handle}', style: Type.body(12.5, Hue.mute)),
                        ],
                      ),
                    ),
                    Text(ago(e.at, now), style: Type.state(12, Hue.mute)),
                  ],
                ),
              ),
            ),
          ),
          if (e.photo != null || e.art != 0)
            AspectRatio(
              aspectRatio: 1.35,
              child: _Picture(photo: e.photo, art: e.art),
            ),
          if (e.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
              child: Text(e.text, style: Type.body(e.photo == null && e.art == 0 ? 19 : 16)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 14, 4),
            child: Row(
              children: [
                if (a != null)
                  IconTap(
                    liked ? Icons.favorite_sharp : Icons.favorite_border_sharp,
                    liked ? 'Unlike' : 'Like',
                    color: liked ? Hue.rose : Hue.mute,
                    size: 22,
                    onTap: () => ref
                        .read(worldProvider.notifier)
                        .perform(Draft(Ev.liked, {'post': e.id, 'on': !liked})),
                  )
                else
                  const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(Icons.favorite_sharp, color: Hue.rose, size: 22),
                  ),
                Text(grouped(e.likes), style: Type.state(14, liked || a == null ? Hue.rose : Hue.mute)),
                if (mine != null) ...[
                  IconTap(
                    Icons.mode_comment_sharp,
                    '$said comments',
                    size: 20,
                    color: said > 0 ? Hue.paper : Hue.mute,
                    onTap: () => context.push('/app/chorus/${e.id}'),
                  ),
                  Text('$said', style: Type.state(14, Hue.mute)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _One extends ConsumerWidget {
  const _One(this.p);
  final UserPost p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    final e = feed(w, now).firstWhere((e) => e.id == p.id), said = commentsOn(p, now);
    return AppPage(
      title: 'Your post',
      color: Hue.flare,
      sim: true,
      compact: true,
      child: ListView(
        padding: Gap.page,
        children: [
          _Card(e, now),
          Text('This post brought ${grouped(p.reach)} new followers.', style: Type.body(14, Hue.mute)),
          const Heading('Comments'),
          if (said.isEmpty) Text('Nobody yet. Give it a minute.', style: Type.body(15, Hue.mute)),
          for (final c in said)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Avatar(c.who.name, c.who.color, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.who.name, style: Type.strong(14)),
                        Text(c.text, style: Type.body(15.5)),
                      ],
                    ),
                  ),
                  Text(ago(c.at, now), style: Type.state(12, Hue.mute)),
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
    return AppPage(
      title: p.name,
      color: p.color,
      sim: true,
      compact: true,
      child: ListView(
        padding: Gap.page,
        children: [
          Row(
            children: [
              Avatar(p.name, p.color, size: 86),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('@${p.handle}', style: Type.body(14, Hue.mute)),
                    const SizedBox(height: 4),
                    Text(p.bio, style: Type.body(16)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              InkButton(
                on ? 'Following' : 'Follow',
                icon: on ? Icons.check_sharp : Icons.add_sharp,
                quiet: on,
                color: p.color,
                onTap: () =>
                    ref.read(worldProvider.notifier).perform(Draft(Ev.followed, {'person': p.id, 'on': !on})),
              ),
              if (p.crew)
                InkButton(
                  'Message',
                  icon: Icons.chat_sharp,
                  quiet: true,
                  color: Hue.line,
                  onTap: () => context.push('/app/crew/${p.id}'),
                ),
            ],
          ),
          const SizedBox(height: 20),
          for (final e in theirs) _Card(e, now),
        ],
      ),
    );
  }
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
    if (all.isEmpty) return say(context, 'Your roll is empty. Take a photo in Cam first');
    final id = await showInkSheet<String>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('From your roll', style: Type.display(24)),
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
                  child: GestureDetector(
                    onTap: () => Navigator.pop(c, p.id),
                    child: _Picture(photo: p.id),
                  ),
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
    if (mounted) context.go('/app/chorus');
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'New post',
    color: Hue.flare,
    sim: true,
    compact: true,
    child: ListView(
      padding: Gap.page,
      children: [
        TextField(
          controller: _text,
          autofocus: _photo == null,
          minLines: 3,
          maxLines: 7,
          maxLength: 240,
          textCapitalization: TextCapitalization.sentences,
          style: Type.body(20),
          decoration: inkField('What does the city need to hear?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        if (_photo != null)
          Stack(
            children: [
              AspectRatio(aspectRatio: 1.35, child: _Picture(photo: _photo)),
              Positioned(
                right: 6,
                top: 6,
                child: ColoredBox(
                  color: Hue.ink,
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
          InkButton('Add a photo', icon: Icons.photo_sharp, quiet: true, color: Hue.line, onTap: _pick),
        const SizedBox(height: 22),
        InkButton(
          'Post',
          icon: Icons.campaign_sharp,
          wide: true,
          onTap: _busy || (_text.text.trim().isEmpty && _photo == null) ? null : _send,
        ),
        const SizedBox(height: 14),
        Text(
          'Chorus is fiction. This stays on your phone and no real person sees it. Photos reach further than words, and so does waiting an hour between posts.',
          style: Type.body(13.5, Hue.mute),
        ),
      ],
    ),
  );
}
