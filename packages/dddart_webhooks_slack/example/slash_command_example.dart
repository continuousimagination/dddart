import 'dart:convert';

import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:dddart_webhooks_slack/dddart_webhooks_slack.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lib/local_server.dart';

const _path = '/slack/commands';

/// Verify a slash command and send one immediate reply to the invoking user.
Future<void> main() => serveSlack(_path, buildHandler);

/// The server and the in-process tests use this same route.
Handler buildHandler(String? signingSecret) {
  final webhook = WebhookResource<SlackSlashCommand, SlackVerificationResult>(
    path: _path,
    verifier: SlackWebhookVerifier(
      signingSecret: requireSigningSecret(signingSecret),
    ),
    deserializer: (body) => WebhookDeserializers.form(
      body,
      SlackSlashCommand.fromForm,
    ),
    handler: _handleSlashCommand,
  );

  final router = Router()..post(webhook.path, webhook.handleRequest);
  return router.call;
}

Future<Response> _handleSlashCommand(
  SlackSlashCommand command,
  SlackVerificationResult verification,
) async {
  // Keep the command text, user details and temporary response URL private.
  final text = switch (command.command) {
    '/status' => 'The demo is running.',
    '/help' => 'Try /status to check the demo.',
    _ => 'Unknown command. Try /help.',
  };
  return Response.ok(
    jsonEncode({'response_type': 'ephemeral', 'text': text}),
    headers: {'Content-Type': 'application/json'},
  );
}
