import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/files.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/develop.dart';
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';

enum _Tool { filter, adjust, crop }

/// One tone the user can turn. Goes from [min] to 1.
class _Dial {
  const _Dial(this.name, this.icon, this.min, this.read, this.write);
  final String name;
  final IconData icon;
  final double min;
  final double Function(Edit) read;
  final Edit Function(Edit, double) write;
}

final _dials = [
  _Dial('Light', Icons.wb_sunny_sharp, -1, (e) => e.light, (e, v) => e.copy(light: v)),
  _Dial('Contrast', Icons.contrast_sharp, -1, (e) => e.contrast, (e, v) => e.copy(contrast: v)),
  _Dial('Colour', Icons.palette_sharp, -1, (e) => e.colour, (e, v) => e.copy(colour: v)),
  _Dial('Warmth', Icons.thermostat_sharp, -1, (e) => e.warmth, (e, v) => e.copy(warmth: v)),
  _Dial('Fade', Icons.blur_on_sharp, 0, (e) => e.fade, (e, v) => e.copy(fade: v)),
  _Dial('Edges', Icons.vignette_sharp, 0, (e) => e.edge, (e, v) => e.copy(edge: v)),
];

const _whole = Rect.fromLTWH(0, 0, 1, 1);

/// Filters, tones and shape of one photo. The original stays as it is.
class Editor extends ConsumerStatefulWidget {
  const Editor(this.photo, {super.key, required this.onClose});
  final Photo photo;
  final VoidCallback onClose;
  @override
  ConsumerState<Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<Editor> {
  late Lens _lens = widget.photo.lens;
  late Edit _edit = widget.photo.edit;
  var _tool = _Tool.filter;
  int _dial = 0;
  bool _before = false, _saving = false, _broken = false;

  /// The original, small enough to work with, then turned and cropped, then
  /// turned only, for the crop frame.
  ui.Image? _raw, _shaped, _turned;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final i in {_raw, _shaped, _turned}) {
      i?.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await ref.read(filesProvider).photo(widget.photo.raw).readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          final k = math.min(1.0, 1500 / math.max(w, h));
          return ui.TargetImageSize(width: (w * k).round(), height: (h * k).round());
        },
      );
      final i = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted) return i.dispose();
      _raw = i;
      await _shape();
    } on Object {
      if (mounted) setState(() => _broken = true);
    }
  }

  /// Draws the shape again after a turn or a crop. Only the last one counts.
  Future<void> _shape() async {
    final raw = _raw, mine = ++_turn;
    if (raw == null) return;
    final shaped = await reshape(raw, _edit), turned = await reshape(raw, _edit.copy(crop: _whole));
    if (!mounted || mine != _turn) {
      for (final i in {shaped, turned}) {
        if (!identical(i, raw)) i.dispose();
      }
      return;
    }
    final old = {_shaped, _turned}.where((i) => i != null && !identical(i, raw)).toList();
    setState(() {
      _shaped = shaped;
      _turned = turned;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final i in old) {
        i!.dispose();
      }
    });
  }

  void _set(Edit e) {
    final shape =
        e.turn != _edit.turn || e.flip != _edit.flip || e.tilt != _edit.tilt || e.crop != _edit.crop;
    setState(() => _edit = e);
    if (shape) unawaited(_shape());
  }

  bool get _changed => _lens != widget.photo.lens || _edit != widget.photo.edit;

  Future<void> _save() async {
    if (!_changed) return widget.onClose();
    setState(() => _saving = true);
    try {
      await ref.read(photoServiceProvider).develop(widget.photo, _lens, _edit);
      ref.thud();
      if (mounted) widget.onClose();
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      say(context, 'The photo could not be saved. Check the free space on this phone');
    }
  }

  Future<void> _leave() async {
    if (_changed &&
        !await confirm(
          context,
          'Leave without saving?',
          'Your changes to this photo will be lost.',
          'Leave',
        )) {
      return;
    }
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final inks = Inks.all[ref.watch(prefsProvider).inks.clamp(0, Inks.all.length - 1)];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) unawaited(_leave());
      },
      child: ColoredBox(
        color: l.ground,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 6),
              child: Row(
                children: [
                  IconTap(Icons.close_sharp, 'Leave the editor', onTap: _saving ? null : _leave),
                  const Spacer(),
                  if (_lens != Lens.none || !_edit.plain)
                    IconTap(
                      Icons.restart_alt_sharp,
                      'Back to the original',
                      onTap: () {
                        setState(() => _lens = Lens.none);
                        _set(Edit.none);
                      },
                    ),
                  const SizedBox(width: 6),
                  _Save(busy: _saving, onTap: _saving ? null : _save),
                ],
              ),
            ),
            Expanded(
              child: _broken
                  ? const Empty('This file is gone', 'It may have been removed outside the app.')
                  : _shaped == null
                  ? Center(child: CircularProgressIndicator(strokeWidth: 3, color: l.mute))
                  : _tool == _Tool.crop
                  ? _CropFrame(_turned!, _edit.crop, _lens, inks, _edit, (r) => _set(_edit.copy(crop: r)))
                  : GestureDetector(
                      onLongPressStart: (_) => setState(() => _before = true),
                      onLongPressEnd: (_) => setState(() => _before = false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: _shaped!.width / _shaped!.height,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _before
                                  ? RawImage(image: _shaped, fit: BoxFit.cover)
                                  : Developed(
                                      _lens,
                                      inks,
                                      _edit,
                                      child: RawImage(image: _shaped, fit: BoxFit.cover),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 134,
              child: _shaped == null
                  ? null
                  : switch (_tool) {
                      _Tool.filter => _filters(inks),
                      _Tool.adjust => _adjust(l),
                      _Tool.crop => _crop(l),
                    },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  for (final (t, icon, name) in const [
                    (_Tool.filter, Icons.auto_awesome_sharp, 'Filter'),
                    (_Tool.adjust, Icons.tune_sharp, 'Adjust'),
                    (_Tool.crop, Icons.crop_sharp, 'Crop'),
                  ])
                    Expanded(
                      child: _Mode(icon, name, on: t == _tool, onTap: () => setState(() => _tool = t)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filters(Inks inks) => Column(
    children: [
      LensStrip(
        value: _lens,
        inks: inks,
        sample: (_) => RawImage(image: _shaped, fit: BoxFit.cover),
        onPick: (x) {
          ref.tick();
          setState(() => _lens = x);
        },
      ),
      AnimatedOpacity(
        opacity: _lens == Lens.none ? .0 : 1,
        duration: const Duration(milliseconds: 160),
        child: IgnorePointer(
          ignoring: _lens == Lens.none,
          child: ExcludeSemantics(
            excluding: _lens == Lens.none,
            child: Ruler(
              name: 'Strength',
              value: _edit.strength,
              min: 0,
              neutral: 1,
              onChanged: (v) => _set(_edit.copy(strength: v)),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _adjust(Look l) {
    final d = _dials[_dial];
    return Column(
      children: [
        SizedBox(
          height: 82,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (final (i, x) in _dials.indexed)
                _DialButton(x, x.read(_edit), on: i == _dial, onTap: () => setState(() => _dial = i)),
            ],
          ),
        ),
        Ruler(
          key: ValueKey(d.name),
          name: d.name,
          value: d.read(_edit),
          min: d.min,
          onChanged: (v) => _set(d.write(_edit, v)),
        ),
      ],
    );
  }

  Widget _crop(Look l) {
    final t = _turned!;
    // Shape of the picture in crop units, so 1:1 really is a square.
    final aspect = t.width / t.height;
    Rect fit(double want) {
      final k = want / aspect;
      final w = k >= 1 ? 1.0 : k, h = k >= 1 ? 1 / k : 1.0;
      return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
    }

    return Column(
      children: [
        SizedBox(
          height: 82,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              _Shape(Icons.rotate_90_degrees_cw_sharp, 'Turn', () {
                _set(_edit.copy(turn: (_edit.turn + 1) % 4, crop: _whole));
              }),
              _Shape(Icons.flip_sharp, 'Mirror', () => _set(_edit.copy(flip: !_edit.flip))),
              for (final (name, a) in const [
                ('All', null),
                ('1:1', 1.0),
                ('4:5', 4 / 5),
                ('3:4', 3 / 4),
                ('9:16', 9 / 16),
                ('16:9', 16 / 9),
              ])
                _Ratio(
                  name,
                  a ?? 1.35,
                  all: a == null,
                  () => _set(_edit.copy(crop: a == null ? _whole : fit(a))),
                ),
            ],
          ),
        ),
        Ruler(
          name: 'Straighten',
          value: _edit.tilt / .35,
          min: -1,
          words: (v) => '${(v * .35 * 180 / math.pi).toStringAsFixed(1)}°',
          onChanged: (v) => _set(_edit.copy(tilt: v * .35)),
        ),
      ],
    );
  }
}

class _Save extends StatelessWidget {
  const _Save({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: 'Save',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 42,
          constraints: const BoxConstraints(minWidth: 82),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: l.accent, borderRadius: BorderRadius.circular(21)),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: busy
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: Look.on(l.accent)),
                )
              : Text('Save', style: l.strong(15.5, Look.on(l.accent))),
        ),
      ),
    );
  }
}

class _Mode extends StatelessWidget {
  const _Mode(this.icon, this.name, {required this.on, required this.onTap});
  final IconData icon;
  final String name;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), c = on ? l.text : l.mute;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: c),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: l.strong(15, c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialButton extends StatelessWidget {
  const _DialButton(this.dial, this.value, {required this.on, required this.onTap});
  final _Dial dial;
  final double value;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: dial.name,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                painter: _RingPainter(value, l.line, l.text, on ? l.text : const Color(0x00000000)),
                child: SizedBox.square(
                  dimension: 50,
                  child: Icon(dial.icon, size: 22, color: on ? l.ground : l.text),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dial.name,
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                style: l.small(12, on ? l.text : l.mute),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far a tone is turned, around its button.
class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.back, this.front, this.fill);
  final double v;
  final Color back, front, fill;
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s,
        p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
    c
      ..drawCircle(r.center, s.width / 2 - 6, Paint()..color = fill)
      ..drawArc(r.deflate(2), 0, math.pi * 2, false, p..color = back);
    if (v != 0) c.drawArc(r.deflate(2), -math.pi / 2, v * math.pi * 2, false, p..color = front);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.fill != fill;
}

class _Shape extends StatelessWidget {
  const _Shape(this.icon, this.name, this.onTap);
  final IconData icon;
  final String name;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) =>
      _Below(name, onTap, Icon(icon, size: 26, color: Look.of(context).text));
}

class _Ratio extends StatelessWidget {
  const _Ratio(this.name, this.aspect, this.onTap, {this.all = false});
  final String name;
  final double aspect;
  final bool all;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), w = aspect >= 1 ? 30.0 : 30 * aspect, h = aspect >= 1 ? 30 / aspect : 30.0;
    return _Below(
      name,
      onTap,
      Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: all ? l.text : null,
          border: Border.all(color: l.text, width: 2),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

class _Below extends StatelessWidget {
  const _Below(this.name, this.onTap, this.child);
  final String name;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: name == 'All' ? 'Whole picture' : name,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(height: 44, child: Center(child: child)),
            const SizedBox(height: 4),
            Text(
              name,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
              style: Look.of(context).small(12),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A ruler that slides under a fixed mark. Double tap goes back to [neutral].
class Ruler extends ConsumerStatefulWidget {
  const Ruler({
    super.key,
    required this.name,
    required this.value,
    required this.min,
    this.neutral = 0,
    this.words,
    required this.onChanged,
  });
  final String name;
  final double value, min, neutral;
  final String Function(double)? words;
  final ValueChanged<double> onChanged;
  @override
  ConsumerState<Ruler> createState() => _RulerState();
}

class _RulerState extends ConsumerState<Ruler> {
  static const _span = 190.0;
  double? _drag;

  String _say(double v) =>
      widget.words?.call(v) ?? '${v > 0 && widget.min < 0 ? '+' : ''}${(v * 100).round()}';

  void _to(double v) {
    var x = v.clamp(widget.min, 1.0);
    // The middle holds on a little, and can be felt.
    if ((x - widget.neutral).abs() < .035) x = widget.neutral;
    if (x == widget.value) return;
    if (x == widget.neutral || (x * 10).truncate() != (widget.value * 10).truncate()) ref.tick();
    widget.onChanged(x);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), v = widget.value;
    return Semantics(
      container: true,
      slider: true,
      label: widget.name,
      value: _say(v),
      increasedValue: _say((v + .1).clamp(widget.min, 1)),
      decreasedValue: _say((v - .1).clamp(widget.min, 1)),
      onIncrease: () => _to(v + .1),
      onDecrease: () => _to(v - .1),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: () => _to(widget.neutral),
          onHorizontalDragStart: (_) => _drag = v,
          onHorizontalDragUpdate: (d) => _to(_drag = (_drag! - d.delta.dx / _span).clamp(widget.min, 1)),
          child: SizedBox(
            height: 52,
            width: double.infinity,
            child: Column(
              children: [
                Text(
                  '${widget.name} ${_say(v)}',
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
                  style: l.strong(13.5),
                ),
                Expanded(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _RulerPainter(v, widget.min, widget.neutral, l.text, l.line),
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

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.v, this.min, this.neutral, this.on, this.off);
  final double v, min, neutral;
  final Color on, off;
  @override
  void paint(Canvas c, Size s) {
    const steps = 20;
    final from = (min * steps).round();
    for (var i = from; i <= steps; i++) {
      final x = s.width / 2 + (i / steps - v) * _RulerState._span;
      if (x < 0 || x > s.width) continue;
      final near = 1 - ((x - s.width / 2).abs() / (s.width / 2));
      final tall = i % 5 == 0;
      final zero = (i / steps - neutral).abs() < 1e-6;
      c.drawLine(
        Offset(x, s.height - 3),
        Offset(x, s.height - (tall ? 19 : 12)),
        Paint()
          ..color = (zero ? on : Color.lerp(off, on, tall ? .45 : .1)!).withValues(alpha: near.clamp(.08, 1))
          ..strokeWidth = zero ? 3 : 2
          ..strokeCap = StrokeCap.round,
      );
    }
    c.drawLine(
      Offset(s.width / 2, s.height),
      Offset(s.width / 2, s.height - 26),
      Paint()
        ..color = on
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RulerPainter o) => o.v != v;
}

/// The whole picture with a frame to pull. What falls outside is dimmed.
class _CropFrame extends StatefulWidget {
  const _CropFrame(this.image, this.crop, this.lens, this.inks, this.edit, this.onDone);
  final ui.Image image;
  final Rect crop;
  final Lens lens;
  final Inks inks;
  final Edit edit;
  final ValueChanged<Rect> onDone;
  @override
  State<_CropFrame> createState() => _CropFrameState();
}

class _CropFrameState extends State<_CropFrame> {
  Rect? _live;
  int _grip = 0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(18),
    child: Center(
      child: AspectRatio(
        aspectRatio: widget.image.width / widget.image.height,
        child: LayoutBuilder(
          builder: (context, box) {
            final s = box.biggest, r = _live ?? widget.crop;
            final px = Rect.fromLTRB(
              r.left * s.width,
              r.top * s.height,
              r.right * s.width,
              r.bottom * s.height,
            );
            return Semantics(
              label: 'Crop frame, ${(r.width * 100).round()} by ${(r.height * 100).round()} percent',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) {
                  // Which sides move: 1 left, 2 top, 4 right, 8 bottom. None moves the frame.
                  final p = d.localPosition;
                  const near = 34.0;
                  _grip =
                      ((p.dx - px.left).abs() < near ? 1 : ((p.dx - px.right).abs() < near ? 4 : 0)) |
                      ((p.dy - px.top).abs() < near ? 2 : ((p.dy - px.bottom).abs() < near ? 8 : 0));
                  _live = r;
                },
                onPanUpdate: (d) => setState(() {
                  final dx = d.delta.dx / s.width, dy = d.delta.dy / s.height, a = _live!;
                  const least = .15;
                  _live = _grip == 0
                      ? a.shift(Offset(dx.clamp(-a.left, 1 - a.right), dy.clamp(-a.top, 1 - a.bottom)))
                      : Rect.fromLTRB(
                          _grip & 1 != 0 ? (a.left + dx).clamp(0, a.right - least) : a.left,
                          _grip & 2 != 0 ? (a.top + dy).clamp(0, a.bottom - least) : a.top,
                          _grip & 4 != 0 ? (a.right + dx).clamp(a.left + least, 1) : a.right,
                          _grip & 8 != 0 ? (a.bottom + dy).clamp(a.top + least, 1) : a.bottom,
                        );
                }),
                onPanEnd: (_) {
                  final done = _live;
                  _live = null;
                  if (done != null) widget.onDone(done);
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    Developed(
                      widget.lens,
                      widget.inks,
                      widget.edit.copy(edge: 0),
                      child: RawImage(image: widget.image, fit: BoxFit.fill),
                    ),
                    CustomPaint(painter: _FramePainter(px, _live != null)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.r, this.moving);
  final Rect r;
  final bool moving;
  @override
  void paint(Canvas c, Size s) {
    c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & s)
        ..addRect(r),
      Paint()..color = Color.fromRGBO(0, 0, 0, moving ? .5 : .68),
    );
    const white = Color(0xFFFFFFFF);
    final thin = Paint()
      ..color = white.withValues(alpha: moving ? .7 : .35)
      ..strokeWidth = 1;
    for (final k in const [1 / 3, 2 / 3]) {
      c
        ..drawLine(Offset(r.left + r.width * k, r.top), Offset(r.left + r.width * k, r.bottom), thin)
        ..drawLine(Offset(r.left, r.top + r.height * k), Offset(r.right, r.top + r.height * k), thin);
    }
    final line = Paint()
      ..color = white
      ..style = PaintingStyle.stroke;
    c.drawRect(r, line..strokeWidth = 1.5);
    line
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.square;
    final arm = math.min(24.0, r.shortestSide / 3);
    for (final (p, x, y) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(p.dx + arm * x, p.dy)
          ..lineTo(p.dx, p.dy)
          ..lineTo(p.dx, p.dy + arm * y),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter o) => o.r != r || o.moving != moving;
}
