import 'package:dddart/dddart.dart';

import 'lib/order_placed_event.dart';

/// A stock failure triggers a separate, local follow-up action.
class InventoryReservationFailed extends DomainEvent<UuidValue, UuidValue> {
  InventoryReservationFailed({required super.aggregateId})
      : super(eventId: UuidValue.generate());
}

class OutOfStock implements Exception {}

class Inventory {
  int available = 5;

  Future<void> reserve(int quantity) async {
    // Stand in for a service that can fail after an asynchronous boundary.
    final inStock = await Future.value(available);
    if (quantity > inStock) throw OutOfStock();
    available -= quantity;
  }
}

class FailureLog {
  int count = 0;

  void record(OutOfStock error) {
    count++;
    print('Inventory rejected an order (${error.runtimeType})');
  }
}

Future<void> main() async {
  final bus = EventBus();
  final inventory = Inventory();
  final failures = FailureLog();
  try {
    final orders = bus.on<OrderPlacedEvent>();
    // Listen before publishing. An independent listener sees both orders.
    final audit = orders.take(2).map((event) => event.aggregateId).toList();
    final followUp = bus.on<InventoryReservationFailed>().first;

    // Stream.listen's onError handles errors sent by the stream. An exception
    // escaping an async listener goes to its zone. Await the work inside the
    // try block. asyncMap also waits before processing the next order.
    final handled = orders.take(2).asyncMap((order) async {
      try {
        await inventory.reserve(order.itemCount);
        return true;
      } on OutOfStock catch (error) {
        failures.record(error);
        bus.publish(InventoryReservationFailed(aggregateId: order.aggregateId));
        return false;
      }
    }).toList();

    final large = _order(10);
    final small = _order(2);
    bus.publish(large);
    bus.publish(small);

    final results = await handled;
    final seen = await audit;
    if (results.first ||
        !results.last ||
        failures.count != 1 ||
        inventory.available != 3 ||
        seen.first != large.aggregateId ||
        seen.last != small.aggregateId ||
        (await followUp).aggregateId != large.aggregateId) {
      throw StateError('Expected one failure and a successful second order');
    }
    print('Flagged the first order for follow-up');
    print(
        'Logged ${failures.count} failure, reserved 2 items, audited ${seen.length} orders');
  } finally {
    await bus.close();
  }
}

OrderPlacedEvent _order(int quantity) => OrderPlacedEvent(
      orderId: UuidValue.generate(),
      customerId: 'demo',
      totalAmount: 10.0 * quantity,
      currency: 'USD',
      itemCount: quantity,
    );
