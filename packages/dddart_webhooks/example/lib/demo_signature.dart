import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dddart_webhooks/dddart_webhooks.dart';
import 'package:shelf/shelf.dart';

/// The sample sender signs the UTF-8 bytes and sends a lowercase hex digest.
String hmacSha256(String secret, String signedText) =>
    Hmac(sha256, utf8.encode(secret))
        .convert(utf8.encode(signedText))
        .toString();

/// Scan every character of an equal-length signature before deciding.
bool signaturesMatch(String supplied, String expected) {
  if (supplied.length != expected.length) return false;
  var difference = 0;
  for (var i = 0; i < expected.length; i++) {
    difference |= supplied.codeUnitAt(i) ^ expected.codeUnitAt(i);
  }
  return difference == 0;
}

class SimpleVerificationResult extends WebhookVerificationResult {
  const SimpleVerificationResult({required super.isValid});
}

/// The JSON and form demos sign only the body. A sender can replay a valid
/// request. See the custom verifier for a protocol with a signed timestamp.
class SimpleWebhookVerifier extends WebhookVerifier<SimpleVerificationResult> {
  SimpleWebhookVerifier({required this.secret});

  final String secret;

  @override
  Future<SimpleVerificationResult> verify(Request request, String body) async {
    final signature = request.headers['x-signature'];
    return SimpleVerificationResult(
      isValid: signature != null &&
          signaturesMatch(signature, hmacSha256(secret, body)),
    );
  }
}
