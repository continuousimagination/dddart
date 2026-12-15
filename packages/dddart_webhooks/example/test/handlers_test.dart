import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../custom_verifier_example.dart' as custom;
import '../form_encoded_example.dart' as commands;
import '../raw_json_example.dart' as events;

const _marker = 'private-test-value';

void main() {
  for (final example in [
    (
      path: '/webhooks/events',
      handler: events.buildHandler(),
      secret: 'json-secret',
      body: '{"type":"user.created","data":{"name":"$_marker"}}',
      response: '{"status":"processed","eventType":"user.created"}',
      malformed: '{"token":"$_marker"',
    ),
    (
      path: '/webhooks/commands',
      handler: commands.buildHandler(),
      secret: 'form-secret',
      body: 'command=/hello&text=$_marker',
      response: '{"response_type":"ephemeral","text":"Hello!"}',
      malformed: 'text=$_marker',
    ),
    (
      path: '/webhooks/custom',
      handler: custom.buildHandler(),
      secret: 'my-secret-key',
      body: '{"event":"user.created","userId":"$_marker"}',
      response: '{"status":"received"}',
      malformed: '{"token":"$_marker"',
    ),
  ]) {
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
        // Sign independently, just as a sender would.
        final usesTimestamp = example.path == '/webhooks/custom';
        final signedText = usesTimestamp ? '$timestamp:$body' : body;
        final digest = Hmac(sha256, utf8.encode(example.secret))
            .convert(utf8.encode(signedText))
            .toString();
        final headers = {
          'content-type': example.path == '/webhooks/commands'
              ? 'application/x-www-form-urlencoded'
              : 'application/json',
          if (usesTimestamp) ...{
            'x-webhook-signature': digest,
            'x-webhook-timestamp': '$timestamp',
            'x-user-id': _marker,
          } else
            'x-signature': digest,
        };
        final handler = example.handler;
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
          expect(content, isNot(contains(example.secret)));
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
