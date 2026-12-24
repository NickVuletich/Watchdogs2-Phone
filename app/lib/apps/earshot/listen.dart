import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import '../../core/content/tracks.dart';
import '../../core/model/events.dart';
import '../../core/services/audio.dart';
import '../../core/services/game.dart';
import '../../core/services/net.dart';
import '../../core/services/secrets.dart';
import 'fingerprint.dart';

/// Where sound comes from. Replaced in tests.
abstract class Mic {
  /// 16-bit mono at 44.1 kHz. Null when the user said no.
  Future<Stream<Uint8List>?> open();
  Future<void> close();
}

class PhoneMic implements Mic {
  // Made on first use, so opening Earshot does not wake the microphone.
  late final _r = AudioRecorder();
  @override
  Future<Stream<Uint8List>?> open() async {
    if (!await _r.hasPermission()) return null;
    return _r.startStream(
      const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 44100, numChannels: 1),
    );
  }

  @override
  Future<void> close() async {
    await _r.stop();
  }
}

final micProvider = Provider<Mic>((_) => PhoneMic());

enum EarStep { idle, listening, asking, found, nothing, problem }

@immutable
class Ear {
  const Ear(this.step, {this.levels = const [], this.title, this.artist, this.track, this.source, this.text});
  final EarStep step;

  /// Loudness so far, 0 to 1.
  final List<double> levels;
  final String? title, artist, track, source, text;
}

final earProvider = NotifierProvider.autoDispose<EarNotifier, Ear>(EarNotifier.new);

class EarNotifier extends Notifier<Ear> {
  static const seconds = 8;
  StreamSubscription<Uint8List>? _sub;
  Timer? _stop;
  final _sound = BytesBuilder();
  Library? _library;

  @override
  Ear build() {
    final mic = ref.watch(micProvider);
    ref.onDispose(() {
      _stop?.cancel();
      unawaited(_sub?.cancel());
      if (_sub != null) unawaited(mic.close());
    });
    return const Ear(EarStep.idle);
  }

  Future<void> listen() async {
    if (state.step == EarStep.listening || state.step == EarStep.asking) return;
    _sound.clear();
    // Our own speaker would drown out the room.
    await ref.read(playerProvider.notifier).pause();
    if (!ref.mounted) return;
    try {
      final stream = await ref.read(micProvider).open();
      if (!ref.mounted) return;
      if (stream == null) {
        state = const Ear(
          EarStep.problem,
          text: 'The microphone is not allowed. You can change that in the system settings.',
        );
        return;
      }
      state = const Ear(EarStep.listening);
      _sub = stream.listen((b) {
        _sound.add(b);
        var peak = 0;
        final d = ByteData.sublistView(b);
        for (var i = 0; i + 1 < b.length; i += 64) {
          peak = max(peak, d.getInt16(i, Endian.little).abs());
        }
        if (state.step == EarStep.listening) {
          state = Ear(EarStep.listening, levels: [...state.levels, min(1, sqrt(peak / 16000))]);
        }
        if (_sound.length >= seconds * 88200) unawaited(_finish());
      }, onError: (Object _) => unawaited(_finish()));
      _stop = Timer(const Duration(seconds: seconds + 4), () => unawaited(_finish()));
    } on Object {
      if (ref.mounted) state = const Ear(EarStep.problem, text: 'The microphone could not be opened.');
    }
  }

  Future<void> cancel() async {
    await _close();
    if (ref.mounted) state = const Ear(EarStep.idle);
  }

  Future<void> _close() async {
    _stop?.cancel();
    final s = _sub;
    _sub = null;
    if (s == null) return;
    await s.cancel();
    await ref.read(micProvider).close();
  }

  Future<void> _finish() async {
    if (state.step != EarStep.listening) return;
    final levels = state.levels;
    state = Ear(EarStep.asking, levels: levels);
    await _close();
    if (!ref.mounted) return;
    final bytes = _sound.takeBytes(), n = bytes.length ~/ 2;
    if (n < 44100) {
      state = const Ear(EarStep.problem, text: 'No sound came in. Try again.');
      return;
    }
    final pcm = Int16List(n), d = ByteData.sublistView(bytes);
    for (var i = 0; i < n; i++) {
      pcm[i] = d.getInt16(i * 2, Endian.little);
    }
    _library ??= Library.read(await rootBundle.load('assets/music/ears.bin'));
    final lib = _library!;
    final hit = await compute((a) => a.$1.match(prepare(a.$2)), (lib, pcm));
    if (!ref.mounted) return;
    if (hit != null) {
      final t = bundledTracks.firstWhere((t) => t.id == hit.song);
      return _found(t.title, t.artist, 'Overcast library', levels, track: t.id);
    }
    final key = await ref.read(secretsProvider).read('audd');
    if (!ref.mounted) return;
    if (key == null) {
      state = Ear(
        EarStep.nothing,
        levels: levels,
        text: 'Not one of the bundled tracks. Add your own AudD key below to look up any song.',
      );
      return;
    }
    try {
      final r = await _ask(key, wav(pcm));
      if (!ref.mounted) return;
      if (r == null) {
        state = Ear(EarStep.nothing, levels: levels, text: 'AudD does not know this one.');
      } else {
        await _found(r.title, r.artist, 'AudD', levels);
      }
    } on NetException catch (e) {
      if (ref.mounted) state = Ear(EarStep.problem, text: e.message);
    }
  }

  Future<void> _found(
    String title,
    String artist,
    String source,
    List<double> levels, {
    String? track,
  }) async {
    state = Ear(EarStep.found, levels: levels, title: title, artist: artist, track: track, source: source);
    await ref
        .read(worldProvider.notifier)
        .perform(
          Draft(Ev.songIdentified, {
            'title': title,
            'artist': artist,
            'source': source,
            'track': ?track,
            'reward': const Reward(signal: 10).toJson(),
          }),
        );
  }

  Future<({String title, String artist})?> _ask(String key, Uint8List file) async {
    const cut = 'earshot-part';
    final body = BytesBuilder()
      ..add(utf8.encode('--$cut\r\nContent-Disposition: form-data; name="api_token"\r\n\r\n$key\r\n'))
      ..add(
        utf8.encode(
          '--$cut\r\nContent-Disposition: form-data; name="file"; filename="clip.wav"\r\nContent-Type: audio/wav\r\n\r\n',
        ),
      )
      ..add(file)
      ..add(utf8.encode('\r\n--$cut--\r\n'));
    final text = await ref
        .read(netProvider.notifier)
        .send(
          Uri.https('api.audd.io', '/'),
          why: 'Name a song',
          method: 'POST',
          headers: {'content-type': 'multipart/form-data; boundary=$cut'},
          body: body.takeBytes(),
        );
    return readAnswer(text);
  }
}

/// The song in an AudD answer. Null when it found nothing.
({String title, String artist})? readAnswer(String text) {
  try {
    final j = jsonDecode(text) as Map<String, Object?>;
    if (j['status'] != 'success') {
      throw NetException('AudD said: ${(j['error'] as Map?)?['error_message'] ?? 'no reason given'}');
    }
    final r = j['result'] as Map<String, Object?>?;
    return r == null
        ? null
        : (title: r['title'] as String? ?? 'Untitled', artist: r['artist'] as String? ?? 'Unknown');
  } on NetException {
    rethrow;
  } on Object {
    throw const NetException('The answer could not be read');
  }
}

/// Mono 16-bit samples as a small WAV file at 11 kHz, which is enough to
/// recognise a song and keeps the upload under 200 kB.
Uint8List wav(Int16List pcm) {
  final x = prepare(pcm), out = ByteData(44 + x.length * 2);
  void s(int o, String t) {
    for (var i = 0; i < t.length; i++) {
      out.setUint8(o + i, t.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  out.setUint32(4, 36 + x.length * 2, Endian.little);
  s(8, 'WAVEfmt ');
  out
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  s(36, 'data');
  out.setUint32(40, x.length * 2, Endian.little);
  for (var i = 0; i < x.length; i++) {
    out.setInt16(44 + i * 2, (x[i] * 32767).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}
