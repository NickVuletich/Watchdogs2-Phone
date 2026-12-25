import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/cam/cam.dart';
import 'package:halftone/apps/deck/listen.dart';
import 'package:halftone/core/content/catalogue.dart';
import 'package:halftone/core/model/events.dart';
import 'package:halftone/core/services/actions.dart';
import 'package:halftone/core/services/audio.dart';
import 'package:halftone/core/services/game.dart';
import 'package:halftone/core/services/net.dart';
import 'package:halftone/core/services/photos.dart';
import 'package:halftone/design/art.dart';
import 'package:halftone/design/develop.dart';
import 'package:halftone/design/lens_strip.dart';
import 'package:halftone/design/widgets.dart';

import 'phone.dart';

const _money = Draft(Ev.sceneRun, {
  'reward': {'scrip': 3000},
});

class _FileMic implements Mic {
  _FileMic(this.pcm);
  final Uint8List pcm;
  @override
  Future<Stream<Uint8List>?> open() async => Stream.fromIterable([
    for (var i = 0; i < pcm.length; i += 8820) pcm.sublist(i, i + 8820 > pcm.length ? pcm.length : i + 8820),
  ]);
  @override
  Future<void> close() async {}
}

class _NoMic implements Mic {
  @override
  Future<Stream<Uint8List>?> open() async => null;
  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('take, filter, favourite and delete a photo', (t) async {
    final p = await Phone.start(t);
    await p.open('/app/cam?lens=halftone');
    await p.shot('cam');
    Future<void> shoot() async {
      await p.tap(find.bySemanticsLabel('Take photo'));
      for (var i = 0; i < 40 && find.byType(CamApp).evaluate().isNotEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump();
      }
    }

    await shoot();
    var photos = p.container.read(photosProvider);
    expect(photos, hasLength(1));
    expect(photos.first.lens, Lens.halftone);
    expect(File('${p.root.path}/photos/${photos.first.file}').lengthSync(), greaterThan(20000));
    expect(p.world.challengesDone, containsAll(['ch_first', 'ch_dots']));
    await p.tap('Duotone');
    await shoot();
    await p.tap('Plain');
    await shoot();
    expect(p.container.read(photosProvider), hasLength(3));

    await p.open('/app/roll');
    await p.settle();
    await p.shot('roll');
    // A long press starts picking, further taps add to it.
    final tiles = find.bySemanticsLabel(RegExp('^Photo from'));
    await t.longPress(tiles.at(0));
    await p.settle();
    await p.tap(tiles.at(1));
    expect(find.text('2 photos picked'), findsOneWidget);
    await p.shot('roll_pick');
    await p.tap('Favourite');
    expect(find.text('2 photos picked'), findsNothing);
    await p.tap('Favourites');
    expect(tiles, findsNWidgets(2));
    await p.tap('Albums');
    await p.tap('Edited');
    await p.shot('roll_album');
    await p.tap(find.bySemanticsLabel('All albums'));
    await p.tap('All 3');
    final last = p.container.read(photosProvider).first;
    await p.open('/app/roll/${last.id}');
    await t.runAsync(
      () => p.container
          .read(photoServiceProvider)
          .develop(last, Lens.blueprint, const Edit(light: .2, turn: 1)),
    );
    await p.settle();
    photos = p.container.read(photosProvider);
    expect(photos.first.lens, Lens.blueprint);
    expect(photos.first.raw, last.file, reason: 'the untouched picture is kept');
    await p.shot('roll_one');
    // The editor: a filter, less of it, a turn, and back out with a save.
    await p.tap('Edit');
    for (var i = 0; i < 20 && find.byType(LensStrip).evaluate().isEmpty; i++) {
      await p.settle(60);
    }
    await p.shot('roll_edit');
    await p.tap('Adjust');
    await t.drag(find.textContaining('Light +'), const Offset(-60, 0));
    await p.settle();
    await p.shot('roll_adjust');
    await p.tap('Crop');
    await p.tap('1:1');
    await p.shot('roll_crop');
    await p.tap('Save');
    for (var i = 0; i < 40 && find.text('Straighten 0.0°').evaluate().isNotEmpty; i++) {
      await p.settle(60);
    }
    await p.settle();
    final now = p.container.read(photosProvider).first;
    expect(now.edit.light, greaterThan(.2));
    expect(now.edit.crop, isNot(const Rect.fromLTWH(0, 0, 1, 1)));
    expect(now.raw, last.file, reason: 'still the untouched picture');
    // Through the buttons: the game's queue only moves while frames are pumped.
    await p.tap('Delete');
    await p.hold(find.byType(HoldButton));
    for (var i = 0; i < 40 && p.container.read(photosProvider).length > 2; i++) {
      await p.settle(60);
    }
    await p.settle();
    expect(p.container.read(photosProvider), hasLength(2));
    expect(
      Directory('${p.root.path}/photos').listSync(),
      hasLength(4),
      reason: 'two files for each filtered photo',
    );
  });

  testWidgets('queue, shuffle, repeat and playlists', (t) async {
    final audio = SilentAudio(), p = await Phone.start(t, audio: audio);
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck');
    await p.tap('Play all');
    await p.shot('deck');
    Playing now() => p.container.read(playerProvider);
    final player = p.container.read(playerProvider.notifier);
    expect(now().on, isTrue);
    expect(audio.loaded, ['night_print']);
    audio.at(const Duration(seconds: 14));
    await p.settle();
    expect(p.world.count('trackPlayed'), 0);
    audio
      ..at(const Duration(seconds: 15))
      ..at(const Duration(seconds: 16));
    await p.settle();
    expect(p.world.count('trackPlayed'), 1, reason: 'counts once');
    audio.end();
    await p.settle();
    expect(now().id, 'fog_signal');
    await player.previous();
    expect(now().id, 'night_print');
    player.shuffle();
    expect(now().id, 'night_print', reason: 'shuffle keeps the current track');
    expect(now().queue.toSet(), hasLength(6));
    player.shuffle();
    expect(now().queue.first, 'night_print');
    player
      ..repeat()
      ..repeat();
    audio.end();
    await p.settle();
    expect(now().id, 'night_print', reason: 'repeat one');
    audio.at(const Duration(seconds: 31));
    await p.open('/app/deck/now');
    await p.shot('deck_now');
  });

  testWidgets('the music goes on where it stopped, after the app was closed', (t) async {
    final audio = SilentAudio();
    final p = await Phone.start(
      t,
      audio: audio,
      docs: {
        'player': {
          'queue': {
            'ids': ['paper_tiger', 'halflight'],
            'plain': ['paper_tiger', 'halflight'],
          },
          'now': {'id': 'halflight', 'ms': 41000, 'shuffle': false, 'again': 'all'},
        },
      },
    );
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck/now');
    final player = p.container.read(playerProvider);
    expect((player.id, player.on, player.again), ('halflight', false, Again.all));
    expect(p.container.read(playheadProvider), const Duration(seconds: 41));
    await p.shot('deck_resumed');
    expect(find.textContaining('Halflight', findRichText: true), findsWidgets);
    await p.container.read(playerProvider.notifier).toggle();
    await p.settle();
    expect(audio.calls, containsAllInOrder(['load halflight', 'seek 41', 'play']));
    expect(p.container.read(playerProvider).on, isTrue);
    audio.at(const Duration(seconds: 60));
    await p.settle();
    expect(p.world.count('trackPlayed'), 0, reason: 'opening the app again is not a new play');
    await p.container.read(playerProvider.notifier).toggle();
    await p.settle();
    expect(p.container.read(docsProvider('player'))['now'], containsPair('ms', 60000));
  });

  testWidgets('a slow track: the button answers at once, and the last choice wins', (t) async {
    final audio = SilentAudio(), p = await Phone.start(t, audio: audio);
    Playing now() => p.container.read(playerProvider);
    final player = p.container.read(playerProvider.notifier);
    final first = audio.slow = Completer<void>();
    unawaited(player.playAll(['night_print', 'fog_signal', 'halflight']));
    await p.settle();
    expect((now().id, now().on), ('night_print', true));
    expect(audio.calls, isNot(contains('play')));
    // Pause and play again while it loads: still one load.
    await player.toggle();
    expect(now().on, isFalse);
    await player.toggle();
    expect(audio.loaded, hasLength(1));
    // On to the next one, which is quick.
    audio.slow = null;
    await player.next();
    await p.settle();
    expect((now().id, now().on), ('fog_signal', true));
    first.complete();
    await p.settle();
    expect(audio.calls.where((c) => c == 'play'), hasLength(1), reason: 'the slow one stays silent');
    // Paused while loading: it is ready, and silent.
    final third = audio.slow = Completer<void>();
    unawaited(player.next());
    await p.settle();
    await player.pause();
    third.complete();
    await p.settle();
    expect((now().id, now().on, audio.calls.last), ('halflight', false, 'pause'));
  });

  testWidgets('the player before the first song offers records', (t) async {
    final audio = SilentAudio(), p = await Phone.start(t, audio: audio);
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck/now');
    expect(find.text('Nothing playing'), findsOneWidget);
    await p.shot('deck_silence');
    await p.tap(find.textContaining('Play all'));
    expect(audio.loaded, hasLength(1));
    expect(find.text('Nothing playing'), findsNothing);
  });

  testWidgets('hear a bundled track, then refuse without a microphone', (t) async {
    late Uint8List clip;
    await t.runAsync(() async {
      final dir = Directory.systemTemp.createTempSync('mic');
      final r = await Process.run('afconvert', [
        '-f', 'WAVE', '-d', 'LEI16@44100', '-c', '1', 'assets/music/last_ferry.m4a', '${dir.path}/a.wav', //
      ]);
      expect(r.exitCode, 0);
      clip = File('${dir.path}/a.wav').readAsBytesSync().sublist(4096 + 88200 * 20, 4096 + 88200 * 29);
      dir.deleteSync(recursive: true);
    });
    var p = await Phone.start(t, mic: _FileMic(clip));
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck/find');
    await p.shot('song_finder');
    await p.tap('Tap to\nlisten');
    for (var i = 0; i < 80 && p.world.songs.isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump();
    }
    await p.settle();
    expect(p.world.songs.single.str('title'), 'Last Ferry');
    await p.shot('song_finder_found');

    p = await Phone.start(t, mic: _NoMic());
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck/find');
    await p.tap('Tap to\nlisten');
    expect(find.textContaining('not allowed'), findsOneWidget);
  });

  test('reads AudD answers', () {
    expect(readAnswer('{"status":"success","result":null}'), isNull);
    expect(readAnswer('{"status":"success","result":{"title":"A","artist":"B"}}'), (title: 'A', artist: 'B'));
    expect(
      () => readAnswer('{"status":"error","error":{"error_message":"bad key"}}'),
      throwsA(isA<NetException>().having((e) => e.message, 'message', contains('bad key'))),
    );
    expect(() => readAnswer('<html>'), throwsA(isA<NetException>()));
  });

  testWidgets('songs of the phone, and the lock screen', (t) async {
    const shelf = MethodChannel('halftone/shelf'), now = MethodChannel('halftone/now');
    final m = t.binding.defaultBinaryMessenger, shown = <Map<Object?, Object?>>[];
    m.setMockMethodCallHandler(
      shelf,
      (c) async => switch (c.method) {
        'allowed' => false,
        'ask' => true,
        'songs' => [
          {
            'id': '71',
            'title': 'Aardvark Radio',
            'artist': 'Test Pressing',
            'album': 'One',
            'ms': 1000,
            'url': '',
          },
          {'id': '72', 'title': '', 'artist': '', 'album': '', 'ms': 2000, 'url': 'ipod-library://x'},
        ],
        _ => null,
      },
    );
    m.setMockMethodCallHandler(now, (c) async {
      if (c.method == 'show') shown.add(c.arguments as Map<Object?, Object?>);
      return null;
    });
    addTearDown(() {
      m
        ..setMockMethodCallHandler(shelf, null)
        ..setMockMethodCallHandler(now, null);
    });
    final audio = SilentAudio(), p = await Phone.start(t, audio: audio);
    await p.game.perform(_money);
    await p.game.install(appById['deck']!);
    await p.open('/app/deck');
    await p.tap('Your music library');
    expect(find.text('Connected, 2 songs'), findsOneWidget);
    await p.shot('deck_shelf');
    await p.container.read(playerProvider.notifier).playAll(['night_print', 'lib_72']);
    await p.settle();
    expect(shown.last, containsPair('on', true));
    expect(shown.last['title'], isNot('Untitled'));
    // A button on the lock screen.
    await m.handlePlatformMessage(
      now.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('next')),
      (_) {},
    );
    await p.settle();
    expect(p.container.read(playerProvider).id, 'lib_72');
    expect(shown.last['title'], 'Untitled');
    final n = shown.length;
    await p.container.read(playerProvider.notifier).seek(const Duration(seconds: 40));
    await p.settle();
    expect(shown, hasLength(n + 1), reason: 'a jump is told, the seconds in between are not');
    expect(shown.last['at'], 40);
  });
}
