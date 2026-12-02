import 'dart:async';

import 'package:dddart/dddart.dart';
import 'package:test/test.dart';

class _Note extends AggregateRoot<UuidValue> {
  _Note({UuidValue? id, super.createdAt, super.updatedAt, this.text = ''})
      : super(id: id ?? UuidValue.generate());

  String text;

  // Deliberately let the constructor default updatedAt: the repository must
  // retain its persisted timestamp on detached reads, not manufacture a new one.
  _Note clone() => _Note(id: id, createdAt: createdAt, text: text);
}

class _Changed extends DomainEvent<UuidValue, UuidValue> {
  _Changed(UuidValue id)
      : super(eventId: UuidValue.generate(), aggregateId: id);
}

class _Entry extends Entity<UuidValue> {
  _Entry({required super.id, required super.updatedAt});
}

class _RejectingPublisher implements EventPublisher {
  @override
  Future<bool> publish(DomainEvent<Identity, Identity> event) async => false;
}

void main() {
  final old = DateTime.utc(2000);

  test('ordinary saves stamp the aggregate without changing creation time',
      () async {
    final note = _Note(createdAt: old, updatedAt: old);
    final repository = InMemoryRepository<_Note, UuidValue>();
    final before = DateTime.now();

    await repository.save(note);

    final stored = await repository.getById(note.id);
    expect(stored.updatedAt.isBefore(before), isFalse);
    expect(stored.updatedAt.isAfter(DateTime.now()), isFalse);
    expect(stored.createdAt, old);
    note.text = 'unsaved edit';
    final lastSave = note.updatedAt;
    expect((await repository.getById(note.id)).updatedAt, lastSave);
  });

  test('timestamp is refreshed before the persistence callback serializes it',
      () async {
    final note = _Note(updatedAt: old);
    DateTime? persistedAt;
    await saveWithEvents(
      aggregate: note,
      persist: () async => persistedAt = note.updatedAt,
    );
    expect(persistedAt, isNot(old));
    expect(note.updatedAt, persistedAt);
  });

  test('owned entities are stamped together and restored by object identity',
      () async {
    final note = _Note(updatedAt: old);
    final first = _Entry(id: note.id, updatedAt: old);
    final otherTime = DateTime.utc(2001);
    final second = _Entry(id: note.id, updatedAt: otherTime);
    await expectLater(
      saveWithEvents(
        aggregate: note,
        entities: [first, first, second, note],
        persist: () async {
          expect(note.updatedAt, isNot(old));
          expect(first.updatedAt, note.updatedAt);
          expect(second.updatedAt, note.updatedAt);
          throw StateError('graph write rejected');
        },
      ),
      throwsStateError,
    );
    expect(note.updatedAt, old);
    expect(first.updatedAt, old);
    expect(second.updatedAt, otherTime);
  });

  test('failed entity enumeration changes no timestamps', () async {
    final note = _Note(updatedAt: old);
    final child = _Entry(id: UuidValue.generate(), updatedAt: old);
    Iterable<Entity<Identity>> children() sync* {
      yield child;
      throw StateError('invalid graph');
    }

    var persisted = false;
    await expectLater(
      saveWithEvents(
        aggregate: note,
        entities: children(),
        persist: () async => persisted = true,
      ),
      throwsStateError,
    );
    expect(persisted, isFalse);
    expect(note.updatedAt, old);
    expect(child.updatedAt, old);
  });

  test('in-memory repositories maintain explicitly enumerated owned entities',
      () async {
    final note = _Note(updatedAt: old);
    final child = _Entry(id: UuidValue.generate(), updatedAt: old);
    final ordinary = InMemoryRepository<_Note, UuidValue>(
      persistedEntities: (_) => [child],
    );
    await ordinary.save(note);
    expect(child.updatedAt, note.updatedAt);

    final conditional = InMemoryConditionalRepository<_Note, UuidValue>(
      clone: (note) => note.clone(),
      persistedEntities: (_) => [child],
    );
    child.updatedAt = old;
    await conditional.saveConditional(
      note,
      expected: const ExpectedRevision.absent(),
    );
    expect(child.updatedAt, note.updatedAt);
    final committed = child.updatedAt;
    await expectLater(
      conditional.saveConditional(
        note,
        expected: const ExpectedRevision.absent(),
      ),
      throwsA(isA<RevisionConflictException<UuidValue>>()),
    );
    expect(child.updatedAt, committed);
  });

  test('conditional snapshots retain the saved timestamp across reads',
      () async {
    final repository = InMemoryConditionalRepository<_Note, UuidValue>(
      clone: (note) => note.clone(),
    );
    final note = _Note(createdAt: old, updatedAt: old);
    final firstRevision = await repository.saveConditional(
      note,
      expected: const ExpectedRevision.absent(),
    );
    final first = await repository.getVersioned(note.id);
    expect(first.aggregate.updatedAt, note.updatedAt);
    expect(first.aggregate.updatedAt, isNot(old));
    expect((await repository.getById(note.id)).updatedAt, note.updatedAt);
    expect(first.aggregate.createdAt, old);

    final edited = first.aggregate;
    edited.text = 'persisted edit';
    edited.updatedAt = old;
    final before = DateTime.now();
    await repository.saveConditional(
      edited,
      expected: ExpectedRevision.match(firstRevision),
    );
    final saved = await repository.getVersioned(note.id);
    expect(saved.aggregate.text, 'persisted edit');
    expect(saved.aggregate.updatedAt, edited.updatedAt);
    expect(saved.aggregate.updatedAt.isBefore(before), isFalse);

    final staleTimestamp = note.updatedAt;
    await expectLater(
      repository.saveConditional(
        note,
        expected: ExpectedRevision.match(firstRevision),
      ),
      throwsA(isA<RevisionConflictException<UuidValue>>()),
    );
    expect(note.updatedAt, staleTimestamp);
    final afterConflict = await repository.getVersioned(note.id);
    expect(afterConflict.revision, saved.revision);
    expect(afterConflict.aggregate.updatedAt, saved.aggregate.updatedAt);
    expect(afterConflict.aggregate.text, 'persisted edit');
  });

  test('failed persistence restores the caller timestamp without publication',
      () async {
    final note = _Note(updatedAt: old);
    await expectLater(
      saveWithEvents(
        aggregate: note,
        persist: () async => throw StateError('write rejected'),
      ),
      throwsStateError,
    );
    expect(note.updatedAt, old);
  });

  test('a failed pending write does not undo a later timestamp change',
      () async {
    final note = _Note(updatedAt: old);
    final write = Completer<void>();
    final pending = saveWithEvents(
      aggregate: note,
      persist: () => write.future,
    );
    final rejection = expectLater(pending, throwsStateError);
    final later = DateTime.utc(2100);
    note.updatedAt = later;
    write.completeError(StateError('write rejected'));
    await rejection;
    expect(note.updatedAt, later);
  });

  test('event publication rejection keeps the committed timestamp', () async {
    final note = _Note(updatedAt: old);
    note.raiseEvent(_Changed(note.id));
    final repository = InMemoryConditionalRepository<_Note, UuidValue>(
      clone: (note) => note.clone(),
      eventPublisher: _RejectingPublisher(),
    );
    await repository.save(note);
    expect(note.updatedAt, isNot(old));
    expect((await repository.getById(note.id)).updatedAt, note.updatedAt);
    expect(note.getUncommittedEvents(), hasLength(1));
  });

  test('an older failure cannot undo a later save with the same timestamp',
      () async {
    final note = _Note(updatedAt: old);
    final pendingWrite = Completer<void>();
    final pending = saveWithEvents(
      aggregate: note,
      persist: () => pendingWrite.future,
    );
    final firstTimestamp = note.updatedAt;
    final rejection = expectLater(pending, throwsStateError);
    await saveWithEvents(
      aggregate: note,
      persist: () async {
        // Reproduce equal timestamps deterministically, as with a coarse clock.
        note.updatedAt = firstTimestamp;
      },
    );
    pendingWrite.completeError(StateError('older write failed'));
    await rejection;
    expect(note.updatedAt, firstTimestamp);
  });

  test('nested save failures restore the original timestamp', () async {
    final note = _Note(updatedAt: old);
    await expectLater(
      saveWithEvents(
        aggregate: note,
        persist: () => saveWithEvents(
          aggregate: note,
          persist: () async => throw StateError('inner write failed'),
        ),
      ),
      throwsStateError,
    );
    expect(note.updatedAt, old);
  });
}
