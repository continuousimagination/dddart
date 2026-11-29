import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:test/test.dart';

part 'persisted_entities_test.g.dart';

@Serializable()
class GraphNode extends Entity<UuidValue> {
  GraphNode({required super.id, this.next, super.createdAt, super.updatedAt});

  GraphNode? next;
}

@Serializable()
class GraphWrapper extends Value {
  const GraphWrapper({this.child});

  final GraphNode? child;

  @override
  List<Object?> get props => [child];
}

@Serializable()
class EmbeddedGraph extends AggregateRoot<UuidValue> {
  EmbeddedGraph({
    required super.id,
    required this.child,
    super.createdAt,
    super.updatedAt,
  });

  final GraphNode child;
}

abstract class GraphBase extends AggregateRoot<UuidValue> {
  GraphBase({
    required super.id,
    this.inheritedChild,
    super.createdAt,
    super.updatedAt,
  });

  final GraphNode? inheritedChild;
}

@Serializable()
class PersistedGraph extends GraphBase {
  PersistedGraph({
    required super.id,
    required this.referenceId,
    required this.wrapper,
    required this.embedded,
    this.nodes,
    this.nodeSet = const {},
    this.nodeGroups = const {},
    super.inheritedChild,
    super.createdAt,
    super.updatedAt,
  });

  final UuidValue referenceId;
  final GraphWrapper wrapper;
  final EmbeddedGraph embedded;
  final List<GraphNode?>? nodes;
  final Set<GraphNode> nodeSet;
  final Map<String, List<GraphNode?>?> nodeGroups;
}

@Serializable()
class GraphRecorded extends DomainEvent<UuidValue, UuidValue> {
  GraphRecorded({
    required super.aggregateId,
    required super.eventId,
    required this.snapshot,
    super.occurredAt,
    super.context,
  });

  final GraphNode snapshot;
}

class HandwrittenChild extends Entity<UuidValue> {
  HandwrittenChild({required super.id, super.createdAt, super.updatedAt});
}

class HandwrittenChildJsonSerializer extends JsonSerializer<HandwrittenChild> {
  HandwrittenChildJsonSerializer.withIdentityCodecs(this.codecs);

  final IdentityCodecRegistry codecs;

  @override
  Map<String, dynamic> toJson(
    HandwrittenChild object, [
    SerializationConfig? config,
  ]) =>
      {
        'id': codecs.toJson(object.id),
        'createdAt': object.createdAt.toIso8601String(),
        'updatedAt': object.updatedAt.toIso8601String(),
      };

  @override
  HandwrittenChild fromJson(dynamic json, [SerializationConfig? config]) =>
      HandwrittenChild(
        id: codecs.fromJson<UuidValue>(json['id']),
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

@Serializable()
class CustomChildGraph extends AggregateRoot<UuidValue> {
  CustomChildGraph({
    required super.id,
    required this.child,
    super.createdAt,
    super.updatedAt,
  });

  final HandwrittenChild child;
}

void main() {
  final old = DateTime.utc(2000);

  PersistedGraph graph(GraphNode first, GraphNode second) => PersistedGraph(
        id: UuidValue.generate(),
        referenceId: UuidValue.generate(),
        wrapper: GraphWrapper(child: first),
        embedded: EmbeddedGraph(
          id: UuidValue.generate(),
          child: second,
          updatedAt: old,
        ),
        inheritedChild: first,
        nodes: [first, null, second],
        nodeSet: {first},
        nodeGroups: {
          'present': [second, null],
          'absent': null,
        },
        updatedAt: old,
      );

  test('enumerates serialized fields by object identity without mutation', () {
    final id = UuidValue.generate();
    final first = GraphNode(id: id, updatedAt: old);
    final second = GraphNode(id: id, updatedAt: old);
    final aggregate = graph(first, second);
    final serializer = PersistedGraphJsonSerializer();
    final before = serializer.serialize(aggregate);

    final entities = serializer.persistedEntities(aggregate).toList();

    expect(entities, hasLength(4));
    for (final expected in [aggregate, aggregate.embedded, first, second]) {
      expect(
        entities.where((entity) => identical(entity, expected)),
        hasLength(1),
      );
    }
    expect(entities.every((entity) => entity.updatedAt == old), isTrue);
    expect(serializer.serialize(aggregate), before);
  });

  test('nullable fields and collection entries do not add entities', () {
    final child = GraphNode(id: UuidValue.generate(), updatedAt: old);
    final aggregate = PersistedGraph(
      id: UuidValue.generate(),
      referenceId: child.id,
      wrapper: const GraphWrapper(),
      embedded: EmbeddedGraph(id: UuidValue.generate(), child: child),
    );
    expect(
      PersistedGraphJsonSerializer().persistedEntities(aggregate),
      hasLength(3),
    );
  });

  test('identity visitation terminates a cycle without changing it', () {
    final node = GraphNode(id: UuidValue.generate(), updatedAt: old);
    node.next = node;
    final entities = GraphNodeJsonSerializer().persistedEntities(node).toList();
    expect(entities, hasLength(1));
    expect(identical(entities.single, node), isTrue);
    expect(identical(node.next, node), isTrue);
    expect(node.updatedAt, old);
  });

  test('repository can stamp children before serializing persisted state',
      () async {
    final first = GraphNode(id: UuidValue.generate(), updatedAt: old);
    final second = GraphNode(id: UuidValue.generate(), updatedAt: old);
    final aggregate = graph(first, second);
    final serializer = PersistedGraphJsonSerializer();
    late PersistedGraph saved;
    await saveWithEvents(
      aggregate: aggregate,
      entities: serializer.persistedEntities(aggregate),
      persist: () async {
        saved = serializer.deserialize(serializer.serialize(aggregate));
      },
    );
    final entities = serializer.persistedEntities(saved).toList();
    expect(aggregate.updatedAt, isNot(old));
    expect(
      entities.every((entity) => entity.updatedAt == aggregate.updatedAt),
      isTrue,
    );
  });

  test('immutable event snapshots are excluded', () {
    final node = GraphNode(id: UuidValue.generate(), updatedAt: old);
    final event = GraphRecorded(
      aggregateId: UuidValue.generate(),
      eventId: UuidValue.generate(),
      snapshot: node,
    );
    final serializer = GraphRecordedJsonSerializer();
    final before = serializer.serialize(event);
    expect(serializer.persistedEntities(event), isEmpty);
    expect(node.updatedAt, old);
    expect(serializer.serialize(event), before);
  });

  test('handwritten children keep serialization but require graph capability',
      () async {
    final aggregate = CustomChildGraph(
      id: UuidValue.generate(),
      child: HandwrittenChild(id: UuidValue.generate(), updatedAt: old),
      updatedAt: old,
    );
    final serializer = CustomChildGraphJsonSerializer();
    final json = serializer.serialize(aggregate);
    expect(serializer.serialize(serializer.deserialize(json)), json);

    var persisted = false;
    await expectLater(
      saveWithEvents(
        aggregate: aggregate,
        entities: serializer.persistedEntities(aggregate),
        persist: () async => persisted = true,
      ),
      throwsA(
        isA<UnsupportedError>().having(
          (error) => error.message,
          'missing capability',
          contains(
            'HandwrittenChildJsonSerializer must implement PersistedEntityGraph',
          ),
        ),
      ),
    );
    expect(persisted, isFalse);
    expect(aggregate.updatedAt, old);
    expect(aggregate.child.updatedAt, old);
  });
}
