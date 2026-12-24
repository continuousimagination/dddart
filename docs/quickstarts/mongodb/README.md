# MongoDB persistence

Generate a note repository and store it in a disposable MongoDB collection.

Before starting Docker, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

## Start MongoDB

Start Docker and create a disposable database on `127.0.0.1:27017`. The
app writes and deletes a note in the `dddart_quickstart` database.

```sh
docker run --rm -d --name dddart-quickstart-mongo -p 127.0.0.1:27017:27017 mongo:latest
```

**Stop if startup fails**, including a container name or port conflict.
Leave any existing service alone. After a successful start, run this check
inside the new container. Repeat it while MongoDB is initializing.

```sh
docker exec dddart-quickstart-mongo mongosh --quiet --eval 'db.runCommand({ping: 1})'
```

Continue when you see `ok: 1`.

## Set up the application

Create an empty directory **outside this repository**, then create the named files:

```sh
mkdir dddart_mongodb_quickstart
cd dddart_mongodb_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Start with the note the application will store. Save as `lib/note.dart`:

<!-- dddart-source: docs/quickstarts/mongodb/lib/note.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_repository_mongodb/dddart_repository_mongodb.dart';
import 'package:mongo_dart/mongo_dart.dart';

part 'note.g.dart';

@Serializable()
@GenerateMongoRepository(collectionName: 'quickstart_notes')
class Note extends AggregateRoot<UuidValue> {
  Note({required this.text, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());
  final String text;
}
```
<!-- /dddart-source -->

Save as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/mongodb/bin/main.dart -->
```dart
import 'package:dddart_repository_mongodb/dddart_repository_mongodb.dart';

import 'package:dddart_mongodb_quickstart/note.dart';

Future<void> main() async {
  final connection = MongoConnection(
      host: '127.0.0.1', port: 27017, databaseName: 'dddart_quickstart');
  await connection.open();
  try {
    final repository = NoteMongoRepository(connection.database);
    final note = Note(text: 'hello');
    await repository.save(note);
    final restored = await repository.getById(note.id);
    if (restored.id != note.id || restored.text != note.text) {
      throw StateError('The saved note did not round trip');
    }
    print('hello: persisted');
    await repository.deleteById(note.id);
  } finally {
    await connection.close();
  }
}
```
<!-- /dddart-source -->

## Run the example

Run only against the [new MongoDB container](#start-mongodb) after the
ping returns `ok: 1`. Stop that container when you finish, even if a command
fails, with `docker stop dddart-quickstart-mongo`.

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/mongodb/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/mongodb/expected/main.txt -->
```text
hello: persisted
```
<!-- /dddart-source -->

The generated repository reads the note back from MongoDB by ID and then
deletes the demo document.
For queries by fields other than ID, see the [custom MongoDB example](../../../packages/dddart_repository_mongodb/example/custom_interface_example.dart).
