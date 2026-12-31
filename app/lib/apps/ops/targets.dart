import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/entities.dart';
import '../../core/content/places.dart';
import '../../core/content/research.dart';
import '../../core/model/world.dart';
import '../../core/services/actions.dart';
import '../../core/services/game.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/icons.dart';
import '../../design/look.dart';
import '../../design/pictures.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';

const _kindColor = {
  EntityKind.device: Color(0xFF2BD6CC),
  EntityKind.person: Color(0xFFFFAF2B),
  EntityKind.system: Color(0xFFFF4B78),
};
const _actionIcon = {
  'scan': Icons.radar_sharp,
  'link': Icons.link_sharp,
  'siphon': Icons.toll_sharp,
  'distract': Icons.phone_in_talk_sharp,
  'flicker': Icons.lightbulb_sharp,
  'reroute': Icons.traffic_sharp,
  'spoof': Icons.badge_sharp,
  'blackout': Icons.power_off_sharp,
};

final _west = entities.map((e) => e.x).reduce(math.min), _east = entities.map((e) => e.x).reduce(math.max);
final _north = entities.map((e) => e.y).reduce(math.min), _south = entities.map((e) => e.y).reduce(math.max);

class TargetsPage extends ConsumerStatefulWidget {
  const TargetsPage({super.key, this.entity});
  final String? entity;
  @override
  ConsumerState<TargetsPage> createState() => _TargetsPageState();
}

class _TargetsPageState extends ConsumerState<TargetsPage> with TickerProviderStateMixin {
  late String _picked = entityById.containsKey(widget.entity) ? widget.entity! : entities.first.id;
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final _t = ArtClock(this);
  String? _action;
  bool _busy = false;

  @override
  void dispose() {
    _hit.dispose();
    _t.dispose();
    super.dispose();
  }

  Future<void> _do(Entity e, String action) async {
    if (_busy) return;
    final game = ref.read(worldProvider.notifier), no = game.traceBlock(e, action);
    if (no != null) return say(context, no);
    setState(() {
      _busy = true;
      _action = action;
    });
    ref.thud();
    if (!MediaQuery.disableAnimationsOf(context)) await _hit.forward(from: 0);
    final late = await game.trace(e, action);
    if (!mounted) return;
    setState(() => _busy = false);
    _hit.value = 0;
    if (late != null) return say(context, late);
    if (action == 'blackout') ref.slam();
    say(context, '${e.name}: ${actionLog[action]}');
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(worldProvider), now = ref.watch(tickProvider);
    _t.running = canMove(context, ref);
    final e = entityById[_picked]!, heat = w.heat(now), l = Look.of(context);
    return AppPage(
      title: 'Targets',
      sim: true,
      compact: true,
      actions: [
        Semantics(
          container: true,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push('/app/research/botnet'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Row(
                children: [
                  if (heat > 1) ...[
                    Icon(Icons.local_fire_department_sharp, size: 18, color: heat > 80 ? Hue.alert : l.mute),
                    Semantics(
                      label: 'Heat ${heat.round()}',
                      excludeSemantics: true,
                      child: Text('${heat.round()}', style: l.title(20, heat > 80 ? Hue.alert : l.mute)),
                    ),
                    const SizedBox(width: 12),
                  ],
                  const Icon(Icons.hub_sharp, size: 18, color: Color(0xFF2BD6CC)),
                  const SizedBox(width: 4),
                  Semantics(
                    label: '${w.cycles(now).floor()} of ${w.cycleCap.round()} cycles. Open Botnet',
                    excludeSemantics: true,
                    child: Text.rich(
                      TextSpan(
                        text: '${w.cycles(now).floor()}',
                        style: l.title(24),
                        children: [TextSpan(text: '/${w.cycleCap.round()}', style: l.title(17, l.mute))],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                // The network fills the space there is.
                Offset at(Entity e) => Offset(
                  50 + (e.x - _west) / (_east - _west) * (box.maxWidth - 100),
                  34 + (e.y - _north) / (_south - _north) * (box.maxHeight - 82),
                );
                return Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _GridPainter(w, at, _picked, _t, _hit, _action)),
                      ),
                    ),
                    for (final n in entities)
                      Positioned.fromRect(
                        rect: Rect.fromCenter(center: at(n) + const Offset(0, 10), width: 104, height: 70),
                        child: _Node(
                          n,
                          seen: w.scanned.contains(n.id),
                          mine: w.nodes.containsKey(n.id),
                          picked: n.id == _picked,
                          onTap: _busy
                              ? null
                              : () {
                                  ref.tick();
                                  setState(() => _picked = n.id);
                                },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          _Profile(e, w: w, now: now, busy: _busy, onAction: (a) => _do(e, a)),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.w, this.at, this.picked, this.t, this.hit, this.action)
    : super(repaint: Listenable.merge([t, hit]));
  final World w;
  final Offset Function(Entity) at;
  final String picked;
  final ValueNotifier<double> t;
  final Animation<double> hit;
  final String? action;

  @override
  void paint(Canvas c, Size s) {
    for (final e in entities) {
      for (final l in e.links) {
        final o = entityById[l]!, a = at(e), b = at(o);
        final known = w.scanned.contains(e.id) || w.scanned.contains(l);
        final both = w.nodes.containsKey(e.id) && w.nodes.containsKey(l);
        // Streets have corners.
        final bend = Offset(b.dx, a.dy);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(bend.dx, bend.dy)
          ..lineTo(b.dx, b.dy);
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = both ? 4 : 2
            ..color = both
                ? const Color(0xFF2BD6CC)
                : known
                ? const Color(0xFF8B8B92)
                : const Color(0xFF3A3A40),
        );
        if (known) {
          final m = path.computeMetrics().first;
          final p = m.getTangentForOffset(m.length * ((t.value * .16 + e.x) % 1));
          if (p != null) c.drawCircle(p.position, 3, Paint()..color = Hue.paper);
        }
      }
    }
    final e = entityById[picked]!, o = at(e), v = hit.value;
    if (v > 0) {
      c.drawCircle(
        o,
        20 + v * (action == 'blackout' ? 280 : 90),
        Paint()
          ..color = _kindColor[e.kind]!.withValues(alpha: 1 - v)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }
    _corners(c, o, 29 + math.sin(t.value * 3) * 1.5);
  }

  void _corners(Canvas c, Offset o, double r) {
    final p = Paint()
      ..color = Hue.paper
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;
    for (final (x, y) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      c.drawPath(
        Path()
          ..moveTo(o.dx + x * r, o.dy + y * (r - 8))
          ..lineTo(o.dx + x * r, o.dy + y * r)
          ..lineTo(o.dx + x * (r - 8), o.dy + y * r),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter o) => true;
}

/// A machine, a person or a system on the network.
class _Node extends StatelessWidget {
  const _Node(this.e, {required this.seen, required this.mine, required this.picked, required this.onTap});
  final Entity e;
  final bool seen, mine, picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), c = _kindColor[e.kind]!;
    return Semantics(
      container: true,
      button: true,
      selected: picked,
      label: seen ? '${e.name}${mine ? ', linked' : ''}' : 'Unknown ${e.kind.name}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            children: [
              const SizedBox(height: 4),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _Badge(e, seen, size: 42),
                  if (mine)
                    Positioned(
                      right: -5,
                      bottom: -3,
                      child: Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: l.text,
                          border: Border.all(color: l.ground, width: 2),
                        ),
                        child: const Icon(Icons.link_sharp, size: 13, color: Hue.ink),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                seen || picked ? e.name : '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                style: Type.body(
                  12,
                  picked ? l.text : (seen ? c : l.mute),
                  620,
                ).copyWith(height: 1.2, backgroundColor: l.ground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round for people, square for machines, a hexagon for systems.
class _Badge extends StatelessWidget {
  const _Badge(this.e, this.seen, {required this.size});
  final Entity e;
  final bool seen;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), c = _kindColor[e.kind]!;
    if (seen && e.kind == EntityKind.person) return Portrait(e.name, c, id: e.id, size: size);
    final edge = seen ? BorderSide.none : BorderSide(color: c.withValues(alpha: .8), width: size * .05);
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: seen ? c : l.surface,
        shape: switch (e.kind) {
          EntityKind.person => CircleBorder(side: edge),
          EntityKind.device => RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(size * .2),
            side: edge,
          ),
          EntityKind.system => BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(size * .3),
            side: edge,
          ),
        },
      ),
      child: Icon(
        seen ? entityIcon(e) : Icons.question_mark_sharp,
        size: size * .56,
        color: seen ? Look.on(c) : c,
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile(this.e, {required this.w, required this.now, required this.busy, required this.onAction});
  final Entity e;
  final World w;
  final DateTime now;
  final bool busy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = w.scanned.contains(e.id), col = _kindColor[e.kind]!;
    final game = ref.read(worldProvider.notifier);
    final place = placeById[e.place];
    final last = w.log.isEmpty ? null : w.log.last, l = Look.of(context);
    return Container(
      // Small screens keep room for the network. The facts scroll.
      height: math.min(322, MediaQuery.sizeOf(context).height * .45),
      decoration: BoxDecoration(
        color: l.surface,
        border: Border(top: BorderSide(color: col, width: 6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Badge(e, seen, size: 82),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.name, style: l.title(30)),
                          const SizedBox(height: 2),
                          Text(e.role, style: l.small(14.5)),
                          const SizedBox(height: 4),
                          if (place != null)
                            Semantics(
                              container: true,
                              button: true,
                              child: GestureDetector(
                                onTap: () => context.push('/app/atlas?place=${place.id}'),
                                child: Row(
                                  children: [
                                    const Icon(Icons.place_sharp, size: 17),
                                    const SizedBox(width: 4),
                                    Flexible(child: Text(place.name, style: l.strong(14))),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (w.nodes.containsKey(e.id)) Tag('Linked', color: l.text, solid: true),
                  ],
                ),
                const SizedBox(height: 10),
                if (seen)
                  for (final f in e.facts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 9),
                            child: Container(width: 6, height: 6, color: col),
                          ),
                          Expanded(child: Text(f, style: l.body(15))),
                        ],
                      ),
                    )
                else
                  Text(
                    w.level < e.level
                        ? 'You need level ${e.level} to scan this.'
                        : 'Not scanned yet. A scan shows what it knows and what it can do.',
                    style: l.body(15, l.mute),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 78 + 14 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 10),
              children: [
                // Finished actions keep their place, so nothing slides under a finger.
                for (final a in e.actions)
                  _ActionTile(
                    a,
                    done: a == 'scan' ? seen : a == 'link' && w.nodes.containsKey(e.id),
                    cost: w.costOf(e, a, now),
                    block: game.traceBlock(e, a),
                    color: col,
                    onTap: busy ? null : () => onAction(a),
                    onResearch: seen && !w.mods.actions.contains(a)
                        ? () => context.push('/app/research/${abilities.firstWhere((x) => x.action == a).id}')
                        : null,
                  ),
              ],
            ),
          ),
          Container(
            color: l.ground,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.fromLTRB(20, 7, 20, 7),
            child: Text(
              last == null
                  ? 'Nothing done yet. All of this is simulated.'
                  : '${entityById[last.str('entity')]?.name}: ${actionLog[last.str('action')] ?? 'released'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: l.small(13),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(
    this.action, {
    required this.cost,
    required this.block,
    required this.color,
    required this.onTap,
    required this.done,
    this.onResearch,
  });
  final bool done;
  final String action;
  final int cost;
  final String? block;
  final Color color;
  final VoidCallback? onTap, onResearch;

  @override
  Widget build(BuildContext context) {
    final ok = block == null, l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: !done,
      label: done
          ? '${actionNames[action]}, done'
          : '${actionNames[action]}, $cost cycles${ok ? '' : '. $block'}',
      child: GestureDetector(
        onTap: done ? null : onResearch ?? onTap,
        child: ExcludeSemantics(
          child: Container(
            width: 112,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.fromLTRB(11, 9, 9, 8),
            decoration: BoxDecoration(
              color: ok ? color : l.raised,
              border: done ? Border.all(color: color, width: 2) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      !done && onResearch != null ? Icons.lock_sharp : _actionIcon[action],
                      size: 24,
                      color: ok ? Hue.ink : (done ? color : l.mute),
                    ),
                    const Spacer(),
                    if (done)
                      Icon(Icons.check_sharp, size: 20, color: color)
                    else
                      Text('$cost', style: l.title(24, ok ? Hue.ink : l.mute)),
                  ],
                ),
                const Spacer(),
                Text(
                  actionNames[action]!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: l.strong(15, ok ? Hue.ink : l.mute),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
