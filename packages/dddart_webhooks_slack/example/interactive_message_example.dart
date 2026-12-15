import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:dddart_webhooks_slack/dddart_webhooks_slack.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lib/local_server.dart';

const _path = '/slack/interactive';

/// Verify an interactive request and acknowledge it immediately.
Future<void> main() => serveSlack(_path, buildHandler);

/// The server and the in-process tests use this same route.
Handler buildHandler(String? signingSecret) {
  final webhook =
      WebhookResource<SlackInteractivePayload, SlackVerificationResult>(
    path: _path,
    verifier: SlackWebhookVerifier(
      signingSecret: requireSigningSecret(signingSecret),
    ),
    // Slack signs the entire form. Only after verification should we decode
    // the JSON carried in its payload field.
    deserializer: (body) => WebhookDeserializers.form(body, (form) {
      final payload = form['payload'];
      if (payload == null) throw const FormatException('Missing payload');
      return WebhookDeserializers.json(
          payload, SlackInteractivePayload.fromJson);
    }),
    handler: _handleInteraction,
  );
  final router = Router()..post(webhook.path, webhook.handleRequest);
  return router.call;
}

/// Read just the fields needed by this example. Avoid retaining response URLs,
/// action values, or any of the user's submitted form data.
class SlackInteractivePayload {
  const SlackInteractivePayload(this.type, {this.actionIds = const []});

  factory SlackInteractivePayload.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    if (type == 'block_actions') {
      final actions = json['actions'] as List<dynamic>;
      if (actions.isEmpty) throw const FormatException('Missing action');
      return SlackInteractivePayload(
        type,
        actionIds: [
          for (final action in actions)
            (action as Map<String, dynamic>)['action_id'] as String,
        ],
      );
    }
    return SlackInteractivePayload(type);
  }

  final String type;
  final List<String> actionIds;
}

Future<Response> _handleInteraction(
  SlackInteractivePayload payload,
  SlackVerificationResult verification,
) async {
  // An empty 200 acknowledges button clicks and modal submissions. A real
  // application would authorize and deduplicate work before changing state.
  // This demo never approves a request, updates a message or calls Slack.
  return Response.ok('');
}
