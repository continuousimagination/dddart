/// Platform-owned persistence for OAuth credentials.
///
/// The Cognito provider restores a complete record. Preserve the strings
/// `access_token`, `id_token`, `refresh_token` and `expires_at` (ISO 8601).
/// A refresh token alone cannot restore a session. Return null after logout.
/// Choose private storage appropriate to the platform and session lifetime.
abstract class OAuthCredentialStore {
  /// Loads retained fields, or null when signed out.
  Future<Map<String, dynamic>?> load();

  /// Saves the complete record for the next [load].
  Future<void> save(Map<String, dynamic> credentials);

  /// Removes retained credentials.
  Future<void> clear();
}
