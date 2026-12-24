# JSON generation and round trip

Generate a serializer for a reservation, then round-trip it as a map and as
JSON text. The model stays responsible for its domain data; the serializer
owns the representation.

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

Create an empty application outside the DDDart repository:

```sh
mkdir dddart_json_quickstart
cd dddart_json_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the model

Save this file as `lib/reservation.dart`. The `.g.dart` part is generated in the
next step.

<!-- dddart-source: docs/quickstarts/json/lib/reservation.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

part 'reservation.g.dart';

@Serializable()
class Reservation extends AggregateRoot<UuidValue> {
  Reservation({
    required this.guestName,
    required this.seats,
    this.note,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  final String guestName;
  final SeatCount seats;
  final String? note;
}

@Serializable()
class SeatCount extends Value {
  factory SeatCount({required int value}) {
    if (value < 1) throw ArgumentError('At least one seat is required');
    return SeatCount._(value);
  }

  const SeatCount._(this.value);
  final int value;

  @override
  List<Object?> get props => [value];
}
```
<!-- /dddart-source -->

<a id="generate-and-use-a-serializer"></a>

## Generate and run

Save this file as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/json/bin/main.dart -->
```dart
import 'package:dddart_json_quickstart/reservation.dart';

void main() {
  final serializer = ReservationJsonSerializer();
  final original = Reservation(
    guestName: 'Sam',
    seats: SeatCount(value: 2),
  );

  final json = serializer.toJson(original);
  final text = serializer.serialize(original);
  final restored = serializer.deserialize(text);
  for (final copy in [serializer.fromJson(json), restored]) {
    if (copy.id != original.id ||
        copy.guestName != original.guestName ||
        copy.seats != original.seats ||
        copy.note != original.note) {
      throw StateError('The reservation changed during the round trip');
    }
  }

  print(json['guestName']); // Sam
  print(restored.id == original.id); // true
  print(restored.seats == original.seats); // true
}
```
<!-- /dddart-source -->

Run these commands in the application directory:

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/json/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

The program prints the serialized guest name and checks the ID and seat count:

<!-- dddart-source: docs/quickstarts/json/expected/main.txt -->
```text
Sam
true
true
```
<!-- /dddart-source -->

That completes the round trip. Use the serializer’s map methods inside a JSON
object and its string methods when sending a complete message.

The generated part shares the imports of the model library, including
`dart:convert`. Match public fields to named parameters on the unnamed
constructor. To keep confirmation private while saving it, follow the
[reservation walkthrough](../reservation/README.md).

## Adapt the wire format

<a id="control-naming-and-nulls"></a>

<details>
<summary>Use snake_case keys or include null fields</summary>

Save this file as `bin/configuration.dart`. It uses the generated reservation
serializer above to show naming and null behavior. A per-call config replaces the constructor
config, which replaces the annotation defaults. Nested serializers receive the effective config:

<!-- dddart-source: docs/quickstarts/json/bin/configuration.dart -->
```dart
import 'package:dddart_serialization/dddart_serialization.dart';

import 'package:dddart_json_quickstart/reservation.dart';

void main() {
  const apiFormat = SerializationConfig(
    fieldRename: FieldRename.snake,
    includeNullFields: true,
  );
  final serializer = ReservationJsonSerializer(apiFormat);
  final reservation = Reservation(
    guestName: 'Sam',
    seats: SeatCount(value: 2),
  );

  final wire = serializer.toJson(reservation);
  print(wire['guest_name']); // Sam
  print(wire.containsKey('note')); // true
  final restored = serializer.fromJson(wire);
  print(restored.guestName); // Sam

  // This call uses the framework settings instead of apiFormat.
  final ordinary = serializer.toJson(reservation, const SerializationConfig());
  print(ordinary['guestName']); // Sam
}
```
<!-- /dddart-source -->

Run `dart run bin/configuration.dart`.

Expected configuration output:

<!-- dddart-source: docs/quickstarts/json/expected/configuration.txt -->
```text
Sam
true
Sam
Sam
```
<!-- /dddart-source -->

</details>

<a id="give-custom-identities-a-codec"></a>

<details>
<summary>Represent an ID made of more than one field</summary>

A key is useful for lookup. A tagged value also tells a decoder what kind of
ID to rebuild. Give both sides the same type tag and codec. Save this model
and codec as `lib/issue.dart`. The reporter is an owned entity in this example.

<!-- dddart-source: docs/quickstarts/json/lib/issue.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

part 'issue.g.dart';

class IssueId extends Identity {
  const IssueId(this.repository, this.number);
  final String repository;
  final int number;

  @override
  List<Object?> get props => [repository, number];
}

class IssueIdCodec implements IdentityCodec<IssueId> {
  const IssueIdCodec();

  @override
  Object toJson(IssueId identity) => {
    'repository': identity.repository,
    'number': identity.number,
  };

  @override
  IssueId fromJson(Object? value) {
    if (value is! Map ||
        value['repository'] is! String ||
        value['number'] is! int) {
      throw const FormatException('Expected repository and integer number');
    }
    return IssueId(value['repository'] as String, value['number'] as int);
  }

  @override
  String toKey(IssueId identity) =>
      jsonEncode([identity.repository, identity.number]);

  @override
  IssueId fromKey(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! List ||
        decoded.length != 2 ||
        decoded[0] is! String ||
        decoded[1] is! int) {
      throw const FormatException('Expected canonical issue key');
    }
    return IssueId(decoded[0] as String, decoded[1] as int);
  }
}

@Serializable()
class Issue extends AggregateRoot<IssueId> {
  Issue({
    required super.id,
    required this.reporter,
    super.createdAt,
    super.updatedAt,
  });
  final Reporter reporter;
}

@Serializable()
class Reporter extends Entity<UuidValue> {
  Reporter({
    required super.id,
    required this.name,
    super.createdAt,
    super.updatedAt,
  });
  final String name;
}
```
<!-- /dddart-source -->

Save `bin/identity.dart`. The default serializer lacks the custom codec. Pass
the registry to the generated `withIdentityCodecs` constructor to make the
same operation succeed. The in-memory repository needs `persistedEntities`
to find owned entities. One save refreshes both write times while preserving
creation times. The old starting date makes that check independent of timers.

<!-- dddart-source: docs/quickstarts/json/bin/identity.dart -->
```dart
import 'package:dddart/dddart.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

import 'package:dddart_json_quickstart/issue.dart';

Future<void> main() async {
  final codecs = IdentityCodecRegistry()
    ..register<IssueId>('issue.v1', const IssueIdCodec());
  const id = IssueId('team/booking', 12);
  final key = codecs.toKey(id);
  print(codecs.fromKey<IssueId>(key) == id); // true
  print(codecs.toTaggedJson(id)['type']); // issue.v1
  final initial = DateTime.utc(2000);
  final issue = Issue(
    id: id,
    createdAt: initial,
    updatedAt: initial,
    reporter: Reporter(
      id: UuidValue.generate(),
      name: 'Sam',
      createdAt: initial,
      updatedAt: initial,
    ),
  );
  try {
    IssueJsonSerializer().serialize(issue);
    throw StateError('Expected a missing codec');
  } on SerializationException {
    print('Missing codec rejected');
  }

  final serializer = IssueJsonSerializer.withIdentityCodecs(codecs);
  final repository = InMemoryRepository<Issue, IssueId>(
    persistedEntities: serializer.persistedEntities,
  );
  await repository.save(issue);
  final copy = serializer.deserialize(serializer.serialize(issue));
  if (copy.id != id ||
      copy.reporter.id != issue.reporter.id ||
      copy.reporter.name != 'Sam' ||
      !copy.createdAt.isAtSameMomentAs(initial) ||
      !copy.reporter.createdAt.isAtSameMomentAs(initial) ||
      !copy.updatedAt.isAfter(initial) ||
      !copy.updatedAt.isAtSameMomentAs(copy.reporter.updatedAt)) {
    throw StateError('Issue did not round trip');
  }
  print('Issue and reporter saved together');
}
```
<!-- /dddart-source -->

Run `dart run build_runner build --delete-conflicting-outputs` again to
generate `issue.g.dart`, then run `dart run bin/identity.dart`.

<!-- dddart-source: docs/quickstarts/json/expected/identity.txt -->
```text
true
issue.v1
Missing codec rejected
Issue and reporter saved together
```
<!-- /dddart-source -->

</details>

See the [serialization contract](../../SERIALIZATION.md) for precedence and error behavior.
