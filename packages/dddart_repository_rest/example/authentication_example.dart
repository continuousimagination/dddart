import 'package:dddart/dddart.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:dddart_rest_client/dddart_rest_client.dart';
import 'package:shelf/shelf.dart';

import 'lib/example_api.dart';
import 'lib/user.dart';

// Only this short-lived loopback API accepts the synthetic token. For a real
// login, pair a device-flow provider with the self-hosted auth example.
class DemoVerifier implements AuthenticationHandler<void> {
  @override
  Future<AuthenticationResult<void>> authenticate(Request request) async =>
      request.headers['authorization'] == 'Bearer local-demo'
          ? AuthenticationResult.success(userId: 'alice')
          : AuthenticationResult.failure('Sign in first.');
}

class DemoProvider implements AuthProvider {
  String? _token;

  @override
  Future<void> login() async => _token = 'local-demo';

  @override
  Future<String> getIdToken() async =>
      _token ?? (throw AuthenticationException('Call login first.'));

  @override
  Future<String> getAccessToken() => getIdToken();

  @override
  Future<bool> isAuthenticated() async => _token != null;

  @override
  Future<void> logout() async => _token = null;
}

Future<void> main() => withExampleApi((baseUrl) async {
      final user = User(
        firstName: 'Alice',
        lastName: 'Johnson',
        email: 'alice@example.com',
      );
      final anonymous = RestConnection(baseUrl: baseUrl);
      try {
        await UserRestRepository(anonymous).save(user);
        throw StateError('Anonymous write unexpectedly succeeded.');
      } on RepositoryException catch (error) {
        if (error.type != RepositoryExceptionType.unauthorized) rethrow;
        print('Anonymous write rejected with 401.');
      } finally {
        anonymous.dispose();
      }

      final provider = DemoProvider();
      await provider.login();
      final connection =
          RestConnection(baseUrl: baseUrl, authProvider: provider);
      try {
        final users = UserRestRepository(connection);
        await users.save(user);
        final loaded = await users.getById(user.id);
        if (loaded.email != user.email || loaded.fullName != user.fullName) {
          throw StateError('The authenticated read returned different data.');
        }
        print('Authenticated read: ${loaded.fullName}');
        await users.deleteById(user.id);
      } finally {
        connection.dispose();
        await provider.logout();
      }
    }, verifier: DemoVerifier());
