/// Request-independent verification and its optional Bearer HTTP adapter.
/// Import this when token issuance and generated refresh/device models are unused.
///
/// [Setup and authorization examples](https://github.com/continuousimagination/dddart/blob/main/packages/dddart_rest/example/README.md)
library;

export 'src/authentication_result.dart';
export 'src/jwt_credential_verifier.dart';
export 'src/oauth_jwt_auth_handler.dart';
export 'src/token_authentication_handler.dart';
