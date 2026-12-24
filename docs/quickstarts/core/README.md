# Core model and local events

An order keeps the same ID as it changes. The order decides whether it can be
placed. The application saves the order, then tells listeners what happened.
If the save fails, the event stays on the order for the caller to handle.

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

Create an empty application outside the DDDart repository:

```sh
mkdir dddart_core_quickstart
cd dddart_core_quickstart
mkdir -p bin
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`. For an existing application, see the
[Git installation guide](../../GIT_INSTALLATION.md).

<a id="model-and-run-an-order"></a>

## Model and publish an order

Save this file as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/core/bin/main.dart -->
```dart
import 'package:dddart/dddart.dart';

class OrderPlaced extends DomainEvent<UuidValue, UuidValue> {
  OrderPlaced({required super.aggregateId})
      : super(eventId: UuidValue.generate());
}

class Order extends AggregateRoot<UuidValue> {
  Order({required this.customer}) : super(id: UuidValue.generate());

  final String customer;
  bool _placed = false;
  bool get isPlaced => _placed;

  void place() {
    if (_placed) throw StateError('The order is already placed');
    _placed = true;
    raiseEvent(OrderPlaced(aggregateId: id));
  }
}

Future<void> main() async {
  final Repository<Order, UuidValue> orders =
      InMemoryRepository<Order, UuidValue>();
  final bus = EventBus();
  final received = bus.on<OrderPlaced>().first;
  final order = Order(customer: 'Sam');

  order.place();
  final batch = order.captureUncommittedEvents();
  await orders.save(order);

  for (final event in batch.events) {
    bus.publish(event);
  }
  batch.acknowledgeAll();

  final event = await received;
  final loaded = await orders.getById(event.aggregateId);
  print('${loaded.customer}: order placed = ${loaded.isPlaced}');
  await bus.close();
}
```
<!-- /dddart-source -->

## Run it

<!-- dddart-source: docs/quickstarts/core/commands.sh -->
```sh
dart pub get
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/core/expected/main.txt -->
```text
Sam: order placed = true
```
<!-- /dddart-source -->

The listener receives the ID of the saved order. That is how it knows which
order to load. The memory repository returns the same object you saved.
Use the [reopen test](../task_tracker/README.md#4-reopen-a-sqlite-database)
to verify persistence across connections. The program subscribes before placing the order because the
local bus only delivers events to active listeners. Publishing after the save
means a failed save cannot announce a successful order.

Try adding a second `order.place();` immediately after the first. Run the
program again. The order throws `StateError` before anything is saved.
Remove the extra call to restore the successful run.

<a id="choose-your-next-step"></a>

## Where to go next

- [Build a task tracker](../task_tracker/README.md) one step at a time.
  Start in memory, then add SQLite, queries and protection against stale writes.
- For a tested application that carries one rule through JSON, SQLite and
  HTTP, [confirm a reservation once](../reservation/README.md).
- To put a rule on a value, such as a positive seat count, follow
  [Model a domain](../../guides/modeling.md) using this same application.
- To send the model across a boundary, follow the [JSON quickstart](../json/README.md).
- To choose storage for your runtime, read the [repository guide](../../guides/repositories.md).
- To read the same note after closing and reopening a database, try the
  [SQLite quickstart](../sqlite/README.md).
- To keep a note across a page refresh, try the
  [IndexedDB browser app](../indexeddb/README.md).
- For the reasoning behind capture, save, publish, and acknowledge, read the
  [domain event guide](../../../packages/dddart/DOMAIN_EVENTS_GUIDE.md).
