import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_metadata_reader/audio_metadata_reader.dart' as meta;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path/path.dart' as p;

import '../content/tracks.dart';
import '../model/events.dart';
import 'files.dart';
import 'game.dart';
import 'native.dart';
import 'shelf.dart';

@immutable
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.art,
    this.asset,
    this.file,
    this.cover,
    this.length,
    this.wave,
    this.shelf,
    this.url,
  });
  final String id, title, artist, album;
  final int art;
  final String? asset, file, cover;
  final Duration? length;

  /// Loudness from 0 to 99, for bundled tracks.
  final List<int>? wave;
  bool get bundled => asset != null;

  /// The number of a song in the music library of the phone. Without a [url]
  /// only the player of the system may play it.
  final String? shelf, url;
}

final _wavesProvider = FutureProvider<Map<String, Object?>>((_) async {
  try {
    return (jsonDecode(await rootBundle.loadString('assets/music/waves.json')) as Map).cast();
  } on Object {
    return const {};
  }
});

/// Bundled tracks first, then the user's own files by title.
final libraryProvider = Provider<List<Track>>((ref) {
  final waves = ref.watch(_wavesProvider).value ?? const {}, files = ref.watch(filesProvider);
  final own = [
    for (final MapEntry(:key, :value) in ref.watch(docsProvider('tracks')).entries)
      Track(
        id: key,
        title: value['title'] as String? ?? 'Untitled',
        artist: value['artist'] as String? ?? 'Unknown artist',
        album: value['album'] as String? ?? '',
        art: key.hashCode & 0xff,
        file: files.track(value['file']! as String).path,
        cover: value['cover'] is String ? files.track(value['cover']! as String).path : null,
        length: value['ms'] is num ? Duration(milliseconds: (value['ms']! as num).toInt()) : null,
      ),
  ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return [
    for (final b in bundledTracks)
      Track(
        id: b.id,
        title: b.title,
        artist: b.artist,
        album: b.album,
        art: b.art,
        asset: 'assets/music/${b.id}.m4a',
        length: switch (waves[b.id]) {
          {'ms': final int ms} => Duration(milliseconds: ms),
          _ => null,
        },
        wave: switch (waves[b.id]) {
          {'wave': final List<Object?> v} => v.cast<int>(),
          _ => null,
        },
      ),
    ...own,
    ...ref.watch(shelfProvider),
  ];
});

/// What plays sound. Replaced in tests.
abstract class AudioEngine {
  Stream<Duration> get position;
  Stream<Duration> get length;
  Stream<bool> get playing;
  Stream<void> get ended;
  Future<void> load(Track t);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration d);
  Future<void> dispose();
}

class PhoneAudio implements AudioEngine {
  PhoneAudio() {
    _p.positionStream.where((_) => !_outside).listen(_position.add);
    _p.durationStream.where((d) => d != null && !_outside).listen((d) => _length.add(d!));
    _p.playingStream.where((_) => !_outside).listen(_playing.add);
    _p.processingStateStream
        .distinct()
        .where((s) => s == ja.ProcessingState.completed && !_outside)
        .listen(_ended.add);
    shelfChannel.setMethodCallHandler((c) async {
      if (c.method != 'state' || !_outside) return;
      final s = c.arguments as Map<Object?, Object?>, on = s['on'] == true;
      _position.add(_seconds(s['at']));
      _length.add(_seconds(s['length']));
      _playing.add(on);
      if (s['ended'] == true && _started) _ended.add(null);
      _started = on || (_started && s['ended'] != true);
    });
  }

  final _p = ja.AudioPlayer();
  final _position = StreamController<Duration>.broadcast(), _length = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast(), _ended = StreamController<void>.broadcast();

  /// The song belongs to the player of the system.
  bool _outside = false, _started = false;

  static Duration _seconds(Object? v) => Duration(milliseconds: ((v as num? ?? 0) * 1000).round());

  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get length => _length.stream;
  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<void> get ended => _ended.stream;

  @override
  Future<void> load(Track t) async {
    final outside = t.shelf != null && t.url == null;
    if (_outside && !outside) await native<void>(shelfChannel, 'stop');
    if (outside && !_outside) await _p.stop();
    _outside = outside;
    _started = false;
    if (outside) {
      if (await native<bool>(shelfChannel, 'load', t.shelf) != true) throw StateError('not playable');
    } else if (t.asset != null) {
      await _p.setAsset(t.asset!);
    } else if (t.url != null) {
      await _p.setUrl(t.url!);
    } else {
      await _p.setFilePath(t.file!);
    }
  }

  // just_audio finishes this future only when playback stops, so do not wait.
  @override
  Future<void> play() async {
    if (_outside) return native<void>(shelfChannel, 'play');
    // Music keeps going with the screen off and pauses for calls. Set every
    // time, because listening in Earshot switches the phone to recording.
    await (await AudioSession.instance).configure(const AudioSessionConfiguration.music());
    unawaited(_p.play());
  }

  @override
  Future<void> pause() => _outside ? native<void>(shelfChannel, 'pause') : _p.pause();
  @override
  Future<void> seek(Duration d) =>
      _outside ? native<void>(shelfChannel, 'seek', d.inMilliseconds / 1000) : _p.seek(d);
  @override
  Future<void> dispose() async {
    await _p.dispose();
    for (final s in <StreamController<Object?>>[_position, _length, _playing, _ended]) {
      await s.close();
    }
  }
}

final engineProvider = Provider<AudioEngine>((ref) {
  final e = PhoneAudio();
  ref.onDispose(() => unawaited(e.dispose()));
  return e;
});

enum Again { off, all, one }

@immutable
class Playing {
  const Playing({
    this.queue = const [],
    this.at = -1,
    this.on = false,
    this.shuffle = false,
    this.again = Again.off,
    this.problem,
  });

  /// Track ids in playing order.
  final List<String> queue;
  final int at;
  final bool on, shuffle;
  final Again again;
  final String? problem;

  String? get id => at >= 0 && at < queue.length ? queue[at] : null;

  Playing copy({List<String>? queue, int? at, bool? on, bool? shuffle, Again? again, String? problem}) =>
      Playing(
        queue: queue ?? this.queue,
        at: at ?? this.at,
        on: on ?? this.on,
        shuffle: shuffle ?? this.shuffle,
        again: again ?? this.again,
        problem: problem,
      );
}

final playerProvider = NotifierProvider<Player, Playing>(Player.new);

/// The track that is loaded, or null.
final nowProvider = Provider<Track?>((ref) {
  final id = ref.watch(playerProvider.select((p) => p.id));
  return ref.watch(libraryProvider).where((t) => t.id == id).firstOrNull;
});

/// Position in the track. Separate, because it changes many times a second.
final playheadProvider = NotifierProvider<Playhead, Duration>(Playhead.new);

class Playhead extends Notifier<Duration> {
  @override
  Duration build() =>
      Duration(milliseconds: (ref.read(docsProvider('player'))['now']?['ms'] as num? ?? 0).toInt());
  void set(Duration d) => state = d;
}

class Player extends Notifier<Playing> {
  bool _wired = false, _counted = false;

  /// The track the engine holds. After a start of the app it holds none, and
  /// the one from last time is only shown.
  String? _loaded;

  /// Counts what was asked for, so that a slow track never plays over the one
  /// chosen after it.
  int _asked = 0;
  bool _loading = false;
  List<String> _plain = const [];
  final _subs = <StreamSubscription<Object?>>[];
  final _random = Random();

  @override
  Playing build() {
    ref.onDispose(() {
      for (final s in _subs) {
        unawaited(s.cancel());
      }
    });
    final was = ref.read(docsProvider('player')), now = was['now'];
    final queue = (was['queue']?['ids'] as List? ?? const []).cast<String>();
    _plain = (was['queue']?['plain'] as List? ?? queue).cast<String>();
    return Playing(
      queue: queue,
      at: queue.indexOf(now?['id'] as String? ?? ''),
      shuffle: now?['shuffle'] == true,
      again: Again.values.asNameMap()[now?['again']] ?? Again.off,
    );
  }

  /// Remembers the place in the music, for the next start of the app.
  Future<void> keep() async {
    final docs = ref.read(docsProvider('player').notifier);
    await docs.put('now', {
      'id': state.id,
      'ms': ref.read(playheadProvider).inMilliseconds,
      'shuffle': state.shuffle,
      'again': state.again.name,
    });
  }

  Future<void> _keepQueue() =>
      ref.read(docsProvider('player').notifier).put('queue', {'ids': state.queue, 'plain': _plain});

  AudioEngine _engine() {
    final e = ref.read(engineProvider);
    if (!_wired) {
      _wired = true;
      _subs.addAll([
        e.playing.listen((v) {
          // Until the track is there, the button shows what was asked for.
          if (_loading) return;
          final stopped = state.on && !v;
          state = state.copy(on: v);
          if (stopped) unawaited(keep());
        }),
        e.ended.listen((_) => unawaited(_ended())),
        e.position.listen((d) {
          if (_loading) return;
          ref.read(playheadProvider.notifier).set(d);
          // A play counts after fifteen seconds, once.
          if (!_counted && d.inSeconds >= 15 && state.id != null) {
            _counted = true;
            unawaited(ref.read(worldProvider.notifier).perform(Draft(Ev.trackPlayed, {'track': state.id})));
          }
        }),
      ]);
    }
    return e;
  }

  Future<void> playAll(List<String> ids, {String? from}) async {
    if (ids.isEmpty) return;
    _plain = [...ids];
    final first = from ?? ids.first;
    state = state.copy(queue: state.shuffle ? _mixed(first) : _plain);
    unawaited(_keepQueue());
    await _open(state.queue.indexOf(first));
  }

  List<String> _mixed(String first) => [
    first,
    ...[..._plain]
      ..remove(first)
      ..shuffle(_random),
  ];

  Future<void> _open(int i, {Duration from = Duration.zero}) async {
    final t = ref.read(libraryProvider).where((t) => t.id == state.queue[i]).firstOrNull, mine = ++_asked;
    state = state.copy(at: i, on: t != null);
    _loading = t != null;
    _loaded = null;
    // Going on after a restart is not a second play.
    _counted = from.inSeconds >= 15;
    ref.read(playheadProvider.notifier).set(from);
    unawaited(keep());
    if (t == null) {
      if (_wired) unawaited(_engine().pause());
      state = state.copy(on: false, problem: 'This track was removed');
      return;
    }
    try {
      final e = _engine();
      await e.load(t);
      if (mine != _asked) return;
      if (from > Duration.zero) await e.seek(from);
      if (mine != _asked) return;
      _loaded = t.id;
      _loading = false;
      // Pause can be pressed while the track is still loading.
      state.on ? await e.play() : await e.pause();
    } on Object {
      if (mine != _asked) return;
      _loading = false;
      state = state.copy(on: false, problem: '${t.title} could not be played');
    }
  }

  Future<void> toggle() async {
    if (state.id == null) return;
    if (_loading) {
      state = state.copy(on: !state.on);
      return;
    }
    if (_loaded != state.id) return _open(state.at, from: ref.read(playheadProvider));
    state.on ? await _engine().pause() : await _engine().play();
  }

  Future<void> pause() async {
    if (_loading) {
      state = state.copy(on: false);
      return;
    }
    if (_wired && state.on) await _engine().pause();
  }

  Future<void> next() async {
    if (state.queue.isEmpty) return;
    final n = state.at + 1;
    if (n < state.queue.length) return _open(n);
    if (state.again != Again.off) return _open(0);
    if (_loaded == state.id) await _engine().pause();
    await seek(Duration.zero);
  }

  /// Back to the start first; to the previous track when already there.
  Future<void> previous() async {
    if (state.id == null) return;
    if (ref.read(playheadProvider).inSeconds > 3 || state.at == 0) return seek(Duration.zero);
    await _open(state.at - 1);
  }

  Future<void> _ended() async {
    if (state.again == Again.one) {
      _counted = false;
      await _engine().seek(Duration.zero);
      return _engine().play();
    }
    await next();
  }

  Future<void> jump(int i) => _open(i);
  Future<void> seek(Duration d) async {
    ref.read(playheadProvider.notifier).set(d);
    if (_loaded == state.id) await _engine().seek(d);
  }

  void shuffle() {
    final id = state.id, on = !state.shuffle;
    if (id == null) {
      state = state.copy(shuffle: on);
      return;
    }
    final q = on ? _mixed(id) : _plain;
    state = state.copy(shuffle: on, queue: q, at: q.indexOf(id));
    unawaited(_keepQueue());
    unawaited(keep());
  }

  void repeat() {
    state = state.copy(again: Again.values[(state.again.index + 1) % 3]);
    unawaited(keep());
  }

  /// Drops a track that is being deleted.
  Future<void> forget(String id) async {
    if (state.id == id) await _engine().pause();
    final now = state.id;
    _plain = [..._plain]..remove(id);
    final q = [...state.queue]..remove(id);
    state = state.copy(queue: q, at: now == null || now == id ? -1 : q.indexOf(now));
    unawaited(_keepQueue());
    unawaited(keep());
  }
}

final musicFilesProvider = Provider<MusicFiles>(MusicFiles.new);

/// Copies the user's audio files into the app and reads their tags.
class MusicFiles {
  MusicFiles(this._ref);
  final Ref _ref;

  static const kinds = ['mp3', 'm4a', 'aac', 'flac', 'wav', 'aiff'];

  Future<bool> add(File source, {String? name}) async {
    final files = _ref.read(filesProvider), id = Game.newId();
    final label = name ?? p.basename(source.path), ext = p.extension(label).toLowerCase();
    if (!kinds.contains(ext.replaceFirst('.', ''))) return false;
    try {
      final copy = await source.copy(files.track('$id$ext').path);
      final data = <String, Object?>{'file': '$id$ext', 'title': p.basenameWithoutExtension(label)};
      try {
        final m = await compute(_tags, copy.path);
        data.addAll({
          if ((m.title ?? '').isNotEmpty) 'title': m.title,
          if ((m.artist ?? '').isNotEmpty) 'artist': m.artist,
          if ((m.album ?? '').isNotEmpty) 'album': m.album,
          if (m.ms != null) 'ms': m.ms,
        });
        if (m.cover != null) {
          await files.track('$id.cover').writeAsBytes(m.cover!);
          data['cover'] = '$id.cover';
        }
      } on Object {
        // No readable tags. The file name is the title.
      }
      await _ref.read(docsProvider('tracks').notifier).put(id, data);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  static ({String? title, String? artist, String? album, int? ms, Uint8List? cover}) _tags(String path) {
    final m = meta.readMetadata(File(path), getImage: true);
    return (
      title: m.title,
      artist: m.artist,
      album: m.album,
      ms: m.duration?.inMilliseconds,
      cover: m.pictures.firstOrNull?.bytes,
    );
  }

  Future<void> remove(String id) async {
    await _ref.read(playerProvider.notifier).forget(id);
    final doc = _ref.read(docsProvider('tracks'))[id], files = _ref.read(filesProvider);
    await _ref.read(docsProvider('tracks').notifier).remove(id);
    for (final f in [doc?['file'], doc?['cover']]) {
      if (f is String && files.track(f).existsSync()) await files.track(f).delete();
    }
  }
}
