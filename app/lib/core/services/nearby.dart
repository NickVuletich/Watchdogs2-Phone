import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'native.dart';

const _channel = MethodChannel('halftone/nearby');

enum Link { off, looking, joined, blocked }

/// A connection to one other phone close by, ios/Runner/Nearby.swift. It only
/// runs while a game asks for it, and carries short messages of that game.
final nearbyProvider = NotifierProvider<Nearby, ({Link link, String? peer})>(Nearby.new);

/// This phone can look for others.
final nearbyHereProvider = FutureProvider<bool>((_) async {
  try {
    await _channel.invokeMethod<void>('stop');
    return true;
  } on Object {
    return false;
  }
});

class Nearby extends Notifier<({Link link, String? peer})> {
  final _in = StreamController<Map<String, Object?>>.broadcast();
  Stream<Map<String, Object?>> get messages => _in.stream;

  @override
  ({Link link, String? peer}) build() {
    _channel.setMethodCallHandler((c) async {
      switch (c.method) {
        case 'joined':
          state = (link: Link.joined, peer: (c.arguments as Map)['name'] as String? ?? 'Player');
        case 'left' when state.link == Link.joined:
          state = (link: Link.off, peer: state.peer);
        case 'blocked':
          state = (link: Link.blocked, peer: null);
        case 'got':
          // It comes from another phone, so nothing in it is taken for granted.
          try {
            final m = jsonDecode(c.arguments as String);
            if (m is Map<String, Object?>) _in.add(m);
          } on Object {
            return;
          }
      }
    });
    ref.onDispose(() {
      unawaited(native<void>(_channel, 'stop'));
      unawaited(_in.close());
    });
    return (link: Link.off, peer: null);
  }

  Future<void> look(String name) async {
    state = (link: Link.looking, peer: null);
    await native<void>(_channel, 'start', name);
  }

  void send(Map<String, Object?> message) => unawaited(native<void>(_channel, 'send', jsonEncode(message)));

  Future<void> stop() async {
    state = (link: Link.off, peer: null);
    await native<void>(_channel, 'stop');
  }
}
