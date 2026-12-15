import 'dart:io';
import 'package:dddart/dddart.dart';

import 'lib/user_aggregate.dart';
import 'lib/user_registered_event.dart';
import 'lib/order_placed_event.dart';

/// File logging example for DDDart.
///
/// This example demonstrates:
/// - FileLogHandler usage
/// - Writing logs to a file
/// - Proper cleanup with close()
///
/// Run from this example directory with: `dart run logging_file.dart`.
Future<void> main() async {
  final tempDirectory = await Directory.systemTemp.createTemp(
    'dddart_logging_example_',
  );
  final logFile =
      '${tempDirectory.path}${Platform.pathSeparator}dddart_example.log';
  try {
    await _runExample(logFile);
  } finally {
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  }
}

Future<void> _runExample(String logFile) async {
  print('📁 DDDart File Logging Example\n');
  print('=' * 60);

  final fileHandler = FileLogHandler(logFile);
  Logger.root.level = Level.ALL;
  final listener = Logger.root.onRecord.listen(fileHandler.call);
  try {
    await _performOperations();
  } finally {
    await listener.cancel();
    await fileHandler.close();
  }

  // Display the log file contents
  await _displayLogFile(logFile);

  print('\n${'=' * 60}');
  print('✅ File logging example completed!');
  print('Removing the temporary log after displaying it.');
  print('=' * 60);
}

/// Perform various operations that generate log messages
Future<void> _performOperations() async {
  print('🔄 Performing operations (logs written to file)...\n');

  // EventBus operations
  print('1. Creating EventBus and subscribing to events...');
  final eventBus = EventBus();
  try {
    final received = eventBus.on<UserRegisteredEvent>().take(2).toList();

    // Repository operations
    print('2. Creating repository and saving aggregates...');
    final repository = InMemoryRepository<UserAggregate, UuidValue>();

    final user1 = UserAggregate.register(
      email: 'alice@example.com',
      fullName: 'Alice Johnson',
      organizationId: 'org-001',
    );

    final user2 = UserAggregate.register(
      email: 'bob@example.com',
      fullName: 'Bob Smith',
      organizationId: 'org-002',
    );

    // Capture before awaiting persistence; later events stay pending.
    final user1Batch = user1.captureUncommittedEvents();
    final user2Batch = user2.captureUncommittedEvents();
    // Persist before notifying local listeners.
    await repository.save(user1);
    await repository.save(user2);

    // Publish events
    print('3. Publishing domain events...');
    for (final event in user1Batch.events) {
      eventBus.publish(event);
    }
    user1.markEventsAsCommitted(batch: user1Batch);

    for (final event in user2Batch.events) {
      eventBus.publish(event);
    }
    user2.markEventsAsCommitted(batch: user2Batch);

    // Publish an order event
    final orderId = UuidValue.generate();
    eventBus.publish(OrderPlacedEvent(
      orderId: orderId,
      customerId: user1.id.uuid,
      totalAmount: 299.99,
      currency: 'USD',
      itemCount: 3,
    ));

    await received;

    print('4. Aggregates already persisted before local notification.');

    // Retrieve from repository
    print('5. Retrieving aggregates from repository...');
    await repository.getById(user1.id);
    await repository.getById(user2.id);

    // Delete an aggregate
    print('6. Deleting an aggregate...');
    await repository.deleteById(user2.id);

    // Try to retrieve deleted aggregate (will log error)
    print('7. Attempting to retrieve deleted aggregate (will fail)...');
    try {
      await repository.getById(user2.id);
      throw StateError('The missing user was returned');
    } on RepositoryException catch (error) {
      if (error.type != RepositoryExceptionType.notFound) rethrow;
    }

    print('8. Closing EventBus...');
  } finally {
    await eventBus.close();
  }

  print('\n✓ All operations completed');
}

/// Display the contents of the log file
Future<void> _displayLogFile(String logFile) async {
  print('\n${'=' * 60}');
  print('📄 Log File Contents:');
  print('=' * 60);
  print('');

  final contents = await File(logFile).readAsString();
  if (!contents.contains('[dddart.repository]') ||
      !contents.contains('[dddart.eventbus]')) {
    throw StateError('Expected repository and event bus logs');
  }
  print(contents);
}
