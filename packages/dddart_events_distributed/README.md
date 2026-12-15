# dddart_events_distributed

Publish typed aggregate events and watch them over HTTP polling. Use the same
`AggregateEventClient` and `AggregateEventTransport` contracts with
[AppSync](../dddart_events_appsync/README.md) when you need live delivery.

## Run an HTTP-only publish/watch example

Follow the [example instructions](example/README.md) and run
[http_polling.dart](example/http_polling.dart). It starts a local server, opens a
watch, checks delivery and recovers two changes made while offline. The
sample has a local test credential and policy. Supply your own credential
verifier and access policy when deploying.

The [distributed events guide](../../docs/DISTRIBUTED_EVENTS.md) explains
publication, checkpoints, recovery and server composition.

## Generate event serializers and registrations

Run the [generated registration example](example/README.md#generate-json-and-an-event-registry)
to see an [event library](example/lib/issue_opened.dart) and a
[producer and consumer](example/generated_registry.dart) with independent
registries. For your own application, follow the
[Git installation guide](../../docs/GIT_INSTALLATION.md) and declare
`dddart`, `dddart_serialization`, `dddart_json` and `dddart_events_distributed`
as direct dependencies. Add `build_runner` as a dev dependency.

1. Define a concrete `@Serializable()` event extending `DomainEvent<A, E>`.
   Expose the base constructor parameters `aggregateId`, `eventId`,
   `occurredAt`, and `context` by name so the serializer can reconstruct it.
2. Import `dart:convert` and the public libraries for core, serialization,
   JSON and distributed events into the owning library. Declare its
   `.g.dart` part. Generated serializers call `jsonEncode` and `jsonDecode`
   using those imports.
3. Use `@DistributedEvent('issue.opened.v1')` to give the event a stable wire
   key. Without the annotation, the Dart class name is its key.
4. Run `dart run build_runner build --delete-conflicting-outputs` in the
   owning package. The JSON and registry builders share the generated part.
5. Call `createGeneratedEventRegistry(identityCodecs: identities)`. Each
   participant needs the same identity keys and encodings. Register custom
   [identity codecs](../../docs/SERIALIZATION.md#defaults-and-composition)
   when either the aggregate or the event uses a non-UUID identity.

Alternatively, use `events.registerSerializer<E>(key, serializer)` for a
handwritten serializer, or set typed encode/decode callbacks with
`events.register<E>`. Preserve base metadata and application fields.

## Store custom event records

Create remote occurrences in [UTC](../../docs/DISTRIBUTED_EVENTS.md#prepare-the-event-contract).
Event history preserves the source occurrence timestamps when accepting an
`EventEnvelope`. It records the first insertion time separately in
`RecordedEvent.ingestedAt`; a retry neither changes those timestamps nor creates
another occurrence. This append contract differs from saving a mutable aggregate.

An application can extend `StoredEvent<A, E>` and generate JSON for that concrete
class. That JSON is independent of the tagged event record used by the
transport. Shared event endpoints accept `EventEnvelope`. See the
[custom record example](example/custom_stored_event_json_example.dart) for
round-tripping an application record.
