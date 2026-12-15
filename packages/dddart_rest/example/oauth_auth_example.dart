// Example: OAuth/OIDC authentication with AWS Cognito
//
// This example demonstrates:
// - Setting up OAuth JWT validation with Cognito
// - Enforcing expiration and not-before claims with clock-skew tolerance
// - Protecting resources with OAuth authentication
// - Extracting claims from Cognito JWTs
// - No auth endpoints needed (Cognito handles authentication)
//
// Prerequisites:
// - AWS Cognito User Pool configured
// - User Pool ID and Client ID
// - JWKS endpoint URL
//
// Run from this example directory: dart run oauth_auth_example.dart
// Then test with an ID token from Cognito

import 'dart:async';
import 'dart:convert';

import 'package:dddart_rest/dddart_rest.dart';
import 'package:shelf/shelf.dart';

import 'lib/demo_server.dart';

// Cognito JWT claims
// These match the structure of Cognito's JWT tokens
class CognitoClaims {
  const CognitoClaims({
    required this.sub,
    required this.email,
    this.name,
    this.cognitoGroups = const [],
    this.cognitoUsername,
  });

  final String sub; // Subject (user ID)
  final String email;
  final String? name;
  final List<String> cognitoGroups;
  final String? cognitoUsername;

  Map<String, dynamic> toJson() => {
        'sub': sub,
        'email': email,
        if (name != null) 'name': name,
        'cognito:groups': cognitoGroups,
        if (cognitoUsername != null) 'cognito:username': cognitoUsername,
      };

  factory CognitoClaims.fromJson(Map<String, dynamic> json) => CognitoClaims(
        sub: json['sub'] as String,
        email: json['email'] as String,
        name: json['name'] as String?,
        cognitoGroups:
            (json['cognito:groups'] as List?)?.cast<String>() ?? const [],
        cognitoUsername: json['cognito:username'] as String?,
      );
}

Future<void> main() async {
  print('Starting OAuth/Cognito auth example...\n');

  // Configuration - Replace with your Cognito details
  const userPoolId = 'us-east-1_ABC123'; // Your User Pool ID
  const region = 'us-east-1'; // Your AWS region
  const clientId = 'your-cognito-client-id'; // Your App Client ID

  final jwksUri =
      'https://cognito-idp.$region.amazonaws.com/$userPoolId/.well-known/jwks.json';
  final issuer = 'https://cognito-idp.$region.amazonaws.com/$userPoolId';

  print('Configuration:');
  print('  JWKS URI: $jwksUri');
  print('  Issuer: $issuer');
  print('  Audience: $clientId\n');

  // Create OAuth auth handler
  final authHandler = OAuthJwtAuthHandler<CognitoClaims>(
    jwksUri: jwksUri,
    issuer: issuer,
    audience: clientId,
    clockSkewTolerance: const Duration(seconds: 30),
    parseClaimsFromJson: CognitoClaims.fromJson,
  );

  // Create HTTP server
  final server = HttpServer(port: 8080);

  // The verifier establishes identity. This route returns only the caller's
  // signed profile. There is no writable directory of accounts or groups.
  server.addRoute('GET', '/me', (Request request) async {
    final result = await authHandler.authenticate(request);
    if (!result.isAuthenticated || result.claims == null) {
      return Response.unauthorized('A valid ID token is required.');
    }
    return Response.ok(
      jsonEncode(result.claims!.toJson()),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // Register public health check
  server.addRoute('GET', '/health', (Request request) async {
    return Response.ok(
      jsonEncode(
        {'status': 'healthy', 'timestamp': DateTime.now().toIso8601String()},
      ),
      headers: {'Content-Type': 'application/json'},
    );
  });

  await serveDemo(server.buildHandler());

  print('✓ Server running on $demoOrigin\n');
  print('This server validates JWTs from AWS Cognito.');
  print('No login endpoints - users authenticate through Cognito.\n');
  print('To test:');
  print(
    '1. Get an ID token from Cognito (use the configured Cognito authorization-code login flow)',
  );
  print('2. Make requests with the ID token:\n');
  print('curl $demoOrigin/me \\');
  print('  -H "Authorization: Bearer <cognito_id_token>"');
  print('\nPress Ctrl+C to stop the server');
}
