import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as ja;

import 'native.dart';

const _channel = MethodChannel('halftone/film');

/// Writes pictures into a video file, ios/Runner/Film.swift.
final filmmakerProvider = Provider<Filmmaker>((_) => Filmmaker());

class Filmmaker {
  /// This phone can write a video.
  bool get here => Platform.isIOS;

  Future<bool> start(File to, int width, int height, int rate) async =>
      await native<bool>(_channel, 'start', {
        'path': to.path,
        'width': width,
        'height': height,
        'rate': rate,
      }) ??
      false;

  /// The pictures come as RGBA, in order.
  Future<bool> frame(int n, Uint8List pixels) async =>
      await native<bool>(_channel, 'frame', {'n': n, 'pixels': pixels}) ?? false;

  /// [asset] is a track of the app. The player of the phone reads files, so it
  /// gets a copy for as long as that takes.
  Future<bool> finish({String? asset}) async {
    File? copy;
    if (asset != null) {
      final data = await rootBundle.load(asset);
      copy = File('${Directory.systemTemp.path}/film_music.m4a');
      await copy.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    try {
      return await native<bool>(_channel, 'finish', {'music': ?copy?.path}) ?? false;
    } finally {
      if (copy != null && copy.existsSync()) copy.deleteSync();
    }
  }

  Future<void> cancel() => native<bool>(_channel, 'cancel');
}

/// The music under a preview.
abstract class Score {
  Future<void> play(String asset, Duration from);
  Future<void> stop();
}

final scoreProvider = Provider.autoDispose<Score>((ref) {
  final s = PhoneScore();
  ref.onDispose(s.dispose);
  return s;
});

class PhoneScore implements Score {
  final _p = ja.AudioPlayer();
  String? _loaded;
  int _wish = 0;

  @override
  Future<void> play(String asset, Duration from) async {
    final wish = ++_wish;
    try {
      if (_loaded != asset) {
        await _p.setAsset(asset);
        _loaded = asset;
      }
      if (wish != _wish) return;
      await _p.seek(from);
      if (wish == _wish) unawaited(_p.play());
    } on Object {
      // The preview goes on without music.
    }
  }

  @override
  Future<void> stop() async {
    _wish++;
    try {
      await _p.pause();
    } on Object {
      // Nothing was playing.
    }
  }

  Future<void> dispose() async {
    _wish++;
    await _p.dispose();
  }
}
