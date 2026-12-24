# Domain events and safe publication

A domain event describes a completed domain action. Extend `DomainEvent<A, E>`
with the aggregate's identity type first and the event occurrence's identity type
second. Both types extend `Identity`, and the base constructor requires both
`aggregateId` and `eventId`. A concrete event may generate a UUID itself or require
an externally assigned identity. Preserve that identity when restoring or retrying
the occurrence; include source scope when IDs are only unique within a provider.
Keep event fields and context values immutable and avoid secrets in event payloads.
An aggregate raises events during business operations; raising does not persist or
publish them.

## Run a complete example

The [core quickstart](../../docs/quickstarts/core/README.md) includes the model,
manifest and runnable program. The [core samples](example/README.md) cover multiple
listeners, event JSON, failures, logging and conditional writes. Distributed
HTTP polling and AppSync use the [shared transport contract](../../docs/DISTRIBUTED_EVENTS.md).

## Choose an event bus or publisher

`EventBus` lets code in this process subscribe to events. Its `publish`
method returns `void`. A repository's `eventPublisher` parameter expects an
`EventPublisher` whose `publish` method returns `Future<bool>`. The repository
needs that result to decide which occurrences to acknowledge. Passing the
bus directly to `eventPublisher` won't compile.

| What you need | Who publishes after the save? | When is the event acknowledged? |
| --- | --- | --- |
| Notify local listeners from an application service | The service calls `bus.publish(event)` as in the [two-listener example](example/events_example.dart). | The service calls `pending.acknowledge(event)` after the bus call returns. |
| Notify local listeners automatically when saving the aggregate | Set [`eventPublisher: LocalBusPublisher(bus)`](example/event_publication.dart) on the repository. | The repository acknowledges when the adapter returns `true`. |
| Wait for a remote server to accept an event | Set [`eventPublisher: client.publisher`](../../docs/DISTRIBUTED_EVENTS.md#publish-after-persistence) on the repository that saves the event's owner. | The repository acknowledges when the publisher reports acceptance. A lost reply can leave an accepted event pending. |

**Choose one publication path per occurrence.** If the repository publishes,
skip the manual publish loop and acknowledgment in the service. In particular,
don't publish a batch captured before the save a second time after it returns.
When the repository saves a separate record, use the service approach below.

To try the adapter, follow the [core example setup](example/README.md) and run
`dart run event_publication.dart`. Expect `Two saves, one local notification.`
The first save publishes the increment and the second has no pending event.
`LocalBusPublisher` is application code in this example. Its success means
only that an open bus accepted the event, even with no subscribers. If the
bus is closed, the adapter logs a warning and returns `false`. The save still
succeeds and the event stays pending on the original instance. The [tests](example/test/event_publication_test.dart)
also check that a failed write sends nothing.

## Persistence and acknowledgment

Capture the pending batch **before the first await**, persist the aggregate, then
publish only that captured batch. Acknowledge an occurrence only after the
publisher accepts it. Events raised while persistence or publication is in flight
must remain pending for a later operation. A failed save must publish nothing;
a failed publication must retain its pending occurrence for retry.

**Which object raised the event?** In the [reservation service](../../docs/quickstarts/reservation/README.md#4-save-before-publishing),
`Reservation.confirm()` records a pending event on the reservation. Its
repository saves a separate `ReservationRecord` containing the booking
state. Only the reservation can supply the pending batch. The service
captures that batch, commits the record, then publishes and acknowledges
the event. Reloading the record cannot recover an unpublished event.

[Run the retry variation](../../docs/quickstarts/reservation/README.md#6-retry-a-remote-publication)
to see the original event ID reused after a lost reply. It also checks
that a stale save never reaches the publisher.

Generated repositories and the in-memory repository accept an optional
`eventPublisher`. A custom basic repository can be wrapped in
[EventPublishingRepository](lib/src/event_publishing_repository.dart).
The separate core `saveWithEvents` helper applies the same captured-batch lifecycle. Do not wrap
a repository already configured to publish events, because two publication owners
can duplicate delivery. The wrapper exposes basic CRUD and does not automatically
forward an underlying repository's optional conditional capability.

The helper also refreshes the aggregate's and enumerated owned entities'
`updatedAt` before persistence, with or without a publisher. Build serialized
data inside its persistence callback.
Domain methods should not call `touch()` for unsaved edits. A persistence failure
restores the prior in-memory timestamps; publication failure keeps the saved ones.
See [save timestamps](README.md#save-timestamps) for uncertainty and transaction
behavior. Pending event occurrence timestamps are not changed by this helper.

For SQL repositories, publication associated with an outer transaction waits for
confirmed commit and runs after its locks are released. Rollback discards that
post-commit publication. Conditional operations own their commit; see
[transaction and uncertainty rules](../../docs/CONDITIONAL_WRITES.md).

`getUncommittedEvents()` is useful for inspection. Calling
`markEventsAsCommitted()` without a captured batch clears all current events and
is unsuitable after asynchronous work. Prefer the captured batch's
`acknowledge(event)`/`acknowledgeAll()` methods or pass the batch explicitly.

## Listener lifecycle and failures

`EventBus.on<EventType>()` returns a broadcast stream. Subscribe before publishing;
there is no replay for late subscribers. Keep subscription handles and cancel them
when their owner is disposed. Await `close()` when shutting down the bus.
`publish` returning does not mean asynchronous listeners completed; wait for an
application-owned completion signal when completion matters.

Handle failures inside asynchronous listeners. The
[stock-check example](example/error_handling_example.dart) awaits each
reservation in a `try` block. A subscription’s `onError` handles stream error
events. It cannot catch a failed future returned by an `onData` callback. The bus is not a transaction
coordinator, retry queue or compensation engine. Model retries and compensating
actions in the application and make external side effects idempotent where needed.
Remote receipt uses `deliver`, which avoids the outbound `onPublished` stream;
republishing received events can create an echo loop.

## Serialization and remote delivery

Use the [JSON workflow](../../docs/quickstarts/json/README.md) for generated
serialization and the [distributed registry guide](../dddart_events_distributed/README.md#generate-event-serializers-and-registrations)
for generated event factories and stable wire keys. Identity codecs preserve
kind and scope; do not replace a typed ID with `toString()` at a storage boundary.

[Distributed events](../../docs/DISTRIBUTED_EVENTS.md) documents acceptance,
checkpoint catch-up, retention, authorization and bounded retries. Polling and
AppSync implement the shared transport interfaces. Persistence, event acceptance,
and durable consumer processing are separate steps.

## Migrating event identities

Replace `DomainEvent<I>` with `DomainEvent<I, UuidValue>` for existing UUID events.
A constructor that previously forwarded optional `super.eventId` can instead take
`UuidValue? eventId` and pass `eventId: eventId ?? UuidValue.generate()` to `super`.
Alternatively, require `super.eventId` and let callers supply it. There is no UUID
convenience base class. The [reservation example](../../docs/guides/modeling.md#confirm-a-reservation)
shows generation in a concrete constructor; the [typed identity example](IDENTITY_GUIDE.md#use-a-scoped-identity)
shows an imported occurrence with a required source-scoped ID.

`AggregateRoot<A>` retains one type parameter and collects
`DomainEvent<A, Identity>`. Event buses and publishers accept
`DomainEvent<Identity, Identity>`; concrete event listeners retain both types.
An event's equality uses its occurrence identity, including the identity kind and
scope. A storage adapter may keep a separate physical row key.
