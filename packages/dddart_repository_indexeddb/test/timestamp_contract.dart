import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_indexeddb/dddart_repository_indexeddb.dart';
import 'package:idb_shim/idb.dart';
import 'package:test/test.dart';

class _Sample extends AggregateRoot<UuidValue> {
  _Sample({
    required this.name,
    this.children = const [],
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  String name;
  final List<_Child> children;
}

class _Child extends Entity<UuidValue> {
  _Child({
    required this.name,
    this.children = const [],
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  final String name;
  final List<_Child> children;
}

Iterable<Entity<Identity>> _persistedEntities(_Sample sample) sync* {
  Iterable<_Child> descendants(_Child child) sync* {
    yield child;
    for (final nested in child.children) {
      yield* descendants(nested);
    }
  }

  for (final child in sample.children) {
    yield* descendants(child);
  }
}

Map<String, Object?> _encodeChild(_Child child) => {
      'id': child.id.uuid,
      'name': child.name,
      'createdAt': child.createdAt.toIso8601String(),
      'updatedAt': child.updatedAt.toIso8601String(),
      'children': child.children.map(_encodeChild).toList(),
    };

_Child _decodeChild(Map<String, dynamic> json) => _Child(
      id: UuidValue.fromString(json['id'] as String),
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      children: (json['children'] as List)
          .map((child) => _decodeChild(child as Map<String, dynamic>))
          .toList(),
    );

String _encode(_Sample sample) => jsonEncode({
      'id': sample.id.uuid,
      'name': sample.name,
      'createdAt': sample.createdAt.toIso8601String(),
      'updatedAt': sample.updatedAt.toIso8601String(),
      'children': sample.children.map(_encodeChild).toList(),
    });

_Sample _decode(String payload) {
  final json = jsonDecode(payload) as Map<String, dynamic>;
  return _Sample(
    id: UuidValue.fromString(json['id'] as String),
    name: json['name'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    children: (json['children'] as List)
        .map((child) => _decodeChild(child as Map<String, dynamic>))
        .toList(),
  );
}

void timestampContract(IdbFactory Function() createFactory) {
  final old = DateTime.utc(2000);

  test('basic save persists a refreshed timestamp and preserves createdAt',
      () async {
    final factory = createFactory();
    final name = 'timestamps-basic-${UuidValue.generate()}';
    final repository = IndexedDbRepository<_Sample, UuidValue>(
      factory: factory,
      databaseName: name,
      storeName: 'samples',
      encode: _encode,
      decode: _decode,
    );
    addTearDown(() async {
      await repository.close();
      await factory.deleteDatabase(name);
    });
    final sample = _Sample(name: 'first', createdAt: old, updatedAt: old);
    final before = DateTime.now();
    await repository.save(sample);
    final saved = await repository.getById(sample.id);
    expect(saved.createdAt, old);
    expect(saved.updatedAt, sample.updatedAt);
    expect(saved.updatedAt.isBefore(before), isFalse);
    expect(saved.updatedAt.isAfter(DateTime.now()), isFalse);

    // Application code need not call touch when it changes the entity.
    sample.name = 'second';
    sample.updatedAt = old;
    await repository.save(sample);
    final replaced = await repository.getById(sample.id);
    expect(replaced.name, 'second');
    expect(replaced.createdAt, old);
    expect(replaced.updatedAt, sample.updatedAt);
    expect(replaced.updatedAt.isAfter(old), isTrue);
  });

  test('failed basic encoding preserves stored and in-memory timestamps',
      () async {
    final factory = createFactory();
    final name = 'timestamps-failure-${UuidValue.generate()}';
    var failEncoding = false;
    final repository = IndexedDbRepository<_Sample, UuidValue>(
      factory: factory,
      databaseName: name,
      storeName: 'samples',
      encode: (sample) {
        if (failEncoding) throw const FormatException('cannot encode');
        return _encode(sample);
      },
      decode: _decode,
    );
    addTearDown(() async {
      await repository.close();
      await factory.deleteDatabase(name);
    });
    final sample = _Sample(name: 'original', createdAt: old, updatedAt: old);
    await repository.save(sample);
    final savedAt = sample.updatedAt;
    sample.name = 'unsaved';
    sample.updatedAt = old;
    failEncoding = true;
    await expectLater(
        repository.save(sample), throwsA(isA<RepositoryException>()));
    expect(sample.updatedAt, old);
    final persisted = await repository.getById(sample.id);
    expect(persisted.name, 'original');
    expect(persisted.updatedAt, savedAt);
  });

  test('basic save timestamps owned entities and restores them on failure',
      () async {
    final factory = createFactory();
    final name = 'timestamps-owned-${UuidValue.generate()}';
    var failEncoding = false;
    final repository = IndexedDbRepository<_Sample, UuidValue>(
      factory: factory,
      databaseName: name,
      storeName: 'samples',
      encode: (sample) {
        if (failEncoding) throw const FormatException('cannot encode');
        return _encode(sample);
      },
      decode: _decode,
      persistedEntities: _persistedEntities,
    );
    addTearDown(() async {
      await repository.close();
      await factory.deleteDatabase(name);
    });
    final nested = _Child(name: 'nested', createdAt: old, updatedAt: old);
    final child = _Child(
      name: 'child',
      children: [nested],
      createdAt: old,
      updatedAt: old,
    );
    final sample = _Sample(
      name: 'root',
      children: [child],
      createdAt: old,
      updatedAt: old,
    );
    await repository.save(sample);
    final savedAt = sample.updatedAt;
    final persisted = await repository.getById(sample.id);
    expect(savedAt.isAfter(old), isTrue);
    for (final entity in [child, nested, ..._persistedEntities(persisted)]) {
      expect(entity.createdAt, old);
      expect(entity.updatedAt, savedAt);
    }

    sample.updatedAt = old;
    child.updatedAt = DateTime.utc(2001);
    nested.updatedAt = DateTime.utc(2002);
    failEncoding = true;
    await expectLater(
        repository.save(sample), throwsA(isA<RepositoryException>()));
    expect(sample.updatedAt, old);
    expect(child.updatedAt, DateTime.utc(2001));
    expect(nested.updatedAt, DateTime.utc(2002));
    final unchanged = await repository.getById(sample.id);
    for (final entity in [unchanged, ..._persistedEntities(unchanged)]) {
      expect(entity.updatedAt, savedAt);
    }
  });

  test('conditional timestamps preserve request digests and receipt replay',
      () async {
    final factory = createFactory();
    final name = 'timestamps-conditional-${UuidValue.generate()}';
    var stampedEncodes = 0;
    final child = _Child(name: 'child', createdAt: old, updatedAt: old);
    final repository = IndexedDbRepository<_Sample, UuidValue>(
      factory: factory,
      databaseName: name,
      storeName: 'samples',
      encode: (sample) {
        if (sample.updatedAt != old) stampedEncodes++;
        return _encode(sample);
      },
      decode: _decode,
      persistedEntities: (sample) {
        expect(identical(sample.children.single, child), isFalse);
        return _persistedEntities(sample);
      },
    );
    addTearDown(() async {
      await repository.close();
      await factory.deleteDatabase(name);
    });
    final sample = _Sample(
      name: 'first',
      children: [child],
      createdAt: old,
      updatedAt: old,
    );
    final request = ConditionalCommit<_Sample, UuidValue>(
      operationId: UuidValue.generate(),
      mutations: [
        ConditionalMutation.put(sample,
            expected: const ExpectedRevision.absent()),
      ],
    );
    final digest = repository.digestFor(request);
    expect(stampedEncodes, 0);
    final before = DateTime.now();
    final result = await repository.commitConditional(request);
    expect(result.decision, CommitDecision.committed);
    expect(result.payloadDigest, digest);
    expect(sample.updatedAt, old);
    expect(child.updatedAt, old);
    expect(repository.digestFor(request), digest);
    final saved = await repository.getVersioned(sample.id);
    expect(saved.aggregate.createdAt, old);
    expect(saved.aggregate.updatedAt.isBefore(before), isFalse);
    expect(saved.aggregate.children.single.createdAt, old);
    expect(
        saved.aggregate.children.single.updatedAt, saved.aggregate.updatedAt);
    expect(stampedEncodes, 1);
    expect((await repository.getById(sample.id)).children.single.updatedAt,
        saved.aggregate.updatedAt);
    expect(child.updatedAt, old);

    final replay = await repository.commitConditional(request);
    expect(replay.revisions, result.revisions);
    expect((await repository.getById(sample.id)).updatedAt,
        saved.aggregate.updatedAt);
    expect((await repository.getById(sample.id)).children.single.updatedAt,
        saved.aggregate.updatedAt);
    expect(child.updatedAt, old);
    expect(stampedEncodes, 1);

    final stale = ConditionalCommit<_Sample, UuidValue>(
      operationId: UuidValue.generate(),
      mutations: [
        ConditionalMutation.put(
          _Sample(id: sample.id, name: 'stale', createdAt: old, updatedAt: old),
          expected: const ExpectedRevision.absent(),
        ),
      ],
    );
    expect((await repository.commitConditional(stale)).decision,
        CommitDecision.rejected);
    expect(stampedEncodes, 1);
    expect((await repository.getById(sample.id)).updatedAt,
        saved.aggregate.updatedAt);
    expect((await repository.getById(sample.id)).children.single.updatedAt,
        saved.aggregate.updatedAt);
    expect(child.updatedAt, old);
  });

  test('failed conditional snapshot encoding leaves request entities unchanged',
      () async {
    final factory = createFactory();
    final name = 'timestamps-conditional-failure-${UuidValue.generate()}';
    var failStampedEncoding = true;
    final repository = IndexedDbRepository<_Sample, UuidValue>(
      factory: factory,
      databaseName: name,
      storeName: 'samples',
      encode: (sample) {
        if (failStampedEncoding && sample.updatedAt != old) {
          throw const FormatException('cannot encode stamped snapshot');
        }
        return _encode(sample);
      },
      decode: _decode,
      persistedEntities: _persistedEntities,
    );
    addTearDown(() async {
      await repository.close();
      await factory.deleteDatabase(name);
    });
    final child = _Child(name: 'child', createdAt: old, updatedAt: old);
    final sample = _Sample(
      name: 'root',
      children: [child],
      createdAt: old,
      updatedAt: old,
    );
    final request = ConditionalCommit<_Sample, UuidValue>(
      operationId: UuidValue.generate(),
      mutations: [
        ConditionalMutation.put(sample,
            expected: const ExpectedRevision.absent()),
      ],
    );
    final digest = repository.digestFor(request);
    await expectLater(repository.commitConditional(request),
        throwsA(isA<RepositoryException>()));
    expect(sample.updatedAt, old);
    expect(child.updatedAt, old);
    expect(repository.digestFor(request), digest);
    await expectLater(
      repository.getById(sample.id),
      throwsA(isA<RepositoryException>().having(
        (error) => error.type,
        'type',
        RepositoryExceptionType.notFound,
      )),
    );

    failStampedEncoding = false;
    final retry = await repository.commitConditional(request);
    expect(retry.decision, CommitDecision.committed);
    expect(retry.payloadDigest, digest);
    expect(sample.updatedAt, old);
    expect(child.updatedAt, old);
    final saved = await repository.getById(sample.id);
    expect(saved.updatedAt.isAfter(old), isTrue);
    expect(saved.children.single.updatedAt, saved.updatedAt);
  });
}
