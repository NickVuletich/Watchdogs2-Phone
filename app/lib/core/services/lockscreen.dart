import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio.dart';
import 'game.dart';
import 'native.dart';

const _channel = MethodChannel('halftone/now');

/// Shows what is playing on the lock screen and in Control Center, and follows
/// the buttons there. iOS counts the time itself, so it only hears of changes.
final lockScreenProvider = Provider<LockScreen>(LockScreen.new);

class LockScreen {
  LockScreen(this._ref);
  final Ref _ref;
  double _at = 0;
  DateTime _since = DateTime(2000);
  bool _on = false, _waiting = false;

  void listen() {
    _channel.setMethodCallHandler((c) async {
      final p = _ref.read(playerProvider.notifier), on = _ref.read(playerProvider).on;
      switch (c.method) {
        case 'play' when !on:
        case 'pause' when on:
        case 'toggle':
          await p.toggle();
        case 'next':
          await p.next();
        case 'previous':
          await p.previous();
        case 'seek':
          await p.seek(Duration(milliseconds: ((c.arguments as num) * 1000).round()));
      }
    });
    _ref
      ..listen(playerProvider.select((p) => (p.id, p.on)), (_, _) => _soon())
      ..listen(playheadProvider, (_, at) {
        // A jump, by a finger on the bar or by a new start.
        final due = _at + (_on ? _ref.read(clockProvider)().difference(_since).inMilliseconds / 1000 : 0);
        if ((at.inMilliseconds / 1000 - due).abs() > 1.5) _soon();
      });
  }

  /// After everyone has heard of the change, so that all of it is new.
  void _soon() {
    if (_waiting) return;
    _waiting = true;
    scheduleMicrotask(() {
      _waiting = false;
      _show();
    });
  }

  void _show() {
    final t = _ref.read(nowProvider);
    if (t == null) {
      unawaited(native<void>(_channel, 'clear'));
      return;
    }
    // Songs of the library that only the system can play show themselves.
    if (t.shelf != null && t.url == null) return;
    _on = _ref.read(playerProvider).on;
    _at = _ref.read(playheadProvider).inMilliseconds / 1000;
    _since = _ref.read(clockProvider)();
    unawaited(
      native<void>(_channel, 'show', {
        'title': t.title,
        'artist': t.artist,
        'album': t.album,
        'at': _at,
        'on': _on,
        if (t.length case final d?) 'length': d.inMilliseconds / 1000,
        'cover': ?t.cover,
      }),
    );
  }
}
