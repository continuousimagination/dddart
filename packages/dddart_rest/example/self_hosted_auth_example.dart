// Run this server first, then use the login, me and logout commands in
// dddart_rest_client/example/cli_tool_example.dart from another terminal.
import 'dart:convert';

import 'package:dddart_rest/dddart_rest.dart';
import 'package:shelf/shelf.dart';

import 'lib/demo_server.dart';

/// The profile contains only fields that the caller may see.
class Profile {
  const Profile(this.username, this.email, this.roles);

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        json['username'] as String,
        json['email'] as String,
        (json['roles'] as List).cast<String>(),
      );

  final String username;
  final String email;
  final List<String> roles;

  Map<String, dynamic> toJson() => {
        'username': username,
        'email': email,
        'roles': roles,
      };
}

/// Return a Shelf handler so the same routes can run in a local test.
Handler buildAuthExample({String origin = demoOrigin}) {
  // Synthetic accounts belong to the server. In an application the validator
  // would call your identity service or verify a stored password hash.
  const accounts = {
    'alice': Profile('alice', 'alice@example.com', ['user']),
    'bob': Profile('bob', 'bob@example.com', ['user']),
  };
  final auth = JwtAuthHandler<Profile, RefreshToken>(
    secret: demoSigningKey(),
    issuer: origin,
    audience: 'user-cli-tool',
    refreshTokenRepository: InMemoryRefreshTokenRepository<RefreshToken>(),
    refreshTokenLifecycle: const StandardRefreshTokenLifecycle(),
    // Both initial issuance and refresh consult the same private directory.
    claimsLoader: (id) async => accounts[id],
    parseClaimsFromJson: Profile.fromJson,
    claimsToJson: (profile) => profile.toJson(),
  );
  final endpoints = AuthEndpoints(
    authHandler: auth,
    deviceCodeRepository: InMemoryDeviceCodeRepository<DeviceCode>(
      lifecycle: const StandardDeviceCodeLifecycle(),
    ),
    deviceCodeLifecycle: const StandardDeviceCodeLifecycle(),
    verificationUri: '$origin/auth/device/verify',
    pollingInterval: 1,
    userValidator: (username, password) async => switch ((username, password)) {
      ('alice', 'password123') || ('bob', 'password456') => username,
      _ => null,
    },
  );

  // Custom routes explicitly verify the caller. A GET-only projection avoids
  // exposing account credentials or changes to roles through general CRUD.
  Future<Response> currentProfile(Request request) async {
    final result = await auth.authenticate(request);
    if (!result.isAuthenticated || result.claims == null) {
      return Response.unauthorized('Sign in to view your profile.');
    }
    return Response.ok(
      jsonEncode(result.claims!.toJson()),
      headers: {'Content-Type': 'application/json'},
    );
  }

  final server = HttpServer()
    ..addRoute('POST', '/auth/login', endpoints.handleLogin)
    ..addRoute('POST', '/auth/refresh', endpoints.handleRefresh)
    ..addRoute('POST', '/auth/logout', endpoints.handleLogout)
    ..addRoute('POST', '/auth/device', endpoints.handleDeviceCode)
    // The browser fetches a form and submits it to the same URL.
    ..addRoute('GET', '/auth/device/verify', endpoints.handleDeviceVerify)
    ..addRoute('POST', '/auth/device/verify', endpoints.handleDeviceVerify)
    ..addRoute('POST', '/auth/token', endpoints.handleToken)
    ..addRoute('GET', '/me', currentProfile);
  return server.buildHandler();
}

Future<void> main() async {
  await serveDemo(buildAuthExample());
  print('Device login is ready on $demoOrigin. Press Ctrl+C to stop.');
  print(
      'In dddart_rest_client/example run dart run cli_tool_example.dart login');
  print(
      'Use the displayed code with alice / password123 or bob / password456.');
}
