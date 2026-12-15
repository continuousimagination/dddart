import 'dart:convert';

import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

import 'lib/issue_opened.dart';

/// Both participants use the same event keys and identity encodings.
EventRegistry registry() {
  final identities = IdentityCodecRegistry()
    ..register<RemoteId>('remote', const RemoteIdCodec());
  return createGeneratedEventRegistry(identityCodecs: identities);
}

void main() {
  final producer = registry();
  final event = IssueOpened(
    aggregateId: const RemoteId('Team/Issue-42'),
    eventId: const RemoteId('Team/Occurrence-17'),
    title: 'Update the guide',
    context: const {'tenantId': 'Team'},
  );
  final envelope = EventEnvelope(
    aggregate: AggregateReference(kind: 'issue', id: event.aggregateId),
    event: StoredEvent.fromDomainEvent(event, registry: producer),
  );
  final message = jsonEncode(envelope.toJson(producer.identityCodecs));

  // Decode with a fresh registry, just as a different process would.
  final consumer = registry();
  final received = EventEnvelope.fromJson(
    jsonDecode(message) as Map<String, dynamic>,
    identityCodecs: consumer.identityCodecs,
  );
  final restored = received.event.restore(consumer) as IssueOpened;
  if (received.event.eventType != 'issue.opened.v1' ||
      restored.aggregateId != event.aggregateId ||
      restored.eventId != event.eventId ||
      restored.occurredAt != event.occurredAt ||
      restored.context['tenantId'] != 'Team' ||
      restored.title != event.title) {
    throw StateError('The event lost fields during the round trip');
  }
  print('${received.event.eventType}: ${restored.title}');
}
