import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:dddart_events_distributed_example/issue_opened.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:test/test.dart';

import '../generated_registry.dart' as demo;

void main() {
  test('a second registry restores the custom identities and message', () {
    expect(demo.main, prints('issue.opened.v1: Update the guide\n'));
  });

  test('an unregistered identity codec fails before publication', () {
    final event = IssueOpened(
      aggregateId: const RemoteId('Team/Issue-42'),
      eventId: const RemoteId('Team/Occurrence-17'),
      title: 'Update the guide',
    );
    final incomplete = createGeneratedEventRegistry();
    expect(
      () => StoredEvent.fromDomainEvent(event, registry: incomplete),
      throwsA(isA<SerializationException>()),
    );
  });
}
