# dddart_rest_client examples

From the root of a DDDart checkout, start with the local examples using the
[example pubspec](pubspec.yaml).

```sh
cd packages/dddart_rest_client/example
dart pub get
dart run cli_tool_example.dart help
dart run credential_store_example.dart
```

| Program | What you need | What to expect |
| --- | --- | --- |
| [cli_tool_example.dart](cli_tool_example.dart) | Local terminal for help. For login, use the server below and a browser. | Help exits immediately. Login writes a credential file, `me` reads your profile, and logout clears the file. |
| [credential_store_example.dart](credential_store_example.dart) | Local run | Restores two synthetic tokens from an in-memory store, clears the session and exits. No Cognito account or file is used. |

## Try a complete device login

Open a second terminal at the checkout root and start the
[self-hosted server](../../dddart_rest/example/self_hosted_auth_example.dart).
It listens on `127.0.0.1:8080` and holds accounts and tokens in memory.

```sh
cd packages/dddart_rest/example
dart pub get
dart run self_hosted_auth_example.dart
```

In the first terminal, run the following command.

```sh
dart run cli_tool_example.dart login
```

Open the printed verification URL on this computer. Enter the displayed code,
username `alice` and sample password `password123`. Wait for the CLI to confirm
authentication, then run both commands.

```sh
dart run cli_tool_example.dart me
dart run cli_tool_example.dart logout
```

Expect `Signed in as alice (alice@example.com).` and `Local credentials cleared.`
Run `me` again to see the sign-in prompt and a nonzero exit. Stop the server
with Ctrl+C. Restarting it creates a fresh signing key, so sign in again
before reusing the CLI.

Only use the synthetic accounts for this exercise. Login writes plain JSON
to `.dddart-example/credentials.json` under `HOME` or `USERPROFILE`. Logout
requests revocation of the refresh token and removes that file. A previously
issued access token may remain valid until it expires.
