import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:halftone/apps/earshot/fingerprint.dart';

/// Uses the encoded tracks as shipped, so the test covers the AAC step too.
void main() {
  final lib = Library.read(File('assets/music/ears.bin').readAsBytesSync().buffer.asByteData());
  final dir = Directory.systemTemp.createTempSync('ear');
  tearDownAll(() => dir.deleteSync(recursive: true));

  Int16List decode(String id) {
    final wav = '${dir.path}/$id.wav';
    final r = Process.runSync('afconvert', [
      '-f',
      'WAVE',
      '-d',
      'LEI16@44100',
      '-c',
      '1',
      'assets/music/$id.m4a',
      wav,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final b = File(wav).readAsBytesSync();
    // Find the data chunk; afconvert pads the header.
    var o = 12;
    while (String.fromCharCodes(b, o, o + 4) != 'data') {
      o += 8 + ByteData.sublistView(b, o + 4).getUint32(0, Endian.little);
    }
    return Int16List.fromList(Int16List.view(b.buffer.asUint8List().sublist(o + 8).buffer));
  }

  /// Seven seconds from [at], through a small speaker in a noisy room.
  Float64List heard(Int16List pcm, double at, double noise) {
    final r = Random(5), cut = pcm.sublist((at * 44100).round(), ((at + 7) * 44100).round());
    var low = 0.0;
    for (var i = 0; i < cut.length; i++) {
      final v = cut[i] * .3;
      low += (v - low) * .03;
      cut[i] = (v - low + (r.nextDouble() * 2 - 1) * noise * 32767).round().clamp(-32768, 32767);
    }
    return prepare(cut);
  }

  for (final id in lib.songs) {
    test('$id is recognised in noise', () {
      final pcm = decode(id);
      for (final at in [9.37, 31.81, 48.13]) {
        final m = lib.match(heard(pcm, at, .03));
        // Only the song is checked. These tracks loop, so the moment is a guess.
        expect(m?.song, id, reason: 'at $at s: $m');
      }
    });
  }

  test('noise, silence and unknown tunes are not recognised', () {
    final r = Random(1);
    expect(lib.match(Float64List(rate * 7)), isNull);
    expect(lib.match(Float64List.fromList([for (var i = 0; i < rate * 7; i++) r.nextDouble() - .5])), isNull);
    final tune = Float64List.fromList([
      for (var i = 0; i < rate * 7; i++)
        .3 * sin(2 * pi * 220 * pow(2, (i ~/ 2700 * 5 % 13) / 12) * i / rate),
    ]);
    expect(lib.match(tune), isNull);
  });
}
