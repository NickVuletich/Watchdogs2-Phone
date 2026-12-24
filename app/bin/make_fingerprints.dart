import 'dart:io';
import 'dart:typed_data';

import 'package:halftone/apps/earshot/fingerprint.dart';

/// dart run bin/make_fingerprints.dart (folder with wav files) assets/music/ears.bin
void main(List<String> args) {
  final files = [
    for (final f in Directory(args[0]).listSync())
      if (f.path.endsWith('.wav')) File(f.path),
  ]..sort((a, b) => a.path.compareTo(b.path));
  final out = BytesBuilder()
    ..add('EAR1'.codeUnits)
    ..addByte(files.length);
  final names = [for (final f in files) f.uri.pathSegments.last.replaceAll('.wav', '')];
  for (final n in names) {
    out
      ..addByte(n.length)
      ..add(n.codeUnits);
  }
  for (final (i, f) in files.indexed) {
    var count = 0;
    for (final (key, t) in keysOf(peaksOf(prepare(wavSamples(f), channels: 2)), fan: 4)) {
      final b = ByteData(7)
        ..setUint32(0, key)
        ..setUint8(4, i)
        ..setUint16(5, t);
      out.add(b.buffer.asUint8List());
      count++;
    }
    stdout.writeln('${names[i]}: $count keys');
  }
  File(args[1]).writeAsBytesSync(out.takeBytes());
}

/// The files come from tools/make_music.py, so the header is always 44 bytes.
Int16List wavSamples(File f) => Int16List.sublistView(f.readAsBytesSync(), 44);
