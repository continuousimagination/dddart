# DynamoDB Local persistence

Generate a note repository and run it against DynamoDB Local.

Before starting Docker, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

## Start DynamoDB Local

Start Docker and create a disposable DynamoDB Local instance. The demo
creates and deletes a `quickstart_notes` table on `127.0.0.1:8000`. It
uses local credentials and requires no AWS account.

```sh
docker run --rm -d --name dddart-quickstart-dynamo -p 127.0.0.1:8000:8000 amazon/dynamodb-local:latest -jar DynamoDBLocal.jar -inMemory -sharedDb
```

**Stop if startup fails**, including a container name or port conflict.
Leave any existing service alone. After a successful start, confirm the
new container is running.

```sh
docker inspect --format '{{.State.Running}}' dddart-quickstart-dynamo
```

Expect `true`. The program below verifies the service itself by requesting
a table list before creating any table. If the check fails, inspect
`docker logs dddart-quickstart-dynamo` and retry once the service is ready.

## Set up the application

Create an empty directory **outside this repository**, then create the named files:

```sh
mkdir dddart_dynamodb_quickstart
cd dddart_dynamodb_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Start with the note the application will store. Save as `lib/note.dart`:

<!-- dddart-source: docs/quickstarts/dynamodb/lib/note.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_repository_dynamodb/dddart_repository_dynamodb.dart';

part 'note.g.dart';

@Serializable()
@GenerateDynamoRepository(tableName: 'quickstart_notes')
class Note extends AggregateRoot<UuidValue> {
  Note({required this.text, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());
  final String text;
}
```
<!-- /dddart-source -->

Save as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/dynamodb/bin/main.dart -->
```dart
import 'package:dddart_repository_dynamodb/dddart_repository_dynamodb.dart';

import 'package:dddart_dynamodb_quickstart/note.dart';

Future<void> main() async {
  final connection = DynamoConnection.local();
  final repository = NoteDynamoRepository(connection);
  try {
    // A successful ListTables response confirms the local API is ready.
    await connection.client.listTables(limit: 1);
    print('DynamoDB Local is ready');

    // This demo owns its table in a fresh, disposable DynamoDB Local instance.
    await repository.createTable();
    try {
      final note = Note(text: 'hello');
      await repository.save(note);
      final restored = await repository.getById(note.id);
      if (restored.id != note.id || restored.text != note.text) {
        throw StateError('The saved note did not round trip');
      }
      print('hello: persisted');
    } finally {
      await connection.client.deleteTable(tableName: 'quickstart_notes');
    }
  } finally {
    connection.dispose();
  }
}
```
<!-- /dddart-source -->

## Run the example

Run only against the [new DynamoDB Local container](#start-dynamodb-local).
If you see a connection error before the readiness message, check startup
and retry `dart run bin/main.dart`. Stop your container when finished, even
if a command fails, with `docker stop dddart-quickstart-dynamo`.

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/dynamodb/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/dynamodb/expected/main.txt -->
```text
DynamoDB Local is ready
hello: persisted
```
<!-- /dddart-source -->

The generated repository loads the note by its partition key. The program deletes
its temporary table when finished.
For a read that needs a secondary index, see the [custom query example](../../../packages/dddart_repository_dynamodb/example/custom_interface_example.dart).
