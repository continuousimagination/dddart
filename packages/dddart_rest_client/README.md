# dddart_rest_client

Make authenticated HTTP calls with a token provider. Start with the
[local login and profile walkthrough](example/README.md#try-a-complete-device-login).
It runs on the Dart VM and uses only the supplied demo accounts.

[Capability boundaries](../../docs/CAPABILITIES.md) · [Supported imports](../../docs/PUBLIC_API.md)

## Choose a client

For a public endpoint, use a plain HTTP client or a generated repository with
`RestConnection(baseUrl: ...)`. The [public HTTP quickstart](../../docs/quickstarts/rest/README.md)
shows both calls.

For an authenticated request, construct [RestClient](lib/src/rest_client.dart)
with an `AuthProvider`. The client calls `getIdToken()` before each request
and sets the bearer header. It uses the ID token for Cognito and the access
token for self-hosted device login. The path helpers concatenate the base URL
and path, so use a base URL without a trailing slash and paths such as `/me`.
Pass objects to the body helpers for JSON encoding. Close the underlying
client when the last request finishes.

## Authentication providers

| Goal | Provider and setup |
| --- | --- |
| Log in from a terminal | [DeviceFlowAuthProvider](lib/src/device_flow_auth_provider.dart) needs `authUrl`, `clientId` and `credentialsPath`. Set `onOutput` to show the verification URL and code to the user. |
| Sign in through hosted Cognito | [CognitoAuthProvider](lib/src/cognito_auth_provider.dart) uses an authorization code with PKCE. Supply `cognitoDomain`, `clientId` and either `credentialStore` or `credentialsPath`. Register the callback URI with the provider. |
| Use an application-specific login | Implement [AuthProvider](lib/src/auth_provider.dart) and make sure `getIdToken()` supplies the bearer token your API verifies. |

Providers attempt a refresh after expiry. Handle sign-in failures and ask
the user to log in again when needed. A device grant is bound to the client
ID and can be used once. A lost success response may require another login.
Device logout requests refresh-token revocation and clears the local file.
Cognito logout clears the configured store.

## Callbacks and storage

| Platform | How to receive the redirect |
| --- | --- |
| Native desktop | `LocalhostCallbackStrategy` starts a temporary listener. Choose an unused port, such as 8081 if the API uses 8080, and register the exact redirect URI. |
| Native terminal | `ManualCallbackStrategy` reads stdin by default. Pass `onOutput` to display instructions and paste the full callback URL. |
| Browser or mobile | Supply an application-specific `OAuthCallbackStrategy` and private storage. Your application handles navigation or platform links. |

For a login spanning a redirect or reload, supply a separate
[OAuthLoginStore](lib/src/oauth_login_store.dart) for the pending transaction.
Navigate to the URI returned by `beginLogin()`. When the application resumes,
pass the returned code and state in a `CallbackResult` to `completeLogin()`.
Use the same redirect URI, domain, client ID and pending store. Completion
consumes the pending record. Start a fresh login after a failed callback.

The [in-memory storage example](example/credential_store_example.dart)
demonstrates the complete `OAuthCredentialStore` contract. Preserve four
strings — `access_token`, `id_token`, `refresh_token` and the ISO 8601
`expires_at` value. A refresh token alone cannot restore the record.
Return `null` from `load()` once `clear()` has removed the session.

The built-in file storage writes unencrypted JSON. Restrict file access
and use platform-appropriate private storage for a deployed application.
Keep tokens and pending authorization data out of logs.
