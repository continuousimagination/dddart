import 'dart:convert';

import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lib/demo_signature.dart';
import 'lib/local_server.dart';

/// Deserialize a signed form into a typed command.
Future<void> main() =>
    serveLocal(buildHandler(), r'''Send a signed request from another terminal:
body='command=/hello&text=world&user_id=U123&user_name=alice&channel_id=C456'
signature=$(printf %s "$body" | openssl dgst -sha256 -hmac 'form-secret' | awk '{print $NF}')
curl -sS http://127.0.0.1:8080/webhooks/commands \
  -H 'Content-Type: application/x-www-form-urlencoded' \
  -H "X-Signature: $signature" \
  --data-binary "$body"
''');

/// The server and the in-process tests use this same route.
Handler buildHandler() {
  final webhook = WebhookResource<CommandPayload, SimpleVerificationResult>(
    path: '/webhooks/commands',
    verifier: SimpleWebhookVerifier(secret: 'form-secret'),
    deserializer: (body) => WebhookDeserializers.form(
      body,
      CommandPayload.fromForm,
    ),
    handler: _handleCommand,
  );

  final router = Router()..post(webhook.path, webhook.handleRequest);
  return router.call;
}

Future<Response> _handleCommand(
  CommandPayload payload,
  SimpleVerificationResult verification,
) async {
  final text = switch (payload.command) {
    '/hello' => 'Hello!',
    '/help' => 'Try /hello or /status.',
    '/status' => 'The demo is running.',
    _ => 'Unknown command. Try /help.',
  };
  return Response.ok(
    jsonEncode({'response_type': 'ephemeral', 'text': text}),
    headers: {'Content-Type': 'application/json'},
  );
}

/// Form-encoded command payload (similar to Slack slash commands).
class CommandPayload {
  CommandPayload({
    required this.command,
    required this.text,
    required this.userId,
    required this.userName,
    required this.channelId,
  });

  /// Creates a CommandPayload from form-encoded data.
  factory CommandPayload.fromForm(Map<String, String> form) {
    final command = form['command'];
    if (command == null || command.isEmpty) {
      throw const FormatException('Missing command');
    }
    return CommandPayload(
      command: command,
      text: form['text'] ?? '',
      userId: form['user_id'] ?? '',
      userName: form['user_name'] ?? '',
      channelId: form['channel_id'] ?? '',
    );
  }

  final String command;
  final String text;
  final String userId;
  final String userName;
  final String channelId;

  Map<String, String> toForm() {
    return {
      'command': command,
      'text': text,
      'user_id': userId,
      'user_name': userName,
      'channel_id': channelId,
    };
  }
}
