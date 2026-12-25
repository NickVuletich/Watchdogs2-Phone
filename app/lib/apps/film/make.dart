import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../core/content/tracks.dart';
import '../../core/services/filmmaker.dart';
import '../../design/art.dart';
import '../../design/develop.dart';
import 'plan.dart';

const rate = 30;

Future<ui.Image> decode(File f, int longSide) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(await f.readAsBytes());
  final d = await ui.ImageDescriptor.encoded(buffer);
  final wide = d.width >= d.height, small = (wide ? d.width : d.height) <= longSide;
  final codec = await d.instantiateCodec(
    targetWidth: small || !wide ? null : longSide,
    targetHeight: small || wide ? null : longSide,
  );
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  d.dispose();
  buffer.dispose();
  return image;
}

/// Draws a film picture by picture and hands it to the phone, which writes the
/// video. [scale] makes it smaller, for tests.
class Making {
  Making(this.f, this.maker, this.inks, this.file, this.to, {this.scale = 1});
  final Film f;
  final Filmmaker maker;
  final Inks inks;
  final File Function(String photo) file;
  final File to;
  final double scale;
  bool _stop = false;

  void stop() => _stop = true;

  /// True when the file is there. Tells how far it is on the way.
  Future<bool> run(void Function(double done) tell) async {
    // Video wants even numbers.
    final w = (f.shape.width * scale) ~/ 2 * 2, h = (f.shape.height * scale) ~/ 2 * 2;
    final size = Size(w.toDouble(), h.toDouble()), frames = (f.seconds * rate).round();
    final open = <String, ui.Image>{};
    var begun = false;
    try {
      if (!await maker.start(to, w, h, rate)) return false;
      begun = true;
      for (var n = 0; n < frames; n++) {
        if (_stop) return false;
        final t = n / rate;
        final need = t < f.picturesTime ? {for (final s in f.on(t)) f.shots[s.shot].photo} : <String>{};
        // Only what is on the screen stays open, at full size.
        for (final id in open.keys.toSet().difference(need)) {
          open.remove(id)!.dispose();
        }
        for (final id in need) {
          open[id] ??= await decode(file(id), 2400);
        }
        var image = await _draw(size, (c) => paintPictures(c, size, f, t, (id) => open[id]));
        if (f.lens != Lens.none && t < f.picturesTime) {
          final plain = image;
          image = await develop(plain, f.lens, inks, Edit.none);
          if (!identical(plain, image)) plain.dispose();
        }
        final under = image;
        final whole = await _draw(size, (c) {
          c.drawImage(under, Offset.zero, Paint());
          paintWords(c, size, f, t);
        });
        under.dispose();
        final data = await whole.toByteData();
        whole.dispose();
        if (data == null || !await maker.frame(n, Uint8List.sublistView(data))) return false;
        tell((n + 1) / frames);
      }
      final asset = f.music == null ? null : 'assets/music/${f.music}.m4a';
      begun = false;
      return await maker.finish(asset: bundledTracks.any((b) => b.id == f.music) ? asset : null);
    } on Object {
      return false;
    } finally {
      if (begun) await maker.cancel();
      for (final i in open.values) {
        i.dispose();
      }
    }
  }

  static Future<ui.Image> _draw(Size s, void Function(Canvas) paint) async {
    final r = ui.PictureRecorder();
    paint(Canvas(r));
    final p = r.endRecording();
    final i = await p.toImage(s.width.toInt(), s.height.toInt());
    p.dispose();
    return i;
  }
}
