import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/device.dart';
import '../../core/services/game.dart';
import '../../core/services/net.dart';
import '../../core/services/photos.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'checks.dart';

final _deviceProvider = FutureProvider<(String, String)?>((_) async {
  final d = DeviceInfoPlugin();
  try {
    if (Platform.isIOS) {
      final i = await d.iosInfo;
      return (i.modelName, '${i.systemName} ${i.systemVersion}');
    }
    if (Platform.isAndroid) {
      final a = await d.androidInfo;
      return ('${a.manufacturer} ${a.model}', 'Android ${a.version.release}');
    }
    if (Platform.isMacOS) {
      final m = await d.macOsInfo;
      return (m.modelName, 'macOS ${m.majorVersion}.${m.minorVersion}');
    }
  } on Object {
    // Shown as unknown.
  }
  return null;
});

class MirrorApp extends ConsumerStatefulWidget {
  const MirrorApp({super.key});
  @override
  ConsumerState<MirrorApp> createState() => _MirrorAppState();
}

class _MirrorAppState extends ConsumerState<MirrorApp> {
  int _tab = 0;
  final _word = TextEditingController();
  bool _busy = false, _show = false;
  int? _hits;
  String? _problem;

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  Future<void> _audit(String kind) => ref
      .read(worldProvider.notifier)
      .perform(
        Draft(Ev.auditDone, {'kind': kind, 'reward': const Reward(signal: 30).toJson()}, 'audit:$kind'),
      );

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _hits = null;
      _problem = null;
    });
    try {
      final n = await ref.read(leakProvider).count(_word.text);
      if (!mounted) return;
      setState(() => _hits = n);
      n == 0 ? ref.thud() : ref.slam();
      await _audit('password');
    } on NetException catch (e) {
      if (mounted) setState(() => _problem = '${e.message}. Nothing was checked.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Mirror',
    color: Hue.paper,
    tabs: const ['You', 'Password', 'Habits'],
    tab: _tab,
    onTab: (i) => setState(() => _tab = i),
    child: ListView(
      padding: Gap.page,
      children: switch (_tab) {
        0 => _you(),
        1 => _password(),
        _ => _habits(),
      },
    ),
  );

  List<Widget> _you() {
    final p = ref.watch(prefsProvider), w = ref.watch(worldProvider), photos = ref.watch(photosProvider);
    final dev = ref.watch(_deviceProvider).value, link = ref.watch(linkProvider).value;
    final power = ref.watch(powerProvider).value, fix = ref.watch(positionProvider).fix;
    final placed = photos.where((p) => p.lat != null).length, now = ref.read(clockProvider)();
    final habits = ref.watch(docsProvider('mirror'))['habits']?.length ?? 0;
    return [
      Container(
        color: Hue.paper,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Avatar(p.name, Hue.flare, size: 92),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: Type.display(25, Hue.ink)),
                  Text('@${p.handle}', style: Type.body(14, Hue.line)),
                  const SizedBox(height: 10),
                  Text('Level ${w.level}, reach ${grouped(w.reach)}', style: Type.state(13, Hue.ink)),
                  Text('$habits of 8 habits', style: Type.state(13, Hue.ink)),
                ],
              ),
            ),
          ],
        ),
      ),
      const Heading('What any app here can see'),
      Text(
        'Trace invents people. This is what your own phone says about you, without asking you first.',
        style: Type.body(14.5, Hue.mute),
      ),
      const SizedBox(height: 8),
      Fact('Phone', dev?.$1 ?? 'Unknown'),
      Fact('System', dev?.$2 ?? 'Unknown'),
      Fact('Language', Platform.localeName),
      Fact('Time zone', now.timeZoneName),
      Fact(
        'Battery',
        power?.level == null ? 'Not reported' : '${power!.level}%${power.charging ? ', charging' : ''}',
      ),
      Fact('Connection', switch (link) {
        Link.wifi => 'Wi-Fi',
        Link.cell => 'Mobile',
        Link.wired => 'Cable',
        Link.none => 'None',
        _ => 'Unknown',
      }),
      Fact(
        'Screen',
        '${MediaQuery.sizeOf(context).width.round()} x ${MediaQuery.sizeOf(context).height.round()}',
      ),
      const Heading('What you let this app see'),
      Fact(
        'Position',
        p.realPosition ? (fix == null ? 'Allowed, no fix' : 'Within ${fix.accuracy.round()} m') : 'Off',
      ),
      Fact('Photos in Roll', '${photos.length}'),
      Fact('With a position inside', '$placed', color: placed > 0 ? Hue.brass : Hue.paper),
      if (placed > 0)
        Text(
          'The position is kept in this app\'s own notes. Check a photo before you share it anyway: other cameras write it into the file.',
          style: Type.body(14, Hue.mute),
        ),
      const SizedBox(height: 18),
      Align(
        alignment: Alignment.centerLeft,
        child: InkButton(
          'Privacy settings',
          quiet: true,
          color: Hue.paper2,
          onTap: () => context.push('/app/settings/privacy'),
        ),
      ),
    ];
  }

  List<Widget> _password() => [
    Text('Has this password leaked?', style: Type.display(26)),
    const SizedBox(height: 10),
    Text(
      'Checks it against passwords from known breaches at Have I Been Pwned. Only five characters of a scrambled version leave this phone. The password is never sent or saved.',
      style: Type.body(15, Hue.mute),
    ),
    const SizedBox(height: 18),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _word,
            obscureText: !_show,
            autocorrect: false,
            enableSuggestions: false,
            style: Type.state(18),
            decoration: inkField('Password'),
            onChanged: (_) => setState(() {
              _hits = null;
              _problem = null;
            }),
          ),
        ),
        IconTap(
          _show ? Icons.visibility_off_sharp : Icons.visibility_sharp,
          _show ? 'Hide' : 'Show',
          onTap: () => setState(() => _show = !_show),
        ),
      ],
    ),
    const SizedBox(height: 14),
    InkButton(
      _busy ? 'Checking' : 'Check',
      wide: true,
      color: Hue.tide,
      onTap: _word.text.isEmpty || _busy ? null : _check,
    ),
    const SizedBox(height: 20),
    if (_problem != null) Text(_problem!, style: Type.strong(16, Hue.brass)),
    if (_hits == 0)
      Panel(
        accent: Hue.leaf,
        color: Hue.ink3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Not found', style: Type.display(28, Hue.leaf)),
            const SizedBox(height: 4),
            Text(
              'It is in no leak they know of. That does not make it strong: long and used once is what counts.',
              style: Type.body(15),
            ),
          ],
        ),
      ),
    if ((_hits ?? 0) > 0)
      Panel(
        accent: Hue.alert,
        color: Hue.ink3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Seen ${grouped(_hits!)} times', style: Type.display(28, Hue.alert)),
            const SizedBox(height: 4),
            Text(
              'Attackers try leaked passwords first. Change it everywhere you use it, to a different one each time.',
              style: Type.body(15),
            ),
          ],
        ),
      ),
  ];

  List<Widget> _habits() {
    final docs = ref.watch(docsProvider('mirror')), on = docs['habits'] ?? const {};
    return [
      Text('${on.length} of ${habits.length}', style: Type.display(44)),
      const SizedBox(height: 8),
      Meter(on.length / habits.length, color: Hue.tide, label: 'Habits'),
      const SizedBox(height: 10),
      Text('Only you can answer these. Nobody else sees them.', style: Type.body(14.5, Hue.mute)),
      const SizedBox(height: 8),
      for (final h in habits)
        InkSwitch(
          h.ask,
          about: h.how,
          value: on.containsKey(h.id),
          onChanged: (v) async {
            final next = {...on};
            v ? next[h.id] = true : next.remove(h.id);
            await ref.read(docsProvider('mirror').notifier).put('habits', next);
            if (next.length == habits.length) await _audit('habits');
          },
        ),
    ];
  }
}
