import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:camera/camera.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:halftone/apps/deck/listen.dart';
import 'package:halftone/core/data/db.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/model/world.dart';
import 'package:halftone/core/services/audio.dart';
import 'package:halftone/core/services/camera.dart';
import 'package:halftone/core/services/clockwork.dart';
import 'package:halftone/core/services/files.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/design/art.dart';
import 'package:halftone/design/city_map.dart';
import 'package:halftone/design/icons.dart';
import 'package:halftone/shell/app.dart';
import 'package:halftone/shell/router.dart';
import 'package:material_ui/material_ui.dart';

/// The whole app on a pretend iPhone, with a clock the test controls.
class Phone {
  Phone._(this.t, this._key, this._now, this.root);
  final WidgetTester t;
  final GlobalKey _key;
  final List<DateTime> _now;
  final Directory root;

  static bool _fonts = false;

  static Future<Phone> start(
    WidgetTester t, {
    Size size = const Size(440, 956),
    double top = 62,
    double bottom = 34,
    DateTime? at,
    List<GameEvent> events = const [],
    Map<String, Map<String, Json>> docs = const {},
    AudioEngine? audio,
    List<CameraDescription> cameras = const [],
    List<Override> more = const [],
    Mic? mic,
  }) async {
    CityMap.plain = true;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final root = Directory.systemTemp.createTempSync('phone');
    await t.runAsync(() async {
      if (!_fonts) {
        _fonts = true;
        final list = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
        for (final f in list.cast<Map<String, Object?>>()) {
          final loader = FontLoader(f['family']! as String);
          for (final a in (f['fonts']! as List).cast<Map<String, Object?>>()) {
            loader.addFont(rootBundle.load(a['asset']! as String));
          }
          await loader.load();
        }
        await Shaders.load();
      }
    });
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = FakeViewPadding(top: top * 2, bottom: bottom * 2);
    t.view.viewPadding = FakeViewPadding(top: top * 2, bottom: bottom * 2);
    addTearDown(t.view.reset);
    addTearDown(() => root.deleteSync(recursive: true));

    // The phone says when a charger goes in. Nothing does in a test.
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/charging'),
      (_) async => null,
    );

    final now = [at ?? DateTime(2026, 6, 1, 21, 41)];
    final store = Store.memory();
    final key = GlobalKey();
    final weather = {
      'temp': 14.2, 'code': 2, 'day': false, 'hi': 18.0, 'lo': 11.0, 'hi2': 21.0, 'lo2': 12.0, //
      'code2': 0, 'at': now.first.millisecondsSinceEpoch, 'local': false,
    };
    final saved = {
      'weather': {'last': weather},
      'prefs': {
        'main': <String, Object?>{'motion': 'calm', 'intro': true},
      },
      ...docs,
    };
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          storeProvider.overrideWithValue(store),
          bootProvider.overrideWithValue(Boot(events, saved)),
          clockProvider.overrideWithValue(() => now.first),
          filesProvider.overrideWithValue(Files(root)),
          camerasProvider.overrideWithValue(() async => cameras),
          engineProvider.overrideWithValue(audio ?? SilentAudio()),
          bellProvider.overrideWithValue(QuietBell()),
          if (mic != null) micProvider.overrideWithValue(mic),
          ...more,
        ],
        child: RepaintBoundary(key: key, child: const PhoneApp()),
      ),
    );
    // Pictures load outside the pretend clock.
    await t.runAsync(() => loadPictures(key.currentContext!));
    final phone = Phone._(t, key, now, root);
    await phone.settle();
    return phone;
  }

  ProviderContainer get container => ProviderScope.containerOf(_key.currentContext!);
  Game get game => container.read(worldProvider.notifier);
  World get world => game.world;
  GoRouter get router => container.read(routerProvider);

  /// Lets saves, transitions and short animations finish.
  Future<void> settle([int ms = 900]) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(Duration(milliseconds: ms ~/ 6));
    }
  }

  Future<void> wait(Duration d) async {
    _now[0] = _now.first.add(d);
    await t.pump(const Duration(seconds: 1));
    await settle();
  }

  Future<void> open(String route) async {
    router.go(route);
    await settle();
  }

  Future<void> tap(Object what) async {
    final f = what is Finder ? what : find.text(what as String);
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await settle();
  }

  Future<void> hold(Finder f) async {
    await t.ensureVisible(f.first);
    await t.pump();
    final g = await t.startGesture(t.getCenter(f.first));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 1100));
    await g.up();
    await settle();
  }

  Future<void> shot(String name) async {
    await t.runAsync(() async {
      final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final f = File('build/shots/$name.png')..createSync(recursive: true);
      f.writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
}

class QuietBell implements Bell {
  String? now;
  @override
  Future<void> ring(String tone) async => now = tone;
  @override
  Future<void> stop() async => now = null;
}

/// Plays nothing, but behaves like a player. Tests move it with [at] and [end].
class SilentAudio implements AudioEngine {
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _ended = StreamController<void>.broadcast(sync: true);
  final loaded = <String>[];

  /// Set to make loading take until it completes.
  Completer<void>? slow;

  /// Everything the player asked for, in order.
  final calls = <String>[];

  void at(Duration d) => _position.add(d);
  void end() => _ended.add(null);

  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get length => const Stream.empty();
  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<void> get ended => _ended.stream;
  @override
  Future<void> load(Track t) async {
    calls.add('load ${t.id}');
    loaded.add(t.id);
    await slow?.future;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration d) async {
    calls.add('seek ${d.inSeconds}');
    _position.add(d);
  }

  @override
  Future<void> dispose() async {}
}
