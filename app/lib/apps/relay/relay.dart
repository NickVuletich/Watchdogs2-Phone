import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'home.dart';

class RelayApp extends ConsumerStatefulWidget {
  const RelayApp({super.key});
  @override
  ConsumerState<RelayApp> createState() => _RelayAppState();
}

class _RelayAppState extends ConsumerState<RelayApp> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(homeProvider.notifier).refresh();
    });
    // Somebody may use the wall switch while this is open.
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!ref.read(homeProvider).demo) ref.read(homeProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _flip(Gadget g) async {
    ref.thud();
    final no = await ref.read(homeProvider.notifier).flip(g);
    if (mounted) say(context, no);
  }

  @override
  Widget build(BuildContext context) {
    final h = ref.watch(homeProvider), home = ref.read(homeProvider.notifier);
    final things = h.gadgets.where((g) => g.on != null && g.kind != 'scene').toList();
    final scenes = h.gadgets.where((g) => g.kind == 'scene').toList();
    final readings = h.gadgets.where((g) => g.on == null).toList();
    return AppPage(
      title: 'Relay',
      color: Hue.brass,
      sim: h.demo,
      actions: [
        IconTap(
          h.demo ? Icons.add_link_sharp : Icons.link_off_sharp,
          h.demo ? 'Connect your home' : 'Disconnect',
          onTap: () async {
            if (h.demo) return _connect();
            if (await confirm(
              context,
              'Disconnect ${h.server!.host}?',
              'The access token is removed from this phone.',
              'Disconnect',
            )) {
              await home.disconnect();
            }
          },
        ),
      ],
      child: RefreshIndicator(
        color: Hue.ink,
        backgroundColor: Hue.brass,
        onRefresh: home.refresh,
        child: ListView(
          padding: Gap.page,
          children: [
            if (h.demo) ...[
              AspectRatio(
                aspectRatio: 1.25,
                child: LayoutBuilder(
                  builder: (_, box) => Semantics(
                    label: 'Plan of the demo flat',
                    // Every lamp is also a switch in the list below.
                    child: GestureDetector(
                      excludeFromSemantics: true,
                      onTapUp: (d) {
                        final i = _Plan.roomAt(d.localPosition, box.biggest);
                        final lamp = things.where((g) => g.room == i && g.kind == 'light').firstOrNull;
                        if (lamp != null) _flip(lamp);
                      },
                      child: CustomPaint(
                        painter: _Plan([
                          for (var r = 0; r < rooms.length; r++)
                            things.where((g) => g.room == r && g.kind == 'light' && g.on!).length,
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'A made-up flat to try things in. Tap a room, or connect your own Home Assistant server.',
                style: Type.body(14.5, Hue.mute),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final s in demoScenes)
                    InkButton(
                      s.name,
                      quiet: true,
                      color: Hue.brass,
                      onTap: () async {
                        await home.demoScene(s);
                        await ref
                            .read(worldProvider.notifier)
                            .perform(
                              Draft(Ev.sceneRun, {
                                'scene': s.id,
                                'reward': const Reward(signal: 10).toJson(),
                              }, 'scene:${s.id}'),
                            );
                      },
                    ),
                ],
              ),
            ] else ...[
              Text(h.server!.host, style: Type.display(24)),
              Text(
                h.problem ??
                    (h.busy && h.gadgets.isEmpty
                        ? 'Connecting'
                        : 'Your own server. These switches are real.'),
                style: Type.body(14.5, h.problem == null ? Hue.mute : Hue.alert),
              ),
              if (scenes.isNotEmpty) ...[
                const Heading('Scenes'),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final s in scenes)
                      InkButton(s.name, quiet: true, color: Hue.brass, onTap: () => _flip(s)),
                  ],
                ),
              ],
            ],
            const Heading('Lights and switches'),
            for (final g in things)
              InkSwitch(
                g.name,
                about: g.reachable ? (g.room == null ? null : rooms[g.room!]) : 'Not reachable',
                value: g.on!,
                onChanged: g.reachable ? (_) => _flip(g) : null,
              ),
            if (readings.isNotEmpty) const Heading('Readings'),
            for (final g in readings.take(20)) Fact(g.name, g.reading!),
            if (h.demo) ...[
              const SizedBox(height: 22),
              InkButton(
                'Connect your home',
                icon: Icons.add_link_sharp,
                color: Hue.brass,
                wide: true,
                onTap: _connect,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _connect() async {
    final ok = await showInkSheet<bool>(context, color: Hue.brass, (_) => const _Connect());
    if ((ok ?? false) && mounted) say(context, 'Connected');
  }
}

class _Connect extends ConsumerStatefulWidget {
  const _Connect();
  @override
  ConsumerState<_Connect> createState() => _ConnectState();
}

class _ConnectState extends ConsumerState<_Connect> {
  final _url = TextEditingController(text: 'homeassistant.local:8123'), _token = TextEditingController();
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final no = await ref.read(homeProvider.notifier).connect(_url.text, _token.text);
    if (!mounted) return;
    if (no == null) return Navigator.pop(context, true);
    setState(() {
      _busy = false;
      _problem = no;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Your Home Assistant', style: Type.display(24)),
      const SizedBox(height: 8),
      Text(
        'In Home Assistant, open your profile, then Security, and create a long-lived access token. It is kept in the system keychain and only sent to this address.',
        style: Type.body(14.5, Hue.mute),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _url,
        autocorrect: false,
        keyboardType: TextInputType.url,
        style: Type.state(15),
        decoration: inkField('Address'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _token,
        autocorrect: false,
        enableSuggestions: false,
        obscureText: true,
        style: Type.state(15),
        decoration: inkField('Access token'),
      ),
      const SizedBox(height: 14),
      if (_problem != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(_problem!, style: Type.strong(15, Hue.brass)),
        ),
      InkButton(_busy ? 'Connecting' : 'Connect', color: Hue.brass, wide: true, onTap: _busy ? null : _go),
    ],
  );
}

/// The demo flat from above. Lit rooms glow in dots around their lamps.
class _Plan extends CustomPainter {
  _Plan(this.lit);
  final List<int> lit;

  static const _parts = [
    Rect.fromLTWH(0, 0, .58, .6),
    Rect.fromLTWH(.58, 0, .42, .42),
    Rect.fromLTWH(.58, .42, .42, .58),
    Rect.fromLTWH(0, .6, .58, .4),
  ];
  static const _door = [Offset(.4, .6), Offset(.58, .3), Offset(.58, .8), Offset(.2, 1)];

  static int roomAt(Offset p, Size s) {
    final q = Offset(p.dx / s.width, p.dy / s.height);
    return _parts.indexWhere((r) => r.contains(q));
  }

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = Hue.ink2);
    for (final (i, part) in _parts.indexed) {
      final r = Rect.fromLTWH(
        part.left * s.width,
        part.top * s.height,
        part.width * s.width,
        part.height * s.height,
      );
      c
        ..save()
        ..clipRect(r);
      if (lit[i] > 0) {
        c.drawRect(r, Paint()..color = Hue.brass.withValues(alpha: .2 + .12 * lit[i]));
        final far = r.longestSide * .75;
        for (var y = r.top, row = 0; y < r.bottom + 9; y += 8, row++) {
          for (var x = r.left + (row.isOdd ? 4.5 : 0); x < r.right + 9; x += 9) {
            final d = (Offset(x, y) - r.center).distance / far;
            c.drawCircle(
              Offset(x, y),
              (5.4 * (1 - d) * (.75 + lit[i] * .2)).clamp(0, 6.4),
              Paint()..color = Hue.brass,
            );
          }
        }
      }
      c.restore();
      final t = TextPainter(
        text: TextSpan(text: rooms[i], style: Type.strong(14, lit[i] > 0 ? Hue.ink : Hue.mute)),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = r.topLeft + const Offset(10, 9);
      if (lit[i] > 0) c.drawRect((at & t.size).inflate(4), Paint()..color = Hue.brass);
      t.paint(c, at);
      t.dispose();
    }
    final wall = Paint()
      ..color = Hue.paper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    for (final part in _parts) {
      c.drawRect(
        Rect.fromLTWH(part.left * s.width, part.top * s.height, part.width * s.width, part.height * s.height),
        wall,
      );
    }
    for (final (i, d) in _door.indexed) {
      final flat = i == 0 || i == 3;
      c.drawRect(
        Rect.fromCenter(
          center: Offset(d.dx * s.width, d.dy * s.height),
          width: flat ? 44 : 7,
          height: flat ? 7 : 40,
        ),
        Paint()..color = Hue.ink3,
      );
    }
  }

  @override
  bool shouldRepaint(_Plan o) => o.lit.join() != lit.join();
}
