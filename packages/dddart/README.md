# dddart

Domain modeling primitives, typed repositories, and local events for Dart.

Start with the [core quickstart](../../docs/quickstarts/core/README.md). It shows
how an order records a domain action, saves through a repository, and publishes
an event. Import the [core library](lib/dddart.dart) as `package:dddart/dddart.dart`.

| Concept | When to use it |
| --- | --- |
| `Value` | Represent immutable domain data whose equality comes from its properties |
| `Entity<I>` and `AggregateRoot<I>` | Model an object with an explicit, stable [identity](IDENTITY_GUIDE.md); an aggregate owns a consistency boundary |
| `Repository<T, I>` | Load, save, and delete an aggregate; add application queries on a separate interface |
| `DomainEvent<A, E>` and `EventBus` | Record [domain events](DOMAIN_EVENTS_GUIDE.md) and notify in-process listeners |

Use an in-memory repository for a prototype or a test where retaining object
references is appropriate. To persist data or prevent lost updates, see the
[adapter guide](../../docs/CAPABILITIES.md) and
[conditional writes contract](../../docs/CONDITIONAL_WRITES.md).

The core library is usable without a database, server, or code generator.
`FileLogHandler` requires native filesystem access. Configure log levels and
listeners in the application, and close file sinks and event subscriptions.

## Save timestamps

`updatedAt` records the time prepared for a data-store write. Repository saves
refresh it immediately before serializing the aggregate; ordinary domain edits
leave it alone. Generated repositories enumerate the root and its serialized
owned entities automatically. `createdAt` is preserved. Before an entity's
first save, `updatedAt` is only its constructor's initial value.

Custom repository implementations can use the existing `saveWithEvents` helper,
even without an event publisher, to share timestamp handling. Its `entities`
argument lists owned child entities; the root is always included. In-memory
and IndexedDB repositories accept a `persistedEntities` callback for this
purpose, which can use a generated JSON serializer's method of the same name.
With a handwritten codec, the repository author must enumerate owned entities
explicitly (or maintain their timestamps at the persistence boundary). This
avoids imposing a new base class on domain models. Identity references and
immutable event occurrences are not owned entity writes. Serialize inside
its persistence callback so the stored value includes the refreshed timestamp.
If that callback throws, the helper restores the previous in-memory timestamps
unless another change has already replaced them. After an uncertain write or an
enclosing transaction rollback, reload the aggregate to establish stored state.
Publication failure after confirmed persistence does not undo the timestamp.
Concurrent writers must use separate, detached aggregate graphs. Do not overlap
saves of the same mutable objects; reload if that occurs, because serialization
and failure restoration cannot establish which in-memory state was stored.

The timestamp uses the repository-side clock and the storage format's precision;
it is not an exact transaction-commit instant or an optimistic-concurrency token.
Use the [conditional write capability](../../docs/CONDITIONAL_WRITES.md) for
conflict detection. Append-only event occurrence stores retain their immutable
source timestamps and record ingestion separately. IndexedDB conditional batches
stamp stored snapshots without changing the request used for retry digests.

Browse the [core examples](example/README.md) for logging, publication,
and conditional writes, or the [documentation index](../../docs/README.md) to choose
another package.
