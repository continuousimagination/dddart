import 'dart:collection';

import 'package:dddart/src/aggregate_root.dart';
import 'package:dddart/src/entity.dart';
import 'package:dddart/src/event_publisher.dart';
import 'package:dddart/src/identity.dart';
import 'package:logging/logging.dart';

// A timestamp can repeat across saves, especially on browser clocks. Track
// attempts by object identity so an older failure cannot undo a newer save.
final _timestampAttempts = Expando<Object>('dddart save timestamp attempt');

/// Persists an aggregate and attempts publication of its captured pending events.
///
/// Refreshes the aggregate's and supplied owned [entities]' `updatedAt`
/// before [persist] serializes/writes
/// the aggregate, even when no [publisher] is configured. Repository authors can
/// reuse this lifecycle without a base class. Build the stored representation
/// inside [persist], not before calling this helper.
/// The aggregate is always included. Pass the other entities actually written
/// by this save; identity references and immutable event occurrences are not
/// owned state. Enumeration completes before any timestamp changes, and each
/// object is stamped once even if several graph paths reach it.
///
/// If persistence throws, restore the previous in-memory timestamp unless a
/// later change has replaced it. This does not prove the store rolled back:
/// uncertain writes and enclosing transaction rollbacks require a fresh read.
/// Publication failure after persistence does not undo the saved timestamp.
/// The timestamp is a write-time value, not an exact commit time or revision.
/// Each concurrent writer must use a detached aggregate graph. Overlapping
/// saves of the same mutable objects are unsupported: serialization can observe
/// another writer's edits and failure restoration cannot establish stored state.
/// Reload after such overlap rather than relying on in-memory timestamps.
///
/// Capture occurs before [persist] is invoked. A persistence failure propagates
/// without publishing or acknowledging events. After successful persistence,
/// publication failure never turns the save into a failure. The publisher owns
/// retry policy and logs rejected publication; unexpected exceptions are logged
/// here and leave the affected event pending. Later events are still attempted.
///
/// Transactional adapters can supply [afterCommit] to defer publication until
/// the enclosing transaction commits. The callback must discard deferred work
/// on rollback and invoke publication outside the transaction context.
///
/// Without [publisher], this preserves an ordinary repository's save behavior.
/// This operation does not make persistence and network publication atomic, and
/// an unaccepted event is not covered by retained distributed history.
Future<void> saveWithEvents<I extends Identity>({
  required AggregateRoot<I> aggregate,
  required Future<void> Function() persist,
  Iterable<Entity<Identity>> entities = const [],
  EventPublisher? publisher,
  Logger? logger,
  Future<void> Function(Future<void> Function())? afterCommit,
}) async {
  final batch = publisher == null ? null : aggregate.captureUncommittedEvents();
  final timestamps = HashMap<Entity<Identity>,
      ({DateTime timestamp, Object? attempt})>.identity();
  for (final entity in [aggregate, ...entities]) {
    timestamps.putIfAbsent(
      entity,
      () => (
        timestamp: entity.updatedAt,
        attempt: _timestampAttempts[entity],
      ),
    );
  }
  final attemptedUpdatedAt = DateTime.now();
  final attempt = Object();
  for (final entity in timestamps.keys) {
    entity.updatedAt = attemptedUpdatedAt;
    _timestampAttempts[entity] = attempt;
  }
  try {
    await persist();
  } catch (_) {
    for (final entry in timestamps.entries) {
      if (identical(_timestampAttempts[entry.key], attempt) &&
          entry.key.updatedAt == attemptedUpdatedAt) {
        entry.key.updatedAt = entry.value.timestamp;
        _timestampAttempts[entry.key] = entry.value.attempt;
      }
    }
    rethrow;
  }
  if (batch == null || publisher == null) return;

  Future<void> publish() async {
    final log = logger ?? Logger('dddart.events.publisher');
    for (final event in batch.events) {
      try {
        if (await publisher.publish(event)) batch.acknowledge(event);
      } catch (error, stackTrace) {
        log.severe(
          'Publication failed after aggregate save: ${event.eventId}',
          error,
          stackTrace,
        );
      }
    }
  }

  if (afterCommit == null) {
    await publish();
  } else {
    await afterCommit(publish);
  }
}
