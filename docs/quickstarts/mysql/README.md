# MySQL persistence

Generate MySQL persistence for a note and exercise it against a disposable database.

Before starting Docker, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

## Start MySQL

Start Docker and create a disposable database on `127.0.0.1:3307`. The app
writes and deletes a note in `test_db`. Use the demo password only here.

```sh
docker run --rm -d --name dddart-quickstart-mysql -p 127.0.0.1:3307:3306 -e MYSQL_ROOT_PASSWORD=test_password -e MYSQL_DATABASE=test_db mysql:8.0
```

**Stop if startup fails**, including a container name or port conflict.
Leave any existing service alone. After a successful start, run this read-only
query inside the new container. Repeat it while MySQL is initializing.

```sh
docker exec dddart-quickstart-mysql mysql -h 127.0.0.1 -u root -ptest_password -D test_db -N -e 'SELECT 1'
```

Continue when you see `1`. The client may also warn about the disposable
password on the command line.

## Set up the application

Create an empty directory **outside this repository**, then create the named files:

```sh
mkdir dddart_mysql_quickstart
cd dddart_mysql_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Start with the note the application will store. Save as `lib/note.dart`:

<!-- dddart-source: docs/quickstarts/mysql/lib/note.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_repository_mysql/dddart_repository_mysql.dart';

part 'note.g.dart';

@Serializable()
@GenerateMysqlRepository(tableName: 'quickstart_notes')
class Note extends AggregateRoot<UuidValue> {
  Note({required this.text, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());
  final String text;
}
```
<!-- /dddart-source -->

Save as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/mysql/bin/main.dart -->
```dart
import 'package:dddart_repository_mysql/dddart_repository_mysql.dart';

import 'package:dddart_mysql_quickstart/note.dart';

Future<void> main() async {
  final connection = MysqlConnection(
      host: '127.0.0.1',
      port: 3307,
      database: 'test_db',
      user: 'root',
      password: 'test_password');
  await connection.open();
  try {
    final repository = NoteMysqlRepository(connection);
    await repository.createTables();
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

Run only against the [new MySQL container](#start-mysql) after the
query returns `1`. Stop that container when you finish, even if a command
fails, with `docker stop dddart-quickstart-mysql`.

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/mysql/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/mysql/expected/main.txt -->
```text
hello: persisted
```
<!-- /dddart-source -->

The generated repository writes the note to `quickstart_notes`, reads it by ID,
and deletes it.
To query by a domain field, see the [custom MySQL example](../../../packages/dddart_repository_mysql/example/custom_repository_example.dart).
