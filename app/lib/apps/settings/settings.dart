import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/content/catalogue.dart';
import '../../core/model/events.dart';
import '../../core/services/alerts.dart';
import '../../core/services/backup.dart';
import '../../core/services/files.dart';
import '../../core/services/game.dart';
import '../../core/services/net.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/weather.dart';
import '../../design/art.dart';
import '../../design/icons.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

const _sections = [
  ('you', 'You', 'Name and handle', Icons.face_sharp, Hue.rose),
  ('look', 'Look', 'Wallpaper, ink, motion and units', Icons.palette_sharp, Hue.flare),
  ('alerts', 'Alerts', 'Banners, system alerts and vibration', Icons.notifications_sharp, Hue.brass),
  ('privacy', 'Privacy', 'Position, permissions and every connection', Icons.shield_sharp, Hue.tide),
  ('storage', 'Storage and backup', 'Space, map file, save and restore', Icons.sd_storage_sharp, Hue.leaf),
  ('about', 'About', 'Version, licences and credits', Icons.info_sharp, Hue.dusk),
  ('reset', 'Reset', 'Start the simulation again', Icons.restart_alt_sharp, Hue.alert),
];

class SettingsApp extends ConsumerWidget {
  const SettingsApp({super.key, this.section});
  final String? section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = _sections.where((s) => s.$1 == section).firstOrNull;
    if (s != null) {
      return AppPage(
        title: s.$2,
        color: s.$5,
        compact: true,
        child: ListView(
          padding: Gap.page,
          children: [
            switch (s.$1) {
              'you' => const _You(),
              'look' => const _Look(),
              'alerts' => const _Alerts(),
              'privacy' => const _Privacy(),
              'storage' => const _Storage(),
              'about' => const _About(),
              _ => const _Reset(),
            },
          ],
        ),
      );
    }
    final p = ref.watch(prefsProvider), w = ref.watch(worldProvider);
    return AppPage(
      title: 'Settings',
      color: Hue.mute,
      child: ListView(
        padding: Gap.page,
        children: [
          Panel(
            onTap: () => context.push('/app/settings/you'),
            child: Row(
              children: [
                Avatar(p.name, Hue.flare, size: 58),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: Type.display(21)),
                      Text('@${p.handle}, level ${w.level}', style: Type.body(14, Hue.mute)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final s in _sections.skip(1))
            Semantics(
              container: true,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.push('/app/settings/${s.$1}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        color: s.$5,
                        child: Icon(s.$4, color: Hue.ink),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.$2, style: Type.strong(17)),
                            Text(s.$3, style: Type.body(13.5, Hue.mute)),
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

class _You extends ConsumerStatefulWidget {
  const _You();
  @override
  ConsumerState<_You> createState() => _YouState();
}

class _YouState extends ConsumerState<_You> {
  late final _name = TextEditingController(text: ref.read(prefsProvider).name);
  late final _handle = TextEditingController(text: ref.read(prefsProvider).handle);

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(prefsProvider);
    Future<void> save(String k, String v, String or) =>
        ref.read(prefsProvider.notifier).set(k, v.trim().isEmpty ? or : v.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Avatar(p.name, Hue.flare, size: 104),
        const Heading('Name'),
        TextField(
          controller: _name,
          maxLength: 24,
          style: Type.body(18),
          textCapitalization: TextCapitalization.words,
          decoration: inkField('Name'),
          onChanged: (v) => save('name', v, 'Proof'),
        ),
        const Heading('Handle on Chorus', top: 6),
        TextField(
          controller: _handle,
          maxLength: 20,
          autocorrect: false,
          style: Type.body(18),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-z0-9_.]'))],
          decoration: inkField('handle'),
          onChanged: (v) => save('handle', v, 'proof'),
        ),
        Text('Any name works. It is only used inside this phone.', style: Type.body(14, Hue.mute)),
      ],
    );
  }
}

class _Look extends ConsumerWidget {
  const _Look();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), set = ref.read(prefsProvider.notifier).set;
    final photo = ref.watch(photosProvider).firstOrNull;
    final inks = Inks.all[p.inks.clamp(0, Inks.all.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Wallpaper', top: 0),
        GridView.count(
          crossAxisCount: 3,
          childAspectRatio: .72,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final (i, n) in sceneNames.indexed)
              _Choice(
                n,
                on: p.wallpaper == i,
                onTap: () => set('wallpaper', i),
                child: Poster(seed: 7, scene: i, inks: inks, cell: 4.4),
              ),
          ],
        ),
        const SizedBox(height: 10),
        InkButton(
          photo == null ? 'Take a photo to use it here' : 'Use a photo',
          icon: Icons.photo_sharp,
          quiet: true,
          color: p.wallpaper == 6 ? Hue.flare : Hue.line,
          onTap: () => context.push(photo == null ? '/app/cam' : '/app/roll'),
        ),
        const Heading('Ink'),
        for (final (i, k) in Inks.all.indexed)
          Semantics(
            container: true,
            button: true,
            selected: p.inks == i,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                ref.tick();
                set('inks', i);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(width: 34, height: 34, color: k.a),
                    Container(width: 34, height: 34, color: k.b),
                    const SizedBox(width: 14),
                    Expanded(child: Text(k.name, style: Type.strong(16))),
                    if (p.inks == i) const Icon(Icons.check_sharp, color: Hue.leaf),
                  ],
                ),
              ),
            ),
          ),
        Text('Used by the wallpaper and the print filters.', style: Type.body(13.5, Hue.mute)),
        const Heading('Motion'),
        InkTabs(
          [for (final m in MotionLevel.values) m.label],
          value: p.motion.index,
          color: Hue.flare,
          onChanged: (i) => set('motion', MotionLevel.values[i].name),
        ),
        const SizedBox(height: 8),
        Text(switch (p.motion) {
          MotionLevel.full => 'Everything moves. Uses the most battery.',
          MotionLevel.calm => 'Short fades only. Wallpapers stand still.',
          MotionLevel.off => 'Nothing moves by itself.',
        }, style: Type.body(14, Hue.mute)),
        const Heading('Units'),
        InkSwitch('24-hour clock', value: p.clock24, onChanged: (v) => set('clock24', v)),
        InkSwitch('Celsius', value: p.celsius, onChanged: (v) => set('celsius', v)),
      ],
    );
  }
}

class _Choice extends ConsumerWidget {
  const _Choice(this.name, {required this.on, required this.onTap, required this.child});
  final String name;
  final bool on;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    selected: on,
    label: name,
    child: GestureDetector(
      onTap: () {
        ref.tick();
        onTap();
      },
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            Align(
              alignment: Alignment.bottomLeft,
              child: Container(
                color: on ? Hue.paper : Hue.ink,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: Text(name, style: Type.strong(13, on ? Hue.ink : Hue.paper)),
              ),
            ),
            if (on)
              DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: Hue.paper, width: 3)),
              ),
          ],
        ),
      ),
    ),
  );
}

class _Alerts extends ConsumerWidget {
  const _Alerts();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), notes = ref.read(prefsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkSwitch(
          'Banners',
          about: 'Short messages at the top while you use the phone.',
          value: p.banners,
          onChanged: (v) => notes.set('banners', v),
        ),
        InkSwitch(
          'System alerts',
          about: 'Tells you when a delivery arrives while the app is closed.',
          value: p.systemAlerts,
          onChanged: (v) async {
            if (v && !await ref.read(alertsProvider).allow()) {
              if (context.mounted) say(context, 'Not allowed. You can change that in the system settings');
              return;
            }
            await notes.set('systemAlerts', v);
          },
        ),
        InkSwitch('Vibration', value: p.haptics, onChanged: (v) => notes.set('haptics', v)),
        const Heading('Alerts from'),
        for (final id in const ['ops', 'crew', 'research', 'atlas', 'scout', 'wheels', 'records', 'depot'])
          InkSwitch(appById[id]!.name, value: p.alertsFor(id), onChanged: (v) => notes.mute(id, !v)),
      ],
    );
  }
}

class _Privacy extends ConsumerWidget {
  const _Privacy();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), set = ref.read(prefsProvider.notifier).set;
    final log = ref.watch(netProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'No account, no tracking, no ads. Your photos, position and progress stay on this phone.',
          style: Type.body(17),
        ),
        const Heading('Position'),
        InkSwitch(
          'Use my real position',
          about: 'Off means you move through the city by travelling in Atlas.',
          value: p.realPosition,
          onChanged: (v) async {
            await set('realPosition', v);
            if (v && !await ref.read(positionProvider.notifier).startReal() && context.mounted) {
              say(context, 'The position is not available. Check the system settings');
            }
          },
        ),
        InkSwitch(
          'Weather',
          about: 'Asks open-meteo.com for the forecast.',
          value: p.weather,
          onChanged: (v) => set('weather', v),
        ),
        InkSwitch(
          'Weather where I am',
          about: 'Sends your position rounded to about ten kilometres. Off means San Francisco.',
          value: p.localWeather,
          onChanged: p.weather
              ? (v) async {
                  await set('localWeather', v);
                  unawaited(ref.read(weatherServiceProvider).refresh(force: true));
                }
              : null,
        ),
        const Heading('What apps may ask for'),
        for (final a in catalogue)
          if (a.needs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  AppIcon(a.id, size: 30),
                  const SizedBox(width: 12),
                  SizedBox(width: 74, child: Text(a.name, style: Type.strong(15))),
                  Expanded(child: Text(a.needs.join(', '), style: Type.body(14, Hue.mute))),
                ],
              ),
            ),
        const SizedBox(height: 12),
        InkButton(
          'Open system settings',
          icon: Icons.settings_sharp,
          quiet: true,
          color: Hue.tide,
          onTap: Geolocator.openAppSettings,
        ),
        const Heading('Connections'),
        Text(
          'The app can only reach these services, plus a Home Assistant server you add in Relay.',
          style: Type.body(14.5, Hue.mute),
        ),
        const SizedBox(height: 6),
        for (final h in NetGate.hosts.entries) Fact(h.value, h.key),
        const Heading('Since you opened the app'),
        if (log.isEmpty) Text('No connections.', style: Type.body(14.5, Hue.mute)),
        for (final e in log.take(30))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '${clockText(e.at, h24: true)}  ${e.host}  ${e.why}  ${e.result}',
              style: Type.state(12, e.result == 'refused' ? Hue.alert : Hue.mute),
            ),
          ),
      ],
    );
  }
}

String _size(int n) => n < 1000000 ? '${(n / 1000).round()} kB' : '${(n / 1000000).toStringAsFixed(1)} MB';

class _Storage extends ConsumerStatefulWidget {
  const _Storage();
  @override
  ConsumerState<_Storage> createState() => _StorageState();
}

class _StorageState extends ConsumerState<_Storage> {
  bool _busy = false;

  Future<void> _do(Future<String?> Function() f) async {
    setState(() => _busy = true);
    String? text;
    try {
      text = await f();
    } on Object {
      text = 'That did not work. Check the free space on this phone';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    say(context, text);
  }

  Future<String?> _save() async {
    final bytes = await ref.read(backupProvider).write(), now = ref.read(clockProvider)();
    String two(int n) => '$n'.padLeft(2, '0');
    final at = await FilePicker.saveFile(
      fileName: 'halftone-${now.year}-${two(now.month)}-${two(now.day)}.json',
      bytes: bytes,
      mimeType: 'application/json',
    );
    return at == null ? null : 'Backup saved, ${_size(bytes.length)}';
  }

  Future<String?> _restore() async {
    final f = (await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json'])).firstOrNull;
    if (f?.path == null || !mounted) return null;
    if (!await confirm(
      context,
      'Restore this backup?',
      'It replaces your progress, settings and playlists on this phone.',
      'Restore',
    )) {
      return null;
    }
    return await ref.read(backupProvider).restore(await File(f!.path!).readAsBytes()) ?? 'Restored';
  }

  Future<String?> _map() async {
    final f = (await FilePicker.pickFiles()).firstOrNull;
    if (f?.path == null) return null;
    final src = File(f!.path!), open = await src.open();
    final Uint8List head;
    try {
      head = await open.read(8);
    } finally {
      await open.close();
    }
    // Version 3 of the format, the only one the map engine reads.
    if (head.length < 8 || String.fromCharCodes(head, 0, 7) != 'PMTiles' || head[7] != 3) {
      return 'That is not a PMTiles 3 map file';
    }
    final part = await src.copy('${ref.read(filesProvider).packs.path}/mine.part');
    await part.rename('${ref.read(filesProvider).packs.path}/mine.pmtiles');
    await ref.read(prefsProvider.notifier).set('ownMap', true);
    return 'Atlas now uses your map';
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(filesProvider), p = ref.watch(prefsProvider);
    final photos = Files.sizeOf(files.photos),
        music = Files.sizeOf(files.music),
        maps = Files.sizeOf(files.packs);
    final mine = File('${files.packs.path}/mine.pmtiles');
    final all = files.used;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_size(all), style: Type.display(44)),
        Text('used by this app on this phone', style: Type.body(15, Hue.mute)),
        const SizedBox(height: 14),
        for (final (n, v, c) in [
          ('Photos', photos, Hue.brass),
          ('Music', music, Hue.flare),
          ('Maps', maps, Hue.tide),
          ('Progress and settings', all - photos - music - maps, Hue.dusk),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(n, style: Type.body(15.5))),
                    Text(_size(v), style: Type.state(13, Hue.mute)),
                  ],
                ),
                const SizedBox(height: 4),
                Meter(all == 0 ? 0 : v / all, color: c, height: 8, label: n),
              ],
            ),
          ),
        const Heading('Backup'),
        Text(
          'One file with your progress, settings, pins and playlists. Photos, music and service keys are not in it.',
          style: Type.body(14.5, Hue.mute),
        ),
        const SizedBox(height: 12),
        InkButton(
          'Save a backup',
          icon: Icons.save_sharp,
          color: Hue.leaf,
          wide: true,
          onTap: _busy ? null : () => _do(_save),
        ),
        const SizedBox(height: 10),
        InkButton(
          'Restore a backup',
          icon: Icons.settings_backup_restore_sharp,
          quiet: true,
          color: Hue.leaf,
          wide: true,
          onTap: _busy ? null : () => _do(_restore),
        ),
        const Heading('Map of another place'),
        Text(
          'Atlas can show your own region from a PMTiles file with OpenStreetMap streets. Routes still follow San Francisco.',
          style: Type.body(14.5, Hue.mute),
        ),
        const SizedBox(height: 12),
        InkButton(
          mine.existsSync() ? 'Replace the map file' : 'Add a map file',
          icon: Icons.map_sharp,
          quiet: true,
          color: Hue.tide,
          wide: true,
          onTap: _busy ? null : () => _do(_map),
        ),
        if (mine.existsSync()) ...[
          const SizedBox(height: 8),
          InkSwitch(
            'Show my map in Atlas',
            value: p.ownMap,
            onChanged: (v) => ref.read(prefsProvider.notifier).set('ownMap', v),
          ),
          InkButton(
            'Remove my map file',
            quiet: true,
            color: Hue.line,
            onTap: () => _do(() async {
              await ref.read(prefsProvider.notifier).set('ownMap', false);
              await mine.delete();
              return 'Removed';
            }),
          ),
        ],
      ],
    );
  }
}

final _infoProvider = FutureProvider<PackageInfo?>((_) async {
  try {
    return await PackageInfo.fromPlatform();
  } on Object {
    return null;
  }
});

class _About extends ConsumerWidget {
  const _About();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), w = ref.watch(worldProvider), info = ref.watch(_infoProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Misprint('Halftone', size: 44),
        const SizedBox(height: 6),
        Text('A phone inside your phone.', style: Type.body(17)),
        const SizedBox(height: 14),
        Fact('Version', info == null ? '0.1' : '${info.version} (${info.buildNumber})'),
        const Fact('Build', kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug')),
        const Heading('Credits'),
        for (final (a, b) in const [
          (
            'Map',
            'Map data © OpenStreetMap contributors, under the Open Database License. Tiles from Protomaps.',
          ),
          ('Weather', 'Open-Meteo.com, CC BY 4.0.'),
          ('Leaked passwords', 'Have I Been Pwned, by Troy Hunt.'),
          ('Type', 'Archivo and Departure Mono, SIL Open Font License.'),
          ('Music, art, icons and writing', 'Made for this app.'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a, style: Type.strong(15)),
                Text(b, style: Type.body(14.5, Hue.mute)),
              ],
            ),
          ),
        InkButton(
          'Open-source licences',
          quiet: true,
          color: Hue.dusk,
          onTap: () => showLicensePage(context: context, applicationName: 'Halftone', useRootNavigator: true),
        ),
        const Heading('For developers'),
        InkSwitch(
          'Show test tools',
          about: 'Counts and shortcuts for trying things out.',
          value: p.debug,
          onChanged: (v) => ref.read(prefsProvider.notifier).set('debug', v),
        ),
        if (p.debug) ...[
          Fact('Events', '${Ev.values.fold(0, (n, e) => n + w.count(e.name))}'),
          Fact('Notices', '${w.notices.length}'),
          Fact('Cycles', '${w.cycles(ref.read(clockProvider)()).floor()} / ${w.cycleCap.floor()}'),
          Fact('Heat', w.heat(ref.read(clockProvider)()).toStringAsFixed(1)),
          const SizedBox(height: 10),
          InkButton(
            'Give me 1,000 scrip, 5 points and 500 signal',
            quiet: true,
            color: Hue.brass,
            onTap: () => ref
                .read(worldProvider.notifier)
                .perform(
                  const Draft(Ev.testGrant, {
                    'reward': {'scrip': 1000, 'points': 5, 'signal': 500},
                  }),
                ),
          ),
        ],
      ],
    );
  }
}

class _Reset extends ConsumerWidget {
  const _Reset();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Start again from the first message.', style: Type.display(26)),
        const SizedBox(height: 14),
        Text(
          'This removes level ${w.level}, ${w.opsDone.length} finished jobs, ${w.unlocked.length} abilities, your vehicles, posts, visits and records. Apps you added in Depot go too.',
          style: Type.body(16.5),
        ),
        const SizedBox(height: 10),
        Text('Photos, music, playlists, pins and settings stay.', style: Type.body(16.5)),
        const SizedBox(height: 10),
        Text('You may want to save a backup first.', style: Type.body(15, Hue.mute)),
        const SizedBox(height: 22),
        InkButton(
          'Go to backup',
          quiet: true,
          color: Hue.leaf,
          onTap: () => context.push('/app/settings/storage'),
        ),
        const SizedBox(height: 14),
        InkButton(
          'Reset the simulation',
          color: Hue.alert,
          wide: true,
          onTap: () async {
            if (!await confirm(context, 'Reset everything?', 'This cannot be undone.', 'Reset')) return;
            await ref.read(worldProvider.notifier).reset();
            ref.slam();
            if (context.mounted) context.go('/');
          },
        ),
      ],
    );
  }
}
