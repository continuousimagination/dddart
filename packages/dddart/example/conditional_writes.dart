import 'package:dddart/dddart.dart';

/// Revisions belong to storage. Cloning and editing preserve both timestamps.
class Counter extends AggregateRoot<UuidValue> {
  Counter(
      {required this.value, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());

  final int value;

  Counter copy({int? value}) => Counter(
        id: id,
        value: value ?? this.value,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

Future<void> main() async {
  final repository = InMemoryConditionalRepository<Counter, UuidValue>(
    clone: (counter) => counter.copy(),
  );
  final counter = Counter(value: 0, createdAt: DateTime.utc(2000));
  await repository.save(counter);
  final first = await repository.getVersioned(counter.id);
  final second = await repository.getVersioned(counter.id);
  print(
      'Starting values: ${first.aggregate.value} and ${second.aggregate.value}');

  Future<void> add(
      VersionedAggregate<Counter, UuidValue> snapshot, int delta) async {
    final before = snapshot.aggregate;
    final edit = before.copy(value: before.value + delta);
    if (edit.createdAt != counter.createdAt ||
        edit.updatedAt != before.updatedAt) {
      throw StateError('An edit changed a persistence timestamp');
    }
    await repository.saveConditional(edit,
        expected: ExpectedRevision.match(snapshot.revision));
  }

  await add(first, 1);
  try {
    await add(second, 10);
    throw StateError('A stale snapshot unexpectedly committed');
  } on RevisionConflictException<UuidValue> {
    final current = await repository.getVersioned(counter.id);
    print('Stale +10 rejected. Reapplying to ${current.aggregate.value}.');
    // Reapplying an increment makes sense here. Recheck the rule on other edits.
    await add(current, 10);
  }
  final saved = await repository.getById(counter.id);
  if (saved.createdAt != counter.createdAt || saved.value != 11) {
    throw StateError('Expected both increments on the original counter');
  }
  print('Final value: ${saved.value}');
}
