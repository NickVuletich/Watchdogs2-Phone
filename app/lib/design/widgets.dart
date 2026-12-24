import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/prefs.dart';
import 'art.dart';
import 'tokens.dart';

/// Whether decorative movement is allowed right now.
bool canMove(BuildContext context, WidgetRef ref) =>
    ref.watch(prefsProvider.select((p) => p.motion)) == MotionLevel.full &&
    !MediaQuery.disableAnimationsOf(context);

/// A title printed with one plate out of register.
class Misprint extends StatelessWidget {
  const Misprint(
    this.text, {
    super.key,
    this.size = 34,
    this.a = Hue.flare,
    this.color = Hue.paper,
    this.lines = 2,
  });
  final String text;
  final double size;
  final Color a, color;
  final int lines;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(
        child: Transform.translate(
          offset: Offset(size * .055, size * .045),
          child: Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, style: Type.display(size, a)),
        ),
      ),
      Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, style: Type.display(size, color)),
    ],
  );
}

/// The main button. Its two plates line up when pressed.
class InkButton extends ConsumerStatefulWidget {
  const InkButton(
    this.label, {
    super.key,
    required this.onTap,
    this.color = Hue.flare,
    this.quiet = false,
    this.icon,
    this.wide = false,
  });
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final bool quiet, wide;
  final IconData? icon;

  @override
  ConsumerState<InkButton> createState() => _InkButtonState();
}

class _InkButtonState extends ConsumerState<InkButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final face = !on
        ? Hue.ink3
        : widget.quiet
        ? Hue.ink3
        : Hue.paper;
    final text = !on
        ? Hue.mute
        : widget.quiet
        ? Hue.paper
        : Hue.ink;
    final gap = !on || _down ? 0.0 : 3.5;
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: on
            ? () {
                ref.tick();
                widget.onTap!();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 70),
            constraints: const BoxConstraints(minHeight: 46),
            width: widget.wide ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              color: face,
              boxShadow: [if (on) BoxShadow(color: widget.color, offset: Offset(gap, gap))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 19, color: text),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: Type.strong(15, text).copyWith(height: 1.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Press and hold. Ink fills the button; letting go cancels.
class HoldButton extends ConsumerStatefulWidget {
  const HoldButton(this.label, {super.key, required this.onDone, this.color = Hue.flare, this.ms = 850});
  final String label;
  final VoidCallback? onDone;
  final Color color;
  final int ms;

  @override
  ConsumerState<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends ConsumerState<HoldButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: Duration(milliseconds: widget.ms),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          ref.thud();
          widget.onDone?.call();
          _c.value = 0;
        }
      });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onDone != null;
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: '${widget.label}. Press and hold',
      // Screen readers cannot hold, so a double tap is enough.
      onTap: widget.onDone,
      child: GestureDetector(
        onTapDown: on
            ? (_) {
                ref.tick();
                _c.forward();
              }
            : null,
        onTapUp: (_) => _c.reverse(),
        onTapCancel: _c.reverse,
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(
              painter: _HoldPainter(_c.value, on ? widget.color : Hue.line),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 54),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Text(
                  on && _c.value == 0 ? 'Hold: ${widget.label}' : widget.label,
                  textAlign: TextAlign.center,
                  style: Type.strong(16, !on ? Hue.mute : (_c.value > .5 ? Hue.ink : Hue.paper)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldPainter extends CustomPainter {
  _HoldPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = Hue.ink3);
    if (v > 0) {
      canvas.save();
      canvas.clipRect(box);
      const cell = 9.0;
      final p = Paint()..color = color;
      for (var x = 0.0; x < size.width + cell; x += cell) {
        final local = ((v * 1.35 - x / size.width) / .35).clamp(0.0, 1.0);
        if (local <= 0) continue;
        for (var y = 0.0, i = 0; y < size.height + cell; y += cell, i++) {
          canvas.drawCircle(Offset(x + (i.isOdd ? cell / 2 : 0), y), local * cell * .78, p);
        }
      }
      canvas.restore();
    }
    canvas.drawRect(
      box.deflate(1),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_HoldPainter o) => o.v != v || o.color != color;
}

/// A flat sheet of card. The accent is a printed edge.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.accent,
    this.onTap,
    this.color = Hue.ink2,
    this.padding = const EdgeInsets.all(14),
    this.label,
  });
  final Widget child;
  final Color? accent;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        border: accent == null ? null : Border(left: BorderSide(color: accent!, width: 4)),
      ),
      child: child,
    );
    if (onTap == null) return body;
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          splashColor: Hue.line,
          highlightColor: Hue.line.withValues(alpha: .4),
          child: body,
        ),
      ),
    );
  }
}

/// Small printed label.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = Hue.mute, this.solid = false});
  final String text;
  final Color color;
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
    decoration: BoxDecoration(
      color: solid ? color : null,
      border: Border.all(color: color, width: 1.2),
    ),
    child: Text(text, style: Type.state(11, solid ? Hue.ink : color)),
  );
}

/// Marks fiction.
class SimTag extends StatelessWidget {
  const SimTag({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Simulated',
    excludeSemantics: true,
    child: const Tag('SIM', color: Hue.dusk),
  );
}

/// A progress bar made of halftone dots that thin out past the value.
class Meter extends StatelessWidget {
  const Meter(
    this.value, {
    super.key,
    this.color = Hue.flare,
    this.height = 12,
    this.label,
    this.track = Hue.line,
  });
  final double value;
  final Color color, track;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value.clamp(0, 1) * 100).round()}%',
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) =>
          CustomPaint(size: Size(double.infinity, height), painter: _MeterPainter(v, color, track)),
    ),
  );
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.v, this.color, this.track);
  final double v;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = math.max(1, (size.height / 5).round());
    final cell = size.height / rows;
    final cols = (size.width / cell).floor();
    final on = Paint()..color = color, off = Paint()..color = track;
    final edge = v * size.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (v > 0) canvas.drawRect(Rect.fromLTWH(0, 0, math.max(0, edge - cell * 3), size.height), on);
    for (var x = 0; x <= cols; x++) {
      final px = (x + .5) * cell;
      if (px < edge - cell * 4.5) continue;
      final fill = v <= 0 ? 0.0 : ((edge - px) / (cell * 5) + .5).clamp(0.0, 1.0);
      for (var y = 0; y < rows; y++) {
        final c = Offset(px + (y.isOdd ? cell / 2 : 0), (y + .5) * cell);
        if (fill < .12) {
          canvas.drawCircle(c, cell * .17, off);
        } else {
          canvas.drawCircle(c, cell * .74 * fill, on);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MeterPainter o) => o.v != v || o.color != color;
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing, this.top = 22});
  final String text;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: Type.display(19))),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Shown when there is nothing yet, with the way forward.
class Empty extends StatelessWidget {
  const Empty(this.title, this.body, {super.key, this.action, this.onAction});
  final String title, body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, textAlign: TextAlign.center, style: Type.display(22)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: Type.body(15, Hue.mute)),
          if (action != null) ...[const SizedBox(height: 18), InkButton(action!, onTap: onAction)],
        ],
      ),
    ),
  );
}

/// The frame inside every app: masthead, optional tabs, content.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.color,
    this.sim = false,
    this.actions = const [],
    this.tabs = const [],
    this.tab = 0,
    this.onTab,
    required this.child,
    this.compact = false,
  });
  final String title;
  final Color color;
  final bool sim, compact;
  final List<Widget> actions;
  final List<String> tabs;
  final int tab;
  final ValueChanged<int>? onTab;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Hue.ink,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, compact ? 8 : 14, 10, compact ? 6 : 10),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Misprint(title, size: compact ? 22 : 32, a: color, lines: 1),
                    ),
                    if (sim) const Padding(padding: EdgeInsets.only(left: 12), child: SimTag()),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
        ),
        if (tabs.isNotEmpty) InkTabs(tabs, value: tab, onChanged: onTab!, color: color),
        Expanded(child: child),
      ],
    ),
  );
}

class InkTabs extends ConsumerWidget {
  const InkTabs(this.tabs, {super.key, required this.value, required this.onChanged, this.color = Hue.flare});
  final List<String> tabs;
  final int value;
  final ValueChanged<int> onChanged;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    height: 44,
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Hue.line, width: 1.5)),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          for (final (i, t) in tabs.indexed)
            Semantics(
              container: true,
              button: true,
              selected: i == value,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i == value) return;
                  ref.tick();
                  onChanged(i);
                },
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  color: i == value ? color : Colors.transparent,
                  child: Text(t, style: Type.strong(14.5, i == value ? Hue.ink : Hue.mute)),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Round-free icon button with a proper touch size and a name.
class IconTap extends ConsumerWidget {
  const IconTap(
    this.icon,
    this.name, {
    super.key,
    required this.onTap,
    this.color = Hue.paper,
    this.size = 24,
  });
  final IconData icon;
  final String name;
  final VoidCallback? onTap;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: name,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              ref.tick();
              onTap!();
            },
      child: SizedBox(
        width: math.max(46, size + 16),
        height: math.max(46, size + 16),
        child: Icon(icon, size: size, color: onTap == null ? Hue.line : color),
      ),
    ),
  );
}

/// Label on the left, value in pixel type on the right.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key, this.color = Hue.paper});
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 4, child: Text(label, style: Type.body(14.5, Hue.mute))),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Text(value, textAlign: TextAlign.right, style: Type.state(13, color)),
        ),
      ],
    ),
  );
}

class InkSwitch extends ConsumerWidget {
  const InkSwitch(this.label, {super.key, this.about, required this.value, required this.onChanged});
  final String label;
  final String? about;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flip = onChanged == null
        ? null
        : () {
            ref.tick();
            onChanged!(!value);
          };
    // One element for screen readers, instead of the label twice.
    return Semantics(
      container: true,
      enabled: flip != null,
      toggled: value,
      label: label,
      hint: about,
      onTap: flip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: flip,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: Type.body(16)),
                      if (about != null) Text(about!, style: Type.body(13, Hue.mute)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 50,
                  height: 27,
                  padding: const EdgeInsets.all(3),
                  color: value ? Hue.tide : Hue.line,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(width: 21, height: 21, color: value ? Hue.ink : Hue.mute),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration inkField(String hint, {Widget? suffix}) => InputDecoration(
  hintText: hint,
  hintStyle: Type.body(16, Hue.mute),
  filled: true,
  fillColor: Hue.ink3,
  counterStyle: Type.state(11, Hue.mute),
  suffixIcon: suffix,
  border: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide.none),
  focusedBorder: const OutlineInputBorder(
    borderRadius: BorderRadius.zero,
    borderSide: BorderSide(color: Hue.flare, width: 2),
  ),
);

/// A panel from the bottom.
Future<T?> showInkSheet<T>(
  BuildContext context,
  Widget Function(BuildContext) child, {
  Color color = Hue.flare,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Hue.ink2,
  barrierColor: Hue.ink.withValues(alpha: .72),
  shape: const RoundedRectangleBorder(),
  builder: (c) => Container(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: color, width: 5)),
    ),
    padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.viewInsetsOf(c).bottom),
    child: SafeArea(top: false, child: SingleChildScrollView(child: child(c))),
  ),
);

/// Asks before anything that cannot be undone.
Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action, {
  Color color = Hue.alert,
}) async =>
    await showInkSheet<bool>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Type.display(24)),
          const SizedBox(height: 8),
          Text(body, style: Type.body(15, Hue.mute)),
          const SizedBox(height: 20),
          HoldButton(action, color: color, onDone: () => Navigator.pop(c, true)),
          const SizedBox(height: 10),
          InkButton(
            'Keep it as it is',
            quiet: true,
            color: Hue.line,
            wide: true,
            onTap: () => Navigator.pop(c, false),
          ),
        ],
      ),
      color: color,
    ) ??
    false;

OverlayEntry? _toast;
Timer? _toastTimer;

/// A short line at the bottom. Null does nothing, so results can go straight in.
void say(BuildContext context, String? text, {Color color = Hue.brass}) {
  if (text == null || !context.mounted) return;
  _toastTimer?.cancel();
  _toast?.remove();
  final entry = OverlayEntry(
    builder: (c) => Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.paddingOf(c).bottom + 62,
      child: IgnorePointer(
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Container(
              decoration: BoxDecoration(
                color: Hue.paper,
                boxShadow: [BoxShadow(color: color, offset: const Offset(4, 4))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: DefaultTextStyle(style: Type.strong(14.5, Hue.ink), child: Text(text)),
            ),
          ),
        ),
      ),
    ),
  );
  _toast = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
  _toastTimer = Timer(const Duration(milliseconds: 2600), () {
    if (_toast == entry) {
      entry.remove();
      _toast = null;
    }
  });
}

/// 12345 becomes 12,345.
String grouped(int n) => n.toString().replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');

String ago(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inSeconds < 60) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  return '${d.inDays}d';
}

String clockText(DateTime t, {required bool h24}) {
  final m = t.minute.toString().padLeft(2, '0');
  if (h24) return '${t.hour.toString().padLeft(2, '0')}:$m';
  return '${t.hour % 12 == 0 ? 12 : t.hour % 12}:$m';
}

const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

String dayText(DateTime t) => '${months[t.month - 1]} ${t.day}, ${t.year}';

String mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// The row of print filters under a picture.
class LensStrip extends StatefulWidget {
  const LensStrip({super.key, required this.value, required this.onPick, this.busy = false});
  final Lens value;
  final ValueChanged<Lens> onPick;
  final bool busy;
  @override
  State<LensStrip> createState() => _LensStripState();
}

class _LensStripState extends State<LensStrip> {
  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show(Duration.zero);
  }

  @override
  void didUpdateWidget(LensStrip old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _show(const Duration(milliseconds: 220));
  }

  /// Brings the chosen filter into view.
  void _show(Duration time) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = _chosen.currentContext;
    if (c != null) Scrollable.ensureVisible(c, alignment: .5, duration: time, curve: Curves.easeOutCubic);
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(12, 9, 6, 8),
    child: Row(
      children: [
        for (final l in Lens.values)
          Semantics(
            key: l == widget.value ? _chosen : null,
            button: true,
            selected: l == widget.value,
            child: GestureDetector(
              onTap: () => widget.onPick(l),
              child: Container(
                height: 44,
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                color: l == widget.value ? (widget.busy ? Hue.mute : Hue.paper) : Hue.ink3,
                child: Text(l.label, style: Type.strong(14, l == widget.value ? Hue.ink : Hue.mute)),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A person: their initial on dotted ink.
class Avatar extends StatelessWidget {
  const Avatar(this.name, this.color, {super.key, this.size = 48});
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AvatarPainter(color, name.hashCode & 0xffff),
        child: Center(
          child: Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            textScaler: TextScaler.noScaling,
            style: Type.display(size * .52, Hue.ink),
          ),
        ),
      ),
    ),
  );
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.color, this.seed);
  final Color color;
  final int seed;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = color);
    final p = Paint()..color = Hue.ink.withValues(alpha: .3),
        cell = s.width / 9,
        a = seed % 360 * math.pi / 180;
    c.clipRect(Offset.zero & s);
    for (var y = 0; y < 10; y++) {
      for (var x = 0; x < 10; x++) {
        final d = (x / 9 - .5) * math.cos(a) + (y / 9 - .5) * math.sin(a) + .35;
        c.drawCircle(
          Offset((x + (y.isOdd ? .5 : 0)) * cell, y * cell),
          (d.clamp(0, 1) * cell * .55).toDouble(),
          p,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter o) => o.color != color || o.seed != seed;
}
