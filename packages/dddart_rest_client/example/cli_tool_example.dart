import 'dart:convert';
import 'dart:io';

import 'package:dddart_rest_client/dddart_rest_client.dart';
import 'package:http/http.dart' as http;

const _usage = '''
Start self_hosted_auth_example.dart in dddart_rest/example first.
From dddart_rest_client/example run, in order:
  dart run cli_tool_example.dart login
  dart run cli_tool_example.dart me
  dart run cli_tool_example.dart logout
Use the verification page printed during login. Only use the sample accounts.
Credentials are stored as plain JSON in ~/.dddart-example/credentials.json.''';

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.singleOrNull == 'help') {
    print(_usage);
    return;
  }
  if (args.length != 1 || !{'login', 'me', 'logout'}.contains(args.first)) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null || home.isEmpty) {
    stderr.writeln('Set HOME or USERPROFILE to a private directory.');
    exitCode = 1;
    return;
  }
  final client = http.Client();
  try {
    await runCommand(
      args.single,
      client: client,
      credentialsPath: '$home/.dddart-example/credentials.json',
    );
  } on AuthenticationException {
    stderr.writeln('Sign in again with dart run cli_tool_example.dart login.');
    exitCode = 1;
  } on http.ClientException {
    stderr.writeln('Check that the local example server is running.');
    exitCode = 1;
  } finally {
    client.close();
  }
}

/// One invocation shares its transport between the token provider and API.
/// Only the credential file survives across commands.
Future<void> runCommand(
  String command, {
  required http.Client client,
  required String credentialsPath,
  String origin = 'http://127.0.0.1:8080',
  void Function(String) output = print,
}) async {
  final provider = DeviceFlowAuthProvider(
    authUrl: '$origin/auth',
    clientId: 'user-cli-tool',
    credentialsPath: credentialsPath,
    httpClient: client,
    onOutput: output,
  );
  switch (command) {
    case 'login':
      await provider.login();
    case 'me':
      final api = RestClient(
        baseUrl: origin,
        authProvider: provider,
        httpClient: client,
      );
      final response = await api.getPath('/me');
      if (response.statusCode == 401) {
        throw AuthenticationException('Session expired.');
      }
      if (response.statusCode != 200) {
        throw StateError('Profile request returned ${response.statusCode}.');
      }
      final profile = jsonDecode(response.body) as Map<String, dynamic>;
      final name = profile['username'] as String;
      final email = profile['email'] as String;
      output('Signed in as $name ($email).');
    case 'logout':
      await provider.logout();
      if (await File(credentialsPath).exists()) {
        throw FileSystemException('Could not clear the demo credentials.');
      }
      output('Local credentials cleared.');
    default:
      throw ArgumentError.value(command, 'command');
  }
}
