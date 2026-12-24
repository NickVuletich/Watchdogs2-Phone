import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/model/events.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'group.dart';
import 'home.dart';

const _amber = Color(0xFF9A6700), _stop = Color(0xFFC4202F);

class HomeControlPage extends ConsumerStatefulWidget {
  const HomeControlPage({super.key});
  @override
  ConsumerState<HomeControlPage> createState() => _HomeControlPageState();
}

class _HomeControlPageState extends ConsumerState<HomeControlPage> {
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
      title: 'Home control',
      compact: true,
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
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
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
                style: Look.of(context).small(14.5),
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
              Text(h.server!.host, style: Look.of(context).title(24)),
              Text(
                h.problem ??
                    (h.busy && h.gadgets.isEmpty
                        ? 'Connecting'
                        : 'Your own server. These switches are real.'),
                style: Look.of(context).small(15, h.problem == null ? null : _stop),
              ),
              if (scenes.isNotEmpty) ...[
                const Heading('Scenes'),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [for (final s in scenes) InkButton(s.name, quiet: true, onTap: () => _flip(s))],
                ),
              ],
            ],
            const SizedBox(height: 22),
            Group(title: 'Lights and switches', inset: 40, [
              for (final g in things)
                Row(
                  children: [
                    Icon(
                      switch (g.kind) {
                        'light' => g.on! ? Icons.lightbulb_sharp : Icons.lightbulb_outline_sharp,
                        'fan' => Icons.air_sharp,
                        _ => Icons.power_sharp,
                      },
                      size: 26,
                      color: g.on! ? const Color(0xFFE3A008) : Look.of(context).mute,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: InkSwitch(
                        g.name,
                        about: g.reachable ? (g.room == null ? null : rooms[g.room!]) : 'Not reachable',
                        value: g.on!,
                        onChanged: g.reachable ? (_) => _flip(g) : null,
                      ),
                    ),
                  ],
                ),
            ]),
            if (readings.isNotEmpty)
              Group(title: 'Readings', [for (final g in readings.take(20)) Fact(g.name, g.reading!)]),
            if (h.demo) ...[
              InkButton('Connect your home', icon: Icons.add_link_sharp, wide: true, onTap: _connect),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _connect() async {
    final ok = await showInkSheet<bool>(context, (_) => const _Connect());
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
      Text('Your Home Assistant', style: Look.of(context).title(24)),
      const SizedBox(height: 8),
      Text(
        'In Home Assistant, open your profile, then Security, and create a long-lived access token. It is kept in the system keychain and only sent to this address.',
        style: Look.of(context).small(14.5),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _url,
        autocorrect: false,
        keyboardType: TextInputType.url,
        style: Look.of(context).body(17),
        decoration: inkField(context, 'Address'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _token,
        autocorrect: false,
        enableSuggestions: false,
        obscureText: true,
        style: Look.of(context).body(17),
        decoration: inkField(context, 'Access token'),
      ),
      const SizedBox(height: 14),
      if (_problem != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(_problem!, style: Look.of(context).strong(15, _amber)),
        ),
      InkButton(_busy ? 'Connecting' : 'Connect', wide: true, onTap: _busy ? null : _go),
    ],
  );
}

/// The demo flat from above. Lit rooms are yellow.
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

  static const _wall = Color(0xFF22303A), _dark = Color(0xFF52636F), _lit = Color(0xFFFFE9A8);

  @override
  void paint(Canvas c, Size s) {
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(18)));
    final line = Paint()
      ..color = _wall.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final (i, part) in _parts.indexed) {
      final r = Rect.fromLTWH(
        part.left * s.width,
        part.top * s.height,
        part.width * s.width,
        part.height * s.height,
      );
      final on = lit[i] > 0;
      c
        ..save()
        ..clipRect(r)
        ..drawRect(r, Paint()..color = on ? _lit : _dark);
      // Floor boards, or tiles in the kitchen and the hall.
      final floor = Paint()
        ..color = (on ? const Color(0xFFDDB75A) : _wall).withValues(alpha: .35)
        ..strokeWidth = 1;
      final gap = i.isOdd ? 17.0 : 13.0;
      for (var y = r.top + gap; y < r.bottom; y += gap) {
        c.drawLine(Offset(r.left, y), Offset(r.right, y), floor);
      }
      if (i.isOdd) {
        for (var x = r.left + gap; x < r.right; x += gap) {
          c.drawLine(Offset(x, r.top), Offset(x, r.bottom), floor);
        }
      }
      if (on) {
        // Every lamp makes the pool of light larger.
        final at = r.center, far = r.longestSide * (.45 + .12 * lit[i]);
        c.drawRect(
          r,
          Paint()
            ..shader = RadialGradient(
              colors: const [Color(0xFFFFFFFF), Color(0xFFFFD65A), Color(0x00FFD65A)],
              stops: const [0, .35, 1],
            ).createShader(Rect.fromCircle(center: at, radius: far)),
        );
      }
      // Furniture, seen from above.
      final fill = Paint()..color = on ? const Color(0xFFFFFDF4) : const Color(0xFF6E808C);
      void piece(double x, double y, double w, double h, [double round = 4]) {
        final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left + x * r.width, r.top + y * r.height, w * r.width, h * r.height),
          Radius.circular(round),
        );
        c
          ..drawRRect(box, fill)
          ..drawRRect(box, line);
      }

      switch (i) {
        case 0:
          piece(.07, .32, .16, .5);
          piece(.42, .5, .34, .3);
          piece(.54, .86, .1, .1, 20);
        case 1:
          piece(.62, .05, .32, .22);
          piece(.72, .3, .22, .6);
          piece(.14, .5, .34, .38, 40);
        case 2:
          piece(.34, .38, .58, .5, 6);
          piece(.7, .43, .18, .17);
          piece(.7, .66, .18, .17);
        default:
          piece(.62, .3, .3, .22);
          piece(.06, .55, .1, .34);
      }
      c.restore();
      final t = TextPainter(
        text: TextSpan(
          text: rooms[i],
          style: Type.strong(14, on ? const Color(0xFF13202A) : const Color(0xFFFFFFFF)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(c, r.topLeft + const Offset(13, 12));
      t.dispose();
    }
    final wall = Paint()
      ..color = _wall
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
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
          width: flat ? 42 : 9,
          height: flat ? 9 : 38,
        ),
        Paint()..color = const Color(0xFFE9EEF1),
      );
    }
  }

  @override
  bool shouldRepaint(_Plan o) => o.lit.join() != lit.join();
}
