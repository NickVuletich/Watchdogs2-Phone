import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/film/editor.dart';
import 'package:halftone/apps/film/film.dart';
import 'package:halftone/apps/film/plan.dart';
import 'package:halftone/core/services/filmmaker.dart';
import 'package:halftone/core/services/photos.dart';
import 'package:halftone/design/art.dart';
import 'package:halftone/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../test/phone.dart';

class _QuietScore implements Score {
  String? now;
  @override
  Future<void> play(String asset, Duration from) async => now = asset;
  @override
  Future<void> stop() async => now = null;
}

/// Counts what it is given, and leaves a file like the phone would.
class _Maker extends Filmmaker {
  final frames = <int>[];
  int bytes = 0, bright = 0;
  File? to;
  String? music;
  bool cancelled = false;
  @override
  bool get here => true;
  @override
  Future<bool> start(File to, int width, int height, int rate) async {
    this.to = to;
    bytes = width * height * 4;
    frames.clear();
    return width.isEven && height.isEven;
  }

  @override
  Future<bool> frame(int n, Uint8List pixels) async {
    if (pixels.length != bytes) return false;
    if (pixels.any((v) => v > 90 && v < 255)) bright++;
    frames.add(n);
    return true;
  }

  @override
  Future<bool> finish({String? asset}) async {
    music = asset;
    to!.writeAsBytesSync([1]);
    return true;
  }

  @override
  Future<void> cancel() async => cancelled = true;
}

void main() {
  test('the times of a film fit together', () {
    final f = Film(
      id: 'f',
      at: DateTime(2026),
      title: 'T',
      credit: 'C',
      shots: const [Shot('a', seconds: 2), Shot('b', seconds: 1.2), Shot('c', seconds: 3)],
    );
    expect(f.startOf(1), closeTo(1.4, .001));
    expect(f.startOf(2), closeTo(2, .001));
    expect(f.seconds, closeTo(7, .001));
    expect(f.on(0).single.shot, 0);
    expect([for (final s in f.on(1.6)) s.shot], [0, 1]);
    expect(f.shotAt(4), 2);
    final back = Film.of('f', f.toJson());
    expect('${back.toJson()}', '${f.toJson()}');
    for (final s in styles) {
      expect(s.on(f).seconds, greaterThan(3), reason: s.label);
    }
  });

  testWidgets('from photos to a video', (t) async {
    final maker = _Maker(), score = _QuietScore();
    final p = await Phone.start(
      t,
      more: [
        filmmakerProvider.overrideWithValue(maker),
        scoreProvider.overrideWithValue(score),
        filmScaleProvider.overrideWithValue(.1),
      ],
    );
    await p.open('/app/film');
    await p.shot('film_empty');
    for (final (i, name) in const ['alamo', 'cablecar', 'coit', 'conservatory'].indexed) {
      final bytes = File('assets/art/places/$name.webp').readAsBytesSync();
      unawaited(p.container.read(photoServiceProvider).add(bytes, Lens.none, scene: true));
      for (var n = 0; n < 80 && p.container.read(photosProvider).length <= i; n++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump();
      }
      expect(p.container.read(photosProvider), hasLength(i + 1));
    }
    await p.settle(1500);
    await p.tap(find.bySemanticsLabel(RegExp('^New film')));
    await p.settle(900);
    for (var i = 1; i <= 4; i++) {
      await p.tap(find.bySemanticsLabel('Photo $i'));
    }
    await p.shot('film_pick');
    await p.tap('Use 4 photos');
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await p.settle(200);
    }
    await p.shot('film_edit');
    Film film() => p.container.read(filmsProvider).single;
    expect(film().shots, hasLength(4));
    // A style plays at once, with its music.
    await p.tap('Press run');
    expect(score.now, 'assets/music/night_print.m4a');
    for (var i = 0; i < 21; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await p.shot('film_dots');
    await p.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Pause'));
    expect(score.now, isNull);
    await p.tap('Shot');
    await t.enterText(find.byType(EditableText), 'Down by the water');
    t.view.viewInsets = const FakeViewPadding(bottom: 672);
    await p.settle();
    await p.shot('film_typing');
    t.view.viewInsets = FakeViewPadding.zero;
    FocusManager.instance.primaryFocus?.unfocus();
    await p.settle();
    await p.tap('Closer');
    await p.settle(600);
    await p.shot('film_shot');
    await p.tap('Film');
    await t.enterText(find.byType(EditableText).first, 'One long day');
    FocusManager.instance.primaryFocus?.unfocus();
    await p.settle();
    await p.tap('Square');
    await p.settle(600);
    await p.shot('film_film');
    expect((film().title, film().shape, film().made), ('One long day', Shape.square, false));

    final want = (film().seconds * 30).round();
    await p.tap('Make the video');
    for (var i = 0; i < 4000 && p.world.films == 0; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(const Duration(milliseconds: 4));
      if (i == 60) await p.shot('film_busy');
    }
    await p.settle(600);
    expect(maker.frames, [for (var i = 0; i < want; i++) i]);
    expect(maker.bright, greaterThan(want * .7), reason: 'the pictures are in it');
    expect(maker.music, 'assets/music/night_print.m4a');
    expect((p.world.films, film().made), (1, true));
    expect(find.text('Save to Photos'), findsOneWidget);
    await p.shot('film_ready');
    // A change makes the video old.
    await p.tap('Wide');
    await p.settle(600);
    expect(film().made, isFalse);
    expect(find.text('Make the video'), findsOneWidget);
    await p.tap('Back');
    await p.shot('film_shelf');
    await p.tap(find.bySemanticsLabel(RegExp('^Open One long day')));
    await p.shot('film_again');
    await p.tap(find.byWidgetPredicate((w) => w is IconTap && w.name == 'Delete the film'));
    await p.hold(find.byType(HoldButton));
    await p.settle(600);
    expect(p.container.read(filmsProvider), isEmpty);
    expect(maker.to!.existsSync(), isFalse);
  });

  testWidgets('every way from shot to shot draws', (t) async {
    // A sheet of all joins in the middle of the change, for the eye.
    await t.runAsync(() async {
      Future<ui.Image> flat(Color c) async {
        final r = ui.PictureRecorder();
        Canvas(r).drawPaint(Paint()..color = c);
        return r.endRecording().toImage(60, 80);
      }

      final a = await flat(const Color(0xFFFF0000)), b = await flat(const Color(0xFF0000FF));
      for (final j in Join.values) {
        final f = Film(id: 'f', at: DateTime(2026), title: '', join: j, shots: const [Shot('a'), Shot('b')]);
        final r = ui.PictureRecorder();
        paintPictures(
          Canvas(r),
          const Size(90, 160),
          f,
          f.startOf(1) + j.seconds / 2,
          (id) => id == 'a' ? a : b,
        );
        final data = (await (await r.endRecording().toImage(90, 160)).toByteData())!.buffer.asUint8List();
        var red = 0, blue = 0;
        for (var i = 0; i < data.length; i += 4) {
          if (data[i] > 60) red++;
          if (data[i + 2] > 60) blue++;
        }
        expect(blue, greaterThan(1000), reason: j.label);
        expect(red, j == Join.cut ? 0 : greaterThan(1000), reason: j.label);
      }
    });
  });
}
