import 'package:dddart/src/aggregate_root.dart';
import 'package:dddart/src/entity.dart';
import 'package:dddart/src/event_publisher.dart';
import 'package:dddart/src/identity.dart';
import 'package:dddart/src/repository.dart';
import 'package:dddart/src/repository_exception.dart';
import 'package:dddart/src/save_with_events.dart';
import 'package:logging/logging.dart';

/// Stores aggregates of type [T] by their [Identity] in a map owned by this instance.
///
/// A read returns the same object that was saved. Mutating it changes what a
/// later read observes, even before another save. Use this repository for a
/// local example or test that can work with shared references. Its contents
/// disappear when the process exits.
///
/// A missing ID throws [RepositoryException]. Use [getAll] to inspect stored
/// objects and [clear] to reset the store between tests.
class InMemoryRepository<T extends AggregateRoot<I>, I extends Identity>
    implements Repository<T, I> {
  /// Creates instance-local storage with optional originated-event publication.
  InMemoryRepository({this.eventPublisher, this.persistedEntities});

  /// Enumerates owned entities written with a root; the root is always included.
  ///
  /// Supply this for aggregates containing child entities. Generic storage cannot
  /// discover application fields; a generated serializer's persistedEntities
  /// method can be passed directly.
  final Iterable<Entity<Identity>> Function(T aggregate)? persistedEntities;

  /// Shared publisher used after successful saves; null preserves manual events.
  final EventPublisher? eventPublisher;

  /// Logger instance for repository operations.
  final Logger _logger = Logger('dddart.repository');

  /// Internal storage map that holds aggregates keyed by their ID.
  final Map<I, T> _storage = {};

  @override
  Future<T> getById(I id) async {
    try {
      _logger.fine('Retrieving $T with ID: $id');
      final aggregate = _storage[id];
      if (aggregate == null) {
        throw RepositoryException(
          'Aggregate with ID $id not found',
          type: RepositoryExceptionType.notFound,
        );
      }
      return aggregate;
    } catch (e, stackTrace) {
      _logger.severe('Failed to retrieve $T with ID: $id', e, stackTrace);
      rethrow;
    }
  }

  @override
  Future<void> save(T aggregate) => saveWithEvents(
        aggregate: aggregate,
        entities: persistedEntities?.call(aggregate) ?? const [],
        persist: () => _saveAggregate(aggregate),
        publisher: eventPublisher,
      );

  Future<void> _saveAggregate(T aggregate) async {
    try {
      _logger.fine('Saving $T with ID: ${aggregate.id}');
      _storage[aggregate.id] = aggregate;
    } catch (e, stackTrace) {
      _logger.severe(
        'Failed to save $T with ID: ${aggregate.id}',
        e,
        stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<void> deleteById(I id) async {
    try {
      _logger.fine('Deleting $T with ID: $id');
      if (!_storage.containsKey(id)) {
        throw RepositoryException(
          'Aggregate with ID $id not found',
          type: RepositoryExceptionType.notFound,
        );
      }
      _storage.remove(id);
    } catch (e, stackTrace) {
      _logger.severe('Failed to delete $T with ID: $id', e, stackTrace);
      rethrow;
    }
  }

  /// Clears all aggregates from the repository.
  ///
  /// This method removes all stored aggregates, resetting the repository
  /// to an empty state. It is particularly useful for test cleanup to
  /// ensure tests start with a clean slate.
  void clear() {
    _storage.clear();
  }

  /// Returns all aggregates in the repository.
  ///
  /// Returns an unmodifiable list containing all aggregate roots currently
  /// stored in the repository. The order of aggregates in the list is not
  /// guaranteed.
  ///
  /// This method is useful for:
  /// * Testing and verification
  /// * Debugging and inspection
  /// * Bulk operations in test scenarios
  ///
  /// Note: The returned list is unmodifiable. Attempting to modify it will
  /// throw an [UnsupportedError].
  Future<List<T>> getAll() async {
    return List.unmodifiable(_storage.values);
  }

  /// Synchronous version of [getAll] for in-memory use cases
  /// where async is unnecessary (e.g., tests, simple lookups).
  List<T> getAllSync() {
    return List.unmodifiable(_storage.values);
  }
}
