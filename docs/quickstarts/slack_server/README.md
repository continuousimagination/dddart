# Set up a Slack webhook server

Receive a slash command, verify Slack’s signature, and return a message to
the caller. You can compile the server locally before connecting Slack.

## Set up the application

Before creating files, run `dart --version` and `git --version`. Check the
SDK range in the [manifest](pubspec.yaml.txt). Pub needs network access to
fetch the pinned Git sources and hosted dependencies.

Create an empty directory outside the repository with a `bin` subdirectory.
Copy the [example pubspec](pubspec.yaml.txt) into the application as `pubspec.yaml`.

## Add the application files

Save as `bin/main.dart`:

<!-- dddart-source: docs/quickstarts/slack_server/bin/main.dart -->
```dart
import 'dart:io' as io;

import 'package:dddart_rest/dddart_rest.dart';
import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:dddart_webhooks_slack/dddart_webhooks_slack.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final secret = io.Platform.environment['SLACK_SIGNING_SECRET'];
  if (secret == null || secret.trim().isEmpty) {
    throw StateError('Set SLACK_SIGNING_SECRET before starting the server.');
  }

  final webhook = WebhookResource<SlackSlashCommand, SlackVerificationResult>(
    path: '/webhooks/slack',
    verifier: SlackWebhookVerifier(signingSecret: secret),
    deserializer: (body) => WebhookDeserializers.form(
      body,
      SlackSlashCommand.fromForm,
    ),
    handler: (command, verification) async {
      // Translate the command into an application use case here.
      return Response.ok('Command received');
    },
  );

  final app = HttpServer()
    ..addRoute('POST', webhook.path, webhook.handleRequest);
  final server = await shelf_io.serve(
    app.buildHandler(), io.InternetAddress.loopbackIPv4, 8080,
  );
  print('Listening on http://127.0.0.1:${server.port}${webhook.path}');
  try {
    await io.ProcessSignal.sigint.watch().first;
  } finally {
    await server.close();
  }
}
```
<!-- /dddart-source -->

## Compile the server

<!-- dddart-source: docs/quickstarts/slack_server/commands.sh -->
```sh
dart pub get
mkdir -p build
dart compile kernel bin/main.dart -o build/server.dill
```
<!-- /dddart-source -->

## Receive a command from Slack

Set `SLACK_SIGNING_SECRET` in the server environment and run `dart run bin/main.dart`.
The server listens on `127.0.0.1:8080`. Use an HTTPS proxy on the same host
to forward only the webhook path. Preserve the body and signature headers.
The [webhook logger](../../../packages/dddart_webhooks/README.md#errors-and-deployment)
records a request number and processing step. Keep raw payloads, signatures
and exceptions out of your application and proxy logs too. In your Slack app,
set the slash command’s Request URL to that address with the path
`/webhooks/slack`. Invoke the command in a workspace where the app is
installed. Expect the reply `Command received`.

Stop the server with Ctrl+C. For signed requests that run locally without
credentials, use `dart test` in the [Slack example directory](../../../packages/dddart_webhooks_slack/example/README.md).
Those programs also handle interactive messages and richer command responses.
