import 'package:dddart/dddart.dart';
import 'package:test/test.dart';

import '../event_publication.dart';

void main() {
  test('a failed write publishes nothing and a saved event is sent once',
      () async {
    final bus = EventBus();
    final received = bus.on<CounterChanged>().toList();
    final outgoing = bus.onPublished<CounterChanged>().toList();
    final publisher = LocalBusPublisher(bus);
    final counter = Counter();
    final local = counter.increment();
    final remote = Counter().increment();
    try {
      await expectLater(
        saveWithEvents(
          aggregate: counter,
          persist: () async => throw StateError('Write rejected'),
          publisher: publisher,
        ),
        throwsStateError,
      );
      expect(counter.getUncommittedEvents(), [same(local)]);

      final repository = InMemoryRepository<Counter, UuidValue>(
        eventPublisher: publisher,
      );
      await repository.save(counter);
      expect(counter.getUncommittedEvents(), isEmpty);
      await repository.save(counter);
      bus.deliver(remote);
    } finally {
      await bus.close();
    }
    expect(await received, [same(local), same(remote)]);
    expect(await outgoing, [same(local)]);
  });

  test('a closed bus rejects publication without failing the write', () async {
    final bus = EventBus();
    await bus.close();
    final repository = InMemoryRepository<Counter, UuidValue>(
      eventPublisher: LocalBusPublisher(bus),
    );
    final counter = Counter();
    final event = counter.increment();
    await repository.save(counter);
    expect(await repository.getById(counter.id), same(counter));
    expect(counter.getUncommittedEvents(), [same(event)]);
  });

  test('acceptance with no subscribers leaves nothing for a late listener',
      () async {
    final bus = EventBus();
    final publisher = LocalBusPublisher(bus);
    final accepted = await publisher.publish(Counter().increment());
    final late = bus.on<CounterChanged>().toList();
    await bus.close();
    expect(accepted, isTrue);
    expect(await late, isEmpty);
  });
}
