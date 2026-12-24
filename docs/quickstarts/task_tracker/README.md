# Build a task tracker

Build one command-line app from the first rule through a working SQLite
database. Add a task, close the program, list it again and complete it.
Two people may try to finish it, but only one completion should be announced.

**Trying the finished app?** Run the [demo and tests](#run-the-finished-app)
and then [use your own tasks](#use-your-own-tasks). With no arguments the
demo works in memory. With commands it opens `tasks.db` in the current
directory. Keep this project in its own directory.

**Building it yourself?** Each step adds a file or a test. Keep the same
project and run each check before going on. The first two steps need only
the core model and events. Later steps use generated JSON and native SQLite.

## Set up the application

Check `dart --version` against the [example pubspec](pubspec.yaml.txt).
Use a native Dart VM, Git and network access for Pub. For SQLite, macOS
includes the shared library and Ubuntu users can install `libsqlite3-0`.

In Bash, outside the DDDart checkout, create an empty project.

```sh
mkdir task_tracker
cd task_tracker
mkdir bin lib test
```

Copy [pubspec.yaml](pubspec.yaml.txt) here. Keep the package name
`task_tracker` because the examples use it in imports. For a project of
your own, see [installing into an existing app](../../GIT_INSTALLATION.md).
Save the following as `analysis_options.yaml` to include generated code in
the same recommended lint checks as your own code.

<!-- dddart-source: docs/quickstarts/task_tracker/analysis_options.yaml -->
```yaml
include: package:lints/recommended.yaml
```
<!-- /dddart-source -->

Run `dart pub get` once. Stay beside `pubspec.yaml` for the rest of the guide.

## 1. Complete a task once

Save `lib/task.dart`. A task keeps the same ID when it changes. The task enforces its rule in
`complete()`. Read that method first. It rejects a second
attempt before changing state or recording a second event.

<!-- dddart-source: docs/quickstarts/task_tracker/lib/task.dart -->
```dart
import 'package:dddart/dddart.dart';

class AlreadyDone implements Exception {}

class Task extends AggregateRoot<UuidValue> {
  Task({required this.title, this.priority = 1})
    : _done = false,
      super(id: UuidValue.generate()) {
    if (title.trim().isEmpty) throw ArgumentError('Give the task a title.');
  }

  Task.restore({
    required super.id,
    required super.createdAt,
    required super.updatedAt,
    required this.title,
    required this.priority,
    required this._done,
  });

  final String title;
  final int priority;
  bool _done;
  bool get done => _done;

  void complete() {
    if (_done) throw AlreadyDone();
    _done = true;
    raiseEvent(TaskCompleted(aggregateId: id));
  }
}

class TaskCompleted extends DomainEvent<UuidValue, UuidValue> {
  TaskCompleted({required super.aggregateId})
    : super(eventId: UuidValue.generate());
}
```
<!-- /dddart-source -->

`TaskCompleted` has two IDs. The task ID tells a listener what changed.
The event ID identifies this occurrence. The task records it locally. No
listener has received it yet. The `restore` constructor will let us rebuild
a saved task later without running `complete()` again.

Save `test/task_test.dart` and run `dart test test/task_test.dart`.

<!-- dddart-source: docs/quickstarts/task_tracker/test/task_test.dart -->
```dart
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

void main() {
  test('a second completion cannot raise a second event', () {
    final task = Task(title: 'Renew library card');
    task.complete();
    expect(task.done, isTrue);
    expect(task.complete, throwsA(isA<AlreadyDone>()));
    final event = task.getUncommittedEvents().single;
    expect(event, isA<TaskCompleted>());
    expect(event.aggregateId, task.id);
  });
}
```
<!-- /dddart-source -->

Expect one passing test. Try commenting out the guard in `complete()`.
The test should now fail on the second call. Restore the guard before moving on.

## 2. Save in memory and notify a listener

Save `bin/memory.dart`. Subscribe first because a local bus has no replay.
Take a snapshot of the pending events before saving, then publish only that
batch. If the save throws, the listener never hears about the change.

<!-- dddart-source: docs/quickstarts/task_tracker/bin/memory.dart -->
```dart
import 'package:dddart/dddart.dart';
import 'package:task_tracker/task.dart';

Future<void> main() async {
  final tasks = InMemoryRepository<Task, UuidValue>();
  final bus = EventBus();
  try {
    final received = bus.on<TaskCompleted>().first;
    final task = Task(title: 'Renew library card')..complete();
    final pending = task.captureUncommittedEvents();
    await tasks.save(task);
    for (final event in pending.events) {
      bus.publish(event);
      pending.acknowledge(event);
    }
    final saved = await tasks.getById((await received).aggregateId);
    print('Completed: ${saved.title}');
  } finally {
    await bus.close();
  }
}
```
<!-- /dddart-source -->

<!-- dddart-source: docs/quickstarts/task_tracker/memory.sh -->
```sh
dart run bin/memory.dart
```
<!-- /dddart-source -->

<!-- dddart-source: docs/quickstarts/task_tracker/expected/memory.txt -->
```text
Completed: Renew library card
```
<!-- /dddart-source -->

The in-memory repository returns the same object you saved. This checks the
order of operations. The later reopen test will prove the data survived.
The bus accepts local notifications. If you want a repository to handle
publication for you, [compare EventBus and EventPublisher](../../../packages/dddart/DOMAIN_EVENTS_GUIDE.md#choose-an-event-bus-or-publisher).

## 3. Restore private state from JSON

A natural next step is to annotate `Task`. The generator cannot rebuild
`_done` from a matching public field. Making it writable would let callers
skip the business rule. Instead, save a public `TaskRecord` and map it to
`Task.restore` on the way back. Named parameter `done` initializes `_done`.
The original ID, timestamps and decision travel with the record. Pending
events stay on the original task.

Save `lib/record.dart`. The JSON and SQLite annotations let one build
generate both adapters. The generated part uses this library’s imports,
including `dart:convert`.

<!-- dddart-source: docs/quickstarts/task_tracker/lib/record.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

import 'task.dart';

part 'record.g.dart';
part 'queries.dart';

@Serializable()
@GenerateSqliteRepository(tableName: 'tasks')
class TaskRecord extends AggregateRoot<UuidValue> {
  TaskRecord({
    required super.id,
    required super.createdAt,
    required super.updatedAt,
    required this.title,
    required this.priority,
    required this.done,
  });

  final String title;
  final int priority;
  final bool done;

  factory TaskRecord.fromDomain(Task task) => TaskRecord(
    id: task.id,
    createdAt: task.createdAt,
    updatedAt: task.updatedAt,
    title: task.title,
    priority: task.priority,
    done: task.done,
  );

  Task restore() => Task.restore(
    id: id,
    createdAt: createdAt,
    updatedAt: updatedAt,
    title: title,
    priority: priority,
    done: done,
  );
}
```
<!-- /dddart-source -->

For now, create `lib/queries.dart` containing the single line
`part of 'record.dart';`. In [step 5](#5-list-and-filter-tasks) you’ll add the
query there. If you downloaded the app, keep the complete file.

Save `test/record_test.dart`.

<!-- dddart-source: docs/quickstarts/task_tracker/test/record_test.dart -->
```dart
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

void main() {
  test('restoring JSON preserves the decision without replaying it', () {
    final task = Task(title: 'Renew library card')..complete();
    final codec = TaskRecordJsonSerializer();
    final json = codec.serialize(TaskRecord.fromDomain(task));
    final restored = codec.deserialize(json).restore();
    expect(restored.id, task.id);
    expect(restored.done, isTrue);
    expect(restored.complete, throwsA(isA<AlreadyDone>()));
    expect(restored.getUncommittedEvents(), isEmpty);
  });
}
```
<!-- /dddart-source -->

```sh
dart run build_runner build --delete-conflicting-outputs
dart test test/record_test.dart
```

If you see an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check for a successful build before changing dependencies. Expect a passing
test and a new `lib/record.g.dart`. Edit the source and regenerate whenever
the stored fields change. For other shapes, see [serialization](../../SERIALIZATION.md#rebuild-private-state).

## 4. Reopen a SQLite database

Save `lib/database.dart`. Each connection calls `prepare`. Start with the
empty database path, version zero. It creates the tables and marks the file
as version two, our current schema. A second call can reuse those tables.
[Step 8](#8-migrate-an-existing-database) explains the version-one path.

<!-- dddart-source: docs/quickstarts/task_tracker/lib/database.dart -->
```dart
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';

import 'record.dart';

Future<TaskRecordSqliteRepository> prepare(SqliteConnection db) async {
  final tasks = TaskRecordSqliteRepository(db);
  await db.transaction(() async {
    final version = (await db.query('PRAGMA user_version'))
        .single
        .values
        .single;
    switch (version) {
      case 0:
        final tables = await db.query(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        );
        if (tables.isNotEmpty) throw StateError('Unknown unversioned database');
        await tasks.createTables();
      case 1:
        await db.execute(
          'ALTER TABLE "tasks" ADD COLUMN "priority" INTEGER NOT NULL DEFAULT 1',
        );
      case 2:
        return;
      default:
        throw StateError('Unsupported task database version: $version');
    }
    await db.execute('PRAGMA user_version = 2');
  });
  return tasks;
}
```
<!-- /dddart-source -->

Save `test/storage_test.dart`. It creates a temporary file, saves a record,
closes the writer and reads the task by ID through a new connection.
`ExpectedRevision.absent()` prevents accidental replacement on creation.

<!-- dddart-source: docs/quickstarts/task_tracker/test/storage_test.dart -->
```dart
import 'dart:io';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:task_tracker/database.dart';
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

void main() {
  test('a second connection reads the saved task', () async {
    final dir = await Directory.systemTemp.createTemp('tasks-');
    addTearDown(() => dir.delete(recursive: true));
    final path = dir.uri.resolve('tasks.db').toFilePath();
    final task = Task(title: 'Renew library card');
    final writer = SqliteConnection.file(path);
    await writer.open();
    try {
      final tasks = await prepare(writer);
      await tasks.saveConditional(
        TaskRecord.fromDomain(task),
        expected: const ExpectedRevision.absent(),
      );
    } finally {
      await writer.close();
    }

    final reader = SqliteConnection.file(path);
    await reader.open();
    addTearDown(reader.close);
    final tasks = await prepare(reader);
    final saved = (await tasks.getById(task.id)).restore();
    expect(saved.id, task.id);
    expect(saved.title, task.title);
    expect(saved.done, isFalse);
  });
}
```
<!-- /dddart-source -->

Run `dart test test/storage_test.dart`. The test removes its own file.
A green result means the task can be reconstructed without the original
Dart object.

## 5. List and filter tasks

How do I retrieve multiple records? The basic `Repository` knows how to
load one ID. A screen needs a particular order, filter and page size.
An unbounded `getAll()` would leave those decisions to every caller.

Replace `lib/queries.dart` with the following code. The `part of` directive
keeps the extension and the generator’s private row helpers in the same
library. This query is specific to the SQLite mapping of this flat record.
For a contract that can have multiple implementations, see the
[custom repository interface](../../../packages/dddart_repository_sqlite/example/lib/custom_user.dart).

<!-- dddart-source: docs/quickstarts/task_tracker/lib/queries.dart -->
```dart
part of 'record.dart';

extension TaskQueries on TaskRecordSqliteRepository {
  Future<List<TaskRecord>> page({
    bool onlyOpen = false,
    int limit = 20,
    int offset = 0,
  }) async {
    RangeError.checkValueInInterval(limit, 1, 100, 'limit');
    RangeError.checkNotNegative(offset, 'offset');
    final rows = await _connection.query(
      'SELECT * FROM "tasks" WHERE (? = 0 OR "done" = 0) '
      'ORDER BY "priority" DESC, "title", "id" LIMIT ? OFFSET ?',
      [onlyOpen ? 1 : 0, limit, offset],
    );
    return [for (final row in rows) _serializer.fromJson(_rowToJson(row))];
  }
}
```
<!-- /dddart-source -->

`page(onlyOpen: true, limit: 10, offset: 0)` requests the first ten open
tasks. Increase the offset by ten for the next page. Priority sorts high
to low. Title and ID break ties, so equal priorities have a stable order.
The query binds user inputs as parameters. An insertion between requests can
move a row to a different page. For a changing feed, consider a cursor over
the sort keys.

Save `test/queries_test.dart` and run `dart test test/queries_test.dart`.

<!-- dddart-source: docs/quickstarts/task_tracker/test/queries_test.dart -->
```dart
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:task_tracker/database.dart';
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

void main() {
  test('page through open tasks by priority, then title and ID', () async {
    final db = SqliteConnection.memory();
    await db.open();
    addTearDown(db.close);
    final tasks = await prepare(db);
    for (final task in [
      Task(title: 'Buy milk'),
      Task(title: 'Print ticket', priority: 2),
      Task(title: 'Archive receipt')..complete(),
    ]) {
      await tasks.save(TaskRecord.fromDomain(task));
    }
    expect(await tasks.page(), hasLength(3));
    final first = await tasks.page(onlyOpen: true, limit: 1);
    final next = await tasks.page(onlyOpen: true, limit: 1, offset: 1);
    expect(first.single.title, 'Print ticket');
    expect(next.single.title, 'Buy milk');
    expect(await tasks.page(onlyOpen: true, offset: 2), isEmpty);
    await expectLater(tasks.page(limit: 0), throwsRangeError);
  });
}
```
<!-- /dddart-source -->

The two open pages should return Print ticket and Buy milk, in that order.
The completed receipt appears only when the filter is off.

## 6. Prevent a second writer from winning

Save `lib/complete.dart`. A versioned read pairs a record with an opaque
revision. `saveConditional` checks that revision during the write. Only the
successful writer reaches the event loop.

<!-- dddart-source: docs/quickstarts/task_tracker/lib/complete.dart -->
```dart
import 'package:dddart/dddart.dart';

import 'record.dart';

Future<void> complete(
  ConditionalAggregateRepository<TaskRecord, UuidValue> tasks,
  EventBus bus,
  VersionedAggregate<TaskRecord, UuidValue> snapshot,
) async {
  final task = snapshot.aggregate.restore()..complete();
  final pending = task.captureUncommittedEvents();
  await tasks.saveConditional(
    TaskRecord.fromDomain(task),
    expected: ExpectedRevision.match(snapshot.revision),
  );
  for (final event in pending.events) {
    bus.publish(event);
    pending.acknowledge(event);
  }
}
```
<!-- /dddart-source -->

Notice which object owns the pending event. We save the record but publish
from the task. This local example can lose a notification if the process
stops after the save. See [publication and recovery](../reservation/README.md#6-retry-a-remote-publication)
for the difference between retrying an event and repeating the command.

Save `test/complete_test.dart` and run `dart test test/complete_test.dart`.

<!-- dddart-source: docs/quickstarts/task_tracker/test/complete_test.dart -->
```dart
import 'package:dddart/dddart.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:task_tracker/complete.dart';
import 'package:task_tracker/database.dart';
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

void main() {
  test('two snapshots, one successful write, one event', () async {
    final db = SqliteConnection.memory();
    await db.open();
    addTearDown(db.close);
    final tasks = await prepare(db);
    final task = Task(title: 'Renew library card');
    await tasks.save(TaskRecord.fromDomain(task));
    final first = await tasks.getVersioned(task.id);
    final stale = await tasks.getVersioned(task.id);
    final bus = EventBus();
    final events = bus.on<TaskCompleted>().toList();
    try {
      await complete(tasks, bus, first);
      await expectLater(
        complete(tasks, bus, stale),
        throwsA(isA<RevisionConflictException<UuidValue>>()),
      );
      final current = await tasks.getVersioned(task.id);
      expect(current.aggregate.done, isTrue);
      await expectLater(
        complete(tasks, bus, current),
        throwsA(isA<AlreadyDone>()),
      );
    } finally {
      await bus.close();
    }
    expect((await events).single.aggregateId, task.id);
  });
}
```
<!-- /dddart-source -->

The stale copy still looks open, so the database must reject its old
revision. A fresh copy is already done, so the task itself rejects the
action. Both paths leave exactly one notification. A timeout is a different
case. [Check the result](../../CONDITIONAL_WRITES.md) before trying again.

## 7. Add the command line

Save `bin/tasks.dart`. With no arguments, the demo uses a temporary in-memory
SQLite database. The commands below use the same repository with a file.
A short-lived command waits for the bus to close before printing all its
notifications.

<!-- dddart-source: docs/quickstarts/task_tracker/bin/tasks.dart -->
```dart
import 'dart:io';

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:task_tracker/complete.dart';
import 'package:task_tracker/database.dart';
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';

Future<void> main(List<String> args) async {
  final db = args.isEmpty
      ? SqliteConnection.memory()
      : SqliteConnection.file('tasks.db');
  await db.open();
  final bus = EventBus();
  final events = bus.on<TaskCompleted>().toList();
  try {
    final tasks = await prepare(db);
    switch (args) {
      case []:
        final task = Task(title: 'Renew library card');
        await tasks.save(TaskRecord.fromDomain(task));
        await complete(tasks, bus, await tasks.getVersioned(task.id));
        final row = (await tasks.page()).single;
        print('${row.title}: done = ${row.done}');
      case ['add', final title]:
        final task = Task(title: title);
        await tasks.saveConditional(
          TaskRecord.fromDomain(task),
          expected: const ExpectedRevision.absent(),
        );
        print('Added ${task.id.uuid}');
      case ['list'] || ['open']:
        final rows = await tasks.page(onlyOpen: args.first == 'open');
        for (final row in rows) {
          print("${row.done ? '[x]' : '[ ]'} ${row.title} ${row.id.uuid}");
        }
        if (rows.isEmpty) print('No matching tasks');
      case ['complete', final id]:
        final snapshot = await tasks.getVersioned(UuidValue.fromString(id));
        await complete(tasks, bus, snapshot);
      default:
        throw ArgumentError('Use add "title", list, open or complete <id>.');
    }
  } on AlreadyDone {
    print('Already complete');
  } on RevisionConflictException<UuidValue> {
    stderr.writeln('Task changed. Reload before deciding what to do.');
    exitCode = 1;
  } on RepositoryException catch (error) {
    if (error.type != RepositoryExceptionType.notFound) rethrow;
    stderr.writeln('Task not found');
    exitCode = 1;
  } on ArgumentError catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } finally {
    await bus.close();
    await db.close();
  }
  if (args.isEmpty) {
    print('Completion events: ${(await events).length}');
    return;
  }
  for (final event in await events) {
    print('Completed ${event.aggregateId.uuid}');
  }
}
```
<!-- /dddart-source -->

Run `dart run bin/tasks.dart` and look for the demo output
[below](#run-the-finished-app).

### Use your own tasks

From the directory containing the app’s `pubspec.yaml`, start with no `tasks.db`.
Keep using that directory so each process opens the same `tasks.db`.

```sh
dart run bin/tasks.dart add "Renew library card"
dart run bin/tasks.dart add "Buy milk"
dart run bin/tasks.dart list
```

Copy the UUID beside Renew library card and replace the placeholder below.

```sh
id='<paste the UUID>'
dart run bin/tasks.dart complete "$id"
dart run bin/tasks.dart open
dart run bin/tasks.dart complete "$id"
dart run bin/tasks.dart list
```

Expect `Completed` with the ID once. Only Buy milk is still open. The
second completion reports `Already complete`. The final list marks the card
with `[x]` and milk with `[ ]`. Each list shows up to twenty tasks.
The file stays on disk when the program exits.

## 8. Migrate an existing database

Imagine yesterday’s app stored a title and completion flag. Today’s app
adds a required integer priority. Regeneration updates the Dart code.
`createTables()` leaves existing tables alone, so old reads can fail on
a null priority and writes can report “no column named priority”.

Look back at [prepare](#4-reopen-a-sqlite-database). We reserve SQLite’s
`user_version` for this app. The version-one branch adds the column with a
default of one for existing rows. The new version and the change to the
table commit together. The next open sees version two and skips the change.
The code rejects unknown versions and unversioned databases containing
application tables. For a real upgrade, make a backup and test on a copy
of a known schema before using it on your data.

Save `test/migration_test.dart`. This test generates the old schema in a
separate in-memory database, writes a completed task, upgrades twice and
checks the original ID, title, completion flag and new default. Then it saves
a higher-priority task and checks the order. It never opens your `tasks.db`.

<!-- dddart-source: docs/quickstarts/task_tracker/test/migration_test.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_sqlite/dddart_repository_sqlite.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:task_tracker/database.dart';
import 'package:task_tracker/record.dart';
import 'package:task_tracker/task.dart';
import 'package:test/test.dart';

part 'migration_test.g.dart';

@Serializable()
@GenerateSqliteRepository(tableName: 'tasks')
class OldTask extends AggregateRoot<UuidValue> {
  OldTask({
    required this.title,
    required this.done,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  final String title;
  final bool done;
}

void main() {
  test('upgrade once and keep existing decisions', () async {
    final db = SqliteConnection.memory();
    await db.open();
    addTearDown(db.close);
    final old = OldTaskSqliteRepository(db);
    await old.createTables();
    await db.execute('PRAGMA user_version = 1');
    final original = OldTask(title: 'Renew library card', done: true);
    await old.save(original);

    await prepare(db);
    final tasks = await prepare(db);
    final saved = await tasks.getById(original.id);
    expect(saved.title, original.title);
    expect(saved.done, isTrue);
    expect(saved.priority, 1);
    final urgent = Task(title: 'Print ticket', priority: 2);
    await tasks.save(TaskRecord.fromDomain(urgent));
    expect((await tasks.page()).first.id, urgent.id);
  });
}
```
<!-- /dddart-source -->

Run the full build below to generate the old model’s test part too.
Try removing the `ALTER TABLE` call in `prepare` and running the migration
test. The old row can no longer be decoded. Restore the call and rerun.

## Run the finished app

Run the following from the unzipped or completed project. If you see an
[analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check whether generation succeeded before changing the manifest.

<!-- dddart-source: docs/quickstarts/task_tracker/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart analyze --fatal-infos
dart test
dart run bin/tasks.dart
```
<!-- /dddart-source -->

Expect six passing tests and the following demo output.

<!-- dddart-source: docs/quickstarts/task_tracker/expected/tasks.txt -->
```text
Renew library card: done = true
Completion events: 1
```
<!-- /dddart-source -->

Next, [try the persistent commands](#use-your-own-tasks), or take the
same rule across an [HTTP boundary](../reservation/README.md).
