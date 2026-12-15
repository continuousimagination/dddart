import 'dart:convert';

import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lib/demo_signature.dart';
import 'lib/local_server.dart';

/// Deserialize signed JSON into a typed event and dispatch by event type.
Future<void> main() =>
    serveLocal(buildHandler(), r'''Send a signed request from another terminal:
body='{"type":"user.created","data":{"id":"123","name":"Alice"}}'
signature=$(printf %s "$body" | openssl dgst -sha256 -hmac 'json-secret' | awk '{print $NF}')
curl -sS http://127.0.0.1:8080/webhooks/events \
  -H 'Content-Type: application/json' \
  -H "X-Signature: $signature" \
  --data-binary "$body"
''');

/// The server and the in-process tests use this same route.
Handler buildHandler() {
  final webhook = WebhookResource<EventPayload, SimpleVerificationResult>(
    path: '/webhooks/events',
    verifier: SimpleWebhookVerifier(secret: 'json-secret'),
    deserializer: (body) => WebhookDeserializers.json(
      body,
      EventPayload.fromJson,
    ),
    handler: _handleEvent,
  );

  final router = Router()..post(webhook.path, webhook.handleRequest);
  return router.call;
}

Future<Response> _handleEvent(
  EventPayload payload,
  SimpleVerificationResult verification,
) async {
  // A signature authenticates the sender. Keep private event data out of
  // responses and logs, and acknowledge only known event types by name.
  final result = switch (payload.type) {
    'user.created' || 'order.placed' => {
        'status': 'processed',
        'eventType': payload.type,
      },
    _ => {'status': 'ignored'},
  };
  return Response.ok(
    jsonEncode(result),
    headers: {'Content-Type': 'application/json'},
  );
}

/// Generic event payload with type and data.
class EventPayload {
  EventPayload({
    required this.type,
    required this.data,
  });

  factory EventPayload.fromJson(Map<String, dynamic> json) {
    return EventPayload(
      type: json['type'] as String,
      data: json['data'] as Map<String, dynamic>,
    );
  }

  final String type;
  final Map<String, dynamic> data;

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'data': data,
    };
  }
}
