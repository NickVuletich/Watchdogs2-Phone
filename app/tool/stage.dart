import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/content/vehicles.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/audio.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/photos.dart';
import 'package:halftone/core/services/prefs.dart';
import 'package:halftone/design/art.dart';
import 'package:halftone/main.dart' as app;
import 'package:halftone/shell/app.dart';
import 'package:halftone/shell/router.dart';
import 'package:material_ui/material_ui.dart';

/// For looking at screens in a simulator while designing. It opens the real app
/// on its own test save and follows the commands in a file on the Mac:
/// flutter run -t tool/stage.dart --dart-define=STAGE=/path/to/commands
///
/// Commands, one per line: "go /app/atlas", "seed", "photos /folder",
/// "deliver VEHICLE", "play TRACK", "pref KEY VALUE", "wait SECONDS",
/// "shot /file.png", "tap LABEL", "at X Y", "hold SECONDS LABEL", "drag X Y DX DY",
/// "perf SECONDS NAME" measures frames from now on and writes them next to the
/// command file, "pinch X Y FROM TO", "size WIDTH HEIGHT TOP BOTTOM" with the safe areas.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory('${Directory.systemTemp.path}/stage_save');
  runApp(_Frame(await app.boot(root)));
  const path = String.fromEnvironment('STAGE');
  if (path.isEmpty) return;
  final file = File(path);
  // Behind a locked screen a Mac sends no frames, so the tool makes its own.
  if (Platform.isMacOS) {
    Timer.periodic(const Duration(milliseconds: 33), (_) {
      final b = WidgetsBinding.instance;
      if (b.lifecycleState != AppLifecycleState.resumed) {
        b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }
      if (b.schedulerPhase != SchedulerPhase.idle) return;
      final now = Duration(microseconds: Timeline.now);
      b
        ..handleBeginFrame(now)
        ..handleDrawFrame();
    });
  }
  var busy = false;
  Timer.periodic(const Duration(milliseconds: 200), (_) async {
    if (busy || !file.existsSync()) return;
    busy = true;
    try {
      final lines = file.readAsLinesSync();
      file.deleteSync();
      for (final l in lines.where((l) => l.trim().isNotEmpty)) {
        await _do(l.trim());
      }
      File('$path.done').writeAsStringSync('ok');
    } on Object catch (e) {
      File('$path.done').writeAsStringSync('$e');
    }
    busy = false;
  });
}

final _picture = GlobalKey();
final _size = ValueNotifier<List<double>?>(null);

/// Gives the app the size of a phone, whatever the size of the window.
class _Frame extends StatelessWidget {
  const _Frame(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _size,
    builder: (context, s, _) {
      final view = MediaQuery.of(context), box = s == null ? view.size : Size(s[0], s[1]);
      final safe = s == null ? view.padding : EdgeInsets.only(top: s[2], bottom: s[3]);
      return Align(
        alignment: Alignment.topLeft,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: box.width,
          maxWidth: box.width,
          minHeight: box.height,
          maxHeight: box.height,
          child: MediaQuery(
            data: view.copyWith(size: box, padding: safe, viewPadding: safe),
            child: RepaintBoundary(key: _picture, child: child),
          ),
        ),
      );
    },
  );
}

/// The middle of the last control on screen with this name.
Offset _find(String name) {
  Offset? at;
  void look(Element e) {
    final w = e.widget;
    if (w is Offstage && w.offstage) return;
    final label = switch (w) {
      Semantics() => w.properties.label,
      Text() => w.data,
      _ => null,
    };
    if (label == name ||
        (name.endsWith('*') && (label ?? '').startsWith(name.substring(0, name.length - 1)))) {
      final r = e.renderObject;
      if (r is RenderBox && r.attached && r.hasSize) at = r.localToGlobal(r.size.center(Offset.zero));
    }
    e.visitChildren(look);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(look);
  return at ?? (throw StateError('nothing called $name'));
}

int _pointer = 100;

/// Moves one or two fingers along [paths].
Future<void> _touch(List<List<Offset>> paths, {int ms = 16, int rest = 0}) async {
  final ids = [for (final _ in paths) _pointer++];
  final clock = Stopwatch()..start();
  void send(PointerEvent e) => GestureBinding.instance.handlePointerEvent(e);
  for (final (i, p) in paths.indexed) {
    send(PointerDownEvent(pointer: ids[i], position: p.first, timeStamp: clock.elapsed));
  }
  for (var k = 1; k < paths.first.length; k++) {
    await Future<void>.delayed(Duration(milliseconds: ms));
    for (final (i, p) in paths.indexed) {
      send(
        PointerMoveEvent(pointer: ids[i], position: p[k], delta: p[k] - p[k - 1], timeStamp: clock.elapsed),
      );
    }
  }
  await Future<void>.delayed(Duration(milliseconds: rest));
  for (final (i, p) in paths.indexed) {
    send(PointerUpEvent(pointer: ids[i], position: p.last, timeStamp: clock.elapsed));
  }
}

List<Offset> _line(Offset a, Offset b, [int n = 20]) => [
  for (var i = 0; i <= n; i++) Offset.lerp(a, b, i / n)!,
];

ProviderContainer get _c {
  Element? found;
  void look(Element e) => found != null ? null : (e.widget is PhoneApp ? found = e : e.visitChildren(look));
  WidgetsBinding.instance.rootElement!.visitChildren(look);
  return ProviderScope.containerOf(found!);
}

Future<void> _do(String line) async {
  final c = _c, at = line.indexOf(' ');
  final verb = at < 0 ? line : line.substring(0, at), rest = at < 0 ? '' : line.substring(at + 1);
  final g = c.read(worldProvider.notifier);
  switch (verb) {
    case 'go':
      c.read(routerProvider).go(rest);
    case 'pref':
      final [k, v] = rest.split(' ');
      final Object value = v == 'true' ? true : (v == 'false' ? false : (num.tryParse(v) ?? v));
      await c.read(prefsProvider.notifier).set(k, value);
    case 'seed':
      await c.read(prefsProvider.notifier).set('intro', true);
      await g.perform(
        const Draft(Ev.testGrant, {
          'reward': {'scrip': 9000, 'signal': 2400, 'points': 14},
        }),
      );
      for (final a in catalogue) {
        if (!g.world.isInstalled(a.id)) await g.install(a);
      }
    case 'photos':
      for (final f in Directory(rest).listSync().whereType<File>()) {
        await c.read(photoServiceProvider).add(f.readAsBytesSync(), Lens.none, scene: true);
      }
    // Made-up people, so the pages of Contacts and playlists have something on them.
    case 'people':
      final book = c.read(docsProvider('contacts').notifier);
      for (final (i, (name, phone, note, star)) in const [
        ('Ada Lindqvist', '+1 415 555 0100', 'Borrowed my ladder', true),
        ('Bram Osei', '+1 415 555 0134', 'Climbing on Thursdays', false),
        ('Beatriz Lang', '+1 628 555 0177', '', false),
        ('Joon Park', '+1 415 555 0112', 'Plays bass', true),
        ('Mina Farrow', '', 'Lives above the bakery', false),
        ('Theo Vance', '+1 510 555 0199', '', true),
      ].indexed) {
        await book.put('demo$i', {
          'name': name,
          'phone': phone,
          'email': i.isEven ? '${name.split(' ').first.toLowerCase()}@example.com' : '',
          'note': note,
          'favourite': star,
        });
      }
      final lists = c.read(docsProvider('playlists').notifier);
      await lists.put('demo_a', {
        'name': 'Night shift',
        'tracks': ['static_bloom', 'night_print', 'paper_tiger', 'halflight'],
      });
      await lists.put('demo_b', {
        'name': 'Walk home',
        'tracks': ['last_ferry', 'fog_signal'],
      });
    case 'deliver':
      await g.requestDelivery(vehicleById[rest]!, dest: 'ferry', lat: 37.7955, lon: -122.3937);
    case 'wait':
      await Future<void>.delayed(Duration(milliseconds: (double.parse(rest) * 1000).round()));
    case 'size':
      _size.value = [for (final n in rest.split(' ')) double.parse(n)];
    case 'shot':
      final b = _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await b.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(rest).writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    case 'perf':
      final i = rest.indexOf(' '), name = rest.substring(i + 1), seen = <FrameTiming>[];
      void note(List<FrameTiming> t) => seen.addAll(t);
      SchedulerBinding.instance.addTimingsCallback(note);
      Timer(Duration(milliseconds: (double.parse(rest.substring(0, i)) * 1000).round()), () {
        SchedulerBinding.instance.removeTimingsCallback(note);
        String ms(Iterable<Duration> d) {
          final l = [for (final x in d) x.inMicroseconds / 1000]..sort();
          if (l.isEmpty) return 'none';
          String at(double q) => l[((l.length - 1) * q).round()].toStringAsFixed(1);
          return '${at(.5)} / ${at(.9)} / ${at(1)}';
        }

        File('${const String.fromEnvironment('STAGE')}.perf').writeAsStringSync(
          '$name: ${seen.length} frames, build ${ms(seen.map((t) => t.buildDuration))}, '
          'raster ${ms(seen.map((t) => t.rasterDuration))}\n',
          mode: FileMode.append,
        );
      });
    case 'tap':
      final p = _find(rest);
      await _touch([
        [p],
      ], rest: 60);
    case 'at':
      final [x, y] = [for (final n in rest.split(' ')) double.parse(n)];
      await _touch([
        [Offset(x, y)],
      ], rest: 60);
    case 'hold':
      final [s, ...name] = rest.split(' ');
      final p = _find(name.join(' '));
      await _touch([
        [p],
      ], rest: (double.parse(s) * 1000).round());
    case 'drag':
      final [x, y, dx, dy] = [for (final n in rest.split(' ')) double.parse(n)];
      await _touch([_line(Offset(x, y), Offset(x + dx, y + dy))]);
    case 'pinch':
      final [x, y, a, b] = [for (final n in rest.split(' ')) double.parse(n)];
      await _touch([
        _line(Offset(x - a / 2, y), Offset(x - b / 2, y)),
        _line(Offset(x + a / 2, y), Offset(x + b / 2, y)),
      ]);
    case 'play':
      await c.read(playerProvider.notifier).playAll([rest]);
  }
}
