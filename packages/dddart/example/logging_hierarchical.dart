import 'package:logging/logging.dart';
import 'package:dddart/dddart.dart';

import 'lib/user_aggregate.dart';
import 'lib/user_registered_event.dart';

/// Run each scenario with the same operations so only the log levels vary.
Future<void> main() async {
  hierarchicalLoggingEnabled = true;
  final parent = Logger('dddart');
  final events = Logger('dddart.eventbus');
  final repository = Logger('dddart.repository');
  final records = <LogRecord>[];
  final listener = Logger.root.onRecord.listen((record) {
    records.add(record);
    print(
        '  ${record.level.name.padRight(7)} [${record.loggerName}] ${record.message}');
  });

  Future<void> demonstrate(String title, Set<String> expected) async {
    print(title);
    records.clear();
    await _performOperations();
    final seen = records.map((r) => '${r.loggerName} ${r.level.name}').toSet();
    if (seen.length != expected.length || !seen.containsAll(expected)) {
      throw StateError('Expected $expected, received $seen');
    }
  }

  try {
    Logger.root.level = Level.ALL;
    await demonstrate('1. All framework records', {
      'dddart.repository FINE',
      'dddart.repository SEVERE',
      'dddart.eventbus FINE',
      'dddart.eventbus INFO',
    });

    Logger.root.level = Level.INFO;
    events.level = Level.FINE;
    await demonstrate('2. Detailed event bus with an INFO root', {
      'dddart.repository SEVERE',
      'dddart.eventbus FINE',
      'dddart.eventbus INFO',
    });

    // Remove the previous override so the child inherits the parent level.
    events.level = null;
    parent.level = Level.SEVERE;
    await demonstrate('3. Both children inherit SEVERE', {
      'dddart.repository SEVERE',
    });

    parent.level = null;
    events.level = Level.OFF;
    repository.level = Level.FINE;
    await demonstrate('4. Only repository logs', {
      'dddart.repository FINE',
      'dddart.repository SEVERE',
    });
  } finally {
    await listener.cancel();
  }
}

/// Perform operations that generate log messages
Future<void> _performOperations() async {
  final eventBus = EventBus();
  try {
    // Create subscription
    final received = eventBus.on<UserRegisteredEvent>().first;

    // Create repository
    final repository = InMemoryRepository<UserAggregate, UuidValue>();

    // Register user
    final user = UserAggregate.register(
      email: 'sam@example.com',
      fullName: 'Sam',
      organizationId: 'org-hierarchical',
    );

    final userBatch = user.captureUncommittedEvents();
    await repository.save(user);

    // Publish event
    for (final event in userBatch.events) {
      eventBus.publish(event);
    }
    user.markEventsAsCommitted(batch: userBatch);

    await received;

    // Repository operations
    await repository.getById(user.id);

    // Try to trigger an error (SEVERE level)
    try {
      await repository.getById(UuidValue.generate());
      throw StateError('The missing user was returned');
    } on RepositoryException catch (error) {
      if (error.type != RepositoryExceptionType.notFound) rethrow;
    }
  } finally {
    await eventBus.close();
  }
}
