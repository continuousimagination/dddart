import 'package:dddart/dddart.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';

import 'lib/example_api.dart';
import 'lib/user.dart';

Future<void> main() => withExampleApi((baseUrl) async {
      final connection = RestConnection(baseUrl: baseUrl);
      try {
        final users = UserRestRepository(connection);
        final initialTime = DateTime.utc(2000);
        final user = User(
          firstName: 'John',
          lastName: 'Doe',
          email: 'john.doe@example.com',
          createdAt: initialTime,
          updatedAt: initialTime,
        );
        await users.save(user);
        final original = await users.getById(user.id);
        if (original.fullName != 'John Doe' ||
            original.email != user.email ||
            original.createdAt != initialTime ||
            !original.updatedAt.isAfter(initialTime)) {
          throw StateError('The created user did not round-trip.');
        }
        print('Created and read ${original.fullName}.');

        // Keep creation and update metadata while editing. Each save stamps its
        // own updatedAt, so reload to see the authoritative server timestamp.
        final edited = User(
          id: original.id,
          firstName: original.firstName,
          lastName: 'Smith',
          email: 'john.smith@example.com',
          createdAt: original.createdAt,
          updatedAt: original.updatedAt,
        );
        if (edited.updatedAt != original.updatedAt) {
          throw StateError('Editing alone changed the save timestamp.');
        }
        await users.save(edited);
        final saved = await users.getById(edited.id);
        if (saved.fullName != 'John Smith' ||
            saved.email != edited.email ||
            saved.createdAt != original.createdAt ||
            saved.updatedAt.isBefore(original.updatedAt)) {
          throw StateError('The edit or its timestamps did not round-trip.');
        }
        print('Updated to ${saved.fullName} and preserved the creation time.');

        await users.deleteById(saved.id);
        try {
          await users.getById(saved.id);
          throw StateError('The deleted user was still readable.');
        } on RepositoryException catch (error) {
          if (error.type != RepositoryExceptionType.notFound) rethrow;
          print('Deleted the user and confirmed the 404.');
        }
      } finally {
        connection.dispose();
      }
    });
