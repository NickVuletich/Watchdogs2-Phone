// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'db.dart';

// ignore_for_file: type=lint
class $EventRowsTable extends EventRows with TableInfo<$EventRowsTable, EventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [seq, id, type, at, data];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'event_rows';
  @override
  VerificationContext validateIntegrity(Insertable<EventRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(_seqMeta, seq.isAcceptableOrUnknown(data['seq']!, _seqMeta));
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(_typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('data')) {
      context.handle(_dataMeta, this.data.isAcceptableOrUnknown(data['data']!, _dataMeta));
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  EventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventRow(
      seq: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}seq'])!,
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      type: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}at'])!,
      data: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}data'])!,
    );
  }

  @override
  $EventRowsTable createAlias(String alias) {
    return $EventRowsTable(attachedDatabase, alias);
  }
}

class EventRow extends DataClass implements Insertable<EventRow> {
  final int seq;
  final String id;
  final String type;
  final int at;
  final String data;
  const EventRow({
    required this.seq,
    required this.id,
    required this.type,
    required this.at,
    required this.data,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['at'] = Variable<int>(at);
    map['data'] = Variable<String>(data);
    return map;
  }

  EventRowsCompanion toCompanion(bool nullToAbsent) {
    return EventRowsCompanion(
      seq: Value(seq),
      id: Value(id),
      type: Value(type),
      at: Value(at),
      data: Value(data),
    );
  }

  factory EventRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventRow(
      seq: serializer.fromJson<int>(json['seq']),
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      at: serializer.fromJson<int>(json['at']),
      data: serializer.fromJson<String>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'at': serializer.toJson<int>(at),
      'data': serializer.toJson<String>(data),
    };
  }

  EventRow copyWith({int? seq, String? id, String? type, int? at, String? data}) => EventRow(
    seq: seq ?? this.seq,
    id: id ?? this.id,
    type: type ?? this.type,
    at: at ?? this.at,
    data: data ?? this.data,
  );
  EventRow copyWithCompanion(EventRowsCompanion data) {
    return EventRow(
      seq: data.seq.present ? data.seq.value : this.seq,
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      at: data.at.present ? data.at.value : this.at,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventRow(')
          ..write('seq: $seq, ')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('at: $at, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(seq, id, type, at, data);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventRow &&
          other.seq == this.seq &&
          other.id == this.id &&
          other.type == this.type &&
          other.at == this.at &&
          other.data == this.data);
}

class EventRowsCompanion extends UpdateCompanion<EventRow> {
  final Value<int> seq;
  final Value<String> id;
  final Value<String> type;
  final Value<int> at;
  final Value<String> data;
  const EventRowsCompanion({
    this.seq = const Value.absent(),
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.at = const Value.absent(),
    this.data = const Value.absent(),
  });
  EventRowsCompanion.insert({
    this.seq = const Value.absent(),
    required String id,
    required String type,
    required int at,
    required String data,
  }) : id = Value(id),
       type = Value(type),
       at = Value(at),
       data = Value(data);
  static Insertable<EventRow> custom({
    Expression<int>? seq,
    Expression<String>? id,
    Expression<String>? type,
    Expression<int>? at,
    Expression<String>? data,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (at != null) 'at': at,
      if (data != null) 'data': data,
    });
  }

  EventRowsCompanion copyWith({
    Value<int>? seq,
    Value<String>? id,
    Value<String>? type,
    Value<int>? at,
    Value<String>? data,
  }) {
    return EventRowsCompanion(
      seq: seq ?? this.seq,
      id: id ?? this.id,
      type: type ?? this.type,
      at: at ?? this.at,
      data: data ?? this.data,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventRowsCompanion(')
          ..write('seq: $seq, ')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('at: $at, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }
}

class $DocRowsTable extends DocRows with TableInfo<$DocRowsTable, DocRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DocRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionMeta = const VerificationMeta('collection');
  @override
  late final GeneratedColumn<String> collection = GeneratedColumn<String>(
    'collection',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [collection, id, data];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'doc_rows';
  @override
  VerificationContext validateIntegrity(Insertable<DocRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection')) {
      context.handle(_collectionMeta, collection.isAcceptableOrUnknown(data['collection']!, _collectionMeta));
    } else if (isInserting) {
      context.missing(_collectionMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('data')) {
      context.handle(_dataMeta, this.data.isAcceptableOrUnknown(data['data']!, _dataMeta));
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collection, id};
  @override
  DocRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DocRow(
      collection: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection'],
      )!,
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      data: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}data'])!,
    );
  }

  @override
  $DocRowsTable createAlias(String alias) {
    return $DocRowsTable(attachedDatabase, alias);
  }
}

class DocRow extends DataClass implements Insertable<DocRow> {
  final String collection;
  final String id;
  final String data;
  const DocRow({required this.collection, required this.id, required this.data});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection'] = Variable<String>(collection);
    map['id'] = Variable<String>(id);
    map['data'] = Variable<String>(data);
    return map;
  }

  DocRowsCompanion toCompanion(bool nullToAbsent) {
    return DocRowsCompanion(collection: Value(collection), id: Value(id), data: Value(data));
  }

  factory DocRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DocRow(
      collection: serializer.fromJson<String>(json['collection']),
      id: serializer.fromJson<String>(json['id']),
      data: serializer.fromJson<String>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collection': serializer.toJson<String>(collection),
      'id': serializer.toJson<String>(id),
      'data': serializer.toJson<String>(data),
    };
  }

  DocRow copyWith({String? collection, String? id, String? data}) =>
      DocRow(collection: collection ?? this.collection, id: id ?? this.id, data: data ?? this.data);
  DocRow copyWithCompanion(DocRowsCompanion data) {
    return DocRow(
      collection: data.collection.present ? data.collection.value : this.collection,
      id: data.id.present ? data.id.value : this.id,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DocRow(')
          ..write('collection: $collection, ')
          ..write('id: $id, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(collection, id, data);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DocRow &&
          other.collection == this.collection &&
          other.id == this.id &&
          other.data == this.data);
}

class DocRowsCompanion extends UpdateCompanion<DocRow> {
  final Value<String> collection;
  final Value<String> id;
  final Value<String> data;
  final Value<int> rowid;
  const DocRowsCompanion({
    this.collection = const Value.absent(),
    this.id = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DocRowsCompanion.insert({
    required String collection,
    required String id,
    required String data,
    this.rowid = const Value.absent(),
  }) : collection = Value(collection),
       id = Value(id),
       data = Value(data);
  static Insertable<DocRow> custom({
    Expression<String>? collection,
    Expression<String>? id,
    Expression<String>? data,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collection != null) 'collection': collection,
      if (id != null) 'id': id,
      if (data != null) 'data': data,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DocRowsCompanion copyWith({
    Value<String>? collection,
    Value<String>? id,
    Value<String>? data,
    Value<int>? rowid,
  }) {
    return DocRowsCompanion(
      collection: collection ?? this.collection,
      id: id ?? this.id,
      data: data ?? this.data,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collection.present) {
      map['collection'] = Variable<String>(collection.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DocRowsCompanion(')
          ..write('collection: $collection, ')
          ..write('id: $id, ')
          ..write('data: $data, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$Store extends GeneratedDatabase {
  _$Store(QueryExecutor e) : super(e);
  $StoreManager get managers => $StoreManager(this);
  late final $EventRowsTable eventRows = $EventRowsTable(this);
  late final $DocRowsTable docRows = $DocRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [eventRows, docRows];
}

typedef $$EventRowsTableCreateCompanionBuilder = EventRowsCompanion Function({
  Value<int> seq,
  required String id,
  required String type,
  required int at,
  required String data,
});
typedef $$EventRowsTableUpdateCompanionBuilder = EventRowsCompanion Function({
  Value<int> seq,
  Value<String> id,
  Value<String> type,
  Value<int> at,
  Value<String> data,
});

class $$EventRowsTableFilterComposer extends Composer<_$Store, $EventRowsTable> {
  $$EventRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnFilters(column));
}

class $$EventRowsTableOrderingComposer extends Composer<_$Store, $EventRowsTable> {
  $$EventRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnOrderings(column));
}

class $$EventRowsTableAnnotationComposer extends Composer<_$Store, $EventRowsTable> {
  $$EventRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq => $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type => $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get at => $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<String> get data => $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$EventRowsTableTableManager
    extends
        RootTableManager<
          _$Store,
          $EventRowsTable,
          EventRow,
          $$EventRowsTableFilterComposer,
          $$EventRowsTableOrderingComposer,
          $$EventRowsTableAnnotationComposer,
          $$EventRowsTableCreateCompanionBuilder,
          $$EventRowsTableUpdateCompanionBuilder,
          (EventRow, BaseReferences<_$Store, $EventRowsTable, EventRow>),
          EventRow,
          PrefetchHooks Function()
        > {
  $$EventRowsTableTableManager(_$Store db, $EventRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$EventRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$EventRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$EventRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> seq = const Value.absent(),
            Value<String> id = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<int> at = const Value.absent(),
            Value<String> data = const Value.absent(),
          }) => EventRowsCompanion(seq: seq, id: id, type: type, at: at, data: data),
          createCompanionCallback: ({
            Value<int> seq = const Value.absent(),
            required String id,
            required String type,
            required int at,
            required String data,
          }) => EventRowsCompanion.insert(seq: seq, id: id, type: type, at: at, data: data),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventRowsTable, EventRow>(table),
                  BaseReferences<_$Store, $EventRowsTable, EventRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$Store,
      $EventRowsTable,
      EventRow,
      $$EventRowsTableFilterComposer,
      $$EventRowsTableOrderingComposer,
      $$EventRowsTableAnnotationComposer,
      $$EventRowsTableCreateCompanionBuilder,
      $$EventRowsTableUpdateCompanionBuilder,
      (EventRow, BaseReferences<_$Store, $EventRowsTable, EventRow>),
      EventRow,
      PrefetchHooks Function()
    >;
typedef $$DocRowsTableCreateCompanionBuilder = DocRowsCompanion Function({
  required String collection,
  required String id,
  required String data,
  Value<int> rowid,
});
typedef $$DocRowsTableUpdateCompanionBuilder = DocRowsCompanion Function({
  Value<String> collection,
  Value<String> id,
  Value<String> data,
  Value<int> rowid,
});

class $$DocRowsTableFilterComposer extends Composer<_$Store, $DocRowsTable> {
  $$DocRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get collection =>
      $composableBuilder(column: $table.collection, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnFilters(column));
}

class $$DocRowsTableOrderingComposer extends Composer<_$Store, $DocRowsTable> {
  $$DocRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get collection =>
      $composableBuilder(column: $table.collection, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnOrderings(column));
}

class $$DocRowsTableAnnotationComposer extends Composer<_$Store, $DocRowsTable> {
  $$DocRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get collection =>
      $composableBuilder(column: $table.collection, builder: (column) => column);

  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get data => $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$DocRowsTableTableManager
    extends
        RootTableManager<
          _$Store,
          $DocRowsTable,
          DocRow,
          $$DocRowsTableFilterComposer,
          $$DocRowsTableOrderingComposer,
          $$DocRowsTableAnnotationComposer,
          $$DocRowsTableCreateCompanionBuilder,
          $$DocRowsTableUpdateCompanionBuilder,
          (DocRow, BaseReferences<_$Store, $DocRowsTable, DocRow>),
          DocRow,
          PrefetchHooks Function()
        > {
  $$DocRowsTableTableManager(_$Store db, $DocRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DocRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$DocRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$DocRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> collection = const Value.absent(),
            Value<String> id = const Value.absent(),
            Value<String> data = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => DocRowsCompanion(collection: collection, id: id, data: data, rowid: rowid),
          createCompanionCallback: ({
            required String collection,
            required String id,
            required String data,
            Value<int> rowid = const Value.absent(),
          }) => DocRowsCompanion.insert(collection: collection, id: id, data: data, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DocRowsTable, DocRow>(table),
                  BaseReferences<_$Store, $DocRowsTable, DocRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DocRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$Store,
      $DocRowsTable,
      DocRow,
      $$DocRowsTableFilterComposer,
      $$DocRowsTableOrderingComposer,
      $$DocRowsTableAnnotationComposer,
      $$DocRowsTableCreateCompanionBuilder,
      $$DocRowsTableUpdateCompanionBuilder,
      (DocRow, BaseReferences<_$Store, $DocRowsTable, DocRow>),
      DocRow,
      PrefetchHooks Function()
    >;

class $StoreManager {
  final _$Store _db;
  $StoreManager(this._db);
  $$EventRowsTableTableManager get eventRows => $$EventRowsTableTableManager(_db, _db.eventRows);
  $$DocRowsTableTableManager get docRows => $$DocRowsTableTableManager(_db, _db.docRows);
}
