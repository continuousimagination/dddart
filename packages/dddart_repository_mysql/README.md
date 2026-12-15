# dddart_repository_mysql

Generated MySQL repositories for typed aggregates on trusted native servers.

[Capability boundaries](../../docs/CAPABILITIES.md) · [Supported imports](../../docs/PUBLIC_API.md)

## Get started

Run the [MySQL quickstart](../../docs/quickstarts/mysql/README.md) for a complete application.

## Models and storage

Use `@GenerateMysqlRepository` with a concrete `AggregateRoot<I>`, complete
constructor and owning generated part. The standalone workflow includes JSON
serialization and both builders. Identity codecs map native/scoped identities to
canonical keys; UUID is the stock identity. MySQL keys use VARBINARY(1024), and
over-budget or malformed keys fail before I/O. DateTime uses UTC DATETIME at
whole-second precision, booleans
TINYINT(1), and values use embedded columns. See [SQL mappings](../dddart_repository_sql/README.md).

Primitive/value List, Set and Map collections and entity Lists have generator
coverage. Entity Set/Map collections are rejected; they are not a supported
schema design. Use fresh InnoDB tables and regenerate parts. `createTables()`
does not upgrade an existing schema.

## Connections and custom queries

[MysqlConnection](lib/src/connection/mysql_connection.dart) uses `mysql_client`
and owns one physical connection. Configure host, port, database, user, password
and timeout; call `open()`/`close()`. Setting `maxConnections` has no effect.
Use the wrapper's constructor as the connection configuration reference.

A shared connection serializes concurrent operations and coordinates nested
ordinary transactions. Each independent connection has its own coordinator.
Use application-owned lifecycle/dependency injection to share connections.

Pass a custom interface to the annotation's `implements:` parameter. Standard
operations alone generate a concrete repository. If the interface adds queries,
extend the generated abstract base in the model's owning library. The
[custom repository example](example/custom_repository_example.dart) uses a
[handwritten query](example/lib/domain/order_with_custom_repo_impl.dart) that
filters and limits orders in SQL, breaking timestamp ties by ID. One more query
loads all the items for that page in the same transaction. Bind parameters for
input values and use only trusted schema names and SQL expressions.

## Atomicity, errors and publication

Complete supported graphs commit atomically. Narrow conditional writes and
versioned reads use the root revision and database locks; conditional writes
must own the physical commit. Ordinary writes may join an outer transaction.
The optional publisher runs only after confirmed outer commit and lock release.
[Conditional writes](../../docs/CONDITIONAL_WRITES.md) explains conflicts,
uncertain results, permissions and retry boundaries. Storage errors are mapped
to `RepositoryException`; inspect its type and cause rather than message text.

The [MySQL examples](example/README.md) show how to configure a connection, persist an order, and query by customer.
