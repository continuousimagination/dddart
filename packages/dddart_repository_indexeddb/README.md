# dddart_repository_indexeddb

Persist detached aggregate snapshots in native browser IndexedDB. The adapter
implements `Repository<T, I>` and the optional `ConditionalRepository<T, I>`
contract for atomic writes across records in one database.

Try the [standalone browser app](../../docs/quickstarts/indexeddb/README.md)
to save a note, refresh the page, and load it again. It uses the native
browser factory and a handwritten JSON codec. No checkout or generator is
required.

## Save and reopen a note in Chrome

Install Dart and Chrome, then run the
[save and reopen example](test/save_and_reopen_browser_test.dart) from the
root of a DDDart checkout. The test runner launches Chrome for you.

```sh
cd packages/dddart_repository_indexeddb
dart pub get
dart test -p chrome test/save_and_reopen_browser_test.dart
```

Look for `All tests passed!` after the browser reopens the note. The example
uses the native IndexedDB factory and JSON callbacks to restore a separate
object with the same ID, text and timestamps. Both connections close and the
test deletes its uniquely named database, even if a check fails. In your
application, choose a stable database name so later visits can find the data.
If the test runner cannot find Chrome, set `CHROME_EXECUTABLE` to its path.

## Set up a repository

1. Follow the [IndexedDB installation instructions](../../docs/GIT_INSTALLATION.md#core-and-indexeddb).
2. Choose a dedicated database for the aggregate and its concrete identity and
   codec. Pass `idbFactoryNative` from `package:idb_shim/idb_client_native.dart`;
   a fallback browser factory may use volatile memory if native storage is
   unavailable.
3. Supply encode/decode callbacks for a complete snapshot. For a custom ID, share
   an explicit `IdentityCodecRegistry` with the serializer and repository. The
   codec's canonical key must round-trip the typed ID, including its full scope.
   The decoder must restore that same ID and preserve the aggregate's createdAt
   and updatedAt timestamps. These fields are part of the saved snapshot.
4. Await saves and deletes. They finish when the transaction commits. Loading
   a missing ID raises a typed `RepositoryException` with type `notFound`.

See the [typed identity contract](test/typed_identity_contract.dart)
for a complete custom codec and a conditional write. Browser storage is scoped
to an origin and is subject to quota and eviction.

Basic save refreshes updatedAt before encoding the aggregate for persistence;
createdAt is preserved. If the encoded aggregate owns other Entity objects,
provide the optional `persistedEntities` callback to enumerate them. A generated
JSON serializer exposes `persistedEntities` for this purpose; handwritten codecs
must enumerate their owned entities themselves. The default refreshes the root
only. With the callback, all persisted entities receive the same save timestamp.
If persistence fails, the helper restores each prior in-memory timestamp unless
another caller has changed it in the meantime.
An uncertain write still requires reloading or reconciliation.

## Conditional transactions

Read the current revision with `getVersioned`. Use `commitConditional` to
check revisions and unique values, change records, and write a receipt in one
read/write transaction. Revisions are opaque and change on every put, including
after deleting and recreating an ID. Ordinary CRUD rejects records already
managed by conditional writes. Use the conditional workflow from the first
write for records that need it.

Conditional puts refresh updatedAt on the detached snapshot and its enumerated
owned entities written to storage after the conditions pass. They do not mutate
the request or its digest. Replaying a saved receipt leaves the timestamp
unchanged. Reload
the aggregate after a confirmed commit to obtain its stored updatedAt. The
timestamp is not the revision token used for conflict detection. The
`persistedEntities` callback receives that detached decoded snapshot, never the
original request object.

Supply the complete desired set of normalized unique values with each put.
Omitted claims are released. A stale revision or unique collision is a
confirmed rejection recorded in the receipt. Reusing an operation ID with
different encoded data or conditions is a constraint error.

Keep the detached request, its operation ID, and its payload digest until the
result is known. After a timeout or uncertain commit, use `resolveOperation`.
A missing receipt leaves the outcome uncertain. Retry only with the identical
ID, conditions, and encoded payload. Re-encoding a modified aggregate changes
the digest. The [conditional tests](test/conditional_browser_test.dart)
demonstrate replay and rejection.

The [adapter](lib/src/indexeddb_repository.dart) enforces these limits.

| What the application supplies | Limit |
| --- | --- |
| Mutations in one commit | 1–32, each for a different aggregate ID |
| Unique values claimed by one aggregate | Up to 16 |
| Encoded payload of one conditional put | 1 MiB of UTF-8, including after timestamp refresh |
| Stored receipts | `maxReceipts` defaults to 100,000 |

Both committed and rejected decisions use receipt capacity. At the limit,
new operations fail with `RepositoryExceptionType.constraint`. Existing receipts
remain available for replay. Plan capacity and retention with your application.
The adapter never prunes receipts automatically.

## Cancellation and close

A caller's timeout or cancelled subscription can stop it waiting while the
database operation continues. Basic CRUD has no operation receipts.

The concrete adapter accepts an `IndexedDbCancellation` signal for
`commitConditional`. Use a separate signal per request:

- Before transaction dispatch, cancellation raises `IndexedDbOperationCancelled`.
  It creates no operation receipt and makes no operation writes.
- After dispatch, cancellation can return `CommitDecision.uncertain` with the
  operation ID and digest. The transaction can still finish; resolve it like
  any other uncertain write. A result already observed by the adapter wins.
- `close()` prevents new transaction dispatch and permanently closes the
  repository. Already dispatched transactions retain their normal outcomes.
  Await them separately if needed. Create a new instance with the same database
  and codec to reconcile a receipt after closing.

The [cancellation tests](test/cancellation_contract.dart) show the distinctions.

## Schema changes across browser contexts

Use the same codec and schema in every tab, worker, or frame sharing the
database. The schema marker guards against incompatible snapshots. If your
application changes its identity or payload encoding, it owns that data
conversion. Reads never silently convert records.

An open blocked by another context raises `IndexedDbOpenBlockedException`
before dispatching a data transaction. Release the older connection and retry;
the abandoned native request must drain first. The adapter closes its own
connections on `versionchange` and invalidates the old repository. Reload
before constructing a compatible replacement. See the
[blocked-open tests](test/blocked_upgrade_browser_test.dart) for the lifecycle.

## Browser support

The [validation guide](../../scripts/README.md#browser-validation) explains how
to run the native Chrome suites and the separate-tab isolation check. The VM
memory backend is a test double. The [physical Safari run](https://github.com/continuousimagination/dddart/issues/77)
covers the browser-tab cases recorded in that issue. Installed PWA behavior,
storage eviction, and forced termination during a write require separate
verification in your application.
