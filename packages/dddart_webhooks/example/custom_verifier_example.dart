import 'dart:convert';

import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'lib/demo_signature.dart';
import 'lib/local_server.dart';

/// Verify a provider-specific signature that covers the timestamp and body.
Future<void> main() =>
    serveLocal(buildHandler(), r'''Send a signed request from another terminal:
body='{"event":"user.created","userId":"123"}'
timestamp=$(date +%s)
signature=$(printf %s "$timestamp:$body" | openssl dgst -sha256 -hmac 'my-secret-key' | awk '{print $NF}')
curl -sS http://127.0.0.1:8080/webhooks/custom \
  -H 'Content-Type: application/json' \
  -H "X-Webhook-Signature: $signature" \
  -H "X-Webhook-Timestamp: $timestamp" \
  --data-binary "$body"
''');

/// The server and the in-process tests use this same route.
Handler buildHandler() {
  final webhook = WebhookResource<MyWebhookPayload, MyVerificationResult>(
    path: '/webhooks/custom',
    verifier: MyWebhookVerifier(secret: 'my-secret-key'),
    deserializer: (body) => WebhookDeserializers.json(
      body,
      MyWebhookPayload.fromJson,
    ),
    handler: _handleWebhook,
  );

  final router = Router()..post(webhook.path, webhook.handleRequest);
  return router.call;
}

Future<Response> _handleWebhook(
  MyWebhookPayload payload,
  MyVerificationResult verification,
) async {
  // Route using the signed payload. The unsigned user hint on the
  // verification result is unsuitable for authorization.
  return Response.ok(
    jsonEncode(
        {'status': payload.event == 'user.created' ? 'received' : 'ignored'}),
    headers: {'Content-Type': 'application/json'},
  );
}

/// Custom verification result with provider-specific metadata.
class MyVerificationResult extends WebhookVerificationResult {
  const MyVerificationResult({
    required super.isValid,
    super.errorMessage,
    this.userId,
    this.timestamp,
  });

  /// Untrusted metadata from X-User-Id; this header is not signed.
  /// Never use it to authorize the caller.
  final String? userId;

  /// The request timestamp from the X-Webhook-Timestamp header.
  final DateTime? timestamp;
}

// ============================================================================
// Custom Webhook Verifier
// ============================================================================

/// Custom webhook verifier implementing HMAC-SHA256 signature verification.
class MyWebhookVerifier extends WebhookVerifier<MyVerificationResult> {
  MyWebhookVerifier({
    required this.secret,
    this.maxTimestampAge = const Duration(minutes: 5),
  });

  /// The secret key used to compute signatures.
  final String secret;

  /// Maximum clock difference in either direction; not request deduplication.
  final Duration maxTimestampAge;

  @override
  Future<MyVerificationResult> verify(Request request, String body) async {
    // Extract required headers
    final signature = request.headers['x-webhook-signature'];
    final timestampStr = request.headers['x-webhook-timestamp'];
    final userId = request.headers['x-user-id'];

    // Validate required headers are present
    if (signature == null) {
      return const MyVerificationResult(
        isValid: false,
        errorMessage: 'Missing X-Webhook-Signature header',
      );
    }

    if (timestampStr == null) {
      return const MyVerificationResult(
        isValid: false,
        errorMessage: 'Missing X-Webhook-Timestamp header',
      );
    }

    // Parse and validate timestamp
    final timestamp = int.tryParse(timestampStr);
    if (timestamp == null ||
        timestamp < -8640000000000 ||
        timestamp > 8640000000000) {
      return const MyVerificationResult(
        isValid: false,
        errorMessage: 'Invalid timestamp format',
      );
    }

    final requestTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    final now = DateTime.now();

    // Bound clock skew in both directions.
    if (now.difference(requestTime).abs() > maxTimestampAge) {
      return MyVerificationResult(
        isValid: false,
        errorMessage: 'Request timestamp outside the allowed window',
        timestamp: requestTime,
      );
    }

    final expected = hmacSha256(secret, '$timestampStr:$body');
    if (!signaturesMatch(signature, expected)) {
      return MyVerificationResult(
        isValid: false,
        errorMessage: 'Signature mismatch',
        timestamp: requestTime,
      );
    }

    // Verification succeeded
    return MyVerificationResult(
      isValid: true,
      userId: userId,
      timestamp: requestTime,
    );
  }
}

/// Example webhook payload.
class MyWebhookPayload {
  MyWebhookPayload({
    required this.event,
    required this.userId,
  });

  factory MyWebhookPayload.fromJson(Map<String, dynamic> json) {
    return MyWebhookPayload(
      event: json['event'] as String,
      userId: json['userId'] as String,
    );
  }

  final String event;
  final String userId;

  Map<String, dynamic> toJson() {
    return {
      'event': event,
      'userId': userId,
    };
  }
}
