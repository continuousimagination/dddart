import 'package:dddart/dddart.dart';
import 'package:dddart_repository_mysql_example/domain/address.dart';
import 'package:dddart_repository_mysql_example/domain/money.dart';
import 'package:dddart_repository_mysql_example/domain/order.dart';
import 'package:dddart_repository_mysql_example/domain/order_item.dart';
import 'package:dddart_repository_mysql_example/mysql_example_connection.dart';

/// Use the disposable MySQL database and environment in the example README.
Future<void> main() async {
  final connection = createMysqlExampleConnection();
  await connection.open();
  try {
    final repository = OrderMysqlRepository(connection);
    await repository.createTables();

    // Simulate an existing order from another caller. It even has the same
    // customer name as the order we will roll back on a separate connection.
    final existing = _order('Rollback Customer');
    final revision = await repository.saveConditional(
      existing,
      expected: const ExpectedRevision.absent(),
    );
    try {
      await _reuseConnection();
      await _demonstrateTransactions();
    } finally {
      // If either demo cleared the table, this read would fail. Remove our
      // fixture only if its revision is still the one we created.
      final preserved = await repository.getVersioned(existing.id);
      if (preserved.revision != revision) {
        throw StateError('The pre-existing order changed');
      }
      await repository.deleteConditional(
        existing.id,
        expected: ExpectedRevision.match(revision),
      );
      print('The unrelated order survived cleanup.');
    }
  } finally {
    await connection.close();
  }

  try {
    await connection.execute('SELECT 1');
  } on StateError {
    print('The closed connection rejected a query as expected.');
    return;
  }
  throw StateError('A closed connection unexpectedly executed a query');
}

Future<void> _reuseConnection() async {
  final connection = createMysqlExampleConnection();
  await connection.open();
  try {
    final repository = OrderMysqlRepository(connection);
    final created = <UuidValue>[];
    try {
      for (var i = 0; i < 5; i++) {
        final order = _order('Customer $i');
        await repository.save(order);
        created.add(order.id);
      }
      print('Saved ${created.length} orders on one connection.');
    } finally {
      // Even if a later save fails, remove only this run's completed saves.
      for (final id in created) {
        await repository.deleteById(id);
      }
    }
  } finally {
    await connection.close();
  }
}

class _CheckoutCancelled implements Exception {}

Future<void> _demonstrateTransactions() async {
  final connection = createMysqlExampleConnection();
  await connection.open();
  try {
    final repository = OrderMysqlRepository(connection);
    final first = _order('First customer');
    final second = _order('Second customer');
    await connection.transaction(() async {
      await repository.save(first);
      await repository.save(second);
    });

    try {
      // A repository save inside an ordinary transaction joins its commit.
      await repository.getById(first.id);
      await repository.getById(second.id);
      print('Both orders committed.');

      final cancelled = _order('Rollback Customer');
      try {
        await connection.transaction<void>(() async {
          await repository.save(cancelled);
          throw _CheckoutCancelled();
        });
      } on _CheckoutCancelled {
        // Only the simulated cancellation is expected. Let database errors fail.
        await _verifyRollback(repository, cancelled.id);
      }
    } finally {
      await repository.deleteById(first.id);
      await repository.deleteById(second.id);
    }
  } finally {
    await connection.close();
  }
}

Future<void> _verifyRollback(
    OrderMysqlRepository repository, UuidValue id) async {
  try {
    await repository.getById(id);
  } on RepositoryException catch (error) {
    if (error.type != RepositoryExceptionType.notFound) rethrow;
    print('Rollback verified by order ID.');
    return;
  }
  throw StateError('The cancelled order was saved');
}

Order _order(String customer) => Order(
      customerName: customer,
      shippingAddress: const Address(
        street: '123 Main St',
        city: 'Springfield',
        state: 'IL',
        postalCode: '62701',
        country: 'USA',
      ),
      items: [
        OrderItem(
          productName: 'Widget',
          quantity: 1,
          unitPrice: const Money(amount: 50, currency: 'USD'),
        ),
      ],
    );
