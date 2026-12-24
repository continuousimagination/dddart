# SQLite persistence

Save a note to a SQLite file, close the database, and read the same note
through a new connection. This uses the same `Note.title` and `readTitle`
as the [in-memory lesson](../../guides/repositories.md#start-in-memory).

This supplied SQLite adapter uses native FFI. Run on a native Dart VM with the
SQLite shared library available (macOS includes it; on Ubuntu install `libsqlite3-0`).
For browser storage, try the [IndexedDB app](../indexeddb/README.md).

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

Create an empty directory **outside this repository**, then create the named files:

```sh
mkdir dddart_sqlite_quickstart
cd dddart_sqlite_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Start with the note the application will store. Add annotations so the
builders generate both the serializer and the repository. The constructor
accepts an existing ID and timestamps to restore a saved note.
Save as `lib/note.dart`.

**Does your model have private state?** This example has only public
stored fields. A private flag such as `_done` keeps callers from bypassing
a rule, but the generator cannot reconstruct it automatically. Keep the
flag private. Map it to a public field on a separate storage record,
then restore the model without raising another event. Follow the
[task tracker round trip](../task_tracker/README.md#3-restore-private-state-from-json)
for the complete mapping and test.

<!-- dddart-source: docs/quickstarts/sqlite/lib/note.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';

part 'note.g.dart';

@Serializable()
@GenerateSqliteRepository(tableName: 'quickstart_notes')
class Note extends AggregateRoot<UuidValue> {
  Note({required this.title, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());

  final String title;
}
```
<!-- /dddart-source -->

Save this as `bin/main.dart`. The generated `NoteSqliteRepository` implements
the same repository interface. The reader needs only that interface and
the ID of the saved note.

<!-- dddart-source: docs/quickstarts/sqlite/bin/main.dart -->
```dart
import 'dart:io';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';

import 'package:dddart_sqlite_quickstart/note.dart';

Future<String> readTitle(
  Repository<Note, UuidValue> notes,
  UuidValue id,
) async {
  final note = await notes.getById(id);
  if (note.id != id) throw StateError('Expected the saved note ID');
  return note.title;
}

Future<void> saveNote(String path, Note note) async {
  final writer = SqliteConnection.file(path);
  await writer.open();
  try {
    final repository = NoteSqliteRepository(writer);
    await repository.createTables();
    await repository.save(note);
  } finally {
    await writer.close();
  }
}

Future<void> main() async {
  final directory = await Directory.systemTemp.createTemp('dddart-note-');
  final path = directory.uri.resolve('notes.db').toFilePath();
  try {
    final note = Note(title: 'Ship the first version');
    await saveNote(path, note);

    final reader = SqliteConnection.file(path);
    await reader.open();
    try {
      final notes = NoteSqliteRepository(reader);
      final title = await readTitle(notes, note.id);
      if (title != note.title) {
        throw StateError('The note title changed after reopening SQLite');
      }
      print(title);
      print('Same note after reopening SQLite');
    } finally {
      await reader.close();
    }
  } finally {
    await directory.delete(recursive: true);
  }
}
```
<!-- /dddart-source -->

## Run the example

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/sqlite/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/sqlite/expected/main.txt -->
```text
Ship the first version
Same note after reopening SQLite
```
<!-- /dddart-source -->

The reader opens the file after the writer closes it. It checks the ID and
title, then the app closes the reader and deletes its temporary directory.
For a long-lived application, choose a stable file location, keep the note's
ID for future lookups, and leave the file in place. See the
[SQLite guide](../../../packages/dddart_repository_sqlite/README.md) for
schema and connection management.

## Keep an existing database

`createTables()` creates missing tables. When you add a required field,
regenerating Dart code alone leaves old rows without a value and old
tables without a column. Back up the database, plan a default or backfill
and test the upgrade on a copy. [Add priority to existing tasks](../task_tracker/README.md#8-migrate-an-existing-database)
to see the schema and version change together in a transaction.

To show a list instead of one note, [filter and page through records](../../guides/repositories.md#retrieve-multiple-records).
Try the [reservation walkthrough](../reservation/README.md) to check that
a domain rule still holds after reloading an aggregate.
