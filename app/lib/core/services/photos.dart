import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../design/art.dart';
import '../content/places.dart';
import '../model/events.dart';
import '../model/modifiers.dart';
import 'actions.dart';
import 'files.dart';
import 'game.dart';
import 'position.dart';
import 'prefs.dart';

@immutable
class Photo {
  const Photo(this.id, this._j);
  final String id;
  final Map<String, Object?> _j;

  String get file => _j['file']! as String;

  /// The picture before the filter, when there is one.
  String get raw => _j['raw'] as String? ?? file;
  Lens get lens => Lens.values.firstWhere((l) => l.name == _j['lens'], orElse: () => Lens.none);
  DateTime get at => DateTime.fromMillisecondsSinceEpoch((_j['at']! as num).toInt());
  bool get favourite => _j['fav'] == true;

  /// Taken of the test scene, not with a camera.
  bool get scene => _j['scene'] == true;
  bool get simPlace => _j['simPlace'] == true;
  String? get place => _j['place'] as String?;
  double? get lat => (_j['lat'] as num?)?.toDouble();
  double? get lon => (_j['lon'] as num?)?.toDouble();
  Map<String, Object?> get json => _j;
}

final photosProvider = Provider<List<Photo>>(
  (ref) => [for (final e in ref.watch(docsProvider('photos')).entries) Photo(e.key, e.value)]
    ..sort(
      (a, b) => switch (b.at.compareTo(a.at)) {
        0 => b.id.compareTo(a.id),
        final n => n,
      },
    ),
);

final photoServiceProvider = Provider<PhotoService>(PhotoService.new);

class PhotoService {
  PhotoService(this._ref);
  final Ref _ref;

  static const longSide = 2400;

  /// Saves a new picture from [bytes] (JPEG, HEIC or PNG) and tells the game.
  Future<Photo> add(Uint8List bytes, Lens lens, {bool scene = false, bool imported = false}) async {
    final files = _ref.read(filesProvider), id = Game.newId(), now = _ref.read(clockProvider)();
    final inks = Inks.all[_ref.read(prefsProvider).inks.clamp(0, Inks.all.length - 1)];
    final raw = '$id.jpg';
    // Phones keep their own file as it is. The test scene arrives as PNG.
    final jpeg = bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8;
    await files.photo(raw).writeAsBytes(jpeg ? bytes : await _render(bytes, Lens.none, inks), flush: true);
    final file = lens == Lens.none ? raw : '${id}_${lens.name}.jpg';
    if (lens != Lens.none)
      await files.photo(file).writeAsBytes(await _render(bytes, lens, inks), flush: true);

    final here = imported ? null : _ref.read(positionProvider.notifier).here;
    final real = _ref.read(prefsProvider).realPosition;
    final near = here == null ? null : _nearest(here.lat, here.lon);
    final data = <String, Object?>{
      'file': file,
      if (file != raw) 'raw': raw,
      'lens': lens.name,
      'at': now.millisecondsSinceEpoch,
      'scene': ?(scene ? true : null),
      if (here != null && real) ...{'lat': here.lat, 'lon': here.lon},
      if (here != null && !real) 'simPlace': true,
      'place': ?near,
    };
    await _ref.read(docsProvider('photos').notifier).put(id, data);
    if (!imported) {
      final game = _ref.read(worldProvider.notifier);
      final recent = _ref.read(photosProvider).where((p) => now.difference(p.at).inHours < 1).length;
      await game.perform(
        Draft(Ev.photoTaken, {
          'photo': id,
          if (lens != Lens.none) 'filter': lens.name,
          'place': ?near,
          'reward': Reward(signal: (12 / recent.clamp(1, 12) * (1 + game.world.mods[Mod.fieldBonus])).round())
              .toJson(),
        }),
      );
    }
    return Photo(id, data);
  }

  String? _nearest(double lat, double lon) {
    String? best;
    var d = 260.0;
    for (final p in places) {
      final m = metresBetween(lat, lon, p.lat, p.lon);
      if (m < d) {
        d = m;
        best = p.id;
      }
    }
    return best;
  }

  /// Prints the untouched picture again with another lens.
  Future<void> relens(Photo p, Lens lens) async {
    final files = _ref.read(filesProvider);
    final inks = Inks.all[_ref.read(prefsProvider).inks.clamp(0, Inks.all.length - 1)];
    // A new name each time, so no old copy stays in the picture cache.
    final file = lens == Lens.none ? p.raw : '${p.id}_${lens.name}_${Game.newId()}.jpg';
    if (lens != Lens.none) {
      await files
          .photo(file)
          .writeAsBytes(await _render(await files.photo(p.raw).readAsBytes(), lens, inks), flush: true);
    }
    final old = p.file;
    await _ref.read(docsProvider('photos').notifier).put(p.id, {
      ...p.json,
      'file': file,
      'raw': p.raw,
      'lens': lens.name,
    });
    if (_ref.read(prefsProvider).wallpaperPhoto == old) {
      await _ref.read(prefsProvider.notifier).set('wallpaperPhoto', file);
    }
    if (old != p.raw && old != file) await _drop(old);
  }

  Future<void> favourite(Photo p) =>
      _ref.read(docsProvider('photos').notifier).put(p.id, {...p.json, 'fav': !p.favourite});

  Future<void> remove(Photo p) async {
    await _ref.read(docsProvider('photos').notifier).remove(p.id);
    if (_ref.read(prefsProvider).wallpaperPhoto == p.file)
      await _ref.read(prefsProvider.notifier).set('wallpaper', 1);
    for (final f in {p.file, p.raw}) {
      await _drop(f);
    }
    await _ref.read(worldProvider.notifier).perform(Draft(Ev.photoDeleted, {'photo': p.id}));
  }

  Future<void> _drop(String name) async {
    final f = _ref.read(filesProvider).photo(name);
    if (f.existsSync()) await f.delete();
  }

  static Future<Uint8List> _render(Uint8List bytes, Lens lens, Inks inks) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) {
        final long = w > h ? w : h;
        if (long <= longSide) return ui.TargetImageSize(width: w, height: h);
        return ui.TargetImageSize(
          width: (w * longSide / long).round(),
          height: (h * longSide / long).round(),
        );
      },
    );
    final src = (await codec.getNextFrame()).image;
    final out = await lens.apply(src, inks);
    final raw = (await out.toByteData())!;
    final w = out.width, h = out.height;
    if (!identical(out, src)) out.dispose();
    src.dispose();
    codec.dispose();
    return compute(_jpeg, (raw.buffer.asUint8List(), w, h));
  }

  static Uint8List _jpeg((Uint8List, int, int) a) => img.encodeJpg(
    img.Image.fromBytes(width: a.$2, height: a.$3, bytes: a.$1.buffer, numChannels: 4),
    quality: 90,
  );
}

/// Where a photo file is now.
extension PhotoFile on Files {
  File of(Photo p) => photo(p.file);
}
