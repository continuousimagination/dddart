import 'package:dddart/src/identity.dart';

/// Base class for all domain entities in the DDD framework.
///
/// Entities have identity and lifecycle timestamps. They are equal based on their ID,
/// not their properties. Each entity has a unique identifier and tracks when it was
/// created and last written to a data store.
abstract class Entity<I extends Identity> {
  /// Creates an entity with an explicitly supplied identity.
  ///
  /// The caller supplies the identity, including UUIDs, and owns its generation.
  /// If [createdAt] is not provided, the current time will be used.
  /// If [updatedAt] is not provided, the current time is an initial value for an
  /// unsaved entity. Repositories maintain it at the persistence boundary.
  Entity({
    required this.id,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Unique identifier for this entity
  final I id;

  /// Timestamp when this entity was created
  final DateTime createdAt;

  /// Timestamp of this entity's most recent data-store write.
  ///
  /// Repositories must refresh this immediately before serializing a save. Editing
  /// fields in memory does not represent a persisted change. Until the first
  /// save this is the constructor's initial value. Storage precision may round
  /// this timestamp; use repository revision tokens for concurrency checks.
  DateTime updatedAt;

  /// Updates the updatedAt timestamp to the current time.
  ///
  /// Call this at the persistence boundary, immediately before writing the
  /// entity to its data store, rather than in ordinary domain mutators.
  /// Repository implementations can use saveWithEvents to maintain the
  /// aggregate and explicitly enumerated owned-entity timestamps and restore
  /// them if the persistence callback fails. Generated repositories supply that
  /// enumeration; handwritten repositories/codecs must describe their graph.
  void touch() {
    updatedAt = DateTime.now();
  }

  /// Entities are equal if they have the same ID and are of the same type.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Entity<Identity> &&
          runtimeType == other.runtimeType &&
          id == other.id;

  /// Hash code is based on the entity's ID.
  @override
  int get hashCode => id.hashCode;

  /// String representation of the entity showing its type and ID.
  @override
  String toString() => '$runtimeType(id: $id)';
}
