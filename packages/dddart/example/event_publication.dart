import 'dart:async';

import 'package:dddart/dddart.dart';

Future<void> main() async {
  await publishToLocalListeners();
  await checkPendingEvents();
}

/// This application counts handing an event to the local bus as acceptance.
/// The bus can accept an event even when no one is listening.
class LocalBusPublisher implements EventPublisher {
  LocalBusPublisher(this.bus);

  final EventBus bus;

  @override
  Future<bool> publish(DomainEvent<Identity, Identity> event) async {
    if (bus.isClosed) {
      bus.logger.warning('Cannot publish to a closed local bus');
      return false;
    }
    bus.publish(event);
    return true;
  }
}

Future<void> publishToLocalListeners() async {
  final bus = EventBus();
  final received = bus.on<CounterChanged>().toList();
  final repository = InMemoryRepository<Counter, UuidValue>(
    eventPublisher: LocalBusPublisher(bus),
  );
  final counter = Counter();
  final event = counter.increment();
  try {
    // The repository publishes and acknowledges. Do not publish manually too.
    await repository.save(counter);
    if (counter.getUncommittedEvents().isNotEmpty) {
      throw StateError('The accepted event should have been acknowledged');
    }
    await repository.save(counter); // No new increment, no new event.
  } finally {
    await bus.close();
  }
  // Collect the entire stream so that a duplicate delivery fails the check.
  if (!identical((await received).single, event)) {
    throw StateError('Expected the original counter event');
  }
  print('Two saves, one local notification.');
}

/// A separate publisher lets us control the timing and reject a publication.
Future<void> checkPendingEvents() async {
  final publisher = DemoPublisher();
  final repository = InMemoryRepository<Counter, UuidValue>(
    eventPublisher: publisher,
  );
  final counter = Counter();
  final first = counter.increment();
  final saving = repository.save(counter);
  await publisher.started.future;
  final later = counter.increment();
  publisher.release.complete();
  await saving;
  if (counter.getUncommittedEvents().length != 1 ||
      !identical(counter.getUncommittedEvents().single, later) ||
      !identical(publisher.seen.single, first)) {
    throw StateError(
        'A save must acknowledge only its accepted captured batch');
  }
  publisher.accept = false;
  await repository.save(counter);
  if (!identical(counter.getUncommittedEvents().single, later)) {
    throw StateError('Rejected publication must remain pending');
  }
  publisher.accept = true;
  await repository.save(counter);
  if (counter.getUncommittedEvents().isNotEmpty) {
    throw StateError('Accepted retry must acknowledge its pending occurrence');
  }
  print(
      'Captured events acknowledged; later/rejected events retained for retry.');
}

class Counter extends AggregateRoot<UuidValue> {
  Counter() : super(id: UuidValue.generate());
  int value = 0;

  CounterChanged increment() {
    final event = CounterChanged(aggregateId: id, value: ++value);
    raiseEvent(event);
    return event;
  }
}

class CounterChanged extends DomainEvent<UuidValue, UuidValue> {
  CounterChanged({required super.aggregateId, required this.value})
      : super(eventId: UuidValue.generate());
  final int value;
}

/// Local test publisher: acceptance is explicit, without a cloud service.
class DemoPublisher implements EventPublisher {
  final started = Completer<void>();
  final release = Completer<void>();
  final seen = <DomainEvent<Identity, Identity>>[];
  bool accept = true;

  @override
  Future<bool> publish(DomainEvent<Identity, Identity> event) async {
    seen.add(event);
    if (!started.isCompleted) started.complete();
    await release.future;
    return accept;
  }
}
