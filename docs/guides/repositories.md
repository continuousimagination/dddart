# Choose a repository

A `Repository<T, I>` loads, saves, and deletes aggregates of a concrete
identity type. Choose the implementation where you construct the application.

## Start in memory

In the application from [Getting started](../quickstarts/core/README.md),
save the following as `bin/repository.dart` and run
`dart run bin/repository.dart`:

<!-- dddart-source: docs/quickstarts/core/bin/repository.dart -->
```dart
import 'package:dddart/dddart.dart';

class Note extends AggregateRoot<UuidValue> {
  Note({required this.title, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());

  final String title;
}

Future<String> readTitle(
  Repository<Note, UuidValue> notes,
  UuidValue id,
) async {
  final note = await notes.getById(id);
  if (note.id != id) throw StateError('Expected the saved note ID');
  return note.title;
}

Future<void> main() async {
  final Repository<Note, UuidValue> notes =
      InMemoryRepository<Note, UuidValue>();
  final note = Note(title: 'Ship the first version');

  await notes.save(note);
  print(await readTitle(notes, note.id));
  await notes.deleteById(note.id);
}
```
<!-- /dddart-source -->

Expect `Ship the first version`. The application deletes the note and exits.
The function reads through the same interface regardless of storage. The
in-memory implementation retains references, which works for a simple test
or prototype. It does not simulate database isolation or durable storage.

## Generate a SQLite repository

The [SQLite quickstart](../quickstarts/sqlite/README.md)
saves the same `Note` to a temporary file. It closes the connection, opens a
new one and calls the same `readTitle` function. Only the application setup
needs to know which repository it uses. The SQLite model adds annotations
and a generated part. Use the adapter in a native Dart or Flutter process.

## Retrieve multiple records

To list all records, decide which rows the reader needs first. A basic
`Repository<T, I>` loads a single aggregate by ID. There is no universal
`getAll()`. Loading every object for a single screen would make the work
grow with the table.

The [task list](../quickstarts/task_tracker/README.md#5-list-and-filter-tasks)
shows a complete query you can run without a checkout.

| Decision | Task tracker example |
| --- | --- |
| Filter | `onlyOpen: true` omits completed tasks in SQL |
| Sort | Priority first, then title and ID to break ties |
| Page | Use `limit: 10, offset: 0` for the first page, then `offset: 10` for the next |
| Restore | Convert each matching row to a `TaskRecord` with the generated helpers |

For a small, stable set, fetch bounded pages until you receive fewer rows
than requested. Concurrent inserts and deletes can move rows between pages.
If that matters, choose a consistent snapshot or a cursor suited to your data.

For a domain query shared by several adapters, define an interface with
the method you need, then implement the method on the generated base. In the
[SQLite checkout examples](../../packages/dddart_repository_sqlite/example/README.md),
follow the setup commands and run `dart run custom_repository_example.dart`.
Start with the [interface and model](../../packages/dddart_repository_sqlite/example/lib/custom_user.dart).
The [handwritten query](../../packages/dddart_repository_sqlite/example/lib/custom_user_repository_impl.dart)
shares that library and its generated part. It uses a parameter for the
limit and sorts by name and ID. Expect `Active users: Ari, Sam`.

## Choose storage for the runtime

- Use [native IndexedDB](../quickstarts/indexeddb/README.md)
  for browser persistence. Supply the browser factory and your codecs.
- Use [a server database](../CAPABILITIES.md#store-and-retrieve-aggregates)
  when trusted services own persistence. The adapter guide compares relational
  and document options, supported shapes, and connection requirements.
- Use [an HTTP repository](../quickstarts/rest/README.md) to call a compatible server from
  a client. Keep database credentials and authoritative access rules on the server.

## Prevent overwrites when it matters

Ordinary saves are unconditional. Use a versioned read and a conditional save
when the operation must fail if another writer changed the record. The database
adapters that implement this capability check the condition in the same write.
An HTTP client depends on a server with that capability. IndexedDB also
offers atomic changes across multiple records and operation receipts.
Read the [conditional writes guide](../CONDITIONAL_WRITES.md)
for the distinction between a confirmed conflict and an unknown outcome.

After a save, choose [a local bus or a publisher](../../packages/dddart/DOMAIN_EVENTS_GUIDE.md#choose-an-event-bus-or-publisher).
For delivery to another process, read [distributed events](../DISTRIBUTED_EVENTS.md).
