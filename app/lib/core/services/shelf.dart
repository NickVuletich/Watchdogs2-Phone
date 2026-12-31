import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio.dart';
import 'native.dart';
import 'prefs.dart';

/// The way to the music library of the phone, ios/Runner/Sound.swift.
const shelfChannel = MethodChannel('halftone/shelf');

/// This device has a music library to ask for.
final shelfHereProvider = FutureProvider<bool>(
  (_) async => await native<bool>(shelfChannel, 'allowed') != null,
);

/// Songs from the user's own music library. Empty until they connect it in
/// Music, and never copied.
final shelfProvider = NotifierProvider<Shelf, List<Track>>(Shelf.new);

class Shelf extends Notifier<List<Track>> {
  @override
  List<Track> build() {
    if (ref.watch(prefsProvider.select((p) => p.shelf))) Future.microtask(_load);
    return const [];
  }

  /// Shows the question of the system. False when the answer is no.
  Future<bool> connect() async {
    if (await native<bool>(shelfChannel, 'ask') != true) return false;
    await ref.read(prefsProvider.notifier).set('shelf', true);
    return true;
  }

  Future<void> disconnect() => ref.read(prefsProvider.notifier).set('shelf', false);

  Future<void> _load() async {
    final songs = await native<List<Object?>>(shelfChannel, 'songs') ?? const [];
    if (!ref.mounted) return;
    String or(Object? v, String or) => v is String && v.trim().isNotEmpty ? v : or;
    state = [
      for (final s in songs.whereType<Map<Object?, Object?>>())
        Track(
          id: 'lib_${s['id']}',
          title: or(s['title'], 'Untitled'),
          artist: or(s['artist'], 'Unknown artist'),
          album: or(s['album'], ''),
          art: '${s['id']}'.hashCode & 0xff,
          shelf: '${s['id']}',
          url: or(s['url'], '').isEmpty ? null : s['url']! as String,
          length: Duration(milliseconds: (s['ms'] as num? ?? 0).toInt()),
        ),
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  }
}

/// The sleeve of a song in the library.
final shelfCoverProvider = FutureProvider.family<Uint8List?, String>(
  (_, id) => native<Uint8List>(shelfChannel, 'cover', id),
);
