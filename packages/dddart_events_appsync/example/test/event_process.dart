import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_events_appsync_example/example_domain.dart';
import 'package:dddart_events_distributed/dddart_events_distributed.dart';

/// Simulates each participant with its own local time zone and event registry.
void main(List<String> arguments) {
  final registry = exampleRegistry();
  if (arguments.isEmpty) {
    final event = ExampleChanged(
      aggregateId: UuidValue.generate(),
      message: 'status changed',
      occurredAt: DateTime(2026, 12, 15, 12, 30),
    );
    final envelope = EventEnvelope(
      aggregate: AggregateReference(kind: 'game', id: event.aggregateId),
      event: StoredEvent.fromDomainEvent(event, registry: registry),
    );
    print(jsonEncode(envelope.toJson(registry.identityCodecs)));
  } else {
    final envelope = EventEnvelope.fromJson(
      jsonDecode(arguments.single) as Map<String, dynamic>,
      identityCodecs: registry.identityCodecs,
    );
    final event = envelope.event.restore(registry) as ExampleChanged;
    print(event.occurredAt.toUtc().toIso8601String());
  }
}
