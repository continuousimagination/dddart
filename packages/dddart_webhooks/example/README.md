# dddart_webhooks examples

## Check the handlers locally

Use a Dart SDK compatible with the [example pubspec](pubspec.yaml). From
the root of a DDDart checkout, run the signed request tests first.

```sh
cd packages/dddart_webhooks/example
dart pub get
dart test
```

Expect `All tests passed!`. The [tests](test/handlers_test.dart) call the same
Shelf routes as the servers, without opening a port. Each route accepts a
signed request (200), rejects a changed body (401) and returns a generic 400
for a signed malformed request. The tests check that private sample values
stay out of output, log records and responses.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [raw_json_example.dart](raw_json_example.dart) | Configured integration | POST to `/webhooks/events` for `{"status":"processed","eventType":"user.created"}`. |
| [form_encoded_example.dart](form_encoded_example.dart) | Configured integration | POST to `/webhooks/commands` for an ephemeral `Hello!` reply. |
| [custom_verifier_example.dart](custom_verifier_example.dart) | Configured integration | POST to `/webhooks/custom` with a signed timestamp for `{"status":"received"}`. |

For a manual round trip, use two terminals. In the example directory, run
one server at a time on `127.0.0.1:8080`.

```sh
dart run raw_json_example.dart
```

Paste the complete command it prints in a second terminal with a POSIX shell,
OpenSSL, awk, curl and date. Expect the reply in the table. Stop the server
with Ctrl+C before starting `dart run form_encoded_example.dart` or
`dart run custom_verifier_example.dart`. The receivers only answer local
requests. They store no events and contact no outside services.

The printed commands use public demo keys. Never expose these receivers or
reuse these keys in an application. The [shared verifier](lib/demo_signature.dart)
checks a body signature. The custom verifier also signs the timestamp and
allows five minutes of clock skew in either direction. A sender can still
repeat a request within that window.

## Troubleshooting

- If port 8080 is occupied, stop the previous demo or use the in-process tests.
- For a 401, sign the exact bytes you send. Whitespace changes the signature.
  For the custom example, regenerate both the timestamp and signature.
- For a 400, check the JSON field types or the required `command` form field.
  The server logs a local request number and failure stage. It omits the body,
  signature and exception details.
