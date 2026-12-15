import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../interactive_message_example.dart' as interactive;
import '../slash_command_example.dart' as commands;

const _secret = 'synthetic-slack-key';

const _marker = 'private-test-value';

void main() {
  for (final example in [
    (
      path: '/slack/commands',
      buildHandler: commands.buildHandler,
      body: 'command=%2Fstatus&text=$_marker&user_id=U1&channel_id=C1'
          '&team_id=T1&response_url=https%3A%2F%2Fexample.invalid%2F$_marker',
      response: '{"response_type":"ephemeral","text":"The demo is running."}',
      malformed: 'command=%2Fstatus&text=$_marker',
    ),
    (
      path: '/slack/interactive',
      buildHandler: interactive.buildHandler,
      body: 'payload=${Uri.encodeQueryComponent(jsonEncode({
            'type': 'block_actions',
            'user': {'id': 'U1'},
            'team': {'id': 'T1'},
            'actions': [
              {'action_id': 'approve_request', 'value': _marker},
            ],
          }))}',
      response: '',
      malformed: 'payload=${Uri.encodeQueryComponent('{"token":"$_marker"')}',
    ),
  ]) {
    test('${example.path} requires a non-blank signing secret', () {
      for (final secret in [null, '', '  ']) {
        expect(() => example.buildHandler(secret), throwsStateError);
      }
    });

    test(
        '${example.path} accepts valid requests and safely rejects tampered or malformed ones',
        () async {
      final output = <String>[];
      final previous = Logger.root.level;
      Logger.root.level = Level.ALL;
      final subscription = Logger.root.onRecord.listen((record) {
        output.add(record.message);
        if (record.error != null) output.add(record.error.toString());
        if (record.stackTrace != null) output.add(record.stackTrace.toString());
      });
      addTearDown(() async {
        await subscription.cancel();
        Logger.root.level = previous;
      });

      Future<String> send(String body, int expectedStatus,
          {bool tamper = false}) async {
        final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        // Slack signs the form itself, before the receiver extracts any JSON.
        final digest = Hmac(sha256, utf8.encode(_secret))
            .convert(utf8.encode('v0:$timestamp:$body'))
            .toString();
        final headers = {
          'content-type': 'application/x-www-form-urlencoded',
          'x-slack-signature': 'v0=$digest',
          'x-slack-request-timestamp': '$timestamp',
        };
        final handler = example.buildHandler(_secret);
        final request = Request(
          'POST',
          Uri.parse('http://127.0.0.1${example.path}'),
          headers: headers,
          body: tamper ? '$body ' : body,
        );
        final response = await runZoned(
          () => handler(request),
          zoneSpecification: ZoneSpecification(
            print: (_, __, ___, line) => output.add(line),
          ),
        );
        final text = await response.readAsString();
        expect(response.statusCode, expectedStatus);
        for (final content in [text, output.join('\n')]) {
          expect(content, isNot(contains(_marker)));
          expect(content, isNot(contains(digest)));
          expect(content, isNot(contains(_secret)));
        }
        return text;
      }

      final success = await send(example.body, 200);
      expect(success, example.response);
      final rejected = await send(example.body, 401, tamper: true);
      expect(jsonDecode(rejected)['message'], 'Invalid signature');
      final malformed = await send(example.malformed, 400);
      expect(jsonDecode(malformed), {
        'error': 'Deserialization failed',
        'message': 'Invalid webhook payload',
      });
      expect(
          output,
          contains(matches(
              RegExp(r'^Webhook request \d+ failed deserialization$'))));
    });
  }
}
