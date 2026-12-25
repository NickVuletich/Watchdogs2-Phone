import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/content/tracks.dart';
import '../../core/model/events.dart';
import '../../core/services/audio.dart';
import '../../core/services/files.dart';
import '../../core/services/filmmaker.dart';
import '../../core/services/game.dart';
import '../../core/services/photos.dart';
import '../../core/services/prefs.dart';
import '../../design/art.dart';
import '../../design/lens_strip.dart';
import '../../design/look.dart';
import '../../design/widgets.dart';
import 'film.dart';
import 'make.dart';
import 'plan.dart';

const _ink = Color(0xFF1C1713), _paper = Color(0xFFFFFBF2);

/// The cutting table: the picture on top, the strip of shots, and what can be
/// changed about them.
class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, required this.film});
  final Film film;
  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_frame);
  late Film _f = widget.film;
  final _pictures = <String, ui.Image>{};
  final _asked = <String>{};
  double _t = 0;
  Duration _last = Duration.zero;
  bool _playing = false;
  int _tab = 0, _shot = 0;
  Making? _making;
  double _done = 0;
  late Score _score;
  Timer? _later;
  late final Docs _docs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _docs = ref.read(docsProvider('films').notifier);
    ref.listenManual(scoreProvider, (_, s) => _score = s, fireImmediately: true);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    if (_later?.isActive ?? false) {
      _later!.cancel();
      unawaited(Future(() => _docs.put(_f.id, _f.toJson())));
    }
    _making?.stop();
    for (final p in _pictures.values) {
      p.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _pause();
      // Nothing can be drawn while the app is away.
      _making?.stop();
    }
  }

  Photo? _photo(String id) => ref.read(photosProvider).where((p) => p.id == id).firstOrNull;

  void _load() {
    for (final s in _f.shots) {
      final p = _photo(s.photo);
      if (p == null || !_asked.add(s.photo)) continue;
      unawaited(() async {
        try {
          final i = await decode(ref.read(filesProvider).of(p), 1000);
          if (!mounted) return i.dispose();
          setState(() => _pictures[s.photo] = i);
        } on Object {
          // The strip shows an empty frame for it.
        }
      }());
    }
  }

  void _change(Film f, {bool keep = false}) {
    setState(() {
      _f = f.copy(made: keep && f.made);
      _shot = _shot.clamp(0, math.max(0, _f.shots.length - 1));
      _t = _t.clamp(0, math.max(0, _f.seconds - .01));
    });
    _load();
    // Not at every letter that is typed.
    _later?.cancel();
    _later = Timer(const Duration(milliseconds: 400), () => unawaited(_docs.put(_f.id, _f.toJson())));
  }

  void _play() {
    if (_f.shots.isEmpty) return;
    ref.tick();
    if (_t >= _f.seconds - .05) _t = 0;
    unawaited(ref.read(playerProvider.notifier).pause());
    if (_f.music case final m?) {
      unawaited(_score.play('assets/music/$m.m4a', Duration(milliseconds: (_t * 1000).round())));
    }
    _last = Duration.zero;
    unawaited(_ticker.start());
    setState(() => _playing = true);
  }

  void _pause() {
    if (!_playing) return;
    _ticker.stop();
    unawaited(_score.stop());
    setState(() => _playing = false);
  }

  void _frame(Duration at) {
    final dt = _last == Duration.zero ? 0.0 : (at - _last).inMicroseconds / 1e6;
    _last = at;
    setState(() {
      _t += dt;
      _shot = _f.shotAt(_t);
    });
    if (_t >= _f.seconds) {
      _pause();
      setState(() => _t = 0);
    }
  }

  void _seek(double t) {
    _pause();
    setState(() {
      _t = t.clamp(0, math.max(0, _f.seconds - .01));
      _shot = _f.shotAt(_t);
    });
  }

  File get _file => ref.read(filesProvider).film('${_f.id}.mp4');

  Future<void> _make() async {
    _pause();
    final maker = ref.read(filmmakerProvider);
    if (!maker.here) return say(context, 'Videos can be written on an iPhone only');
    final files = ref.read(filesProvider);
    final m = Making(
      _f.copy(
        shots: [
          for (final s in _f.shots)
            if (_photo(s.photo) != null) s,
        ],
      ),
      maker,
      Inks.all[ref.read(prefsProvider).inks.clamp(0, Inks.all.length - 1)],
      (id) => files.of(_photo(id)!),
      _file,
      scale: ref.read(filmScaleProvider),
    );
    setState(() {
      _making = m;
      _done = 0;
    });
    final ok = await m.run((d) {
      if (mounted) {
        setState(() {
          _done = d;
          _t = d * _f.seconds;
        });
      }
    });
    if (!mounted) return;
    setState(() {
      _making = null;
      _t = 0;
    });
    if (!ok) return say(context, 'The video was not finished');
    _change(_f.copy(made: true), keep: true);
    ref.well();
    // Paid once for every film, however often it is made again.
    await ref
        .read(worldProvider.notifier)
        .perform(
          Draft(Ev.filmMade, {
            'film': _f.id,
            'title': _f.title,
            'seconds': _f.seconds.round(),
            'reward': const Reward(signal: 10, scrip: 15).toJson(),
          }, 'film_${_f.id}'),
        );
  }

  Future<void> _keep() async {
    try {
      if (!await Gal.requestPermission()) {
        if (mounted) say(context, 'Photos are not allowed. You can change that in the system settings');
        return;
      }
      await Gal.putVideo(_file.path);
      if (mounted) say(context, 'Saved to your photo library');
    } on Object {
      if (mounted) say(context, 'The photo library did not accept it');
    }
  }

  Future<void> _share() async {
    final box = context.findRenderObject()! as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(_file.path)],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & Size(box.size.width, 80),
        ),
      );
    } on Object {
      if (mounted) say(context, 'Sharing is not available here');
    }
  }

  Future<void> _delete() async {
    final yes = await confirm(
      context,
      'Delete this film?',
      'The cut and the video in Halftone go away. Your photos stay, and so does a video in your photo library.',
      'Delete',
    );
    if (!yes || !mounted) return;
    _later?.cancel();
    if (_file.existsSync()) _file.deleteSync();
    context.go('/app/film');
    await _docs.remove(_f.id);
  }

  @override
  Widget build(BuildContext context) {
    final l = Look.of(context), ready = _f.made && _file.existsSync();
    if (_f.shots.isEmpty) {
      return AppPage(
        title: 'Director',
        child: Empty(
          'No shots left',
          'Add photos to go on, or delete the film.',
          action: 'Add photos',
          onAction: () => unawaited(_add()),
        ),
      );
    }
    return ColoredBox(
      color: l.ground,
      child: LayoutBuilder(
        builder: (context, box) {
          // While somebody writes, the keyboard takes half of the screen.
          final typing = View.of(context).viewInsets.bottom > 0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: typing
                    ? math.min(box.maxHeight * .4, 190.0)
                    : (box.maxHeight * .46).clamp(190.0, 470.0),
                child: _screen(l),
              ),
              if (!typing) _strip(l),
              if (_making != null)
                Expanded(child: _busy(l))
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 4, 12, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkTabs(
                          const ['Style', 'Shot', 'Film'],
                          value: _tab,
                          onChanged: (t) => setState(() => _tab = t),
                        ),
                      ),
                      IconTap(
                        Icons.delete_outline_sharp,
                        'Delete the film',
                        onTap: () => unawaited(_delete()),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(_tab),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: switch (_tab) {
                        0 => _styles(l),
                        1 => _shotTools(l),
                        _ => _filmTools(l),
                      },
                    ),
                  ),
                ),
                if (!typing)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: ready
                        ? Row(
                            children: [
                              Expanded(
                                child: InkButton(
                                  'Save to Photos',
                                  wide: true,
                                  onTap: () => unawaited(_keep()),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkButton(
                                  'Share',
                                  icon: Icons.ios_share_sharp,
                                  wide: true,
                                  quiet: true,
                                  onTap: () => unawaited(_share()),
                                ),
                              ),
                            ],
                          )
                        : InkButton(
                            'Make the video',
                            icon: Icons.movie_creation_sharp,
                            wide: true,
                            onTap: () => unawaited(_make()),
                          ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _screen(Look l) => ColoredBox(
    color: _ink,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: AspectRatio(
          aspectRatio: _f.shape.aspect,
          child: Semantics(
            container: true,
            button: true,
            label: _playing ? 'Pause' : 'Play the film',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: _making != null ? null : (_playing ? _pause : _play),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRect(
                    child: Filtered(
                      _f.lens,
                      Inks.all[ref.watch(prefsProvider).inks.clamp(0, Inks.all.length - 1)],
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: PicturesPainter(_f, _t, (id) => _pictures[id]),
                      ),
                    ),
                  ),
                  ClipRect(child: CustomPaint(painter: WordsPainter(_f, _t))),
                  if (!_playing && _making == null)
                    Align(
                      alignment: const Alignment(.9, .94),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: l.accent),
                        child: const Icon(Icons.play_arrow_sharp, size: 34, color: _paper),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// The shots as wide as they are long, with the playhead over them.
  Widget _strip(Look l) => ColoredBox(
    color: _ink,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 58,
              child: LayoutBuilder(
                builder: (_, box) {
                  final all = _f.seconds, w = box.maxWidth;
                  return Semantics(
                    container: true,
                    label: 'Time in the film',
                    value: '${_t.toStringAsFixed(1)} of ${all.toStringAsFixed(1)} seconds',
                    increasedValue: 'forward',
                    decreasedValue: 'back',
                    onIncrease: () => _seek(_t + 1),
                    onDecrease: () => _seek(_t - 1),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: _making != null ? null : (d) => _seek(d.localPosition.dx / w * all),
                      onHorizontalDragUpdate: _making != null
                          ? null
                          : (d) => _seek(d.localPosition.dx / w * all),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (final (i, s) in _f.shots.indexed)
                            Positioned(
                              left: _f.startOf(i) / all * w,
                              width: math.max(
                                2,
                                ((i + 1 < _f.shots.length ? _f.startOf(i + 1) : _f.picturesTime) -
                                            _f.startOf(i)) /
                                        all *
                                        w -
                                    2,
                              ),
                              top: 0,
                              bottom: 0,
                              child: Container(
                                foregroundDecoration: BoxDecoration(
                                  border: Border.all(
                                    color: i == _shot ? l.accent : const Color(0x00000000),
                                    width: 4,
                                  ),
                                ),
                                color: const Color(0xFF3A322A),
                                child: _pictures[s.photo] == null
                                    ? null
                                    : RawImage(image: _pictures[s.photo], fit: BoxFit.cover),
                              ),
                            ),
                          if (_f.credit.isNotEmpty)
                            Positioned(
                              left: _f.picturesTime / all * w,
                              right: 0,
                              top: 0,
                              bottom: 0,
                              child: const ColoredBox(
                                color: Color(0xFF000000),
                                child: Icon(Icons.short_text_sharp, color: _paper, size: 20),
                              ),
                            ),
                          Positioned(
                            left: (_t / all * w - 2).clamp(0, w - 4),
                            width: 4,
                            top: -5,
                            bottom: -5,
                            child: const ColoredBox(color: _paper),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconTap(
            Icons.add_photo_alternate_sharp,
            'Add photos',
            color: _paper,
            size: 30,
            onTap: _making != null ? null : () => unawaited(_add()),
          ),
        ],
      ),
    ),
  );

  Future<void> _add() async {
    _pause();
    final room = 24 - _f.shots.length;
    if (room <= 0) return say(context, 'A film has 24 shots at most');
    final ids = await pickShots(context, ref, most: room);
    if (ids == null || !mounted) return;
    final long = _f.shots.isEmpty ? 2.5 : _f.shots.last.seconds;
    _change(
      _f.copy(
        shots: [
          ..._f.shots,
          for (final (i, id) in ids.indexed)
            Shot(id, seconds: long, move: Move.values[1 + (i + _f.shots.length) % 5]),
        ],
      ),
    );
  }

  Widget _busy(Look l) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${(_done * 100).round()}%', style: l.title(72)),
        const SizedBox(height: 8),
        Meter(_done, height: 12, label: 'Video written'),
        const SizedBox(height: 14),
        Text(
          _done >= 1
              ? 'Adding the music'
              : 'Writing ${_f.shape.width} by ${_f.shape.height} at $rate pictures a second. Keep Halftone open.',
          style: l.body(16),
        ),
        const Spacer(),
        InkButton('Stop', quiet: true, wide: true, onTap: () => _making?.stop()),
      ],
    ),
  );

  List<Widget> _styles(Look l) => [
    for (final s in styles)
      () {
        final on = _f.join == s.join && _f.lens == s.lens && _f.music == s.music;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            selected: on,
            child: Panel(
              color: on ? _ink : null,
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
              onTap: () {
                _change(s.on(_f));
                _seek(0);
                _play();
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.label, style: l.title(23, on ? _paper : null)),
                        Text(s.about, style: l.small(15, on ? const Color(0xFFE4D8C2) : null)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    on ? Icons.replay_sharp : Icons.play_arrow_sharp,
                    color: on ? _paper : l.accent,
                    size: 28,
                  ),
                ],
              ),
            ),
          ),
        );
      }(),
  ];

  Widget _label(Look l, String text, {double top = 18}) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 8),
    child: Semantics(header: true, child: Text(text, style: l.strong(16))),
  );

  Widget _choices<T>(List<T> all, T now, String Function(T) name, ValueChanged<T> pick) => Wrap(
    spacing: 7,
    runSpacing: 7,
    children: [
      for (final v in all)
        Semantics(
          selected: v == now,
          child: InkButton(name(v), quiet: v != now, onTap: () => pick(v)),
        ),
    ],
  );

  List<Widget> _shotTools(Look l) {
    final i = _shot, s = _f.shots[i];
    void set(Shot to) => _change(_f.copy(shots: [..._f.shots]..[i] = to));
    void go(int by) {
      final list = [..._f.shots], moved = list.removeAt(i);
      list.insert(i + by, moved);
      _shot = i + by;
      _change(_f.copy(shots: list));
      _seek(_f.startOf(i + by) + .01);
    }

    return [
      Row(
        children: [
          Expanded(child: Text('Shot ${i + 1} of ${_f.shots.length}', style: l.title(25))),
          IconTap(Icons.chevron_left_sharp, 'Move earlier', size: 30, onTap: i == 0 ? null : () => go(-1)),
          IconTap(
            Icons.chevron_right_sharp,
            'Move later',
            size: 30,
            onTap: i == _f.shots.length - 1 ? null : () => go(1),
          ),
          IconTap(
            Icons.close_sharp,
            'Remove the shot',
            onTap: () => _change(_f.copy(shots: [..._f.shots]..removeAt(i))),
          ),
        ],
      ),
      _label(l, 'Words on it', top: 8),
      TextFormField(
        key: ValueKey('${_f.id}$i${s.photo}'),
        initialValue: s.words,
        maxLength: 90,
        style: l.body(17),
        decoration: inkField(context, 'What the picture does not say').copyWith(counterText: ''),
        onChanged: (v) => set(s.copy(words: v.trim())),
      ),
      _label(l, 'Seconds'),
      _choices<double>(
        const [1.2, 2, 2.5, 3.5, 5],
        s.seconds,
        (v) => v == v.roundToDouble() ? '${v.round()}' : '$v',
        (v) => set(s.copy(seconds: v)),
      ),
      _label(l, 'Movement'),
      _choices(Move.values, s.move, (m) => m.label, (m) => set(s.copy(move: m))),
    ];
  }

  List<Widget> _filmTools(Look l) => [
    _label(l, 'Title', top: 0),
    TextFormField(
      initialValue: _f.title,
      maxLength: 50,
      style: l.body(17),
      decoration: inkField(context, 'No title').copyWith(counterText: ''),
      onChanged: (v) => _change(_f.copy(title: v.trim())),
    ),
    _label(l, 'Directed by'),
    TextFormField(
      initialValue: _f.credit,
      maxLength: 40,
      style: l.body(17),
      decoration: inkField(context, 'No end card').copyWith(counterText: ''),
      onChanged: (v) => _change(_f.copy(credit: v.trim())),
    ),
    _label(l, 'Shape'),
    _choices(Shape.values, _f.shape, (s) => s.label, (s) => _change(_f.copy(shape: s))),
    _label(l, 'Between the shots'),
    _choices(Join.values, _f.join, (j) => j.label, (j) => _change(_f.copy(join: j))),
    _label(l, 'Filter'),
    _choices(Lens.values, _f.lens, (v) => v.label, (v) => _change(_f.copy(lens: v))),
    _label(l, 'Music'),
    _choices<String?>(
      [null, for (final b in bundledTracks) b.id],
      _f.music,
      trackName,
      (m) => _change(_f.copy(music: () => m)),
    ),
    const SizedBox(height: 10),
    Text('The music is made for Halftone, so a film with it can be shown anywhere.', style: l.small(14.5)),
  ];
}

/// Smaller videos for tests.
final filmScaleProvider = Provider<double>((_) => 1);
