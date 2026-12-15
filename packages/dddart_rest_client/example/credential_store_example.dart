import 'package:dddart_rest_client/dddart_rest_client.dart';

/// One session in memory. An application can substitute private storage
/// appropriate to the target platform and desired session lifetime.
class SessionCredentials implements OAuthCredentialStore {
  Map<String, dynamic>? _record;

  @override
  Future<void> save(Map<String, dynamic> credentials) async {
    _record = Map.unmodifiable(credentials);
  }

  @override
  Future<Map<String, dynamic>?> load() async => _record;

  @override
  Future<void> clear() async {
    _record = null;
  }
}

Future<void> main() async {
  final store = SessionCredentials();
  // Simulate the complete record CognitoAuthProvider saves after sign-in.
  // Never log tokens or hard-code actual credentials.
  await store.save({
    'access_token': 'example-access',
    'id_token': 'example-id',
    'refresh_token': 'example-refresh',
    'expires_at':
        DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
  });
  final provider = CognitoAuthProvider(
    cognitoDomain: 'https://example.invalid',
    clientId: 'demo',
    credentialStore: store,
  );
  if (await provider.getIdToken() != 'example-id' ||
      await provider.getAccessToken() != 'example-access') {
    throw StateError('The provider could not restore the session.');
  }
  await provider.logout();
  if (await store.load() != null) {
    throw StateError('The session survived logout.');
  }
  print('Restored both tokens and cleared the in-memory session.');
}
