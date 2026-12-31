import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../model/events.dart';
import 'files.dart';
import 'game.dart';

final backupProvider = Provider<Backup>(Backup.new);

/// Everything in the database as one JSON file. Photos, music and service
/// keys are not in it.
class Backup {
  Backup(this._ref);
  final Ref _ref;
  static const version = 1;

  Future<Uint8List> write() async {
    final s = _ref.read(storeProvider);
    return utf8.encode(
      jsonEncode({
        'format': 'halftone-backup',
        'version': version,
        'saved': _ref.read(clockProvider)().toIso8601String(),
        'events': [
          for (final e in await s.events())
            {'id': e.id, 'type': e.type.name, 'at': e.at.millisecondsSinceEpoch, 'data': e.data},
        ],
        'docs': await s.docs(),
      }),
    );
  }

  /// Replaces everything with [bytes]. Returns a reason when the file is no
  /// good; then nothing has changed.
  Future<String?> restore(Uint8List bytes) async {
    final List<GameEvent> events;
    final Map<String, Map<String, Json>> docs;
    try {
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      if (j['format'] != 'halftone-backup') return 'This is not a backup from this app';
      if ((j['version']! as int) > version) return 'This backup comes from a newer version of the app';
      final types = {for (final t in Ev.values) t.name: t};
      events = [
        for (final e in (j['events']! as List).cast<Map<String, Object?>>())
          if (types[e['type']] case final type?)
            GameEvent(
              type,
              (e['data']! as Map).cast(),
              id: e['id']! as String,
              at: DateTime.fromMillisecondsSinceEpoch(e['at']! as int),
            ),
      ];
      docs = {
        for (final c in (j['docs']! as Map).cast<String, Map<String, Object?>>().entries)
          c.key: {for (final d in c.value.entries) d.key: (d.value! as Map).cast<String, Object?>()},
      };
      if (events.isEmpty || events.first.type != Ev.gameStarted) return 'This backup is incomplete';
      // Replaying is the real test: a damaged event shows up here.
      Game.replay(events);
    } on Object {
      return 'This file could not be read';
    }
    // Pictures and songs that are not on this phone would only show as gaps.
    final files = _ref.read(filesProvider);
    docs['photos']?.removeWhere((_, p) => !files.photo('${p['file']}').existsSync());
    docs['tracks']?.removeWhere((_, t) => !files.track('${t['file']}').existsSync());
    try {
      await _ref.read(worldProvider.notifier).restore(events, docs);
      return null;
    } on Object {
      return 'The backup could not be saved. Nothing was changed';
    }
  }
}
