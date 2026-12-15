# Confirm a reservation once

Two people see the same booking. Sam confirms it, then a colleague saves a
copy from before Sam clicked. How do you keep the second write from sending
another confirmation? Build one application that enforces the rule in memory,
over HTTP and after reopening a SQLite file.

Start here after [your first order](../core/README.md). This standalone app
continues the [modeling guide](../../guides/modeling.md). It separates creating
a reservation from restoring one, so you can test both paths.
Use a native Dart VM with SQLite available (on Ubuntu install `libsqlite3-0`).
It opens one ephemeral loopback port and removes its temporary database on exit.
No account or external database is needed.

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

You can [create all the files at once](../../QUICKSTARTS.md#create-the-files-automatically)
or type them in as you read. For the manual path, create the application
outside the checkout.

```sh
mkdir dddart_reservation_quickstart
cd dddart_reservation_quickstart
mkdir -p lib bin test
```

Copy the [example pubspec](pubspec.yaml.txt) into that directory as `pubspec.yaml`.

## 1. Decide what must change together

Save `lib/reservation.dart`. A reservation keeps its ID when its state changes.
Two instances of `SeatCount(value: 2)` are interchangeable. A value compares
by its contents.
The reservation owns the count and confirmation flag. One decision checks the
flag, changes it and records the fact. That makes the reservation our aggregate
root. Allocating seats across multiple bookings would require another decision
about where to enforce capacity. We only check that this booking has seats.

<!-- dddart-source: docs/quickstarts/reservation/lib/reservation.dart -->
```dart
import 'package:dddart/dddart.dart';

class SeatCount extends Value {
  SeatCount({required this.value}) {
    if (value < 1) throw ArgumentError.value(value, 'value');
  }

  final int value;

  @override
  List<Object> get props => [value];
}

class ReservationConfirmed extends DomainEvent<UuidValue, UuidValue> {
  ReservationConfirmed({required super.aggregateId, required this.guestName})
    : super(eventId: UuidValue.generate(), occurredAt: DateTime.now().toUtc());

  final String guestName;
}

class AlreadyConfirmed implements Exception {}

class Reservation extends AggregateRoot<UuidValue> {
  Reservation({required this.guestName, required this.seats})
    : _confirmed = false,
      super(id: UuidValue.generate());

  Reservation.restore({
    required super.id,
    required super.createdAt,
    required super.updatedAt,
    required this.guestName,
    required this.seats,
    required bool confirmed,
  }) : _confirmed = confirmed;

  final String guestName;
  final SeatCount seats;
  bool _confirmed;
  bool get confirmed => _confirmed;

  void confirm() {
    if (_confirmed) throw AlreadyConfirmed();
    _confirmed = true;
    raiseEvent(ReservationConfirmed(aggregateId: id, guestName: guestName));
  }
}
```
<!-- /dddart-source -->

Only `confirm()` performs the transition. The named constructor rebuilds
trusted stored state without announcing a new decision. Keep this file in a
portable library. It can also run in a browser.

## 2. Store the decision

Save `lib/record.dart`. Generated serializers reconstruct an object using its
unnamed constructor and named arguments matching the persisted fields.
Annotating a class with a private `_confirmed` field and a `confirmed`
constructor argument would break that match. Give storage its own public
fields and copy the identity and timestamps in both directions. The mapping
also checks the seat count on the way back in.

<!-- dddart-source: docs/quickstarts/reservation/lib/record.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

import 'reservation.dart';

part 'record.g.dart';

@Serializable()
@GenerateSqliteRepository(tableName: 'reservations')
class ReservationRecord extends AggregateRoot<UuidValue> {
  ReservationRecord({
    required super.id,
    required super.createdAt,
    required super.updatedAt,
    required this.guestName,
    required this.seats,
    required this.confirmed,
  });

  final String guestName;
  final int seats;
  final bool confirmed;

  factory ReservationRecord.fromDomain(Reservation r) => ReservationRecord(
    id: r.id,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
    guestName: r.guestName,
    seats: r.seats.value,
    confirmed: r.confirmed,
  );

  Reservation restore() => Reservation.restore(
    id: id,
    createdAt: createdAt,
    updatedAt: updatedAt,
    guestName: guestName,
    seats: SeatCount(value: seats),
    confirmed: confirmed,
  );
}
```
<!-- /dddart-source -->

The generated part belongs to `record.dart` and uses its imports, including
`dart:convert`. The JSON builder supplies `ReservationRecordJsonSerializer`.
Use `serialize` and `deserialize` for strings or `toJson` and `fromJson` for
maps. The SQLite builder supplies `ReservationRecordSqliteRepository`.
Keep this native adapter on the server.

## 3. Check the rule and reconstruction

Save `test/reservation_test.dart`. Checking the ID alone would miss a lost
confirmation flag. Check the restored behavior and pending events too.

<!-- dddart-source: docs/quickstarts/reservation/test/reservation_test.dart -->
```dart
import 'package:dddart_reservation_quickstart/record.dart';
import 'package:dddart_reservation_quickstart/reservation.dart';
import 'package:test/test.dart';

void main() {
  test('a reservation needs at least one seat', () {
    expect(() => SeatCount(value: 0), throwsArgumentError);
    expect(() => SeatCount(value: -1), throwsArgumentError);
    expect(SeatCount(value: 2), SeatCount(value: 2));
  });

  test('only the first confirmation raises an event', () {
    final r = Reservation(guestName: 'Sam', seats: SeatCount(value: 2))
      ..confirm();
    expect(r.confirm, throwsA(isA<AlreadyConfirmed>()));
    final event = r.getUncommittedEvents().single as ReservationConfirmed;
    expect(event.guestName, r.guestName);
    expect(event.aggregateId, r.id);
  });

  test('JSON restores the rule without replaying confirmation', () {
    final r = Reservation(guestName: 'Sam', seats: SeatCount(value: 2))
      ..confirm();
    final codec = ReservationRecordJsonSerializer();
    final json = codec.serialize(ReservationRecord.fromDomain(r));
    final copy = codec.deserialize(json).restore();
    expect(copy.id, r.id);
    expect(copy.guestName, r.guestName);
    expect(copy.seats, r.seats);
    expect(copy.createdAt.isAtSameMomentAs(r.createdAt), isTrue);
    expect(copy.updatedAt.isAtSameMomentAs(r.updatedAt), isTrue);
    expect(copy.confirmed, isTrue);
    expect(copy.confirm, throwsA(isA<AlreadyConfirmed>()));
    expect(copy.getUncommittedEvents(), isEmpty);
  });
}
```
<!-- /dddart-source -->

<!-- dddart-source: docs/quickstarts/reservation/setup.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart test
```
<!-- /dddart-source -->

All three tests should pass. Try removing `_confirmed = true` and rerun
`dart test`. The second call now succeeds. Restore the assignment to continue.

## 4. Save before publishing

Save `lib/confirm.dart`. Two processes can both pass the in-memory check.
The application service asks the database to accept only the revision it
read. Only a successful write can reach the publisher. Acknowledging an event
removes it from that instance's pending batch. An in-process bus cannot
guarantee delivery across a crash between save and publish.

The route exposes a command. A caller supplies only the ID and cannot
submit a replacement confirmation flag. This local example is public.
Add authentication and check access to the specific reservation in a real
service before changing it.

<!-- dddart-source: docs/quickstarts/reservation/lib/confirm.dart -->
```dart
import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:shelf/shelf.dart';

import 'record.dart';
import 'reservation.dart';

class ConfirmReservation {
  ConfirmReservation(this.records, this.bus);

  final ConditionalAggregateRepository<ReservationRecord, UuidValue> records;
  final EventBus bus;

  Future<ReservationRecord> call(
    VersionedAggregate<ReservationRecord, UuidValue> snapshot,
  ) async {
    final reservation = snapshot.aggregate.restore()..confirm();
    final pending = reservation.captureUncommittedEvents();
    final record = ReservationRecord.fromDomain(reservation);
    await records.saveConditional(
      record,
      expected: ExpectedRevision.match(snapshot.revision),
    );
    for (final event in pending.events) {
      bus.publish(event);
      pending.acknowledge(event);
    }
    return record;
  }
}

Handler routes(ConfirmReservation confirm) {
  final app = HttpServer();
  app.addRoute('POST', '/reservations/<id>/confirm', (
    Request request,
    String id,
  ) async {
    final UuidValue key;
    try {
      key = UuidValue.fromString(id);
    } on ArgumentError {
      return Response.badRequest(body: 'Invalid reservation ID');
    }
    try {
      final saved = await confirm(await confirm.records.getVersioned(key));
      return Response.ok(
        ReservationRecordJsonSerializer().serialize(saved),
        headers: {'content-type': 'application/json'},
      );
    } on AlreadyConfirmed {
      return Response(409, body: 'Already confirmed');
    } on RevisionConflictException<UuidValue> {
      return Response(409, body: 'Reservation changed. Reload first.');
    } on RepositoryException catch (error) {
      if (error.type == RepositoryExceptionType.notFound) {
        return Response.notFound('Unknown reservation');
      }
      return Response.internalServerError(
        body: 'Check the outcome before retrying',
      );
    }
  });
  return app.buildHandler();
}
```
<!-- /dddart-source -->

The repeated HTTP call returns 409 because the booking is already confirmed.
The example also passes an old snapshot directly to the service, which
throws `RevisionConflictException`. If another writer committed between the
route’s own read and save, the route would translate that exception to 409.
Reload and reconsider the decision. A storage error can leave the outcome
unknown. [Reconcile it before retrying](../../CONDITIONAL_WRITES.md).

## 5. Confirm over HTTP, then reopen the database

Save `bin/main.dart`. Take one snapshot *before* making the request. This
reproduces the race in a fixed order, without timers. The second HTTP call
sees current state. The old snapshot still passes the domain check but fails
at the database. Closing the bus lets us count every notification.

<!-- dddart-source: docs/quickstarts/reservation/bin/main.dart -->
```dart
import 'dart:io' as io;

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:dddart_reservation_quickstart/confirm.dart';
import 'package:dddart_reservation_quickstart/record.dart';
import 'package:dddart_reservation_quickstart/reservation.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final dir = await io.Directory.systemTemp.createTemp('reservations-');
  final path = '${dir.path}/bookings.db';
  final original = Reservation(guestName: 'Sam', seats: SeatCount(value: 2));
  final bus = EventBus();
  final events = bus.on<ReservationConfirmed>().toList();
  try {
    final db = SqliteConnection.file(path);
    await db.open();
    try {
      final records = ReservationRecordSqliteRepository(db);
      await records.createTables();
      await records.saveConditional(
        ReservationRecord.fromDomain(original),
        expected: const ExpectedRevision.absent(),
      );
      final stale = await records.getVersioned(original.id);
      final confirm = ConfirmReservation(records, bus);
      await postConfirmation(confirm, original.id);
      try {
        await confirm(stale);
        throw StateError('A stale confirmation committed');
      } on RevisionConflictException<UuidValue> {
        print('Stale write rejected');
      }
    } finally {
      await db.close();
    }

    final reopened = SqliteConnection.file(path);
    await reopened.open();
    try {
      final records = ReservationRecordSqliteRepository(reopened);
      final r = (await records.getById(original.id)).restore();
      if (r.id != original.id ||
          r.guestName != original.guestName ||
          r.seats != original.seats ||
          !r.confirmed ||
          r.createdAt.millisecondsSinceEpoch !=
              original.createdAt.millisecondsSinceEpoch ||
          r.getUncommittedEvents().isNotEmpty) {
        throw StateError('Stored reservation changed');
      }
      try {
        r.confirm();
        throw StateError('Confirmed twice');
      } on AlreadyConfirmed {
        print('Reopened: already confirmed');
      }
    } finally {
      await reopened.close();
    }
  } finally {
    await bus.close();
    await dir.delete(recursive: true);
  }
  if ((await events).single.aggregateId != original.id) {
    throw StateError('Expected one event for this reservation');
  }
  print('One confirmation event');
}

Future<void> postConfirmation(ConfirmReservation confirm, UuidValue id) async {
  final server = await shelf_io.serve(
    routes(confirm),
    io.InternetAddress.loopbackIPv4,
    0,
  );
  final url = Uri.parse(
    'http://127.0.0.1:${server.port}/reservations/$id/confirm',
  );
  final client = http.Client();
  try {
    final response = await client.post(url);
    if (response.statusCode != 200) throw StateError(response.body);
    final record = ReservationRecordJsonSerializer().deserialize(response.body);
    if (record.id != id || !record.confirmed) throw StateError('Bad response');
    print('200: ${record.guestName} confirmed ${record.seats} seats');
    final again = await client.post(url);
    if (again.statusCode != 409) throw StateError('Expected a conflict');
    print('409: ${again.body}');
  } finally {
    client.close();
    await server.close(force: true);
  }
}
```
<!-- /dddart-source -->

<!-- dddart-source: docs/quickstarts/reservation/commands.sh -->
```sh
dart run bin/main.dart
```
<!-- /dddart-source -->

The program checks the reloaded identity, guest, seats, confirmation and
creation time (at millisecond precision), then tries to confirm again.

<!-- dddart-source: docs/quickstarts/reservation/expected/main.txt -->
```text
200: Sam confirmed 2 seats
409: Already confirmed
Stale write rejected
Reopened: already confirmed
One confirmation event
```
<!-- /dddart-source -->

For the smaller pieces, see [modeling](../../guides/modeling.md),
[portable contracts](../../guides/contracts.md), [SQLite](../sqlite/README.md)
and [HTTP repositories](../rest/README.md).
