import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/content/people.dart';
import '../../core/model/rules.dart';
import '../../core/services/contacts.dart';
import '../../core/services/files.dart';
import '../../core/services/game.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'threads.dart';

/// The user's own contacts, next to the fictional crew.
class ContactsApp extends ConsumerStatefulWidget {
  const ContactsApp({super.key, this.page, this.edit = false});

  /// Someone from the crew, a contact, or 'new'.
  final String? page;
  final bool edit;
  @override
  ConsumerState<ContactsApp> createState() => _ContactsAppState();
}

class _ContactsAppState extends ConsumerState<ContactsApp> {
  // New messages are what the badge on the icon is about.
  late int _tab = unreadMessages(ref.read(worldProvider)) > 0 ? 1 : 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    if (page == 'new') return const _Edit(null);
    if (threads.containsKey(page)) return Thread(personById[page]!);
    final all = ref.watch(contactsProvider);
    if (page != null) {
      final c = all.where((c) => c.id == page).firstOrNull;
      if (c != null) return widget.edit ? _Edit(c) : _Page(c);
    }
    final fresh = unreadMessages(ref.watch(worldProvider));
    return AppPage(
      title: 'Contacts',
      actions: [
        IconTap(Icons.import_contacts_sharp, 'Bring in people from this phone', onTap: _bring),
        IconTap(Icons.person_add_sharp, 'Add a contact', onTap: () => context.push('/app/crew/new')),
      ],
      tabs: ['Contacts ${all.length}', fresh > 0 ? 'Messages, $fresh new' : 'Messages'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: _tab == 1 ? const Messages() : _list(all),
    );
  }

  Future<void> _bring() async {
    final r = await ref.pickPeople();
    if (!mounted) return;
    if (r == null) return say(context, 'This device has no address book to pick from');
    if (r.added + r.updated == 0) return;
    ref.well();
    setState(() => _tab = 0);
    say(
      context,
      r.added == 0
          ? (r.updated == 1 ? 'One contact is up to date' : '${r.updated} contacts are up to date')
          : (r.added == 1 ? 'One person added' : '${r.added} people added'),
    );
  }

  Widget _list(List<Contact> all) {
    final found = [
      for (final c in all)
        if (c.matches(_q)) c,
    ];
    final stars = found.where((c) => c.favourite).toList();
    final crew = [
      for (final p in people)
        if (p.crew && p.name.toLowerCase().contains(_q.trim().toLowerCase())) p,
    ];
    final l = Look.of(context), rest = [...found.where((c) => !c.favourite)];
    const side = EdgeInsets.symmetric(horizontal: 20);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Padding(
          padding: side,
          child: TextField(
            style: l.body(16.5),
            textInputAction: TextInputAction.search,
            decoration: inkField(
              context,
              'Name, number or note',
              prefix: Icon(Icons.search_sharp, color: l.mute),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        if (found.isEmpty && crew.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Text('Nobody by that name.', style: l.body(16, l.mute)),
          ),
        if (crew.isNotEmpty) ...[
          const Padding(
            padding: side,
            child: Heading('Crew', trailing: SimTag(), top: 20),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 20, right: 8),
            child: Row(children: [for (final p in crew) _CrewCard(p)]),
          ),
        ],
        if (stars.isNotEmpty) ...[
          const Padding(padding: side, child: Heading('Favourites')),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 20, right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final c in stars) _Star(c)],
            ),
          ),
        ],
        if (all.isEmpty && _q.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: _IndexCard(
              letter: 'A',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your own people', style: l.title(23, Hue.ink)),
                  const SizedBox(height: 6),
                  Text(
                    'Pick people from your address book, or write them down here. Only the ones you pick come in, and they stay on this phone.',
                    style: l.body(15, _cardMute),
                  ),
                  const SizedBox(height: 14),
                  InkButton('Pick from this phone', icon: Icons.import_contacts_sharp, onTap: _bring),
                  const SizedBox(height: 10),
                  InkButton(
                    'Write a new one',
                    icon: Icons.person_add_sharp,
                    quiet: true,
                    onTap: () => context.push('/app/crew/new'),
                  ),
                ],
              ),
            ),
          ),
        if (rest.isNotEmpty) ...[
          Padding(padding: side, child: Heading(stars.isEmpty ? 'Your contacts' : 'Everyone else')),
          for (final (letter, some) in _byLetter(rest))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: _IndexCard(
                letter: letter,
                child: Column(
                  children: [
                    for (final (i, c) in some.indexed) ...[
                      if (i > 0) const Divider(height: 1, thickness: 1, color: _cardLine),
                      _Line(c),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  static List<(String, List<Contact>)> _byLetter(List<Contact> all) {
    final by = <String, List<Contact>>{};
    for (final c in all) {
      final first = c.name.trim().characters.first.toUpperCase();
      by.putIfAbsent(first, () => []).add(c);
    }
    return [for (final e in by.entries) (e.key, e.value)];
  }
}

extension on WidgetRef {
  /// Their picture, when they have one.
  ImageProvider? faceOf(Contact c) =>
      c.photo == null ? null : ResizeImage(FileImage(read(filesProvider).photo(c.photo!)), width: 360);
}

const _card = Color(0xFFFBF3E2), _cardLine = Color(0xFFE6D9BD), _cardMute = Color(0xFF675C45);

/// Everyone keeps the colour that comes from their name.
Color colorOf(String name) {
  const all = [
    Color(0xFFFF9A2E), Color(0xFF38C7BE), Color(0xFFFF6F91), Color(0xFF7AA5FF), //
    Color(0xFFB7DB4A), Color(0xFFC493FF), Color(0xFFFFD04A),
  ];
  return all[name.codeUnits.fold(0, (a, b) => (a * 31 + b) & 0xffffff) % all.length];
}

/// A card of paper with a letter on its tab, as in a box of addresses.
class _IndexCard extends StatelessWidget {
  const _IndexCard({required this.letter, required this.child});
  final String letter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.only(left: 14),
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
            decoration: BoxDecoration(
              color: l.accent,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            ),
            child: Text(letter, style: l.title(17, Hue.ink)),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(l.radius),
            border: Border(top: BorderSide(color: l.accent, width: 3)),
          ),
          child: child,
        ),
      ],
    );
  }
}

/// One of the crew, as a picture card.
class _CrewCard extends ConsumerWidget {
  const _CrewCard(this.p);
  final Person p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider);
    final here = arrivedMessages(w, p.id);
    final fresh = here.where((m) => !w.readMessages.contains(m.id)).length;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/crew/${p.id}');
        },
        child: Container(
          width: 148,
          height: 196,
          margin: const EdgeInsets.only(right: 12),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(l.radius)),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 10,
                height: 148,
                child: Pic(Art.person(p.id), align: Alignment.bottomCenter),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: l.raised,
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.title(18)),
                      ),
                      if (fresh > 0) _Count(fresh),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.n);
  final int n;
  @override
  Widget build(BuildContext context) => Semantics(
    label: n == 1 ? '1 new message' : '$n new messages',
    excludeSemantics: true,
    child: Container(
      constraints: const BoxConstraints(minWidth: 24),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Look.of(context).accent, borderRadius: BorderRadius.circular(12)),
      child: Text('$n', textScaler: TextScaler.noScaling, style: Type.strong(13, Hue.ink)),
    ),
  );
}

class _Star extends ConsumerWidget {
  const _Star(this.c);
  final Contact c;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        ref.tick();
        context.push('/app/crew/${c.id}');
      },
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              Portrait(c.name, colorOf(c.name), size: 76, photo: ref.faceOf(c)),
              const SizedBox(height: 7),
              Text(
                c.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Look.of(context).strong(13.5).copyWith(height: 1.15),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Line extends ConsumerWidget {
  const _Line(this.c);
  final Contact c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    final under = [c.phone, c.email, c.note].firstWhere((t) => t.isNotEmpty, orElse: () => '');
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ref.tick();
          context.push('/app/crew/${c.id}');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Portrait(c.name, colorOf(c.name), size: 46, photo: ref.faceOf(c)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: l.strong(16.5, Hue.ink),
                    ),
                    if (under.isNotEmpty)
                      Text(
                        under,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: l.small(14, _cardMute),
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

class _Page extends ConsumerWidget {
  const _Page(this.c);
  final Contact c;

  /// Hands over to the phone's own app. That app asks before it calls or sends.
  Future<void> _open(BuildContext context, String scheme, String path) async {
    var ok = false;
    try {
      ok = await launchUrl(
        Uri(scheme: scheme, path: path),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      // Shown below. A simulator or tablet may have no app for this.
    }
    if (!ok && context.mounted) say(context, 'No app on this device can do that');
  }

  /// A message in the phone's own sheet, or in the messages app where there
  /// is no sheet.
  Future<void> _message(
    BuildContext context,
    WidgetRef ref, {
    String? body,
    List<File> files = const [],
  }) async {
    switch (await composeMessage([c.dial], body: body, files: files)) {
      case Sent.sent:
        ref.well();
        if (context.mounted) say(context, 'Sent to ${c.name}');
      case Sent.failed:
        ref.wrong();
        if (context.mounted) say(context, 'The message was not sent');
      case Sent.cancelled:
        break;
      case Sent.none:
        if (context.mounted) await _open(context, 'sms', c.dial);
    }
  }

  Future<void> _where(BuildContext context, WidgetRef ref) async {
    final fix = ref.read(positionProvider).fix;
    if (fix == null) {
      return say(context, 'Turn on your real position in Settings, Privacy');
    }
    final at = '${fix.lat.toStringAsFixed(5)},${fix.lon.toStringAsFixed(5)}';
    await _message(context, ref, body: 'I am here: https://maps.apple.com/?ll=$at&q=$at');
  }

  Future<void> _photo(BuildContext context, WidgetRef ref) async {
    final p = await pickPhoto(context, ref, 'Which photo?');
    if (p != null && context.mounted) {
      await _message(context, ref, files: [ref.read(filesProvider).of(p)]);
    }
  }

  Future<void> _share(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(utf8.encode(c.vcard), mimeType: 'text/vcard', name: '${c.name}.vcf')],
          fileNameOverrides: ['${c.name}.vcf'],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
        ),
      );
    } on Object {
      if (context.mounted) say(context, 'Sharing is not available here');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), color = colorOf(c.name), on = Look.on(color);
    return ColoredBox(
      color: l.ground,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ColoredBox(
            color: color,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconTap(
                        c.favourite ? Icons.star_sharp : Icons.star_border_sharp,
                        c.favourite ? 'Remove from favourites' : 'Add to favourites',
                        color: on,
                        size: 27,
                        onTap: () => ref.saveContact(c.copy(favourite: !c.favourite)),
                      ),
                      IconTap(
                        Icons.edit_sharp,
                        'Edit ${c.name}',
                        color: on,
                        onTap: () => context.push('/app/crew/${c.id}/edit'),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: on),
                          child: Portrait(c.name, color, size: 118, photo: ref.faceOf(c)),
                        ),
                        const SizedBox(height: 14),
                        Semantics(
                          header: true,
                          child: Text(c.name, textAlign: TextAlign.center, style: l.title(32, on)),
                        ),
                        if (c.phone.isNotEmpty || c.email.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (c.phone.isNotEmpty) ...[
                                _Way('Call', Icons.call_sharp, on, () => _open(context, 'tel', c.dial)),
                                _Way('Message', Icons.sms_sharp, on, () => _message(context, ref)),
                              ],
                              if (c.email.isNotEmpty)
                                _Way('Write', Icons.mail_sharp, on, () => _open(context, 'mailto', c.email)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(l.radius)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (c.phone.isEmpty && c.email.isEmpty && c.note.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text('Only a name so far.', style: l.body(16, _cardMute)),
                        ),
                      for (final (i, (label, text)) in [
                        if (c.phone.isNotEmpty) ('Phone', c.phone),
                        if (c.email.isNotEmpty) ('Email', c.email),
                        if (c.note.isNotEmpty) ('Note', c.note),
                      ].indexed) ...[
                        if (i > 0) const Divider(height: 1, thickness: 1, color: _cardLine),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label, style: l.small(13, _cardMute)),
                              SelectableText(text, style: l.strong(18, Hue.ink)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (c.phone.isNotEmpty) ...[
                  _Act(Icons.photo_sharp, 'Send a photo', () => _photo(context, ref)),
                  _Act(Icons.near_me_sharp, 'Send where I am', () => _where(context, ref)),
                ],
                _Act(Icons.ios_share_sharp, 'Share this contact', () => _share(context)),
                const SizedBox(height: 20),
                Center(
                  child: InkButton(
                    'Delete contact',
                    icon: Icons.delete_sharp,
                    quiet: true,
                    onTap: () async {
                      if (!await confirm(
                        context,
                        'Delete ${c.name}?',
                        'The number, address and note go away. This cannot be undone.',
                        'Delete',
                      )) {
                        return;
                      }
                      await ref.removeContact(c);
                      if (context.mounted) context.go('/app/crew');
                    },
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

/// One of your photos, or null.
Future<Photo?> pickPhoto(BuildContext context, WidgetRef ref, String title) {
  final all = ref.read(photosProvider), files = ref.read(filesProvider);
  if (all.isEmpty) {
    say(context, 'There are no photos in Gallery yet');
    return Future.value();
  }
  return showInkSheet<Photo>(
    context,
    (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: Look.of(c).title(25)),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 130,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
          ),
          itemCount: math.min(all.length, 60),
          itemBuilder: (_, i) => Semantics(
            button: true,
            label: 'Photo ${i + 1}',
            child: GestureDetector(
              onTap: () => Navigator.pop(c, all[i]),
              child: Image.file(files.of(all[i]), fit: BoxFit.cover, cacheWidth: 300),
            ),
          ),
        ),
      ],
    ),
  );
}

/// One more thing to do with someone.
class _Act extends ConsumerWidget {
  const _Act(this.icon, this.name, this.onTap);
  final IconData icon;
  final String name;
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              const SizedBox(width: 6),
              Icon(icon, size: 23, color: l.accent),
              const SizedBox(width: 16),
              Expanded(child: Text(name, style: l.strong(16.5))),
              Icon(Icons.chevron_right_sharp, color: l.mute),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round button with its name below.
class _Way extends ConsumerWidget {
  const _Way(this.name, this.icon, this.color, this.onTap);
  final String name;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        ref.tick();
        onTap();
      },
      child: SizedBox(
        width: 92,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              child: Icon(icon, size: 26, color: Look.on(color)),
            ),
            const SizedBox(height: 6),
            Text(name, style: Type.strong(14, color)),
          ],
        ),
      ),
    ),
  );
}

class _Edit extends ConsumerStatefulWidget {
  const _Edit(this.c);

  /// Null adds a new contact.
  final Contact? c;
  @override
  ConsumerState<_Edit> createState() => _EditState();
}

class _EditState extends ConsumerState<_Edit> {
  late final _name = TextEditingController(text: widget.c?.name);
  late final _phone = TextEditingController(text: widget.c?.phone);
  late final _email = TextEditingController(text: widget.c?.email);
  late final _note = TextEditingController(text: widget.c?.note);
  bool _busy = false;

  /// A new picture, kept until the contact is saved.
  Uint8List? _face;
  bool _noFace = false;

  Future<void> _pickFace() async {
    final p = await pickPhoto(context, ref, 'A picture of them');
    if (p == null) return;
    final bytes = await ref.read(filesProvider).of(p).readAsBytes();
    // Small and square is enough for a face.
    final src = await decodeImageFromList(bytes), side = math.min(src.width, src.height).toDouble();
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      src,
      Rect.fromCenter(center: Offset(src.width / 2, src.height / 2), width: side, height: side),
      const Rect.fromLTWH(0, 0, 480, 480),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final out = await rec.endRecording().toImage(480, 480);
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted) return;
    setState(() {
      _face = png!.buffer.asUint8List();
      _noFace = false;
    });
  }

  @override
  void dispose() {
    for (final t in [_name, _phone, _email, _note]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final no = contactProblem(name: _name.text, phone: _phone.text, email: _email.text);
    if (no != null) return say(context, no);
    setState(() => _busy = true);
    final id = widget.c?.id ?? Game.newId();
    final c = Contact(
      id,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      note: _note.text.trim(),
      favourite: widget.c?.favourite ?? false,
      photo: widget.c?.photo,
      from: widget.c?.from,
    );
    await ref.saveContact(c);
    if (_face != null || _noFace) await ref.setFace(c, _face);
    if (!mounted) return;
    ref.thud();
    widget.c == null ? context.pushReplacement('/app/crew/$id') : context.pop();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: widget.c == null ? 'New contact' : 'Edit contact',
    compact: true,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Row(
          children: [
            ListenableBuilder(
              listenable: _name,
              builder: (_, _) {
                final n = _name.text.trim().isEmpty ? '?' : _name.text;
                final old = widget.c == null || _noFace ? null : ref.faceOf(widget.c!);
                return Portrait(n, colorOf(n), size: 84, photo: _face != null ? MemoryImage(_face!) : old);
              },
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkButton('Choose a picture', quiet: true, onTap: _pickFace),
                  if (_face != null || (widget.c?.photo != null && !_noFace)) ...[
                    const SizedBox(height: 8),
                    InkButton(
                      'Remove it',
                      quiet: true,
                      onTap: () => setState(() {
                        _face = null;
                        _noFace = true;
                      }),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        for (final (label, field, hint, keys, caps) in [
          ('Name', _name, 'First and last name', TextInputType.name, TextCapitalization.words),
          ('Phone', _phone, 'Number', TextInputType.phone, TextCapitalization.none),
          ('Email', _email, 'name@example.com', TextInputType.emailAddress, TextCapitalization.none),
          ('Note', _note, 'Where you met, a birthday', TextInputType.multiline, TextCapitalization.sentences),
        ]) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(label, style: Look.of(context).strong(14.5)),
          ),
          TextField(
            controller: field,
            autofocus: widget.c == null && label == 'Name',
            keyboardType: keys,
            textCapitalization: caps,
            autocorrect: label == 'Note',
            minLines: 1,
            maxLines: label == 'Note' ? 5 : 1,
            textInputAction: label == 'Note' ? TextInputAction.newline : TextInputAction.next,
            style: Look.of(context).body(17),
            decoration: inkField(context, hint),
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 4),
        InkButton('Save', icon: Icons.check_sharp, wide: true, onTap: _busy ? null : _save),
        if (widget.c != null) ...[
          const SizedBox(height: 10),
          InkButton('Leave without saving', quiet: true, wide: true, onTap: () => context.pop()),
        ],
      ],
    ),
  );
}
