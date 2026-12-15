// ignore_for_file: avoid_print

import 'package:dddart/dddart.dart';
import 'package:dddart_repository_dynamodb/dddart_repository_dynamodb.dart';
import 'lib/dynamodb_example_tables.dart';
import 'lib/domain/user.dart';

/// Basic CRUD example demonstrating DynamoDB repository usage.
///
/// This example shows:
/// - Creating a DynamoDB connection
/// - Creating and saving aggregates
/// - Retrieving aggregates by ID
/// - Updating aggregates
/// - Deleting aggregates
/// - Basic error handling
///
/// Prerequisites:
/// - DynamoDB Local running on localhost:8000
/// - Or update connection parameters below
/// - The example creates the `users` table when needed
Future<void> main() async {
  print('=== Basic CRUD Example ===\n');

  // Step 1: Create connection to DynamoDB Local
  print('1. Creating DynamoDB connection...');
  final connection = DynamoConnection.local();
  print('   ✓ Connection created (DynamoDB Local on port 8000)\n');

  // Step 2: Create repository
  print('2. Creating repository...');
  final userRepo = UserDynamoRepository(connection);
  print('   ✓ Repository created\n');

  try {
    await ensureDynamoTable(
      connection: connection,
      tableName: userRepo.tableName,
      createTable: userRepo.createTable,
    );
    print('   ✓ Table ready: ${userRepo.tableName}\n');

    // Step 3: Create and save a new user
    print('3. Creating and saving a new user...');
    // A fixed starting time makes the first save visible even on coarse clocks.
    final initialTime = DateTime.utc(2000);
    final user = User(
      createdAt: initialTime,
      updatedAt: initialTime,
      firstName: 'John',
      lastName: 'Doe',
      email: 'john.doe@example.com',
    );
    print('   User ID: ${user.id}');
    print('   Name: ${user.fullName}');
    print('   Email: ${user.email}');

    await userRepo.save(user);
    print('   ✓ User saved to DynamoDB\n');

    // Step 4: Retrieve the user by ID
    print('4. Retrieving user by ID...');
    final retrievedUser = await userRepo.getById(user.id);
    if (retrievedUser.createdAt != initialTime ||
        !retrievedUser.updatedAt.isAfter(initialTime)) {
      throw StateError('Expected the first save to change only updatedAt');
    }
    print('   ✓ User retrieved');
    print('   Name: ${retrievedUser.fullName}');
    print('   Email: ${retrievedUser.email}\n');

    // Step 5: Update the user
    print('5. Updating user...');
    final updatedUser = User(
      id: retrievedUser.id,
      createdAt: retrievedUser.createdAt,
      updatedAt: retrievedUser.updatedAt,
      firstName: retrievedUser.firstName,
      lastName: 'Smith',
      email: 'john.smith@example.com',
    );
    // Carry the previous write time through the edit. The repository stamps it.
    if (updatedUser.updatedAt != retrievedUser.updatedAt) {
      throw StateError('The edit changed the last save time');
    }
    await userRepo.save(updatedUser);
    print('   ✓ User updated\n');

    // Step 6: Verify the update
    print('6. Verifying update...');
    final verifiedUser = await userRepo.getById(user.id);
    if (verifiedUser.email != updatedUser.email ||
        verifiedUser.fullName != updatedUser.fullName ||
        verifiedUser.createdAt != retrievedUser.createdAt ||
        verifiedUser.updatedAt != updatedUser.updatedAt) {
      throw StateError('The saved update or timestamps did not round-trip');
    }
    print('   ✓ Update verified');
    print('   Name: ${verifiedUser.fullName}');
    print('   Email: ${verifiedUser.email}\n');

    // Step 7: Delete the user
    print('7. Deleting user...');
    await userRepo.deleteById(user.id);
    print('   ✓ User deleted\n');

    // Step 8: Verify deletion
    print('8. Verifying deletion...');
    try {
      await userRepo.getById(user.id);
      throw StateError('User still exists after deletion');
    } on RepositoryException catch (e) {
      if (e.type == RepositoryExceptionType.notFound) {
        print('   ✓ User not found (expected)');
      } else {
        rethrow;
      }
    }

    print('\n=== Example completed successfully ===');
  } catch (e, stackTrace) {
    print('\n✗ Error: $e');
    print('Stack trace: $stackTrace');
    rethrow;
  } finally {
    // Step 9: Clean up connection
    print('\n9. Disposing connection...');
    connection.dispose();
    print('   ✓ Connection disposed');
  }
}
