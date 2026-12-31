import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/content/people.dart';
import '../../core/model/events.dart';
import '../../core/services/game.dart';
import '../../core/services/nearby.dart';
import '../../core/services/prefs.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/widgets.dart';
import 'boards.dart';
import 'duel.dart';
import 'play.dart';

/// Circuit duels, and who is ahead this week.
class RivalsApp extends ConsumerWidget {
  const RivalsApp({super.key, this.page});
  final String? page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bot = bots.where((b) => b.id == page).firstOrNull;
    return switch (page) {
      'same' => const DuelPage(mode: Mode.same),
      'near' => const _Near(),
      _ when bot != null => DuelPage(mode: Mode.crew, bot: bot),
      _ => const _Front(),
    };
  }
}

class _Front extends StatefulWidget {
  const _Front();
  @override
  State<_Front> createState() => _FrontState();
}

class _FrontState extends State<_Front> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Rivals',
    tabs: const ['Duel', 'Boards', 'Played'],
    tab: _tab,
    onTab: (t) => setState(() => _tab = t),
    child: switch (_tab) {
      0 => const _Ways(),
      1 => const _Boards(),
      _ => const _Played(),
    },
  );
}

class _Ways extends ConsumerWidget {
  const _Ways();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), w = ref.watch(worldProvider);
    final near = ref.watch(nearbyHereProvider).value ?? false;
    void go(String to) => unawaited(context.push('/app/rivals/$to'));
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        SizedBox(
          height: 216,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: TablePainter(at: .48)),
              Positioned(
                left: 20,
                top: 16,
                child: Transform.rotate(angle: -.04, child: Text('Same circuit.', style: l.title(35))),
              ),
              Positioned(
                right: 20,
                bottom: 16,
                child: Transform.rotate(
                  angle: -.04,
                  child: Text('First to close it.', style: l.title(35, bolt)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Turn the tiles until every one has current. Each quarter of the board earns a surge, '
                'which turns two tiles on the other side. Best of three.',
                style: l.body(15.5),
              ),
              const SizedBox(height: 18),
              InkButton('Two on this phone', icon: Icons.people_sharp, wide: true, onTap: () => go('same')),
              const SizedBox(height: 10),
              InkButton(
                near ? 'A phone nearby' : 'A phone nearby: iPhone only',
                icon: Icons.phonelink_ring_sharp,
                wide: true,
                quiet: true,
                onTap: near ? () => go('near') : null,
              ),
              const Heading('The crew', trailing: SimTag()),
              for (final b in bots)
                () {
                  final p = personById[b.id]!;
                  final of = w.duels.where((e) => e.str('rival') == b.id && e.str('kind') == 'crew');
                  final won = of.where((e) => e.flag('won')).length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      label: 'Play ${p.name}. ${b.word}',
                      padding: const EdgeInsets.all(12),
                      onTap: () => go(b.id),
                      child: Row(
                        children: [
                          Portrait(p.name, p.color, id: p.id, size: 58, frame: Frame.square),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.name, style: l.title(21)),
                                Text(b.word, style: l.small(14)),
                                if (of.isNotEmpty)
                                  Text('$won won, ${of.length - won} lost', style: l.strong(14, bolt)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('§${b.pay}', style: l.title(20)),
                        ],
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Boards extends ConsumerStatefulWidget {
  const _Boards();
  @override
  ConsumerState<_Boards> createState() => _BoardsState();
}

class _BoardsState extends ConsumerState<_Boards> {
  Board _b = Board.duels;

  Future<void> _share(BuildContext context, int place, int score) async {
    final box = context.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: '${_b.label}: ${grouped(score)} this week, place $place on my board.',
          sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
        ),
      );
    } on Object {
      if (context.mounted) say(context, 'Sharing is not available here');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), w = ref.watch(worldProvider), now = ref.watch(clockProvider)();
    final rows = standing(w, _b, now, ref.watch(prefsProvider).name);
    final at = rows.indexWhere((r) => r.me), me = rows[at], left = 7 - now.weekday;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in Board.values)
              InkButton(b.label, quiet: b != _b, onTap: () => setState(() => _b = b)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                left == 0 ? 'Ends tonight' : 'Ends in $left day${left == 1 ? '' : 's'}',
                style: l.strong(15),
              ),
            ),
            const SimTag(),
          ],
        ),
        Text('Your own score is real. Everyone else on the list is made up.', style: l.small(14)),
        const SizedBox(height: 14),
        for (final (i, r) in rows.indexed)
          Semantics(
            container: true,
            label: 'Place ${i + 1}, ${r.name}, ${grouped(r.score)}',
            excludeSemantics: true,
            child: Container(
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
              decoration: ShapeDecoration(
                color: r.me ? bolt : (i == 0 ? redSide : l.surface),
                shape: const SlantBorder(6),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text('${i + 1}', style: l.title(24, r.me ? Look.on(bolt) : null)),
                  ),
                  Portrait(
                    r.name,
                    personById[r.id]?.color ??
                        const [redSide, Color(0xFF0E9F8E), Color(0xFF7A4DE8)][r.name.length % 3],
                    id: r.me ? 'you' : r.id,
                    size: 34,
                    frame: Frame.square,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      r.me ? '${r.name} (you)' : r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: l.strong(17, r.me ? Look.on(bolt) : null),
                    ),
                  ),
                  Text(grouped(r.score), style: l.title(21, r.me ? Look.on(bolt) : null)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        if (me.score == 0)
          InkButton(
            w.canOpen(_b.app) ? 'Play for a place' : 'Get ${_b.label} in the App Shop',
            wide: true,
            onTap: () => w.canOpen(_b.app)
                ? (_b == Board.duels ? context.push('/app/rivals/kern') : context.go('/app/${_b.app}'))
                : context.go('/app/depot/${_b.app}'),
          )
        else
          InkButton(
            'Share my place',
            icon: Icons.ios_share_sharp,
            wide: true,
            onTap: () => unawaited(_share(context, at + 1, me.score)),
          ),
      ],
    );
  }
}

class _Played extends ConsumerWidget {
  const _Played();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), all = ref.watch(worldProvider).duels.reversed.toList();
    if (all.isEmpty) {
      return Empty(
        'No duels yet',
        'Put the phone between you and somebody else, or start with Kern.',
        action: 'Two on this phone',
        onAction: () => unawaited(context.push('/app/rivals/same')),
      );
    }
    String name(GameEvent e) => switch (e.str('kind')) {
      'same' => 'On this phone',
      _ => personById[e.str('rival')]?.name ?? e.str('rival'),
    };
    final won = all.where((e) => e.flag('won') && e.str('kind') != 'same').length;
    final real = all.where((e) => e.str('kind') != 'same').length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Row(
          children: [
            for (final (n, t) in [
              ('${all.length}', 'played'),
              ('$won', 'won'),
              (real == 0 ? '-' : '${(won / real * 100).round()}%', 'of duels won'),
            ])
              Expanded(
                child: Column(
                  children: [
                    Text(n, style: l.title(34, bolt)),
                    Text(t, style: l.small(14)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        for (final e in all.take(60))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: l.line, width: .8)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bolt_sharp,
                  size: 28,
                  color: e.str('kind') != 'same' && !e.flag('won') ? l.line : bolt,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: l.strong(17)),
                      Text(
                        '${switch (e.str('kind')) {
                          'near' => 'Phone nearby',
                          'crew' => 'Simulated',
                          _ => 'Blue against red',
                        }}, ${agoText(e.at, ref.watch(clockProvider)())}',
                        style: l.small(14),
                      ),
                    ],
                  ),
                ),
                Text('${e.integer('blue')} : ${e.integer('red')}', style: l.title(24)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Looks for a phone that is doing the same.
class _Near extends ConsumerStatefulWidget {
  const _Near();
  @override
  ConsumerState<_Near> createState() => _NearState();
}

class _NearState extends ConsumerState<_Near> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Nearby _near;
  String? _peer;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _near = ref.read(nearbyProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    canMove(context, ref) ? _c.repeat() : _c.stop();
  }

  void _look() => unawaited(_near.look(ref.read(prefsProvider).name));

  @override
  void dispose() {
    _c.dispose();
    unawaited(Future(_near.stop));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), s = ref.watch(nearbyProvider);
    if (s.link == Link.joined) {
      if (_peer == null) ref.well();
      _peer = s.peer;
    }
    // Once two phones met the duel stays, also to say that the other has left.
    if (_peer case final peer?) return DuelPage(mode: Mode.near, name: peer);
    final blocked = s.link == Link.blocked;
    return AppPage(
      title: 'A phone nearby',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          children: [
            Expanded(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) =>
                    CustomPaint(size: Size.infinite, painter: _WavePainter(blocked ? null : _c.value)),
              ),
            ),
            Text(blocked ? 'No access to the network' : 'Looking for a phone', style: l.title(28)),
            const SizedBox(height: 8),
            Text(
              blocked
                  ? 'Allow Local Network for Halftone in the Settings app of the iPhone, then try again.'
                  : 'The other phone opens Rivals and taps the same button. Keep both within a few metres, '
                        'with Bluetooth or Wi-Fi on. Only your name and the moves of the duel are sent.',
              textAlign: TextAlign.center,
              style: l.body(15.5),
            ),
            const SizedBox(height: 18),
            InkButton(
              blocked ? 'Try again' : 'Stop looking',
              wide: true,
              quiet: !blocked,
              onTap: blocked ? _look : () => context.go('/app/rivals'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t);
  final double? t;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), most = math.min(s.width, s.height) * .48;
    if (t case final t?) {
      for (var i = 0; i < 3; i++) {
        final k = (t + i / 3) % 1;
        c.drawCircle(
          m,
          40 + (most - 40) * k,
          Paint()
            ..color = bolt.withValues(alpha: 1 - k)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * (1 - k) + 1,
        );
      }
    }
    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(center: m, width: 46, height: 82),
      const Radius.circular(9),
    );
    c
      ..drawRRect(phone, Paint()..color = t == null ? const Color(0xFF6C97EE) : redSide)
      ..drawRRect(phone.deflate(6), Paint()..color = const Color(0xFF0C1330));
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.t != t;
}
