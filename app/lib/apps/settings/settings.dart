import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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
import '../../design/art.dart';
import '../../design/icons.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'checks.dart';
import 'exposure.dart';
import 'group.dart';
import 'home.dart';
import 'home_control.dart';
import 'sensors.dart';
import 'weather_page.dart';

const _blue = Color(0xFF1E6FD9), _green = Color(0xFF17885A), _violet = Color(0xFF6B4FD8);
const _sections = [
  [
    ('look', 'Look', Icons.palette_sharp, Color(0xFFD9397F)),
    ('alerts', 'Alerts', Icons.notifications_sharp, Color(0xFFD94A2B)),
    ('weather', 'Weather', Icons.wb_cloudy_sharp, Color(0xFF2B79C9)),
  ],
  [('privacy', 'Privacy', Icons.shield_sharp, _blue), ('check', 'Privacy check', Icons.policy_sharp, _blue)],
  [
    ('sensors', 'Sensors', Icons.explore_sharp, _green),
    ('home', 'Home control', Icons.lightbulb_sharp, Color(0xFFE3A008)),
  ],
  [
    ('storage', 'Storage and backup', Icons.sd_storage_sharp, _violet),
    ('about', 'About', Icons.info_sharp, Color(0xFF53626E)),
    ('reset', 'Reset', Icons.restart_alt_sharp, Color(0xFFC4202F)),
  ],
];

/// Single settings that search finds, and the page they are on.
const _index = [
  ('Name', 'you'), ('Handle', 'you'), ('Wallpaper', 'look'), ('Icon order', 'look'), //
  ('Photo filter colours', 'look'), ('Motion and animations', 'look'), ('24-hour clock', 'look'),
  ('Banners', 'alerts'), ('System alerts and notifications', 'alerts'), ('Vibration and haptics', 'alerts'),
  ('Alerts by app', 'alerts'), ('Forecast', 'weather'), ('Simulated sky', 'weather'),
  ('Celsius and Fahrenheit', 'weather'), ('Real position and GPS', 'privacy'),
  ('Permissions of apps', 'privacy'), ('Connections', 'privacy'), ('Leaked passwords', 'check'),
  ('Strong passwords', 'check'),
  ('Compass', 'sensors'),
  ('Level', 'sensors'),
  ('Pressure and height', 'sensors'),
  ('Home Assistant and lights', 'home'), ('Save a backup', 'storage'), ('Restore a backup', 'storage'),
  ('Map file', 'storage'), ('Used space', 'storage'), ('Version', 'about'), ('Credits and licences', 'about'),
  ('Test tools', 'about'), ('Start again', 'reset'),
];

class SettingsApp extends ConsumerStatefulWidget {
  const SettingsApp({super.key, this.section});
  final String? section;
  @override
  ConsumerState<SettingsApp> createState() => _SettingsAppState();
}

class _SettingsAppState extends ConsumerState<SettingsApp> {
  String _q = '';
  String? get section => widget.section;

  /// What fits the search, best first: pages, then single settings.
  Widget _found(BuildContext context, Look l) {
    final q = _q.trim().toLowerCase(),
        pages = {
          for (final g in _sections)
            for (final s in g) s.$1: s,
        };
    final hits = [
      for (final s in pages.values)
        if (s.$2.toLowerCase().contains(q)) (s.$2, s.$1),
      for (final (name, at) in _index)
        if (name.toLowerCase().contains(q)) (name, at),
    ];
    if (hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
        child: Text('No setting by that name.', style: l.body(16, l.mute)),
      );
    }
    return Group(inset: 50, [
      for (final (name, at) in hits)
        GroupRow(
          name,
          icon: pages[at]?.$3 ?? Icons.person_sharp,
          color: pages[at]?.$4,
          about: pages[at]?.$2 == name ? null : 'In ${pages[at]?.$2 ?? 'You'}',
          onTap: () {
            ref.tick();
            context.push('/app/settings/$at');
          },
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    switch (section) {
      case 'check':
        return const ExposurePage();
      case 'sensors':
        return const SensorsPage();
      case 'home':
        return const HomeControlPage();
    }
    final s = section == 'you'
        ? ('you', 'You')
        : [
            for (final g in _sections)
              for (final s in g)
                if (s.$1 == section) (s.$1, s.$2),
          ].firstOrNull;
    if (s != null) {
      return AppPage(
        title: s.$2,
        compact: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            switch (s.$1) {
              'you' => const _You(),
              'look' => const _Look(),
              'alerts' => const _Alerts(),
              'weather' => const WeatherPage(),
              'privacy' => const _Privacy(),
              'storage' => const _Storage(),
              'about' => const _About(),
              _ => const _Reset(),
            },
          ],
        ),
      );
    }
    final p = ref.watch(prefsProvider), w = ref.watch(worldProvider), l = Look.of(context);
    final home = ref.watch(homeProvider);
    final now = <String, String>{
      'look': p.wallpaper == 6 ? 'Your photo' : 'Original',
      'alerts': p.banners ? 'On' : 'Off',
      'weather': p.sky != null
          ? 'Your own sky'
          : (p.weather ? (p.localWeather ? 'Near you' : 'San Francisco') : 'Off'),
      'privacy': p.realPosition ? 'Position on' : 'Position off',
      'check': '${ref.watch(docsProvider('mirror'))['habits']?.length ?? 0} of ${habits.length}',
      'home': home.demo ? 'Demo flat' : 'Connected',
      'storage': _size(ref.watch(filesProvider).used),
      'about': ref.watch(_infoProvider).value?.version ?? '',
    };
    return AppPage(
      title: 'Settings',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextField(
            style: l.body(16.5),
            autocorrect: false,
            textInputAction: TextInputAction.search,
            decoration: inkField(context, 'Find a setting', prefix: Icon(Icons.search_sharp, color: l.mute)),
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: 14),
          if (_q.trim().isNotEmpty)
            _found(context, l)
          else ...[
            Semantics(
              container: true,
              button: true,
              child: GestureDetector(
                onTap: () {
                  ref.tick();
                  context.push('/app/settings/you');
                },
                child: Container(
                  height: 132,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: l.accent, borderRadius: BorderRadius.circular(20)),
                  child: Stack(
                    children: [
                      Positioned(
                        right: 2,
                        bottom: 0,
                        width: 126,
                        height: 126,
                        child: Pic(Art.person('you'), align: Alignment.bottomCenter),
                      ),
                      Positioned(
                        left: 20,
                        right: 132,
                        top: 0,
                        bottom: 0,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: l.title(30, _white),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '@${p.handle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: l.body(15, _white),
                            ),
                            Text('Level ${w.level}', style: l.strong(15, _white)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            for (final g in _sections)
              Group(inset: 50, [
                for (final s in g)
                  GroupRow(
                    s.$2,
                    icon: s.$3,
                    color: s.$4,
                    value: now[s.$1],
                    onTap: () {
                      ref.tick();
                      context.push('/app/settings/${s.$1}');
                    },
                  ),
              ]),
          ],
        ],
      ),
    );
  }
}

const _white = Color(0xFFFFFFFF);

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
    final l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 210,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: l.accent, borderRadius: BorderRadius.circular(20)),
          child: Pic(Art.person('you'), align: Alignment.bottomCenter, fit: BoxFit.contain),
        ),
        const SizedBox(height: 12),
        Text(
          p.name,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: l.title(32),
        ),
        const Heading('Name', top: 16),
        TextField(
          controller: _name,
          maxLength: 24,
          style: l.body(18),
          textCapitalization: TextCapitalization.words,
          decoration: inkField(context, 'Name'),
          onChanged: (v) => save('name', v, 'Proof'),
        ),
        const Heading('Handle on the city feed', top: 6),
        TextField(
          controller: _handle,
          maxLength: 20,
          autocorrect: false,
          style: l.body(18),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-z0-9_.]'))],
          decoration: inkField(context, 'handle'),
          onChanged: (v) => save('handle', v, 'proof'),
        ),
        Text('Any name works. It is only used inside this phone.', style: l.small(14)),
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
    final saved = p.wallpaperPhoto == null ? null : ref.watch(filesProvider).photo(p.wallpaperPhoto!);
    final mine = saved != null && saved.existsSync() ? saved : null;
    final own = p.wallpaper == 6 && mine != null;
    final l = Look.of(context), ownOrder = ref.watch(docsProvider('layout'))['home'] != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (_, box) => SizedBox(
            // Two phones next to each other.
            height: math.min(280, (box.maxWidth - 14) / 2 / .56),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Choice('Original', on: !own, onTap: () => set('wallpaper', 0), child: const Backdrop()),
                const SizedBox(width: 14),
                if (mine != null)
                  _Choice(
                    'Your photo',
                    on: own,
                    onTap: () => set('wallpaper', 6),
                    child: Image.file(mine, fit: BoxFit.cover, cacheWidth: 400),
                  )
                else
                  AspectRatio(
                    aspectRatio: .56,
                    child: Semantics(
                      container: true,
                      button: true,
                      child: GestureDetector(
                        onTap: () => context.push(photo == null ? '/app/cam' : '/app/roll'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: l.surface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_sharp, size: 38, color: l.accent),
                              const SizedBox(height: 8),
                              Text(
                                photo == null ? 'Take a photo to use it here' : 'Use a photo',
                                textAlign: TextAlign.center,
                                style: l.strong(14.5),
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
        ),
        const SizedBox(height: 18),
        Group(title: 'Home screen', [
          if (mine != null)
            GroupRow(
              'Use another photo',
              onTap: () => context.push(photo == null ? '/app/cam' : '/app/roll'),
            ),
          GroupRow(
            'Reset icon order',
            onTap: !ownOrder
                ? null
                : () async {
                    await ref.read(docsProvider('layout').notifier).remove('home');
                    if (context.mounted) say(context, 'Icons are back in their first order');
                  },
          ),
        ]),
        Group(title: 'Photo filter colours', [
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
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      // Two inks printed over each other.
                      SizedBox(
                        width: 56,
                        height: 34,
                        child: Stack(
                          children: [
                            CircleAvatar(radius: 17, backgroundColor: k.a),
                            Positioned(
                              left: 21,
                              child: CircleAvatar(radius: 17, backgroundColor: k.b.withValues(alpha: .88)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: Text(k.name, style: l.strong(16.5))),
                      if (p.inks == i) Icon(Icons.check_sharp, color: l.accent),
                    ],
                  ),
                ),
              ),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Semantics(header: true, child: Text('Motion', style: l.title(19))),
        ),
        InkTabs(
          [for (final m in MotionLevel.values) m.label],
          value: p.motion.index,
          onChanged: (i) => set('motion', MotionLevel.values[i].name),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 22),
          child: Text(switch (p.motion) {
            MotionLevel.full => 'Everything moves. Uses the most battery.',
            MotionLevel.calm => 'Short fades only. Drawings stand still.',
            MotionLevel.off => 'Nothing moves by itself.',
          }, style: l.small(14)),
        ),
        Group(title: 'Clock', [
          InkSwitch('24-hour clock', value: p.clock24, onChanged: (v) => set('clock24', v)),
        ]),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context);
    return AspectRatio(
      aspectRatio: .56,
      child: Semantics(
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
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: on ? l.accent : l.line,
                borderRadius: BorderRadius.circular(20),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child,
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: on ? l.accent : const Color(0xE6FFFFFF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(name, style: l.strong(13, on ? _white : l.text)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Alerts extends ConsumerWidget {
  const _Alerts();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), notes = ref.read(prefsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Group([
          InkSwitch(
            'Banners',
            about: 'Short messages at the top while you use the phone.',
            value: p.banners,
            onChanged: (v) => notes.set('banners', v),
          ),
          InkSwitch(
            'System alerts',
            about: 'Deliveries and the daily challenges, while the app is closed. Alarms ask for themselves.',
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
        ]),
        Group(title: 'Alerts from', inset: 46, [
          for (final id in const [
            'ops',
            'crew',
            'research',
            'atlas',
            'scout',
            'wheels',
            'driver',
            'depot',
            'tasks',
          ])
            Row(
              children: [
                AppIcon(id, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: InkSwitch(
                    appById[id]!.name,
                    value: p.alertsFor(id),
                    onChanged: (v) => notes.mute(id, !v),
                  ),
                ),
              ],
            ),
        ]),
      ],
    );
  }
}

class _Privacy extends ConsumerWidget {
  const _Privacy();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider), set = ref.read(prefsProvider.notifier).set;
    final log = ref.watch(netProvider), l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.shield_sharp, size: 34, color: _white),
              const SizedBox(height: 10),
              Text('No account, no tracking, no ads', style: l.title(23, _white)),
              const SizedBox(height: 4),
              Text('Your photos, position and progress stay on this phone.', style: l.body(16, _white)),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Group(title: 'Position', [
          InkSwitch(
            'Use my real position',
            about: 'Off means you move through the city by travelling in Maps.',
            value: p.realPosition,
            onChanged: (v) async {
              await set('realPosition', v);
              if (v && !await ref.read(positionProvider.notifier).startReal() && context.mounted) {
                say(context, 'The position is not available. Check the system settings');
              }
            },
          ),
          GroupRow(
            'Weather',
            about: 'Where the forecast comes from.',
            onTap: () => context.push('/app/settings/weather'),
          ),
        ]),
        Group(title: 'What apps may ask for', inset: 46, [
          for (final a in catalogue)
            if (a.needs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    AppIcon(a.id, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.name, style: l.strong(16)),
                          Text(a.needs.join(', '), style: l.small(14)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          const GroupRow('Open system settings', onTap: Geolocator.openAppSettings),
        ]),
        Group(
          title: 'Connections',
          note:
              'The app can only reach these services, plus a Home Assistant server you add in Home control.',
          [for (final h in NetGate.hosts.entries) Fact(h.value, h.key)],
        ),
        Group(title: 'Since you opened the app', [
          if (log.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Text('No connections.', style: l.body(15.5, l.mute)),
            ),
          for (final e in log.take(30))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 56, child: Text(clockText(e.at, h24: true), style: l.small(14))),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.why, style: l.strong(15)),
                        Text(e.host, style: l.small(13.5)),
                      ],
                    ),
                  ),
                  Text(e.result, style: l.small(14, e.result == 'refused' ? const Color(0xFFC4202F) : null)),
                ],
              ),
            ),
        ]),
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
    return 'Maps now uses your map';
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(filesProvider), p = ref.watch(prefsProvider);
    final photos = Files.sizeOf(files.photos),
        music = Files.sizeOf(files.music),
        maps = Files.sizeOf(files.packs);
    final mine = File('${files.packs.path}/mine.pmtiles');
    final all = files.used, l = Look.of(context);
    final parts = [
      ('Photos', photos, const Color(0xFFE3A008)),
      ('Music', music, const Color(0xFFD9397F)),
      ('Maps', maps, _blue),
      ('Progress and settings', math.max(0, all - photos - music - maps), _violet),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          margin: const EdgeInsets.only(bottom: 22),
          decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_size(all), style: l.title(46)),
              Text('used by this app on this phone', style: l.small(15)),
              const SizedBox(height: 14),
              // One bar for everything, a colour for each part.
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    height: 26,
                    child: Row(
                      children: [
                        for (final (i, (_, v, c)) in parts.indexed)
                          if (v > 0)
                            Expanded(
                              flex: math.max(18, all == 0 ? 0 : v * 1000 ~/ all),
                              child: Container(
                                color: c,
                                margin: EdgeInsets.only(right: i == parts.length - 1 ? 0 : 2),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final (n, v, c) in parts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: MergeSemantics(
                    child: Row(
                      children: [
                        CircleAvatar(radius: 6, backgroundColor: c),
                        const SizedBox(width: 11),
                        Expanded(child: Text(n, style: l.body(16))),
                        Text(_size(v), style: l.strong(15)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Group(
          title: 'Backup',
          note: 'One file with your progress, settings, contacts, pins and playlists. Photos, music and service keys are not in it.',
          [
            GroupRow(
              'Save a backup',
              icon: Icons.save_sharp,
              color: _green,
              onTap: _busy ? null : () => _do(_save),
            ),
            GroupRow(
              'Restore a backup',
              icon: Icons.settings_backup_restore_sharp,
              color: _violet,
              onTap: _busy ? null : () => _do(_restore),
            ),
          ],
        ),
        Group(
          title: 'Map of another place',
          note: 'Maps can show your own region from a PMTiles file with OpenStreetMap streets. Routes still follow San Francisco.',
          [
            GroupRow(
              mine.existsSync() ? 'Replace the map file' : 'Add a map file',
              icon: Icons.map_sharp,
              color: _blue,
              onTap: _busy ? null : () => _do(_map),
            ),
            if (mine.existsSync()) ...[
              InkSwitch(
                'Show my map in Maps',
                value: p.ownMap,
                onChanged: (v) => ref.read(prefsProvider.notifier).set('ownMap', v),
              ),
              GroupRow(
                'Remove my map file',
                red: true,
                onTap: () => _do(() async {
                  await ref.read(prefsProvider.notifier).set('ownMap', false);
                  await mine.delete();
                  return 'Removed';
                }),
              ),
            ],
          ],
        ),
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
    final l = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Backdrop(align: Alignment(0, -.75)),
                const Fade(color: Hue.ink, from: .2, strength: .9),
                Positioned(
                  left: 18,
                  bottom: 15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Halftone', style: Look.shell.title(42)),
                      Text('A phone inside your phone.', style: Look.shell.body(16)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Group([
          Fact('Version', info == null ? '0.3' : '${info.version} (${info.buildNumber})'),
          const Fact('Build', kReleaseMode ? 'release' : (kProfileMode ? 'profile' : 'debug')),
        ]),
        Group(title: 'Credits', [
          for (final (a, b) in const [
            (
              'Map',
              'Map data © OpenStreetMap contributors, under the Open Database License. Tiles from Protomaps.',
            ),
            ('Weather', 'Open-Meteo.com, CC BY 4.0.'),
            ('Leaked passwords', 'Have I Been Pwned, by Troy Hunt.'),
            ('Type', 'Archivo and Departure Mono, SIL Open Font License.'),
            ('App icons and wallpaper', 'Supplied by the owner of this phone.'),
            ('Music, pictures and writing', 'Made for this app.'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a, style: l.strong(16)),
                  Text(b, style: l.small(14.5)),
                ],
              ),
            ),
          GroupRow(
            'Open-source licences',
            onTap: () =>
                showLicensePage(context: context, applicationName: 'Halftone', useRootNavigator: true),
          ),
        ]),
        Group(title: 'For developers', [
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
            GroupRow(
              'Give me 1,000 scrip, 5 points and 500 signal',
              onTap: () => ref
                  .read(worldProvider.notifier)
                  .perform(
                    const Draft(Ev.testGrant, {
                      'reward': {'scrip': 1000, 'points': 5, 'signal': 500},
                    }),
                  ),
            ),
          ],
        ]),
      ],
    );
  }
}

class _Reset extends ConsumerWidget {
  const _Reset();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(worldProvider);
    final l = Look.of(context);
    Widget list(String title, IconData icon, Color c, List<String> all) => Group(title: title, inset: 34, [
      for (final t in all)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 21, color: c),
              const SizedBox(width: 13),
              Expanded(child: Text(t, style: l.body(16))),
            ],
          ),
        ),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Start again from the first message.', style: l.title(30)),
        const SizedBox(height: 18),
        list('This goes', Icons.close_sharp, const Color(0xFFC4202F), [
          'Level ${w.level} and your abilities, ${w.unlocked.length} so far',
          'Your finished jobs, ${w.opsDone.length} so far, and your awards',
          'Your vehicles, rides, posts and visits',
          'Apps you added in App Shop',
        ]),
        list('This stays', Icons.check_sharp, _green, const [
          'Photos and music',
          'Playlists and pins',
          'Settings',
        ]),
        Group([
          GroupRow(
            'Save a backup first',
            icon: Icons.save_sharp,
            color: _green,
            onTap: () => context.push('/app/settings/storage'),
          ),
        ]),
        InkButton(
          'Reset the simulation',
          color: const Color(0xFFC4202F),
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
