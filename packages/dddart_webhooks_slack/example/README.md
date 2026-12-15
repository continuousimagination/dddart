# dddart_webhooks_slack examples

## Check the handlers without Slack

Use a Dart SDK compatible with the [example pubspec](pubspec.yaml). From
the root of a DDDart checkout, run the signed request tests first.

```sh
cd packages/dddart_webhooks_slack/example
dart pub get
dart test
```

Expect `All tests passed!`. The [tests](test/handlers_test.dart) sign a slash
command and a button click with a synthetic key and call the actual Shelf
routes. They check a valid request (200), a changed body (401), a signed
malformed request (400) and rejection of missing or blank secrets. The tests
also check that private values stay out of responses, logs and printed output.
No workspace, Slack credentials, open port or public URL is needed.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [slash_command_example.dart](slash_command_example.dart) | Configured integration | POST to `/slack/commands` with `/status` for an immediate, ephemeral “The demo is running.” reply. |
| [interactive_message_example.dart](interactive_message_example.dart) | Configured integration | POST to `/slack/interactive` for an empty HTTP 200 acknowledging a button click or modal submission. |

## Run with a Slack app

Use a development workspace. Supply the app's signing secret through
`SLACK_SIGNING_SECRET` in the server environment using your secret manager.
Keep it out of source, terminal history and logs. In the example directory,
start one server at a time.

```sh
dart run slash_command_example.dart
```

Expect `Listening on http://127.0.0.1:8080/slack/commands`. For interactive
requests, stop that server with Ctrl+C and run the other program.

```sh
dart run interactive_message_example.dart
```

The servers listen on loopback. For Slack to reach one, use an HTTPS proxy
on the same host to forward its public callback path to the matching local
URL. Preserve the original body, `X-Slack-Signature` and
`X-Slack-Request-Timestamp`. Disable request-body and sensitive header logging.
In your development Slack app, register the **public HTTPS URL** as the
`/status` slash command's Request URL or the Interactivity Request URL,
using the corresponding path in the table. Try the command or click a button
from your app. Acknowledging a button click leaves the message unchanged.

These demos return an immediate HTTP response. They store no payloads, make
no outbound requests and send no delayed replies. Stop the server with Ctrl+C,
stop the proxy and remove any temporary callback configuration. For a separate
application using DDDart's HTTP server, see the
[Slack quickstart](../../../docs/quickstarts/slack_server/README.md).

## Troubleshooting

- Startup fails if the secret is missing, empty or whitespace. Check that the
  server process receives it and that port 8080 is free.
- A 401 means verification failed. Check the app's signing secret, forwarded
  body and headers, and the server clock. The default window is five minutes.
- A 400 means the body could not be decoded or parsed. Slash commands need
  form fields including `command`, `team_id`, `channel_id`, `user_id` and
  `response_url`. Interactive requests carry JSON in the form's `payload` field.
