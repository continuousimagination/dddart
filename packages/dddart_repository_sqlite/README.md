# dddart_repository_sqlite

Generated native SQLite repositories for typed DDDart aggregates.

[Capability boundaries](../../docs/CAPABILITIES.md) · [Supported imports](../../docs/PUBLIC_API.md)

## Get started

Run the [SQLite quickstart](../../docs/quickstarts/sqlite/README.md) for a complete application.

## Model and generation

Use `@GenerateSqliteRepository`, `@Serializable`, a complete aggregate constructor
and the model's owning `.g.dart` part. JSON and repository builders run together.
Use the package's runtime library in your model. Its builder factory is a
separate [build-time entrypoint](../../docs/PUBLIC_API.md).

For a private field, [map a public record to the domain model](../../docs/quickstarts/task_tracker/README.md#3-restore-private-state-from-json).
If generation reports an [analyzer version warning](../../docs/QUICKSTARTS.md#analyzer-version-warning),
check the build result before adjusting dependencies.

Supported aggregate graphs, nested entities and collections are persisted by
generated code. Value objects use prefixed columns; DateTime uses ISO 8601 TEXT,
booleans use INTEGER, and identity keys use canonical UTF-8 BLOBs. Supply an
`IdentityCodecRegistry` for non-UUID identities. The same registry reaches nested
serializers. [SQL mappings](../dddart_repository_sql/README.md) describe limits.

## Connections and queries

`SqliteConnection.file` and `SqliteConnection.memory` require `open()` and
`close()`. This is a native FFI adapter with no browser/WASM implementation.
Use `createTables()` for fresh tables. To change existing tables, follow the
[tested schema migration](../../docs/quickstarts/task_tracker/README.md#8-migrate-an-existing-database).

Use `implements:` on the annotation to supply your repository interface.
If the interface only declares standard operations, the generator produces a
concrete repository. Extra query methods produce an abstract base. Put your
handwritten subclass in the model library so it can use the generated helpers. See
the [active-user query](example/lib/custom_user_repository_impl.dart) and its
[runnable example](example/custom_repository_example.dart).
To [retrieve multiple records](../../docs/guides/repositories.md#retrieve-multiple-records),
choose a filter, stable order and page size. Basic CRUD has no `getAll()`.

## Transactions and conditions

A save writes the complete supported graph in a database transaction. A shared
connection serializes overlapping operations; nested ordinary transactions join
the outer one. Narrow conditional writes must own their physical commit and
reject nesting. Versioned reads are coherent; stale revisions fail explicitly.
A failed or uncertain commit must not be treated as successful publication.
[Conditional writes](../../docs/CONDITIONAL_WRITES.md) defines the exact contract.

An optional `eventPublisher` publishes the captured pending batch after confirmed
commit, including an outer transaction's commit. Rollback retains pending events.
This does not implement a transactional outbox.

Try the [order example](example/complex_aggregate_example.dart) to see a graph of related objects stored and reloaded together.
