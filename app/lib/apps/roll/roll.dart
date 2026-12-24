import 'dart:async';
import 'dart:io';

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
import '../../design/tokens.dart';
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
    final all = ref.watch(photosProvider);
    final start = all.indexWhere((p) => p.id == widget.photo);
    if (start >= 0) return _Viewer(start);
    final shown = switch (_tab) {
      1 => all.where((p) => p.favourite).toList(),
      2 => all.where((p) => p.lens != Lens.none).toList(),
      _ => all,
    };
    final files = ref.watch(filesProvider);
    return AppPage(
      title: 'Roll',
      color: Hue.brass,
      actions: [
        IconTap(Icons.add_photo_alternate_sharp, 'Add from this phone', onTap: _busy ? null : _import),
        IconTap(Icons.photo_camera_sharp, 'Open Cam', onTap: () => context.push('/app/cam')),
      ],
      tabs: ['All ${all.length}', 'Favourites', 'Printed'],
      tab: _tab,
      onTab: (i) => setState(() => _tab = i),
      child: shown.isEmpty
          ? Empty(
              all.isEmpty ? 'An empty roll' : 'Nothing here yet',
              all.isEmpty
                  ? 'Photos you take in Cam are kept here, on this phone only.'
                  : 'Mark a favourite or add a print filter to see it here.',
              action: all.isEmpty ? 'Take a photo' : null,
              onAction: () => context.push('/app/cam'),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(3),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 150,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) => Semantics(
                button: true,
                label: 'Photo from ${shown[i].at.day}/${shown[i].at.month}',
                child: GestureDetector(
                  onTap: () => context.push('/app/roll/${shown[i].id}'),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        files.of(shown[i]),
                        fit: BoxFit.cover,
                        cacheWidth: 420,
                        errorBuilder: (_, _, _) => const ColoredBox(
                          color: Hue.ink2,
                          child: Icon(Icons.broken_image_sharp, color: Hue.mute),
                        ),
                      ),
                      if (shown[i].favourite)
                        const Positioned(
                          right: 5,
                          bottom: 5,
                          child: Icon(Icons.star_sharp, size: 18, color: Hue.brass),
                        ),
                    ],
                  ),
                ),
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
  bool _printing = false, _zoomed = false;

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
    final all = ref.watch(photosProvider), files = ref.watch(filesProvider);
    if (all.isEmpty) return const Empty('An empty roll', 'Photos you take in Cam are kept here.');
    final i = _at.clamp(0, all.length - 1), p = all[i], t = p.at.toLocal();
    final place = placeById[p.place];
    final h24 = ref.watch(prefsProvider).clock24;
    return ColoredBox(
      color: Hue.ink,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.day}/${t.month}/${t.year}, ${clockText(t, h24: h24)}',
                        style: Type.strong(15),
                      ),
                      Text(
                        [
                          if (p.scene) 'Test scene',
                          if (place != null) 'near ${place.name}${p.simPlace ? ' (simulated)' : ''}',
                          '${i + 1} of ${all.length}',
                        ].join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.body(13, Hue.mute),
                      ),
                    ],
                  ),
                ),
                IconTap(
                  p.favourite ? Icons.star_sharp : Icons.star_border_sharp,
                  p.favourite ? 'Remove from favourites' : 'Favourite',
                  color: Hue.brass,
                  onTap: () => ref.read(photoServiceProvider).favourite(p),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: all.length,
              onPageChanged: (n) => setState(() {
                _at = n;
                _zoomed = false;
              }),
              itemBuilder: (_, n) => InteractiveViewer(
                maxScale: 6,
                onInteractionEnd: (d) {},
                onInteractionUpdate: (d) {
                  if (d.pointerCount > 1 && !_zoomed) setState(() => _zoomed = true);
                },
                child: Center(
                  child: Image.file(
                    files.of(all[n]),
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) =>
                        const Empty('This file is gone', 'It may have been removed outside the app.'),
                  ),
                ),
              ),
            ),
          ),
          LensStrip(value: p.lens, busy: _printing, onPick: (l) => _lens(p, l)),
          Container(
            color: Hue.ink2,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Do(Icons.campaign_sharp, 'Post', () => context.push('/app/chorus/new?photo=${p.id}')),
                _Do(Icons.wallpaper_sharp, 'Wallpaper', () async {
                  final set = ref.read(prefsProvider.notifier).set;
                  await set('wallpaperPhoto', p.file);
                  await set('wallpaper', 6);
                  if (context.mounted) say(context, 'On your home screen');
                }),
                _Do(Icons.save_alt_sharp, 'Export', () => _export(p)),
                _Do(Icons.ios_share_sharp, 'Share', () async {
                  final box = context.findRenderObject()! as RenderBox;
                  try {
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(files.of(p).path)],
                        sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
                      ),
                    );
                  } on Object {
                    if (context.mounted) say(context, 'Sharing is not available here');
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
                  final last = all.length == 1;
                  await ref.read(photoServiceProvider).remove(p);
                  if (last && context.mounted) context.go('/app/roll');
                }),
              ],
            ),
          ),
        ],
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(),
      child: ExcludeSemantics(
        child: SizedBox(
          width: 70,
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 3),
              Text(label, style: Type.body(12)),
            ],
          ),
        ),
      ),
    ),
  );
}
