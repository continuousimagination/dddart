import 'package:dddart/dddart.dart';

import '../exceptions/user_exceptions.dart';
import '../models/user.dart';

/// One page returned by the example's explicit user read operations.
final class UserPage {
  const UserPage(this.items, {required this.totalCount});

  final List<User> items;
  final int totalCount;
}

/// Application-specific persistence contract for user collection reads.
abstract interface class UserRepository implements Repository<User, UuidValue> {
  Future<UserPage> list({required int skip, required int take});

  Future<UserPage> findByFirstName(
    String firstName, {
    required int skip,
    required int take,
  });

  Future<UserPage> findByEmail(
    String email, {
    required int skip,
    required int take,
  });
}

/// Instance-local user repository for this runnable example.
final class InMemoryUserRepository extends InMemoryRepository<User, UuidValue>
    implements UserRepository {
  InMemoryUserRepository()
      : super(
          persistedEntities: (user) => [
            if (user.profile case final profile?) profile,
          ],
        );

  // Keep the example's format rule deliberately small. A persistent adapter
  // would also enforce uniqueness with an index in the database.
  @override
  Future<void> save(User aggregate) async {
    final email = aggregate.email;
    if (!RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(email)) {
      throw const InvalidEmailException();
    }
    if (getAllSync().any((other) =>
        other.id != aggregate.id &&
        other.email.toLowerCase() == email.toLowerCase())) {
      throw const DuplicateEmailException();
    }
    await super.save(aggregate);
  }

  @override
  Future<UserPage> list({required int skip, required int take}) async {
    return _page(getAllSync(), skip: skip, take: take);
  }

  @override
  Future<UserPage> findByFirstName(
    String firstName, {
    required int skip,
    required int take,
  }) async {
    final matches = getAllSync().where(
      (user) => user.firstName.toLowerCase() == firstName.toLowerCase(),
    );
    return _page(matches, skip: skip, take: take);
  }

  @override
  Future<UserPage> findByEmail(
    String email, {
    required int skip,
    required int take,
  }) async {
    final matches = getAllSync().where(
      (user) => user.email.toLowerCase() == email.toLowerCase(),
    );
    return _page(matches, skip: skip, take: take);
  }

  UserPage _page(
    Iterable<User> matchingUsers, {
    required int skip,
    required int take,
  }) {
    final matches = matchingUsers.toList(growable: false)
      ..sort((a, b) => a.email.compareTo(b.email));
    return UserPage(
      List.unmodifiable(matches.skip(skip).take(take)),
      totalCount: matches.length,
    );
  }
}
