import 'dart:io';

import 'package:dddart/dddart.dart';
import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

/// Finite local HTTP example: no AppSync dependency, AWS account or database.
Future<void> main() async {
  final registry = EventRegistry()
    ..register<CounterChanged>(
      'counter.changed.v1',
      encode: (event) => event.toJson(),
      decode: CounterChanged.fromJson,
    );
  final reference =
      AggregateReference(kind: 'counter', id: UuidValue.generate());
  final service = AggregateEventService<String>(
    history: InMemoryAggregateEventRepository(),
    channels: InMemoryEventChannelRepository(),
    registry: registry,
    policy: DemoPolicy(reference),
  );
  final endpoints = AggregateEventHttpEndpoints(
    service: service,
    // Local fixture only. An application supplies its real token verifier.
    authenticate: (token) async => token == 'local-demo'
        ? EventPrincipal(userId: 'demo', claims: 'demo')
        : null,
  );
  final routes = <String, Handler>{
    'events/resolve': endpoints.resolve,
    'events/read': endpoints.read,
    'events/publish': endpoints.publish,
    'events/target': endpoints.target,
  };
  final server = await shelf_io.serve(
    (request) =>
        routes[request.url.path]?.call(request) ?? Response.notFound(''),
    InternetAddress.loopbackIPv4,
    0,
  );
  final AggregateEventTransport transport = HttpAggregateEventTransport(
    baseUrl: Uri.parse('http://127.0.0.1:${server.port}/events'),
    wire: AggregateEventWire(registry.identityCodecs),
    tokenProvider: () async => 'local-demo',
  );
  final client = AggregateEventClient(
    transport: transport,
    registry: registry,
    aggregateKind: (_) => 'counter',
    interval: const Duration(milliseconds: 50),
  );
  Future<void> publish(CounterChanged event) async {
    if (!await client.publisher.publish(event)) {
      throw StateError('Event publication was not accepted');
    }
  }

  try {
    final watch = client.watch(reference);
    // Start listening immediately. A broadcast stream drops earlier deliveries.
    final first = watch.events.take(1).toList();
    await requireActive(watch);
    final event = CounterChanged(aggregateId: reference.id, value: 1);
    await publish(event);
    final delivered = (await first.timeout(timeout)).single as CounterChanged;
    checkDelivery(event, delivered);
    print(
        'HTTP polling accepted and delivered counter value ${delivered.value}.');

    // This example has one writer. We have processed the only change so far.
    // In a real app a checkpoint can cover work still waiting in a listener.
    final saved = watch.checkpoint!;
    await watch.close();

    // Publish two changes while the listener is offline.
    final second = CounterChanged(aggregateId: reference.id, value: 2);
    final third = CounterChanged(aggregateId: reference.id, value: 3);
    await publish(second);
    await publish(third);

    final resumed = client.watch(reference, checkpoint: saved);
    // Catch-up starts before ready completes. Deduplicate by occurrence ID.
    // Keep a durable record of applied IDs if effects must survive a restart.
    final seen = <Identity>{event.eventId};
    final recovery = resumed.events
        .where((change) => seen.add(change.eventId))
        .take(2)
        .toList();
    await requireActive(resumed);
    final changes = await recovery.timeout(timeout);
    checkDelivery(second, changes.first as CounterChanged);
    checkDelivery(third, changes.last as CounterChanged);
    print('Resumed from the checkpoint and recovered values 2 and 3.');
    await resumed.close();
  } finally {
    await client.close();
    await server.close(force: true);
  }
}

const timeout = Duration(seconds: 5);

Future<void> requireActive(AggregateEventWatch watch) async {
  await watch.ready.timeout(timeout);
  if (watch.status != EventWatchStatus.active) {
    throw StateError('Cannot watch the demo counter: ${watch.status}');
  }
}

void checkDelivery(CounterChanged sent, CounterChanged received) {
  if (received.eventId != sent.eventId ||
      received.aggregateId != sent.aggregateId ||
      received.occurredAt != sent.occurredAt ||
      received.value != sent.value) {
    throw StateError('Polling did not preserve the accepted event');
  }
}

/// Demo-only access to this one aggregate; replace with application membership.
class DemoPolicy implements AggregateEventPolicy<String> {
  DemoPolicy(this.reference);
  final AggregateReference<UuidValue> reference;

  @override
  Future<bool> canSubscribe(
    EventPrincipal<String> principal,
    AggregateReference<Identity> aggregate,
  ) async =>
      principal.userId == 'demo' && aggregate == reference;

  @override
  Future<bool> canPublish(
    EventPrincipal<String> principal,
    EventEnvelope envelope,
  ) =>
      canSubscribe(principal, envelope.aggregate);
}

/// Handwritten codec keeps this example runnable without generated files.
/// Applications can also use @Serializable and @DistributedEvent registrations.
class CounterChanged extends DomainEvent<UuidValue, UuidValue> {
  CounterChanged({
    required super.aggregateId,
    required this.value,
    UuidValue? eventId,
    DateTime? occurredAt,
    super.context,
  }) : super(
          eventId: eventId ?? UuidValue.generate(),
          occurredAt: (occurredAt ?? DateTime.now()).toUtc(),
        );

  // Older payloads may lack a time zone. Preserve their original representation
  // so their timestamps still agree with the stored envelope during replay.
  CounterChanged._restored({
    required super.aggregateId,
    required super.eventId,
    required super.occurredAt,
    required super.context,
    required this.value,
  });

  final int value;

  Map<String, dynamic> toJson() => {
        'aggregateId': aggregateId.uuid,
        'eventId': eventId.uuid,
        'occurredAt': occurredAt.toIso8601String(),
        'context': context,
        'value': value,
      };

  static CounterChanged fromJson(Map<String, dynamic> json) =>
      CounterChanged._restored(
        aggregateId: UuidValue.fromString(json['aggregateId'] as String),
        eventId: UuidValue.fromString(json['eventId'] as String),
        occurredAt: DateTime.parse(json['occurredAt'] as String),
        context: Map<String, dynamic>.from(json['context'] as Map),
        value: json['value'] as int,
      );
}
