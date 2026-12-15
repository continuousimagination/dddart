import 'dart:convert';

import 'package:dddart_webhooks/dddart_webhooks.dart' show WebhookDeserializers;
import 'package:dddart_webhooks/src/webhook_deserializers.dart'
    show WebhookDeserializers;
import 'package:dddart_webhooks/src/webhook_verification_result.dart';
import 'package:dddart_webhooks/src/webhook_verifier.dart';
import 'package:logging/logging.dart';
import 'package:shelf/shelf.dart';

final _log = Logger('WebhookResource');
int _requestSequence = 0;

/// HTTP resource for handling incoming webhooks.
///
/// Provides signature verification, payload deserialization, and handler
/// invocation with strongly-typed payloads and verification results.
///
/// The generic type parameters allow for complete type safety:
/// - `TPayload`: The type of the deserialized webhook payload
/// - `TVerification`: The type of verification result (must extend
///   [WebhookVerificationResult])
///
/// ## Request Processing Flow
///
/// 1. **Read Request Body**: The raw body is read as a String
/// 2. **Verify Signature**: The [verifier] validates the request authenticity
/// 3. **Deserialize Payload**: The [deserializer] converts the body to
///    `TPayload`
/// 4. **Invoke Handler**: The [handler] processes the verified payload
/// 5. **Return Response**: The handler's response is returned to the provider
///
/// ## Error Handling
///
/// - **Verification Failure**: Returns 401 Unauthorized
/// - **Verifier Exception**: Returns a sanitized 500 Internal Server Error
/// - **Deserialization Failure**: Returns 400 Bad Request (or custom via
///   [onDeserializationError])
/// - **Handler Exception**: Returns 500 Internal Server Error
///
/// Logs identify the processing step and an isolate-local request number.
/// Verifier messages and thrown errors can contain private payloads, so the
/// resource omits them from log records.
///
/// ## Security Considerations
///
/// - Always use HTTPS in production to prevent man-in-the-middle attacks
/// - Store signing secrets securely (environment variables, secret managers)
/// - Implement proper signature verification in your [WebhookVerifier]
/// - Bound past/future timestamps and deduplicate requests when required
/// - Use constant-time comparison for signatures to prevent timing attacks
///
/// See also:
/// - [WebhookVerifier] for implementing signature verification
/// - [WebhookVerificationResult] for verification result types
/// - [WebhookDeserializers] for common deserialization helpers
class WebhookResource<TPayload,
    TVerification extends WebhookVerificationResult> {
  /// Creates a webhook resource.
  ///
  /// Parameters:
  /// - [path]: The HTTP path for this webhook endpoint
  /// - [verifier]: The verifier used to validate webhook signatures
  /// - [deserializer]: Optional function to convert raw body String to
  ///   `TPayload`. If null and `TPayload` is String, raw body is passed to
  ///   handler.
  /// - [handler]: Function invoked with verified and deserialized payload
  /// - [onDeserializationError]: Optional custom error handler for
  ///   deserialization failures. If not provided, returns 400 Bad Request.
  WebhookResource({
    required this.path,
    required this.verifier,
    required this.handler,
    this.deserializer,
    this.onDeserializationError,
  });

  /// The HTTP path for this webhook endpoint.
  final String path;

  /// The verifier used to validate webhook signatures.
  final WebhookVerifier<TVerification> verifier;

  /// Handler function invoked with verified and deserialized payload.
  ///
  /// Receives:
  /// - payload: The deserialized webhook payload of type `TPayload`
  /// - verification: The verification result with provider-specific metadata
  ///
  /// Returns a [Response] to send back to the webhook provider.
  ///
  /// If the handler throws an exception, a 500 Internal Server Error response
  /// is returned automatically.
  final Future<Response> Function(
    TPayload payload,
    TVerification verification,
  ) handler;

  /// Optional deserializer to convert raw body to strongly-typed payload.
  ///
  /// Receives the raw request body as a String and is responsible for parsing
  /// the format (JSON, form-encoded, XML, etc.) and converting to `TPayload`.
  ///
  /// If null and `TPayload` is String, raw body is passed to handler.
  /// If omitted for a non-String payload, the runtime cast can fail and is
  /// handled as a deserialization error.
  final TPayload Function(String body)? deserializer;

  /// Optional error handler for deserialization failures.
  ///
  /// If provided, receives:
  /// - body: The raw request body String that failed to deserialize
  /// - error: The exception thrown during deserialization
  ///
  /// Returns a [Response] to send back to the webhook provider.
  ///
  /// If not provided, returns 400 Bad Request on deserialization failure.
  final Future<Response> Function(String body, Object error)?
      onDeserializationError;

  /// Handles incoming webhook POST requests.
  ///
  /// This method is called by the HTTP server when a POST request is received
  /// at the webhook [path]. It orchestrates the complete webhook processing
  /// flow: verification, deserialization, and handler invocation.
  ///
  /// Returns a [Response] to send back to the webhook provider.
  ///
  /// ## Error Responses
  ///
  /// - **401 Unauthorized**: Signature verification failed
  /// - **500 Internal Server Error**: Signature verifier threw an exception
  /// - **400 Bad Request**: Deserialization failed (if no custom error handler)
  /// - **500 Internal Server Error**: Handler threw an exception
  Future<Response> handleRequest(Request request) async {
    // Generate the identifier locally. Even a header can contain private data.
    final requestId = ++_requestSequence;
    final String body;
    try {
      body = await request.readAsString();
    } on FormatException {
      _log.warning('Webhook request $requestId could not be decoded');
      return _invalidPayload();
    }

    // Verify the exact body before parsing.
    _log.fine('Verifying webhook request $requestId');
    late final TVerification verification;
    try {
      verification = await verifier.verify(request, body);
    } catch (_) {
      _log.severe('Webhook request $requestId failed in the verifier');

      return Response(
        500,
        body: jsonEncode({
          'error': 'Internal server error',
          'message': 'Unable to process webhook',
        }),
        headers: {'Content-Type': 'application/json'},
      );
    }

    if (!verification.isValid) {
      _log.warning('Webhook request $requestId failed signature verification');
      return Response(
        401,
        body: jsonEncode({
          'error': 'Signature verification failed',
          'message': 'Invalid signature',
        }),
        headers: {'Content-Type': 'application/json'},
      );
    }

    // Deserialize only verified payloads.
    TPayload payload;
    try {
      if (deserializer != null) {
        _log.fine('Deserializing webhook request $requestId');
        payload = deserializer!(body);
      } else {
        // If no deserializer and TPayload is String, use raw body
        payload = body as TPayload;
      }
    } catch (e) {
      _log.warning('Webhook request $requestId failed deserialization');

      // Handle deserialization error
      if (onDeserializationError != null) {
        return onDeserializationError!(body, e);
      }

      return _invalidPayload();
    }

    // Invoke the application handler.
    try {
      _log.fine('Handling webhook request $requestId');
      return await handler(payload, verification);
    } catch (_) {
      _log.severe('Webhook request $requestId failed in the handler');

      return Response(
        500,
        body: jsonEncode({
          'error': 'Internal server error',
          'message': 'Handler threw exception',
        }),
        headers: {'Content-Type': 'application/json'},
      );
    }
  }

  Response _invalidPayload() => Response(
        400,
        body: jsonEncode({
          'error': 'Deserialization failed',
          'message': 'Invalid webhook payload',
        }),
        headers: {'Content-Type': 'application/json'},
      );
}
