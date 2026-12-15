import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dddart/dddart.dart';
import 'package:dddart_events_appsync_example/example_domain.dart';
import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:test/test.dart';

void main() {
  test('new occurrences have unambiguous UTC timestamps', () {
    final event = ExampleChanged(
      aggregateId: UuidValue.generate(),
      message: 'created',
    );
    expect(event.occurredAt.isUtc, isTrue);
    expect(event.toJson()['occurredAt'], endsWith('Z'));
  });

  test('older offset-free payloads still agree with their stored envelope', () {
    final registry = exampleRegistry();
    final payload = ExampleChanged(
      aggregateId: UuidValue.generate(),
      message: 'historical',
    ).toJson()
      ..['occurredAt'] = '2026-01-02T03:04:05.000';
    final stored = StoredEvent(
      id: UuidValue.fromString(payload['eventId'] as String),
      aggregateId: UuidValue.fromString(payload['aggregateId'] as String),
      createdAt: DateTime.parse(payload['occurredAt'] as String),
      eventType: 'example.changed.v1',
      eventJson: jsonEncode(payload),
    );
    final restored = stored.restore(registry);
    expect(restored.occurredAt, stored.createdAt);
    expect(restored.occurredAt.isUtc, isFalse);
  });

  test('a Madrid occurrence restored in UTC keeps its original instant',
      () async {
    final packages = await Isolate.packageConfig;
    Future<String> inZone(String zone, [String? envelope]) async {
      final result = await Process.run(
        Platform.resolvedExecutable,
        [
          '--packages=${packages!.toFilePath()}',
          'test/event_process.dart',
          if (envelope != null) envelope,
        ],
        environment: {'TZ': zone},
      );
      expect(result.exitCode, 0, reason: result.stderr.toString());
      return result.stdout.toString().trim();
    }

    // Madrid is one hour ahead of UTC in December.
    final envelope = await inZone('Europe/Madrid');
    expect(await inZone('UTC', envelope), '2026-12-15T11:30:00.000Z');
  }, skip: Platform.isWindows ? 'Requires a POSIX TZ environment' : false);
}
