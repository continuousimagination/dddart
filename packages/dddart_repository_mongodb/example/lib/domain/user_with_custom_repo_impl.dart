part of 'user_with_custom_repo.dart';

/// Concrete MongoDB repository implementation for UserWithCustomRepo.
///
/// This class extends the generated abstract base class and implements
/// the custom query methods using MongoDB queries.
class UserWithCustomRepoMongoRepository
    extends UserWithCustomRepoMongoRepositoryBase {
  /// Creates a repository instance.
  UserWithCustomRepoMongoRepository(super.database);

  /// Finds a user by their email address.
  @override
  Future<UserWithCustomRepo?> findByEmail(String email) async {
    try {
      final doc =
          await _collection.findOne(where.eq('email', email).sortBy('_id'));
      return doc == null ? null : fromDocument(doc);
    } catch (e) {
      throw RepositoryException(
        'Failed to find user by email: $e',
        type: RepositoryExceptionType.unknown,
        cause: e,
      );
    }
  }

  @override
  Future<List<UserWithCustomRepo>> findByLastName(
    String lastName, {
    int limit = 20,
  }) async {
    RangeError.checkValueInInterval(limit, 1, 100, 'limit');
    try {
      final selector = where
          .eq('lastName', lastName)
          .sortBy('email')
          .sortBy('_id')
          .limit(limit);
      return await _collection.find(selector).map(fromDocument).toList();
    } catch (e) {
      throw RepositoryException(
        'Failed to find users by last name: $e',
        type: RepositoryExceptionType.unknown,
        cause: e,
      );
    }
  }
}
