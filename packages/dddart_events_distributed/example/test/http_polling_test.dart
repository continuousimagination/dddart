import 'package:dddart/dddart.dart';
import 'package:test/test.dart';

import '../http_polling.dart' as demo;

void main() {
  test('the resumed HTTP watch receives both offline changes in order',
      () async {
    await expectLater(
      demo.main,
      prints('HTTP polling accepted and delivered counter value 1.\n'
          'Resumed from the checkpoint and recovered values 2 and 3.\n'),
    );
  });

  test('counter payloads preserve a supplied local instant as UTC', () {
    final local = DateTime(2026, 12, 15, 15, 30);
    final event = demo.CounterChanged(
      aggregateId: UuidValue.generate(),
      value: 1,
      occurredAt: local,
    );
    expect(event.toJson()['occurredAt'], local.toUtc().toIso8601String());
    expect(
        demo.CounterChanged.fromJson(event.toJson()).occurredAt, local.toUtc());
  });
}
