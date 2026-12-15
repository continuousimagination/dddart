import 'package:dddart/dddart.dart';

import 'lib/user_aggregate.dart';
import 'lib/user_registered_event.dart';

/// Console logging example for DDDart.
///
/// This example demonstrates:
/// - Basic console logging setup
/// - EventBus logging output
/// - Repository logging output
/// - How to configure log levels
///
/// Run from this example directory with: `dart run logging_console.dart`.
Future<void> main() async {
  print('🔊 DDDart Console Logging Example\n');
  print('=' * 60);

  // Configure console logging
  // Set the root logger level to capture all messages
  Logger.root.level = Level.ALL;

  // Attach a console handler that prints log records
  final logs = Logger.root.onRecord.listen((record) {
    print('${record.level.name}: ${record.time}: ${record.message}');
    if (record.error != null) {
      print('  Error: ${record.error}');
    }
    if (record.stackTrace != null) {
      print('  Stack trace:\n${record.stackTrace}');
    }
  });

  print('Console logging configured. All DDDart components will now log.\n');
  print('=' * 60);
  print('');

  try {
    await _demonstrateEventBusLogging();
    await _demonstrateRepositoryLogging();
  } finally {
    await logs.cancel();
  }

  print('\n${'=' * 60}');
  print('✅ Console logging example completed!');
  print('=' * 60);
}

/// Demonstrate EventBus logging output
Future<void> _demonstrateEventBusLogging() async {
  print('📢 EventBus Logging Demo');
  print('-' * 60);

  final eventBus = EventBus();
  try {
    // Create a subscription (logs at FINE level)
    final received = eventBus.on<UserRegisteredEvent>().first;

    // Register a user (raises an event)
    final user = UserAggregate.register(
      email: 'console.demo@example.com',
      fullName: 'Console Demo User',
      organizationId: 'org-console',
    );

    // Publish the event (logs at FINE level)
    final userBatch = user.captureUncommittedEvents();
    for (final event in userBatch.events) {
      eventBus.publish(event);
    }
    user.markEventsAsCommitted(batch: userBatch);

    final registration = await received;
    print('Application received a registration for ${registration.fullName}');
  } finally {
    await eventBus.close();
  }

  print('-' * 60);
  print('');
}

/// Demonstrate Repository logging output
Future<void> _demonstrateRepositoryLogging() async {
  print('💾 Repository Logging Demo');
  print('-' * 60);

  final repository = InMemoryRepository<UserAggregate, UuidValue>();

  // Create a user
  final user = UserAggregate.register(
    email: 'repo.demo@example.com',
    fullName: 'Repository Demo User',
    organizationId: 'org-repo',
  );
  // This logging-only repository demo does not publish pending events.

  // Save operation (logs at FINE level)
  await repository.save(user);

  // Retrieve operation (logs at FINE level)
  final retrieved = await repository.getById(user.id);
  print('  ✓ Retrieved user: ${retrieved.email}');

  // Delete operation (logs at FINE level)
  await repository.deleteById(user.id);

  // Try to retrieve deleted user (logs at SEVERE level)
  try {
    await repository.getById(user.id);
    throw StateError('The missing user was returned');
  } on RepositoryException catch (error) {
    if (error.type != RepositoryExceptionType.notFound) rethrow;
  }

  print('-' * 60);
  print('');
}
