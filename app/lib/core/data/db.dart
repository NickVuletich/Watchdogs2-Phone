import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../model/events.dart';

part 'db.g.dart';

/// The append-only log. Rows are never changed.
class EventRows extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get id => text().unique()();
  TextColumn get type => text()();
  IntColumn get at => integer()();
  TextColumn get data => text()();
}

/// Everything that is a thing, not something that happened: photos, pins,
/// playlists, preferences.
class DocRows extends Table {
  TextColumn get collection => text()();
  TextColumn get id => text()();
  TextColumn get data => text()();
  @override
  Set<Column> get primaryKey => {collection, id};
}

typedef Json = Map<String, Object?>;

@DriftDatabase(tables: [EventRows, DocRows])
class Store extends _$Store {
  Store(super.e);
  Store.file(File f) : super(NativeDatabase.createInBackground(f));
  Store.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  /// Saves an event. Returns false when an event with this id already exists.
  Future<bool> append(GameEvent e) async {
    final rows = await into(eventRows).insertReturningOrNull(
      EventRowsCompanion.insert(
        id: e.id,
        type: e.type.name,
        at: e.at.millisecondsSinceEpoch,
        data: jsonEncode(e.data),
      ),
      mode: InsertMode.insertOrIgnore,
    );
    return rows != null;
  }

  Future<List<GameEvent>> events() async {
    final rows = await (select(eventRows)..orderBy([(t) => OrderingTerm(expression: t.seq)])).get();
    final names = {for (final t in Ev.values) t.name: t};
    return [
      for (final r in rows)
        // A type this version does not know is skipped, never deleted.
        if (names[r.type] case final type?)
          GameEvent(
            type,
            (jsonDecode(r.data) as Map).cast(),
            id: r.id,
            at: DateTime.fromMillisecondsSinceEpoch(r.at),
          ),
    ];
  }

  Future<Map<String, Map<String, Json>>> docs() async {
    final out = <String, Map<String, Json>>{};
    for (final r in await select(docRows).get()) {
      (out[r.collection] ??= {})[r.id] = (jsonDecode(r.data) as Map).cast();
    }
    return out;
  }

  Future<void> putDoc(String collection, String id, Json data) => into(
    docRows,
  ).insertOnConflictUpdate(DocRowsCompanion.insert(collection: collection, id: id, data: jsonEncode(data)));

  Future<void> removeDoc(String collection, String id) =>
      (delete(docRows)..where((t) => t.collection.equals(collection) & t.id.equals(id))).go();

  Future<void> clearEvents() => delete(eventRows).go();

  /// Replaces everything in one step, or nothing at all.
  Future<void> restore(List<GameEvent> events, Map<String, Map<String, Json>> docs) => transaction(() async {
    await delete(eventRows).go();
    await delete(docRows).go();
    for (final e in events) {
      await append(e);
    }
    for (final c in docs.entries) {
      for (final d in c.value.entries) {
        await putDoc(c.key, d.key, d.value);
      }
    }
  });
}
