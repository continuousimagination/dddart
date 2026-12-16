# dddart_rest examples

Start with the leaderboard to see an anonymous read, a rejected write, and
a successful submission. Run these commands from the
[checkout root](../../../docs/QUICKSTARTS.md#get-the-checkout) using the
[example pubspec](pubspec.yaml).

```sh
cd packages/dddart_rest/example
dart pub get
dart run public_leaderboard_example.dart
dart run etag_concurrency_example.dart
dart test
```

Both programs open a temporary loopback port and exit after checking their
responses. The tests exercise device login, profile access, document ownership
and input validation in memory. They need no external provider.

## Choose a program

Run `dart run` followed by the filename from the same directory. Servers
listen on `http://127.0.0.1:8080` until you press Ctrl+C. Run one server at a
time. All data and signing keys created by the examples disappear on exit.

| Program | What you need | What to expect |
| --- | --- | --- |
| [public_leaderboard_example.dart](public_leaderboard_example.dart) | Local run | Public reads work. A moderator can correct a score that a player cannot edit. |
| [etag_concurrency_example.dart](etag_concurrency_example.dart) | Local run | One writer succeeds, the other gets 412, and a reviewed merge commits after reload. |
| [main.dart](main.dart) | Local server, curl | Five seeded users. The first-name filter below returns two matching rows. |
| [custom_routes_example.dart](custom_routes_example.dart) | Local server, curl | `GET /health` returns `healthy` and `POST /events` acknowledges a request alongside the CRUD API. |
| [self_hosted_auth_example.dart](self_hosted_auth_example.dart) | Local server and [device CLI](../../dddart_rest_client/example/README.md) | Sign in as Alice or Bob and view only the signed-in profile. The CLI writes a local credential file until logout. |
| [authorization_example.dart](authorization_example.dart) | Local server, curl and jq | Follow the printed commands to compare a filtered page with a denied item read, then try owner and admin edits. |
| [oauth_auth_example.dart](oauth_auth_example.dart) | Cognito user pool, region and app client ID | Set the three constants in the file. `GET /me` requires a Cognito ID token with `sub` and `email`. Verification fetches public keys from the configured provider. |

## Query a collection

Run `dart run main.dart`. In a second terminal, try a page of one and inspect
the `X-Total-Count` header. The first request returns one of two Johns.
The second finds only John Doe.

```sh
curl -i 'http://127.0.0.1:8080/users?firstName=John&take=1'
curl -i 'http://127.0.0.1:8080/users?email=john.doe@example.com'
```

The [user repository](lib/repositories/user_repository.dart) checks email
format and uniqueness on save. The [exception handlers](lib/handlers/exception_handlers.dart)
turn these failures into 400 and 409. This model has a required address.
For a matching generated client and server, use the
[separate repository examples](../../dddart_repository_rest/example/README.md).

## Compare query and item permissions

Stop the previous server, run `dart run authorization_example.dart` and use
the printed login command. Substitute the returned `access_token` for
`<alice_token>` in the subsequent commands. The server first narrows Alice's
collection to documents she may see. Filtering by Bob's ID therefore returns
200, `[]` and `X-Total-Count: 0`. A direct read of Bob's private document
returns 403. The [policy](authorization_example.dart) checks ownership against
the stored document before permitting edits.

Use the printed `curl` and `jq` pipeline to GET a document, change its title
and content and PUT the complete snapshot. Compare `createdAt` before and
after the edit. The server sets it on creation and refuses changes, even by
an administrator. The repository refreshes `updatedAt` on save. An owner
may also change `isPublic`. Only an administrator may transfer ownership.

Run `dart test` to verify these [timestamp checks](test/http_examples_test.dart).
For a narrower API, the [reservation command](../../../docs/quickstarts/reservation/README.md#4-save-before-publishing)
accepts only the ID and makes the change on the server.
