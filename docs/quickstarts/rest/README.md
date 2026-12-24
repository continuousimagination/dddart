# Public HTTP reads and protected writes

Serve a note with Shelf and fetch it with a generated HTTP repository.

The server binds to a temporary loopback port on the Dart VM. Read a note
without a token, try an anonymous write, then update it as a local writer.

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

Create an empty directory **outside this repository**, then create the named files:

```sh
mkdir dddart_rest_quickstart
cd dddart_rest_quickstart
mkdir -p bin lib
```

Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Start with the note the application will serve. Save as `lib/note.dart`:

<!-- dddart-source: docs/quickstarts/rest/lib/note.dart -->
```dart
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

part 'note.g.dart';

@Serializable()
@GenerateRestRepository(resourcePath: '/notes')
class Note extends AggregateRoot<UuidValue> {
  Note({required this.text, UuidValue? id, super.createdAt, super.updatedAt})
      : super(id: id ?? UuidValue.generate());
  final String text;
}
```
<!-- /dddart-source -->

## Choose who can write

Registering `CrudResource` also registers writes. **Without a verifier or
access policies, anyone who can reach the server can create, replace and
delete notes.** Here the verifier makes authentication the default and two
explicit policies allow anonymous reads. Only the local test writer has
a valid token.

| Route | Result in this app |
| --- | --- |
| `GET /notes/{id}` | 200 for the seeded note, 404 for a missing ID |
| `GET /notes` | 400 even with permission to query, because there is no `collectionHandler` |
| `POST /notes` | 401 without credentials, 201 for a new ID with the writer token |
| `PUT /notes/{id}` | 401 without credentials, 200 for a replacement or 201 for a new note with the token |
| `DELETE /notes/{id}` | 401 without credentials, 204 for a successful deletion with the token |

Save as `bin/main.dart`. The fixed token is for this loopback exercise only.
Use a real verifier and resource-specific permissions in an application.

<!-- dddart-source: docs/quickstarts/rest/bin/main.dart -->
```dart
import 'dart:convert';
import 'dart:io' as io;

import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'package:dddart_rest_quickstart/note.dart';

class DemoWriter implements AuthenticationHandler<String> {
  @override
  Future<AuthenticationResult<String>> authenticate(Request request) async =>
      request.headers['authorization'] == 'Bearer local-writer'
      ? AuthenticationResult.success(userId: 'writer', claims: 'writer')
      : AuthenticationResult.failure('Unknown writer');
}

Future<void> main() async {
  final serializer = NoteJsonSerializer();
  final repository = InMemoryRepository<Note, UuidValue>();
  final note = Note(text: 'public hello');
  await repository.save(note);
  final app = HttpServer()
    ..registerResource(
      CrudResource<Note, UuidValue, String>(
        path: '/notes',
        repository: repository,
        serializer: serializer,
        authenticationHandler: DemoWriter(),
        operationPolicies: {
          CrudOperation.read: const AccessPolicy.public(),
          CrudOperation.query: const AccessPolicy.public(),
        },
      ),
    );
  final server = await shelf_io.serve(
    app.buildHandler(),
    io.InternetAddress.loopbackIPv4,
    0,
  );
  final client = http.Client();
  final connection = RestConnection(baseUrl: 'http://127.0.0.1:${server.port}');
  try {
    final notes = Uri.parse('http://127.0.0.1:${server.port}/notes');
    final item = Uri.parse('$notes/${note.id.uuid}');
    final response = await client.get(item);
    if (response.statusCode != 200 ||
        serializer.deserialize(response.body).text != note.text) {
      throw StateError(
        'Public read failed: ${response.statusCode} ${response.body}',
      );
    }
    final remote = NoteRestRepository(connection);
    if ((await remote.getById(note.id)).text != note.text) {
      throw StateError('Generated REST repository read failed');
    }
    print('200: public hello');
    if ((await client.get(notes)).statusCode != 400) {
      throw StateError('Expected an unconfigured collection');
    }
    final edit = (jsonDecode(response.body) as Map<String, dynamic>)
      ..['text'] = 'edited';
    const json = {'Content-Type': 'application/json'};
    final body = jsonEncode(edit);
    final denied = await client.put(item, headers: json, body: body);
    if (denied.statusCode != 401 ||
        (await remote.getById(note.id)).text != note.text) {
      throw StateError('Expected the anonymous edit to be rejected');
    }
    print('401: anonymous edit rejected');
    final allowed = await client.put(
      item,
      headers: {...json, 'Authorization': 'Bearer local-writer'},
      body: body,
    );
    if (allowed.statusCode != 200 ||
        (await remote.getById(note.id)).text != 'edited') {
      throw StateError('The writer could not update the note');
    }
    print('200: writer edit saved');
  } finally {
    connection.dispose();
    client.close();
    await server.close(force: true);
  }
}
```
<!-- /dddart-source -->

<a id="run-a-public-server-and-client"></a>

## Run the example

If generation prints an [analyzer version warning](../../QUICKSTARTS.md#analyzer-version-warning),
check the build result before changing dependencies.

<!-- dddart-source: docs/quickstarts/rest/commands.sh -->
```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run bin/main.dart
```
<!-- /dddart-source -->

Expected output:

<!-- dddart-source: docs/quickstarts/rest/expected/main.txt -->
```text
200: public hello
401: anonymous edit rejected
200: writer edit saved
```
<!-- /dddart-source -->

The plain HTTP client and generated repository both read without a token.
Only the authenticated edit changes the stored text. The program closes its
temporary listener and discards the note. To share an existing listener,
compose `HttpServer.buildHandler()` into that host.

For the next step, [get the checkout](../../QUICKSTARTS.md#get-the-checkout)
and try the [paired CRUD examples](../../../packages/dddart_repository_rest/example/README.md).
The client and server share a generated model, including its
identity and timestamps. The [route table](../../../packages/dddart_rest/README.md#http-and-query-behavior)
shows how a repository save maps to PUT.

## Public and protected operations

An authenticated player can submit a score. Should the player also be able
to correct it? From the [checkout root](../../QUICKSTARTS.md#get-the-checkout),
run the [public leaderboard](../../../packages/dddart_rest/example/public_leaderboard_example.dart).

```sh
cd packages/dddart_rest/example
dart pub get
dart run public_leaderboard_example.dart
```

The program checks 401 for anonymous submission, 201 for the player's
submission, 403 for the player's correction and 200 for a moderator's
correction. It closes the loopback server and discards the scores.
Unlike a missing credential (401), 403 means the caller lacks permission.

For collection queries, apply the authorized scope to rows and counts before
paging. The [REST policy guide](../../../packages/dddart_rest/README.md#optional-access-policies)
covers revision checks and authorization for writes.

## Prevent lost updates

The note above uses plain in-memory CRUD. For a versioned store, run the
[two-writer example](../../../packages/dddart_rest/example/etag_concurrency_example.dart)
with `dart run etag_concurrency_example.dart` from the
[REST example directory](../../../packages/dddart_rest/example/README.md)
after `dart pub get`. Expect one successful update and one 412, followed by
a deliberate merge. The [request table](../../../packages/dddart_rest/README.md#conditional-requests)
explains how to interpret each outcome.

Compare this 412 with the [reservation command](../reservation/README.md#4-save-before-publishing).
There the caller asks to confirm a booking without sending a revision.
A booking that is already confirmed conflicts with the command (409).

Use versioned reads and explicit conditional calls when one writer must
detect another's change. A strong ETag carries the stored revision. A stale
condition needs a reload and an application decision about whether to reapply
the update. Ordinary `save` uses unconditional PUT where the resource allows
it. The [conditional writes guide](../../CONDITIONAL_WRITES.md)
describes the required storage capability and how to handle an unknown result.

## Authentication providers and platforms

On the server, choose a credential verifier and resource policies. On the
client, supply a token provider only for calls that need authentication. The
[REST client guide](../../../packages/dddart_rest_client/README.md)
describes device flow, Cognito/OIDC callbacks, and credential storage.
[Try device login locally](../../../packages/dddart_rest_client/example/README.md#try-a-complete-device-login)
to read a signed-in profile and log out. Supply
storage and callback handling appropriate to your browser or mobile
application.
