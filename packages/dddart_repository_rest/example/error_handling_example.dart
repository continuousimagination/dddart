import 'package:dddart/dddart.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'lib/example_api.dart';
import 'lib/user.dart';

/// Retry a read once on a transient transport failure. A write with an unknown
/// outcome needs reconciliation before deciding whether it is safe to retry.
Future<User> readWithRetry(UserRestRepository users, UuidValue id) async {
  try {
    return await users.getById(id);
  } on RepositoryException catch (error) {
    if (error.type != RepositoryExceptionType.connection &&
        error.type != RepositoryExceptionType.timeout) {
      rethrow;
    }
    print('Transient read failure. Retrying once.');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return users.getById(id);
  }
}

Future<void> main() => withExampleApi((baseUrl) async {
      final connection = RestConnection(baseUrl: baseUrl);
      try {
        final users = UserRestRepository(connection);
        final user =
            User(firstName: 'Ada', lastName: 'Ng', email: 'ada@example.com');
        try {
          await users.getById(user.id);
          throw StateError('Expected the new ID to be absent.');
        } on RepositoryException catch (error) {
          if (error.type != RepositoryExceptionType.notFound) rethrow;
          print('Missing user mapped to notFound.');
        }

        // Ordinary save is PUT upsert. For create-only behavior, ask the server
        // to check absence atomically, then repeat the same request.
        const absent = ExpectedRevision.absent();
        final revision = await users.saveConditional(user, expected: absent);
        try {
          await users.saveConditional(user, expected: absent);
          throw StateError('Expected the second create to fail.');
        } on RevisionConflictException<UuidValue> {
          final current = await users.getVersioned(user.id);
          if (current.revision != revision) {
            throw StateError('The rejected write changed the revision.');
          }
          print(
              'Second create rejected with 412. The original revision survived.');
        }

        // Simulate one disconnected read without relying on an unused TCP port.
        var attempts = 0;
        final flaky = RestConnection(
          baseUrl: baseUrl,
          httpClient: MockClient((request) async {
            if (++attempts == 1) throw http.ClientException('Offline');
            return connection.client.get(request.url, headers: request.headers);
          }),
        );
        try {
          final result =
              await readWithRetry(UserRestRepository(flaky), user.id);
          if (attempts != 2 || result.email != user.email) {
            throw StateError('The second read did not recover.');
          }
          print('Read recovered on attempt $attempts.');
        } finally {
          flaky.dispose();
        }
        await users.deleteById(user.id);
      } finally {
        connection.dispose();
      }
    });
