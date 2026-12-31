import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/game.dart';
import '../../core/services/position.dart';
import '../../core/services/prefs.dart';
import '../../core/services/weather.dart';
import '../../design/look.dart';
import '../../design/sky.dart';
import '../../design/tokens.dart';
import '../../design/widgets.dart';
import 'group.dart';

const _white = Color(0xFFFFFFFF);

/// The forecast in full, and where it comes from.
class WeatherPage extends ConsumerStatefulWidget {
  const WeatherPage({super.key});
  @override
  ConsumerState<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends ConsumerState<WeatherPage> {
  bool _busy = false;

  Future<void> _refresh() async {
    setState(() => _busy = true);
    final problem = await ref.read(weatherServiceProvider).refresh(force: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) ref.wrong();
    say(context, problem ?? 'Up to date');
  }

  Future<void> _pick(Sky? sky) async {
    ref.tick();
    await ref.read(prefsProvider.notifier).set('sky', sky?.name);
    if (sky == null) unawaited(ref.read(weatherServiceProvider).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final wx = ref.watch(weatherProvider), p = ref.watch(prefsProvider), l = Look.of(context);
    final now = ref.watch(tickProvider), set = ref.read(prefsProvider.notifier).set;
    final show = wx != null && (p.weather || wx.made);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (show) ...[
          _Now(wx, now, p, busy: _busy, onRefresh: wx.made ? null : _refresh),
          const SizedBox(height: 14),
          if (wx.hours.length > 3) _Hours(wx, p),
          if (wx.days.isNotEmpty) _Days(wx, p),
        ] else
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 22),
            decoration: BoxDecoration(color: l.surface, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.weather ? 'No forecast yet' : 'Weather is off', style: l.title(23)),
                const SizedBox(height: 6),
                Text(
                  p.weather
                      ? 'It needs a connection once. After that the last forecast stays.'
                      : 'Turn the forecast on, or choose a sky of your own.',
                  style: l.body(15.5, l.mute),
                ),
                if (p.weather) ...[
                  const SizedBox(height: 14),
                  InkButton('Get the forecast', onTap: _busy ? null : _refresh),
                ],
              ],
            ),
          ),
        Group(
          title: 'Choose the sky',
          note: 'A sky you choose is made up by the app and needs no connection.',
          [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: LayoutBuilder(
                builder: (_, box) {
                  final cols = math.max(3, box.maxWidth ~/ 96), w = (box.maxWidth - 10 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 12,
                    children: [
                      _SkyChoice(null, w, on: p.sky == null, onTap: () => _pick(null)),
                      for (final s in Sky.values)
                        _SkyChoice(s, w, on: p.sky == s.name, onTap: () => _pick(s)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        Group(title: 'Real forecast', [
          InkSwitch(
            'Weather',
            about: 'Asks open-meteo.com for the forecast.',
            value: p.weather,
            onChanged: (v) => set('weather', v),
          ),
          InkSwitch(
            'Weather where I am',
            about: 'Sends your position rounded to about ten kilometres. Off means San Francisco.',
            value: p.localWeather,
            onChanged: p.weather
                ? (v) async {
                    await set('localWeather', v);
                    if (v && !p.realPosition) {
                      await set('realPosition', true);
                      if (!await ref.read(positionProvider.notifier).startReal() && context.mounted) {
                        say(context, 'The position is not available. Check the system settings');
                      }
                    }
                    unawaited(ref.read(weatherServiceProvider).refresh(force: true));
                  }
                : null,
          ),
          InkSwitch('Celsius', value: p.celsius, onChanged: (v) => set('celsius', v)),
        ]),
      ],
    );
  }
}

int _deg(double c, Prefs p) => (p.celsius ? c : c * 9 / 5 + 32).round();

String _hour(DateTime t, Prefs p) =>
    p.clock24 ? '${t.hour}'.padLeft(2, '0') : '${(t.hour + 11) % 12 + 1} ${t.hour < 12 ? 'am' : 'pm'}';

class _Now extends StatelessWidget {
  const _Now(this.wx, this.now, this.p, {required this.busy, required this.onRefresh});
  final Weather wx;
  final DateTime now;
  final Prefs p;
  final bool busy;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    Widget fact(IconData i, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 17, color: _white),
        const SizedBox(width: 5),
        Text(t, style: l.strong(14, _white)),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Positioned.fill(child: SkyView(wx.sky, night: wx.nightAt(now))),
          // Keeps white text readable on snow and fog.
          const Positioned.fill(child: ColoredBox(color: Color(0x33000000))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        wx.made ? 'Your own sky' : (wx.local ? 'Near you' : 'San Francisco'),
                        style: l.strong(16, _white),
                      ),
                    ),
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.6, color: _white),
                        ),
                      )
                    else if (onRefresh != null)
                      IconTap(Icons.refresh_sharp, 'Get the newest forecast', color: _white, onTap: onRefresh)
                    else
                      const Padding(
                        padding: EdgeInsets.fromLTRB(0, 11, 12, 11),
                        child: Tag('Simulated', color: _white, solid: true),
                      ),
                  ],
                ),
                Text('${_deg(wx.temp, p)}°', style: Type.state(88, _white).copyWith(height: 1.1)),
                Text(Weather.words(wx.code), style: l.title(27, _white)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    fact(Icons.thermostat_sharp, '${_deg(wx.lo, p)}° to ${_deg(wx.hi, p)}°'),
                    if (wx.wind != null)
                      fact(
                        Icons.air_sharp,
                        p.celsius ? '${wx.wind!.round()} km/h' : '${(wx.wind! / 1.609).round()} mph',
                      ),
                    if (wx.humidity != null) fact(Icons.water_drop_sharp, '${wx.humidity!.round()}%'),
                    if (wx.up != null) fact(Icons.wb_twilight_sharp, clockText(wx.up!, h24: p.clock24)),
                    if (wx.down != null) fact(Icons.nightlight_sharp, clockText(wx.down!, h24: p.clock24)),
                  ],
                ),
                if (!wx.made && now.difference(wx.at).inMinutes > 60)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('Forecast from ${ago(wx.at, now)} ago', style: l.small(13.5, _white)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The next day as one line, with the chance of rain below it.
class _Hours extends StatelessWidget {
  const _Hours(this.wx, this.p);
  final Weather wx;
  final Prefs p;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), h = wx.hours;
    final all = [for (final x in h) x.temp];
    final lo = all.reduce(math.min), hi = all.reduce(math.max);
    const step = 58.0;
    return Group([
      SizedBox(
        height: 158,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: SizedBox(
              width: step * h.length,
              child: CustomPaint(
                painter: _LinePainter(
                  [for (final t in all) hi == lo ? .5 : (t - lo) / (hi - lo)],
                  step,
                  l.accent,
                ),
                child: Row(
                  children: [
                    for (final (i, x) in h.indexed)
                      SizedBox(
                        width: step,
                        child: MergeSemantics(
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              Text(i == 0 ? 'Now' : _hour(x.at, p), maxLines: 1, style: l.small(13)),
                              const SizedBox(height: 5),
                              Icon(
                                skyIcon(x.code, night: wx.nightAt(x.at)),
                                size: 22,
                                color: l.text,
                                semanticLabel: Weather.words(x.code),
                              ),
                              const Spacer(),
                              Text('${_deg(x.temp, p)}°', style: l.strong(15)),
                              Text(
                                x.rain > 9 ? '${x.rain}%' : '',
                                style: l.strong(12, const Color(0xFF1E6FD9)),
                              ),
                              const SizedBox(height: 6),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.v, this.step, this.color);
  final List<double> v;
  final double step;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    Offset at(int i) => Offset((i + .5) * step, 108 - v[i] * 32);
    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = at(i - 1), b = at(i), m = (a.dx + b.dx) / 2;
      line.cubicTo(m, a.dy, m, b.dy, b.dx, b.dy);
    }
    c
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = color,
      )
      ..drawCircle(at(0), 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.v != v;
}

class _Days extends StatelessWidget {
  const _Days(this.wx, this.p);
  final Weather wx;
  final Prefs p;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), d = wx.days;
    final lo = d.map((x) => x.lo).reduce(math.min), hi = d.map((x) => x.hi).reduce(math.max);
    final span = math.max(.1, hi - lo);
    return Group([
      for (final (i, x) in d.indexed)
        MergeSemantics(
          child: SizedBox(
            height: 50,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      i == 0 ? 'Today' : weekdays[x.at.weekday - 1],
                      maxLines: 1,
                      style: l.strong(15.5),
                    ),
                  ),
                  Icon(
                    skyIcon(x.code, night: false),
                    size: 21,
                    color: l.text,
                    semanticLabel: Weather.words(x.code),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      x.rain > 9 ? '${x.rain}%' : '',
                      textAlign: TextAlign.center,
                      style: l.strong(12.5, const Color(0xFF1E6FD9)),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text('${_deg(x.lo, p)}°', textAlign: TextAlign.right, style: l.small(15)),
                  ),
                  const SizedBox(width: 10),
                  // Where this day lies between the coldest and the warmest.
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, box) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: l.raised,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Container(
                            height: 6,
                            margin: EdgeInsets.only(left: (x.lo - lo) / span * box.maxWidth),
                            width: math.max(8, (x.hi - x.lo) / span * box.maxWidth),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              gradient: const LinearGradient(colors: [Color(0xFF3C8EE0), Color(0xFFF2A32C)]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text('${_deg(x.hi, p)}°', textAlign: TextAlign.right, style: l.strong(15)),
                  ),
                ],
              ),
            ),
          ),
        ),
    ]);
  }
}

class _SkyChoice extends StatelessWidget {
  const _SkyChoice(this.sky, this.width, {required this.on, required this.onTap});

  /// Null is the real forecast.
  final Sky? sky;
  final double width;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context);
    final name = switch (sky) {
      null => 'Forecast',
      Sky.clear => 'Clear',
      Sky.partly => 'Broken',
      Sky.cloud => 'Overcast',
      Sky.fog => 'Fog',
      Sky.rain => 'Rain',
      Sky.snow => 'Snow',
      Sky.storm => 'Thunder',
    };
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: sky == null ? 'The real forecast' : '$name sky',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Container(
                height: 66,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: on ? l.accent : const Color(0x00000000), width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: sky == null
                      ? ColoredBox(
                          color: l.accent,
                          child: Center(child: Icon(Icons.public_sharp, size: 30, color: Look.on(l.accent))),
                        )
                      : SkyView(sky!, night: false, moving: false),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: on ? l.strong(13) : l.small(13, l.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
