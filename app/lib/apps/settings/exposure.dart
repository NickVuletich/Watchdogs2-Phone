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
import '../../design/pictures.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'checks.dart';
import 'group.dart';

const _go = Color(0xFF17885A), _stop = Color(0xFFC4202F);
const _amber = Color(0xFF9A6700), _white = Color(0xFFFFFFFF);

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

class ExposurePage extends ConsumerStatefulWidget {
  const ExposurePage({super.key});
  @override
  ConsumerState<ExposurePage> createState() => _ExposurePageState();
}

class _ExposurePageState extends ConsumerState<ExposurePage> {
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
    title: 'Privacy check',
    compact: true,
    tabs: const ['You', 'Password', 'Habits'],
    tab: _tab,
    onTab: (i) => setState(() => _tab = i),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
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
    final l = Look.of(context);
    return [
      // What a stranger would read about you.
      Container(
        margin: const EdgeInsets.only(bottom: 22),
        height: 170,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: const Color(0xFF1E6FD9), borderRadius: BorderRadius.circular(20)),
        child: Stack(
          children: [
            Positioned(
              right: 0,
              bottom: 0,
              width: 158,
              height: 158,
              child: Pic(Art.person('you'), align: Alignment.bottomCenter),
            ),
            Positioned(
              left: 18,
              top: 0,
              bottom: 0,
              right: 158,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: l.title(28, _white)),
                  Text('@${p.handle}', maxLines: 1, style: l.body(14.5, _white)),
                  const SizedBox(height: 12),
                  Text('Level ${w.level}, reach ${grouped(w.reach)}', style: l.strong(14.5, _white)),
                  Text('$habits of 8 habits', style: l.strong(14.5, _white)),
                ],
              ),
            ),
          ],
        ),
      ),
      Group(
        title: 'What any app here can see',
        note: 'The targets in Operations are invented. This is what your own phone says about you, without asking you first.',
        [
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
        ],
      ),
      Group(
        title: 'What you let this app see',
        note: placed == 0 ? null : 'The position is kept in this app\'s own notes. Check a photo before you share it anyway: other cameras write it into the file.',
        [
          Fact(
            'Position',
            p.realPosition ? (fix == null ? 'Allowed, no fix' : 'Within ${fix.accuracy.round()} m') : 'Off',
          ),
          Fact('Photos in Gallery', '${photos.length}'),
          Fact('With a position inside', '$placed', color: placed > 0 ? _amber : null),
          GroupRow('Privacy settings', onTap: () => context.push('/app/settings/privacy')),
        ],
      ),
    ];
  }

  List<Widget> _password() => [
    Text('Has this password leaked?', style: Look.of(context).title(26)),
    const SizedBox(height: 10),
    Text(
      'Checks it against passwords from known breaches at Have I Been Pwned. Only five characters of a scrambled version leave this phone. The password is never sent or saved.',
      style: Look.of(context).small(15),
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
            style: Look.of(context).body(17),
            decoration: inkField(context, 'Password'),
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
    InkButton(_busy ? 'Checking' : 'Check', wide: true, onTap: _word.text.isEmpty || _busy ? null : _check),
    const SizedBox(height: 20),
    if (_problem != null) Text(_problem!, style: Look.of(context).strong(16, _amber)),
    if (_hits == 0)
      Panel(
        accent: _go,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Not found', style: Look.of(context).title(30, _go)),
            const SizedBox(height: 4),
            Text(
              'It is in no leak they know of. That does not make it strong: long and used once is what counts.',
              style: Look.of(context).body(15),
            ),
          ],
        ),
      ),
    if ((_hits ?? 0) > 0)
      Panel(
        accent: _stop,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Seen ${grouped(_hits!)} times', style: Look.of(context).title(30, _stop)),
            const SizedBox(height: 4),
            Text(
              'Attackers try leaked passwords first. Change it everywhere you use it, to a different one each time.',
              style: Look.of(context).body(15),
            ),
          ],
        ),
      ),
  ];

  List<Widget> _habits() {
    final docs = ref.watch(docsProvider('mirror')), on = docs['habits'] ?? const {};
    return [
      Text('${on.length} of ${habits.length}', style: Look.of(context).title(52)),
      Text('Only you can answer these. Nobody else sees them.', style: Look.of(context).small(15)),
      const SizedBox(height: 14),
      // One shield for every habit.
      Semantics(
        label: 'Habits',
        value: '${on.length} of ${habits.length}',
        child: Row(
          children: [
            for (var i = 0; i < habits.length; i++)
              Expanded(
                child: Icon(
                  i < on.length ? Icons.verified_user_sharp : Icons.shield_outlined,
                  size: 33,
                  color: i < on.length ? _go : const Color(0xFF9AA8B2),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Group([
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
      ]),
    ];
  }
}
