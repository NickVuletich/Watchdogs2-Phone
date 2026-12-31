import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// How the tabs of an app look.
enum TabStyle { line, pill, words }

/// The brand of one app: colours, the voice of its titles, and the shape of
/// its controls. Shared widgets read it from [Look.of], so a control is built
/// once and still belongs to the app it sits in.
@immutable
class Look {
  const Look({
    required this.ground,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.mute,
    required this.accent,
    this.light = false,
    this.width = 100,
    this.weight = 720,
    this.radius = 4,
    this.slant = 0,
    this.stroke = 0,
    this.tabs = TabStyle.line,
  });

  /// Page, panel, and what lies on a panel.
  final Color ground, surface, raised;
  final Color line, text, mute, accent;
  final bool light;

  /// Archivo runs from 62 (narrow) to 125 (wide) and from 100 to 900.
  final double width, weight;

  /// Corners of buttons and panels. [slant] leans their sides instead.
  final double radius, slant;

  /// Outline around panels and buttons.
  final double stroke;
  final TabStyle tabs;

  static Look of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Themed>()?.look ?? shell;

  /// Text colour that reads on [c].
  static Color on(Color c) {
    final l = c.computeLuminance();
    return (l + .05) / .055 >= 1.05 / (l + .05) ? Hue.ink : const Color(0xFFFFFFFF);
  }

  /// Titles in this app's voice.
  TextStyle title(double size, [Color? c]) => TextStyle(
    fontFamily: 'Archivo',
    fontVariations: [FontVariation('wdth', width), FontVariation('wght', weight)],
    fontSize: size,
    height: 1.04,
    letterSpacing: width < 90 ? 0 : -size * .012,
    wordSpacing: width < 90 ? size * .07 : 0,
    color: c ?? text,
  );

  TextStyle body([double size = 15, Color? c]) => Type.body(size, c ?? text);
  TextStyle strong([double size = 15, Color? c]) => Type.strong(size, c ?? text);
  TextStyle small([double size = 13, Color? c]) => Type.body(size, c ?? mute, 480);

  /// Shape of a control [height] tall.
  OutlinedBorder shape({double? radius, BorderSide side = BorderSide.none}) => slant > 0
      ? SlantBorder(slant, side: side)
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius ?? this.radius), side: side);

  static const shell = Look(
    ground: Hue.ink,
    surface: Hue.ink2,
    raised: Hue.ink3,
    line: Hue.line,
    text: Hue.paper,
    mute: Hue.mute,
    accent: Hue.flare,
    radius: 16,
  );
}

/// The look of every app. App Shop and the switcher use them too.
const looks = <String, Look>{
  // Paper map, blue pencil.
  'atlas': Look(
    ground: Color(0xFFF3F1EC),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEDEBE4),
    line: Color(0xFFD9D6CC),
    text: Color(0xFF14181F),
    mute: Color(0xFF5B616C),
    accent: Color(0xFF1463E0),
    light: true,
    weight: 700,
    radius: 14,
    tabs: TabStyle.pill,
  ),
  // Black walls, spray paint, narrow poster type.
  'ops': Look(
    ground: Color(0xFF0A0A0B),
    surface: Color(0xFF171719),
    raised: Color(0xFF26262A),
    line: Color(0xFF3A3A40),
    text: Color(0xFFF7F6F1),
    mute: Color(0xFFA6A5A0),
    accent: Color(0xFFFF4B33),
    width: 64,
    weight: 860,
    radius: 0,
    tabs: TabStyle.words,
  ),
  // Deep blue light table, white drawing.
  'research': Look(
    ground: Color(0xFF0B1A66),
    surface: Color(0xFF13268A),
    raised: Color(0xFF2039AE),
    line: Color(0xFF4159C8),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFB4C1F7),
    accent: Color(0xFFFFFFFF),
    width: 112,
    weight: 620,
    radius: 22,
    tabs: TabStyle.pill,
  ),
  // Showroom at night, mint light, wide type, leaning shapes.
  'wheels': Look(
    ground: Color(0xFF0A0F17),
    surface: Color(0xFF131B27),
    raised: Color(0xFF1F2A3A),
    line: Color(0xFF32415A),
    text: Color(0xFFF1F6FB),
    mute: Color(0xFF9AA9BD),
    accent: Color(0xFF55EDC0),
    width: 122,
    weight: 560,
    slant: 9,
  ),
  // Daylight, navy ink, amber lamp.
  'driver': Look(
    ground: Color(0xFFF2F4F8),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE6EAF2),
    line: Color(0xFFD2D8E4),
    text: Color(0xFF111C3A),
    mute: Color(0xFF59637D),
    accent: Color(0xFFFFB31A),
    light: true,
    width: 104,
    weight: 740,
    radius: 16,
    tabs: TabStyle.pill,
  ),
  // A bright shop window, violet price tags.
  'depot': Look(
    ground: Color(0xFFF4F1FB),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE8E2F8),
    line: Color(0xFFD8D0EE),
    text: Color(0xFF1A1230),
    mute: Color(0xFF675E80),
    accent: Color(0xFF5B2FE8),
    light: true,
    width: 110,
    weight: 700,
    radius: 22,
    tabs: TabStyle.pill,
  ),
  // Plum room, crimson light.
  'deck': Look(
    ground: Color(0xFF17060F),
    surface: Color(0xFF2A0E1E),
    raised: Color(0xFF3F1730),
    line: Color(0xFF5E2A4A),
    text: Color(0xFFFFF1F5),
    mute: Color(0xFFD0A2B6),
    accent: Color(0xFFFF3D74),
    width: 78,
    weight: 700,
    radius: 26,
    tabs: TabStyle.pill,
  ),
  'cam': Look(
    ground: Color(0xFF000000),
    surface: Color(0xFF151515),
    raised: Color(0xFF2A2A2A),
    line: Color(0xFF454545),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFB4B4B4),
    accent: Color(0xFFFFD21F),
    weight: 640,
    radius: 24,
  ),
  // White album pages.
  'roll': Look(
    ground: Color(0xFFFBFAF7),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEFEDE7),
    line: Color(0xFFDDDAD1),
    text: Color(0xFF191817),
    mute: Color(0xFF66635D),
    accent: Color(0xFF191817),
    light: true,
    width: 88,
    weight: 620,
    radius: 10,
    tabs: TabStyle.words,
  ),
  // Charcoal, lime and safety orange.
  'scout': Look(
    ground: Color(0xFF171A15),
    surface: Color(0xFF23271F),
    raised: Color(0xFF343A2D),
    line: Color(0xFF4B5341),
    text: Color(0xFFF6F8EE),
    mute: Color(0xFFABB39C),
    accent: Color(0xFFC9F23A),
    width: 92,
    weight: 820,
    radius: 6,
    tabs: TabStyle.words,
  ),
  // A yellow handbook with black rules.
  'guide': Look(
    ground: Color(0xFFFFD92E),
    surface: Color(0xFFFFF6CC),
    raised: Color(0xFFFFFFFF),
    line: Color(0xFF17150B),
    text: Color(0xFF17150B),
    mute: Color(0xFF5A5025),
    accent: Color(0xFF17150B),
    light: true,
    width: 74,
    weight: 840,
    radius: 0,
    stroke: 2,
  ),
  // Navy card box, orange cards.
  'crew': Look(
    ground: Color(0xFF101935),
    surface: Color(0xFF1B2749),
    raised: Color(0xFF2B3961),
    line: Color(0xFF3F4F7E),
    text: Color(0xFFF6F7FC),
    mute: Color(0xFFA9B4D4),
    accent: Color(0xFFFF9A2E),
    weight: 700,
    radius: 12,
    tabs: TabStyle.pill,
  ),
  // Billiard green, cream card, gold.
  'tasks': Look(
    ground: Color(0xFF0B6A44),
    surface: Color(0xFF095737),
    raised: Color(0xFF0F8052),
    line: Color(0xFF3F9E76),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFBFE3D0),
    accent: Color(0xFFFFC928),
    width: 80,
    weight: 800,
    radius: 14,
    tabs: TabStyle.pill,
  ),
  // Script paper, clapper red.
  'film': Look(
    ground: Color(0xFFF1E8D8),
    surface: Color(0xFFFFFBF2),
    raised: Color(0xFFE4D8C2),
    line: Color(0xFFD3C5AB),
    text: Color(0xFF1C1713),
    mute: Color(0xFF6B5F50),
    accent: Color(0xFFD8322A),
    light: true,
    width: 72,
    weight: 800,
    radius: 8,
    tabs: TabStyle.line,
  ),
  // Blue corner, red corner, yellow lightning.
  'rivals': Look(
    ground: Color(0xFF1450C4),
    surface: Color(0xFF1043A6),
    raised: Color(0xFF2C68DE),
    line: Color(0xFF6C97EE),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFCFDDFB),
    accent: Color(0xFFFFD62A),
    width: 118,
    weight: 860,
    slant: 8,
    tabs: TabStyle.words,
  ),
  // A dark room with something in it.
  'ghosts': Look(
    ground: Color(0xFF04191C),
    surface: Color(0xFF0A2C30),
    raised: Color(0xFF134247),
    line: Color(0xFF24656B),
    text: Color(0xFFE9FFFB),
    mute: Color(0xFF93C2BE),
    accent: Color(0xFF1FE0CB),
    width: 96,
    weight: 700,
    radius: 30,
    tabs: TabStyle.pill,
  ),
  // Asphalt and road paint.
  'dash': Look(
    ground: Color(0xFF2A2D33),
    surface: Color(0xFF363A42),
    raised: Color(0xFF484D57),
    line: Color(0xFF626874),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFBCC1CB),
    accent: Color(0xFFFFCB1F),
    width: 106,
    weight: 820,
    radius: 10,
    tabs: TabStyle.line,
  ),
  // The red of an alarm clock, white dials.
  'clock': Look(
    ground: Color(0xFFCB2A25),
    surface: Color(0xFFB01F1B),
    raised: Color(0xFF93150F),
    line: Color(0xFFE77A72),
    text: Color(0xFFFFFFFF),
    mute: Color(0xFFFFD5D0),
    accent: Color(0xFFFFFFFF),
    width: 84,
    weight: 780,
    radius: 22,
    tabs: TabStyle.pill,
  ),
  // Quiet and clear.
  'settings': Look(
    ground: Color(0xFFEDF1F3),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE2E8EC),
    line: Color(0xFFD5DDE2),
    text: Color(0xFF13202A),
    mute: Color(0xFF566570),
    accent: Color(0xFF08748A),
    light: true,
    weight: 680,
    radius: 12,
    tabs: TabStyle.pill,
  ),
};

/// Puts a [Look] on everything below it, including plain text and fields.
class Themed extends InheritedWidget {
  Themed({super.key, required this.look, required Widget child})
    : super(
        child: _Dress(look: look, child: child),
      );
  final Look look;

  @override
  bool updateShouldNotify(Themed old) => old.look != look;
}

class _Dress extends StatelessWidget {
  const _Dress({required this.look, required this.child});
  final Look look;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: lookTheme(look),
    child: DefaultTextStyle(
      style: Type.body(15, look.text),
      child: IconTheme(
        data: IconThemeData(color: look.text),
        child: child,
      ),
    ),
  );
}

ThemeData lookTheme(Look l) => ThemeData(
  brightness: l.light ? Brightness.light : Brightness.dark,
  scaffoldBackgroundColor: l.ground,
  canvasColor: l.ground,
  fontFamily: 'Archivo',
  splashFactory: InkRipple.splashFactory,
  colorScheme: ColorScheme(
    brightness: l.light ? Brightness.light : Brightness.dark,
    primary: l.accent,
    onPrimary: Look.on(l.accent),
    secondary: l.accent,
    onSecondary: Look.on(l.accent),
    surface: l.surface,
    onSurface: l.text,
    error: Hue.alert,
    onError: Hue.ink,
  ),
  textTheme: TextTheme(bodyMedium: Type.body(15, l.text), bodyLarge: Type.body(16, l.text)),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: l.accent,
    selectionColor: l.accent.withValues(alpha: .35),
    selectionHandleColor: l.accent,
  ),
  sliderTheme: SliderThemeData(
    trackHeight: 5,
    activeTrackColor: l.accent,
    inactiveTrackColor: l.light ? l.line : l.raised,
    thumbColor: l.light ? l.accent : l.text,
    overlayColor: l.accent.withValues(alpha: .14),
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9, elevation: 0, pressedElevation: 0),
  ),
);

/// A rectangle whose upright sides lean to the right.
class SlantBorder extends OutlinedBorder {
  const SlantBorder(this.lean, {super.side});
  final double lean;

  Path _path(Rect r) => Path()
    ..moveTo(r.left + lean, r.top)
    ..lineTo(r.right, r.top)
    ..lineTo(r.right - lean, r.bottom)
    ..lineTo(r.left, r.bottom)
    ..close();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect.deflate(side.width));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint()..strokeJoin = StrokeJoin.miter);
  }

  @override
  SlantBorder copyWith({BorderSide? side}) => SlantBorder(lean, side: side ?? this.side);
  @override
  ShapeBorder scale(double t) => SlantBorder(lean * t, side: side.scale(t));
  @override
  bool operator ==(Object other) => other is SlantBorder && other.lean == lean && other.side == side;
  @override
  int get hashCode => Object.hash(lean, side);
}
