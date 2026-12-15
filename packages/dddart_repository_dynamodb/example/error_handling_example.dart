// ignore_for_file: avoid_print

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_dynamodb/dddart_repository_dynamodb.dart';
import 'lib/dynamodb_example_tables.dart';
import 'lib/domain/user.dart';

/// Error handling example demonstrating exception handling patterns.
///
/// This example shows:
/// - Handling missing users and retrying transient read failures
/// - Reloading after a confirmed conflict
/// - Reconciling an uncertain write without repeating it
///
/// Prerequisites:
/// - DynamoDB Local running on localhost:8000
/// - The example creates the `users` table when needed
Future<void> main() async {
  print('=== Error Handling Example ===\n');

  // Step 1: Create connection
  print('1. Creating DynamoDB connection...');
  final connection = DynamoConnection.local();
  print('   ✓ Connection created\n');

  final userRepo = UserDynamoRepository(connection);

  try {
    await ensureDynamoTable(
      connection: connection,
      tableName: userRepo.tableName,
      createTable: userRepo.createTable,
    );
    print('   ✓ Table ready: ${userRepo.tableName}\n');

    // Step 2: Handle not found errors
    print('2. Handling not found errors...');
    final nonExistentId = UuidValue.generate();
    try {
      await userRepo.getById(nonExistentId);
      throw StateError('Expected RepositoryException.notFound');
    } on RepositoryException catch (e) {
      if (e.type == RepositoryExceptionType.notFound) {
        print('   ✓ Correctly caught notFound exception');
        print('   Message: ${e.message}');
      } else {
        rethrow;
      }
    }
    print('');

    // Step 3: Graceful handling with null return
    print('3. Graceful handling with null return...');
    final user = await _getUserOrNull(userRepo, nonExistentId);
    if (user != null) throw StateError('Expected a missing user');
    print('   ✓ Gracefully handled missing user');
    print('');

    // Step 4: Retry logic for transient errors
    print('4. Demonstrating retry logic pattern...');
    final testUser = User(
      firstName: 'Test',
      lastName: 'User',
      email: 'test@example.com',
    );
    await userRepo.save(testUser);
    print('   ✓ Saved test user');

    try {
      // Always edit the state that belongs to the revision we will check.
      final snapshot = await _getVersionedWithRetry(userRepo, testUser.id);
      final retrieved = snapshot.aggregate;
      print('   ✓ Retrieved user with retry logic: ${retrieved.fullName}');

      final expected = ExpectedRevision.match(snapshot.revision);
      final changed = User(
        id: retrieved.id,
        createdAt: retrieved.createdAt,
        updatedAt: retrieved.updatedAt,
        firstName: retrieved.firstName,
        lastName: retrieved.lastName,
        email: 'changed@example.com',
      );

      print('5. Reconciling a simulated lost acknowledgment...');
      try {
        await _simulateLostReply(userRepo, changed, expected);
      } on ConditionalWriteUncertainException {
        // A timeout does not tell us whether the write reached storage.
        // Reload before deciding what to do. Here the desired email is visible.
        final current = await userRepo.getById(testUser.id);
        if (current.email != changed.email) rethrow;
        print('   ✓ Desired email already visible. No retry needed.');
      }

      print('6. Trying to save an older copy...');
      try {
        await userRepo.saveConditional(snapshot.aggregate, expected: expected);
        throw StateError('A stale write unexpectedly succeeded');
      } on RevisionConflictException<UuidValue> {
        // The stale write was rejected. Choose to keep the newer email.
        final current = await userRepo.getById(testUser.id);
        if (current.email != changed.email) {
          throw StateError('The rejected write changed the stored email');
        }
        print('   ✓ Conflict confirmed. Keeping the newer email.');
      }
    } finally {
      await userRepo.deleteById(testUser.id);
    }

    print('=== Example completed successfully ===');
  } catch (e, stackTrace) {
    print('\n✗ Error: $e');
    print('Stack trace: $stackTrace');
    rethrow;
  } finally {
    // Step 7: Clean up connection
    print('\n7. Disposing connection...');
    connection.dispose();
    print('   ✓ Connection disposed');
  }
}

/// Simulates an acknowledgment lost after storage committed the write.
Future<void> _simulateLostReply(
  UserDynamoRepository repo,
  User user,
  ExpectedRevision expected,
) async {
  await repo.saveConditional(user, expected: expected);
  throw const ConditionalWriteUncertainException();
}

/// Gets a user by ID, returning null if not found.
Future<User?> _getUserOrNull(
  UserDynamoRepository repo,
  UuidValue id,
) async {
  try {
    return await repo.getById(id);
  } on RepositoryException catch (e) {
    if (e.type == RepositoryExceptionType.notFound) {
      return null;
    }
    rethrow;
  }
}

/// Read the user and its revision together, retrying transient failures.
Future<VersionedAggregate<User, UuidValue>> _getVersionedWithRetry(
  UserDynamoRepository repo,
  UuidValue id, {
  int maxRetries = 3,
}) async {
  for (var attempt = 0; attempt < maxRetries; attempt++) {
    try {
      return await repo.getVersioned(id);
    } on RepositoryException catch (e) {
      if (e.type == RepositoryExceptionType.timeout ||
          e.type == RepositoryExceptionType.connection) {
        if (attempt == maxRetries - 1) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt + 1));
        continue;
      }
      rethrow;
    }
  }
  throw StateError('Should not reach here');
}
