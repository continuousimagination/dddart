import 'package:dddart/dddart.dart';
import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:dddart_events_dynamodb/dddart_events_dynamodb.dart';
import 'package:dddart_repository_dynamodb/dddart_repository_dynamodb.dart';

/// Explicit local-only table lifecycle; repository constructors never provision.
Future<void> main() async {
  final connection = DynamoConnection.local();
  final table =
      'dddart_example_${UuidValue.generate().uuid.replaceAll('-', '')}';
  try {
    await _createTable(connection, table);
    try {
      await _recoverAndRotate(connection, table);
    } finally {
      await connection.client.deleteTable(tableName: table);
    }
  } finally {
    connection.dispose();
  }
}

Future<void> _createTable(DynamoConnection connection, String table) async {
  await connection.client.createTable(
    tableName: table,
    billingMode: BillingMode.payPerRequest,
    attributeDefinitions: [
      AttributeDefinition(
        attributeName: 'pk',
        attributeType: ScalarAttributeType.s,
      ),
      AttributeDefinition(
        attributeName: 'sk',
        attributeType: ScalarAttributeType.s,
      ),
    ],
    keySchema: [
      KeySchemaElement(attributeName: 'pk', keyType: KeyType.hash),
      KeySchemaElement(attributeName: 'sk', keyType: KeyType.range),
    ],
  );
}

Future<void> _recoverAndRotate(
    DynamoConnection connection, String table) async {
  final registry = EventRegistry()
    ..register<NoteEdited>(
      'note.edited.v1',
      encode: (event) => event.toJson(),
      decode: NoteEdited.fromJson,
    );
  final history = DynamoAggregateEventRepository(
    client: connection.client,
    tableName: table,
    identityCodecs: registry.identityCodecs,
  );
  final channels = DynamoEventChannelRepository(
    client: connection.client,
    tableName: table,
    identityCodecs: registry.identityCodecs,
  );
  final reference = AggregateReference(kind: 'note', id: UuidValue.generate());
  final head = await history.head(reference);
  final event = NoteEdited(
    aggregateId: reference.id,
    eventId: UuidValue.generate(),
    occurredAt: DateTime.now().toUtc(),
    message: 'Draft ready',
  );
  final envelope = EventEnvelope(
    aggregate: reference,
    event: StoredEvent.fromDomainEvent(event, registry: registry),
  );
  await history.append(envelope);
  final recovered = await history.read(reference, after: head);
  final restored =
      recovered.events.single.envelope.event.restore(registry) as NoteEdited;
  if (restored.eventId != event.eventId ||
      restored.aggregateId != reference.id ||
      restored.occurredAt != event.occurredAt ||
      restored.message != event.message) {
    throw StateError('Recovery failed');
  }

  final before = await channels.resolve(reference);
  final rotation = await channels.rotate(reference, envelope.id);
  if (before.id == rotation.current.id) throw StateError('Rotation failed');
  print('Recovered "${restored.message}" and rotated the note channel.');
}

class NoteEdited extends DomainEvent<UuidValue, UuidValue> {
  NoteEdited({
    required super.aggregateId,
    required super.eventId,
    required super.occurredAt,
    required this.message,
    super.context,
  });

  final String message;

  Map<String, dynamic> toJson() => {
        'aggregateId': aggregateId.uuid,
        'eventId': eventId.uuid,
        'occurredAt': occurredAt.toIso8601String(),
        'context': context,
        'message': message,
      };

  static NoteEdited fromJson(Map<String, dynamic> json) => NoteEdited(
        aggregateId: UuidValue.fromString(json['aggregateId'] as String),
        eventId: UuidValue.fromString(json['eventId'] as String),
        occurredAt: DateTime.parse(json['occurredAt'] as String),
        context: Map<String, dynamic>.from(json['context'] as Map),
        message: json['message'] as String,
      );
}
