import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/prefs.dart';
import 'look.dart';
import 'tokens.dart';

/// Whether decorative movement is allowed right now.
bool canMove(BuildContext context, WidgetRef ref) =>
    ref.watch(prefsProvider.select((p) => p.motion)) == MotionLevel.full &&
    !MediaQuery.disableAnimationsOf(context);

/// The large title of a page.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.size = 34, this.color, this.lines = 2});
  final String text;
  final double size;
  final Color? color;
  final int lines;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: Look.of(context).title(size, color),
  );
}

/// Corners as round as those of the supplied icon tiles.
const corner = BorderRadius.all(Radius.circular(4));

/// The main button. [quiet] ones are outlined.
class InkButton extends ConsumerStatefulWidget {
  const InkButton(
    this.label, {
    super.key,
    required this.onTap,
    this.color,
    this.quiet = false,
    this.icon,
    this.wide = false,
  });
  final String label;
  final VoidCallback? onTap;
  final Color? color;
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
    final l = Look.of(context), color = widget.color ?? l.accent;
    final face = !on || widget.quiet ? l.raised : color;
    final text = !on ? l.mute : (widget.quiet ? l.text : Look.on(color));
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
        child: AnimatedScale(
          duration: const Duration(milliseconds: 90),
          scale: _down && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            width: widget.wide ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            foregroundDecoration: _down
                ? ShapeDecoration(shape: l.shape(), color: Hue.ink.withValues(alpha: .12))
                : null,
            decoration: ShapeDecoration(
              color: face,
              shape: l.shape(
                side: l.stroke > 0 && on ? BorderSide(color: l.line, width: l.stroke) : BorderSide.none,
              ),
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

/// Press and hold until the bar is full. Letting go cancels.
class HoldButton extends ConsumerStatefulWidget {
  const HoldButton(this.label, {super.key, required this.onDone, this.color, this.ms = 850});
  final String label;
  final VoidCallback? onDone;
  final Color? color;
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
    final on = widget.onDone != null, l = Look.of(context);
    final color = on ? widget.color ?? l.accent : l.line;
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
              painter: _HoldPainter(_c.value, color, l.raised, l.shape()),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 58),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Text(
                  on && _c.value == 0 ? 'Hold: ${widget.label}' : widget.label,
                  textAlign: TextAlign.center,
                  style: Type.strong(16, !on ? l.mute : (_c.value > .5 ? Look.on(color) : l.text)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fills from the left while the finger stays down.
class _HoldPainter extends CustomPainter {
  _HoldPainter(this.v, this.color, this.back, this.shape);
  final double v;
  final Color color, back;
  final OutlinedBorder shape;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, path = shape.getOuterPath(box);
    canvas
      ..save()
      ..clipPath(path)
      ..drawRect(box, Paint()..color = back)
      ..drawRect(Rect.fromLTWH(0, 0, size.width * v, size.height), Paint()..color = color)
      ..restore();
    shape.copyWith(side: BorderSide(color: color, width: 2)).paint(canvas, box);
  }

  @override
  bool shouldRepaint(_HoldPainter o) => o.v != v || o.color != color || o.back != back;
}

/// A panel in the shape of the app. An [accent] tints it.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.accent,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.label,
  });
  final Widget child;
  final Color? accent, color;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    var fill = color ?? l.surface;
    if (accent != null) fill = Color.alphaBlend(accent!.withValues(alpha: l.light ? .14 : .16), fill);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(l.slant > 0 ? 3 : l.radius * .8),
      side: l.stroke > 0 ? BorderSide(color: l.line, width: l.stroke) : BorderSide.none,
    );
    final body = Padding(padding: padding, child: child);
    if (onTap == null) {
      return Container(
        width: double.infinity,
        decoration: ShapeDecoration(color: fill, shape: shape),
        child: body,
      );
    }
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: l.line.withValues(alpha: .5),
          highlightColor: l.line.withValues(alpha: .25),
          child: SizedBox(width: double.infinity, child: body),
        ),
      ),
    );
  }
}

/// Small label.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.solid = false});
  final String text;
  final Color? color;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), c = color ?? l.mute;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: solid ? c : c.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(l.radius.clamp(0, 9)),
      ),
      child: Text(text, style: Type.strong(12, solid ? Look.on(c) : (color == null ? l.text : c))),
    );
  }
}

/// Marks fiction.
class SimTag extends StatelessWidget {
  const SimTag({super.key});
  @override
  Widget build(BuildContext context) =>
      Semantics(label: 'Simulated', excludeSemantics: true, child: const Tag('Simulated'));
}

/// A progress bar.
class Meter extends StatelessWidget {
  const Meter(this.value, {super.key, this.color, this.height = 8, this.label, this.track});
  final double value;
  final Color? color, track;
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
      builder: (context, v, _) {
        final l = Look.of(context);
        return CustomPaint(
          size: Size(double.infinity, height),
          painter: _MeterPainter(v, color ?? l.accent, track ?? (l.light ? l.line : l.raised)),
        );
      },
    ),
  );
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.v, this.color, this.track);
  final double v;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, r), Paint()..color = track);
    if (v <= 0) return;
    final to = math.max(size.height, v * size.width);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, to, size.height), r),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MeterPainter o) => o.v != v || o.color != color;
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing, this.top = 28});
  final String text;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: Look.of(context).title(21))),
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
          Text(title, textAlign: TextAlign.center, style: Look.of(context).title(24)),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: Look.of(context).body(15, Look.of(context).mute)),
          if (action != null) ...[const SizedBox(height: 18), InkButton(action!, onTap: onAction)],
        ],
      ),
    ),
  );
}

/// A page with a title, for the parts of an app that are lists or forms. Front
/// pages draw their own.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.sim = false,
    this.actions = const [],
    this.tabs = const [],
    this.tab = 0,
    this.onTab,
    required this.child,
    this.compact = false,
    this.backdrop,
  });
  final String title;
  final bool sim, compact;

  /// Lies behind the whole page.
  final Widget? backdrop;
  final List<Widget> actions;
  final List<String> tabs;
  final int tab;
  final ValueChanged<int>? onTab;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, compact ? 13 : 13, 12, compact ? 7 : 7),
          // As high as its buttons also without one, so it stays in place from tab to tab.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Semantics(header: true, child: PageTitle(title, size: compact ? 24 : 34, lines: 1)),
                      if (sim) const SimTag(),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ),
        ),
        if (tabs.isNotEmpty) InkTabs(tabs, value: tab, onChanged: onTab!),
        Expanded(child: child),
      ],
    );
    return ColoredBox(
      color: Look.of(context).ground,
      child: backdrop == null ? page : Stack(fit: StackFit.expand, children: [backdrop!, page]),
    );
  }
}

/// The parts of an app, in the style of its [Look].
class InkTabs extends ConsumerWidget {
  const InkTabs(this.tabs, {super.key, required this.value, required this.onChanged});
  final List<String> tabs;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = Look.of(context), still = MediaQuery.disableAnimationsOf(context);
    final time = still ? Duration.zero : const Duration(milliseconds: 180);
    Widget face(String t, bool on) => switch (l.tabs) {
      TabStyle.pill => AnimatedContainer(
        duration: time,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        margin: const EdgeInsets.only(right: 6),
        decoration: BoxDecoration(
          color: on ? (l.light ? l.text : l.accent) : (l.light ? l.surface : l.raised),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          t,
          style: Type.strong(14.5, on ? Look.on(l.light ? l.text : l.accent) : l.text).copyWith(height: 1.15),
        ),
      ),
      TabStyle.words => Padding(
        padding: const EdgeInsets.only(right: 18),
        child: AnimatedDefaultTextStyle(
          duration: time,
          style: l.title(26, on ? l.text : l.mute.withValues(alpha: .72)),
          child: Text(t),
        ),
      ),
      TabStyle.line => AnimatedContainer(
        duration: time,
        margin: const EdgeInsets.only(right: 22),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: on ? l.accent : Colors.transparent, width: 3)),
        ),
        child: Text(t, style: Type.strong(15, on ? l.text : l.mute)),
      ),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 10),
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
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Center(widthFactor: 1, child: face(t, i == value)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Something drawn that can be pressed. A screen reader hears [label] and can
/// press it too, whatever is drawn inside.
class Press extends StatelessWidget {
  const Press(this.label, {super.key, required this.onTap, required this.child, this.selected});
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
  );
}

/// Icon button with a proper touch size and a name.
class IconTap extends ConsumerWidget {
  const IconTap(
    this.icon,
    this.name, {
    super.key,
    required this.onTap,
    this.color,
    this.size = 24,
    this.fill,
  });
  final IconData icon;
  final String name;
  final VoidCallback? onTap;
  final Color? color;

  /// Puts the icon on a round plate.
  final Color? fill;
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
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
          child: Icon(
            icon,
            size: size,
            color: onTap == null
                ? Look.of(context).line
                : color ?? (fill == null ? Look.of(context).text : Look.on(fill!)),
          ),
        ),
      ),
    ),
  );
}

/// Label on the left, value on the right.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key, this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 4, child: Text(label, style: Look.of(context).small(14.5))),
        const SizedBox(width: 12),
        Expanded(
          flex: 5,
          child: Text(value, textAlign: TextAlign.right, style: Look.of(context).strong(14.5, color)),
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
    final l = Look.of(context), go = l.accent;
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
                      Text(label, style: l.body(16)),
                      if (about != null) Text(about!, style: l.small(13)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 52,
                  height: 31,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: value ? go : (l.light ? const Color(0xFFB9C3CA) : l.line),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value
                          ? Look.on(go) == Hue.ink && l.light
                                ? const Color(0xFFFFFFFF)
                                : Look.on(go)
                          : const Color(0xFFFFFFFF),
                    ),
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

InputDecoration inkField(BuildContext context, String hint, {Widget? suffix, Widget? prefix}) {
  final l = Look.of(context);
  final round = BorderRadius.circular(l.radius.clamp(0, 24));
  return InputDecoration(
    hintText: hint,
    hintStyle: l.body(16, l.mute),
    filled: true,
    fillColor: l.light ? l.surface : l.raised,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    counterStyle: l.small(12),
    suffixIcon: suffix,
    prefixIcon: prefix,
    border: OutlineInputBorder(borderRadius: round, borderSide: BorderSide.none),
    enabledBorder: OutlineInputBorder(
      borderRadius: round,
      borderSide: l.light ? BorderSide(color: l.line, width: l.stroke > 0 ? l.stroke : 1) : BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: round,
      borderSide: BorderSide(color: l.accent, width: 2),
    ),
  );
}

/// A panel from the bottom, in the look of the app that opened it.
Future<T?> showInkSheet<T>(BuildContext context, Widget Function(BuildContext) child, {Look? look}) {
  final l = look ?? Look.of(context);
  final round = BorderRadius.vertical(top: Radius.circular(l.radius.clamp(0, 24)));
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: l.ground,
    barrierColor: Hue.ink.withValues(alpha: .6),
    shape: RoundedRectangleBorder(
      borderRadius: round,
      side: l.stroke > 0 ? BorderSide(color: l.line, width: l.stroke) : BorderSide.none,
    ),
    builder: (c) => Themed(
      look: l,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 18 + MediaQuery.viewInsetsOf(c).bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: l.line, borderRadius: BorderRadius.circular(2)),
              ),
              Flexible(
                child: SingleChildScrollView(child: Builder(builder: child)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Asks before anything that cannot be undone.
Future<bool> confirm(BuildContext context, String title, String body, String action, {Color? color}) async =>
    await showInkSheet<bool>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Look.of(c).title(27)),
          const SizedBox(height: 10),
          Text(body, style: Look.of(c).body(15.5, Look.of(c).mute)),
          const SizedBox(height: 20),
          HoldButton(action, color: color ?? Hue.badge, onDone: () => Navigator.pop(c, true)),
          const SizedBox(height: 10),
          InkButton('Keep it as it is', quiet: true, wide: true, onTap: () => Navigator.pop(c, false)),
        ],
      ),
    ) ??
    false;

OverlayEntry? _toast;
Timer? _toastTimer;

/// A short line at the bottom. Null does nothing, so results can go straight in.
void say(BuildContext context, String? text) {
  if (text == null || !context.mounted) return;
  _toastTimer?.cancel();
  _toast?.remove();
  final light = Look.of(context).light;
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
                color: light ? Hue.ink : Hue.paper,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 6))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: DefaultTextStyle(
                style: Type.strong(14.5, light ? Hue.paper : Hue.ink),
                child: Text(text),
              ),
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

/// "just now", "5 min ago".
String agoText(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} day${d.inDays == 1 ? '' : 's'} ago';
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

String distanceText(double m) =>
    m < 1000 ? '${(m / 10).round() * 10} m' : '${(m / 1000).toStringAsFixed(m < 100000 ? 1 : 0)} km';

String mmss(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
