import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File;

import 'package:dddart/dddart.dart';
import 'package:dddart_rest_client/dddart_rest_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../../../dddart_rest_client/example/cli_tool_example.dart' as cli;
import '../authorization_example.dart';
import '../main.dart' as users;
import '../self_hosted_auth_example.dart';

const _origin = 'http://127.0.0.1:8080';

/// Transport the real client's requests to the example's Shelf routes in memory.
http.Client _transport(Handler handler) => MockClient((request) async {
      final response = await handler(Request(
        request.method,
        request.url,
        headers: request.headers,
        body: request.bodyBytes,
      ));
      return http.Response(
        await response.readAsString(),
        response.statusCode,
        headers: response.headers,
      );
    });

void main() {
  test('the CLI completes device login, reads its own profile and logs out',
      () async {
    final client = _transport(buildAuthExample());
    addTearDown(client.close);
    final directory = await Directory.systemTemp.createTemp('profile_demo_');
    addTearDown(() => directory.delete(recursive: true));
    final credentials = File('${directory.path}/credentials.json');
    final code = Completer<String>();
    final output = <String>[];
    Future<void> run(String command) => cli.runCommand(
          command,
          client: client,
          credentialsPath: credentials.path,
          output: (message) {
            output.add(message);
            if (message.startsWith('Enter code: ')) {
              code.complete(message.substring('Enter code: '.length));
            }
          },
        );

    final me = Uri.parse('$_origin/me');
    expect((await client.get(me)).statusCode, 401);
    final login = run('login');
    final userCode = await code.future;
    final verification = Uri.parse('$_origin/auth/device/verify');
    expect(output, contains('Visit: $verification'));
    final form = await client.get(verification);
    expect(form.statusCode, 200);
    expect(form.body, contains('method="POST" action="/auth/device/verify"'));
    final approval = await client.post(verification, body: {
      'username': 'alice',
      'password': 'password123',
      'user_code': userCode,
    });
    expect(approval.statusCode, 200);
    await login;
    await run('me');
    expect(output, contains('Signed in as alice (alice@example.com).'));

    final record = jsonDecode(await credentials.readAsString()) as Map;
    final headers = {
      'Authorization': "Bearer ${record['access_token']}",
      'Content-Type': 'application/json',
    };
    final mutation = jsonEncode({
      'roles': ['admin'],
      'passwordHash': 'changed'
    });
    expect((await client.put(me, headers: headers, body: mutation)).statusCode,
        404);
    expect(
        (await client.post(Uri.parse('$_origin/users'),
                headers: headers, body: mutation))
            .statusCode,
        404);

    final refresh = Uri.parse('$_origin/auth/refresh');
    final refreshBody = jsonEncode({'refresh_token': record['refresh_token']});
    final renewed = await client.post(refresh, body: refreshBody);
    expect(renewed.statusCode, 200);
    final profile = await client.get(me, headers: {
      'Authorization': "Bearer ${jsonDecode(renewed.body)['access_token']}",
    });
    expect(jsonDecode(profile.body), {
      'username': 'alice',
      'email': 'alice@example.com',
      'roles': ['user'],
    });
    await run('logout');
    expect(await credentials.exists(), isFalse);
    expect((await client.post(refresh, body: refreshBody)).statusCode, 401);
    await expectLater(run('me'), throwsA(isA<AuthenticationException>()));
  });

  test(
      'the owner filter narrows rows and counts, while item reads can be denied',
      () async {
    final client = _transport(await buildAuthorizationExample());
    addTearDown(client.close);
    final login = await client.post(
      Uri.parse('$_origin/auth/login'),
      body: jsonEncode({'username': 'alice', 'password': 'password123'}),
    );
    final headers = {
      'Authorization': "Bearer ${jsonDecode(login.body)['access_token']}"
    };
    final docs = Uri.parse('$_origin/documents');
    final filtered = await client.get(
      docs.replace(queryParameters: {'ownerId': 'user-bob-id'}),
      headers: headers,
    );
    expect(filtered.statusCode, 200);
    expect(filtered.headers['x-total-count'], '0');
    expect(jsonDecode(filtered.body), isEmpty);
    final private = Uri.parse('$docs/00000000-0000-0000-0000-000000000003');
    expect((await client.get(private, headers: headers)).statusCode, 403);
    final update = jsonEncode({
      'id': private.pathSegments.last,
      'ownerId': 'user-bob-id',
      'title': 'Updated',
      'content': 'Edited text',
    });
    final edit = await client.put(
      private,
      headers: {...headers, 'Content-Type': 'application/json'},
      body: update,
    );
    expect(edit.statusCode, 403);
    final admin = await client.post(
      Uri.parse('$_origin/auth/login'),
      body: jsonEncode({'username': 'admin', 'password': 'admin123'}),
    );
    final authorized = await client.put(
      private,
      headers: {
        'Authorization': "Bearer ${jsonDecode(admin.body)['access_token']}",
        'Content-Type': 'application/json',
      },
      body: update,
    );
    expect(authorized.statusCode, 200);
    expect(jsonDecode(authorized.body)['title'], 'Updated');
  });

  test('the documented filter returns one user and email errors do not persist',
      () async {
    final client = _transport(await users.buildUserExample());
    addTearDown(client.close);
    final collection = Uri.parse('$_origin/users');
    final filtered =
        collection.replace(queryParameters: {'email': 'john.doe@example.com'});
    final response = await client.get(filtered);
    expect(response.statusCode, 200);
    final john = (jsonDecode(response.body) as List).single as Map;
    Future<http.Response> create(Map body) => client.post(
          collection,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({...body, 'id': UuidValue.generate().uuid}),
        );
    expect((await create({})).statusCode, 400);
    final malformed = await create({...john, 'email': 'missing-at-sign'});
    expect(malformed.statusCode, 400);
    expect(malformed.body, isNot(contains('missing-at-sign')));
    final duplicate = await create(john);
    expect(duplicate.statusCode, 409);
    expect(duplicate.body, isNot(contains(john['email'])));
    expect(
        (await create({...john, 'email': 'new@example.com'})).statusCode, 201);
    expect((await client.get(collection)).headers['x-total-count'], '6');
  });
}
