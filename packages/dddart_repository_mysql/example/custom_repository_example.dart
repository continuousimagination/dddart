// ignore_for_file: avoid_print

import 'package:dddart_repository_mysql_example/domain/address.dart';
import 'package:dddart_repository_mysql_example/domain/money.dart';
import 'package:dddart_repository_mysql_example/domain/order_item.dart';
import 'package:dddart_repository_mysql_example/domain/order_with_custom_repo.dart';
import 'package:dddart_repository_mysql_example/mysql_example_connection.dart';

/// Custom repository example demonstrating extended repository functionality.
///
/// This example shows:
/// - Defining a custom repository interface with domain-specific methods
/// - Using the generated abstract base class
/// - Implementing custom query methods using MySQL queries
/// - Using both generated CRUD methods and custom query methods
///
/// Prerequisites:
/// - MySQL configured through MYSQL_HOST, MYSQL_PORT, MYSQL_DATABASE,
///   MYSQL_USER, and MYSQL_PASSWORD (documented local defaults are used)
Future<void> main() async {
  print('=== Custom Repository Example ===\n');

  // Step 1: Create and open connection
  print('1. Connecting to MySQL...');
  final connection = createMysqlExampleConnection();

  try {
    await connection.open();
    print('   ✓ Connected to MySQL\n');

    // Step 2: Create repository with custom implementation
    print('2. Creating custom repository...');
    final orderRepo = OrderWithCustomRepoMysqlRepository(connection);
    print('   ✓ Custom repository created\n');

    // Step 3: Create database tables
    print('3. Creating database tables...');
    await orderRepo.createTables();
    print('   ✓ Tables created\n');

    // Step 4: Create and save multiple orders
    print('4. Creating and saving multiple orders...');
    final orders = [
      OrderWithCustomRepo(
        customerName: 'Alice Johnson',
        shippingAddress: const Address(
          street: '123 Main St',
          city: 'Boston',
          state: 'MA',
          postalCode: '02101',
          country: 'USA',
        ),
        items: [
          OrderItem(
            productName: 'Laptop',
            quantity: 1,
            unitPrice: const Money(amount: 999.99, currency: 'USD'),
          ),
        ],
      ),
      OrderWithCustomRepo(
        customerName: 'Bob Smith',
        shippingAddress: const Address(
          street: '456 Oak Ave',
          city: 'Seattle',
          state: 'WA',
          postalCode: '98101',
          country: 'USA',
        ),
        items: [
          OrderItem(
            productName: 'Mouse',
            quantity: 2,
            unitPrice: const Money(amount: 29.99, currency: 'USD'),
          ),
          OrderItem(
            productName: 'Keyboard',
            quantity: 1,
            unitPrice: const Money(amount: 79.99, currency: 'USD'),
          ),
        ],
      ),
      OrderWithCustomRepo(
        customerName: 'Alice Johnson',
        shippingAddress: const Address(
          street: '789 Pine Rd',
          city: 'Portland',
          state: 'OR',
          postalCode: '97201',
          country: 'USA',
        ),
        items: [
          OrderItem(
            productName: 'Monitor',
            quantity: 1,
            unitPrice: const Money(amount: 299.99, currency: 'USD'),
          ),
        ],
      ),
    ];

    for (final order in orders) {
      await orderRepo.save(order);
      print('   ✓ Saved: ${order.customerName} - '
          '\$${order.totalAmount.amount.toStringAsFixed(2)}');
    }
    print('');

    // Step 5: Use custom query method - findByCustomerName
    print('5. Finding orders by customer name (custom method)...');
    final aliceOrders = await orderRepo.findByCustomerName('Alice Johnson');
    final first = await orderRepo.findByCustomerName('Alice Johnson', limit: 1);
    if (aliceOrders.length != 2 ||
        first.single.id != aliceOrders.first.id ||
        !aliceOrders.contains(orders[0]) ||
        !aliceOrders.contains(orders[2])) {
      throw StateError(
          'Expected two orders for Alice and a stable first order');
    }
    print('   ✓ Found ${aliceOrders.length} orders for Alice Johnson:');
    for (final order in aliceOrders) {
      print('     - Order ${order.id}: '
          '\$${order.totalAmount.amount.toStringAsFixed(2)}');
      print('       Shipping to: ${order.shippingAddress.city}, '
          '${order.shippingAddress.state}');
    }
    print('');

    // Step 6: Use custom query method - findByMinimumAmount
    print('6. Finding orders with minimum amount (custom method)...');
    final highValueOrders = await orderRepo.findByMinimumAmount(200);
    if (highValueOrders.length != 2 ||
        highValueOrders.any((order) => order.totalAmount.amount < 200) ||
        !highValueOrders.contains(orders[0]) ||
        !highValueOrders.contains(orders[2])) {
      throw StateError('Expected only the laptop and monitor orders');
    }
    print('   ✓ Found ${highValueOrders.length} orders >= \$200.00:');
    for (final order in highValueOrders) {
      print('     - ${order.customerName}: '
          '\$${order.totalAmount.amount.toStringAsFixed(2)}');
    }
    print('');

    // Step 7: Use generated CRUD method - getById
    print('7. Retrieving order by ID (generated method)...');
    final orderById = await orderRepo.getById(orders[0].id);
    print('   ✓ Retrieved: ${orderById.customerName}');
    print('   Total: \$${orderById.totalAmount.amount.toStringAsFixed(2)}');
    print('');

    // Step 8: Test custom query with no results
    print('8. Testing custom query with no results...');
    final notFound = await orderRepo.findByCustomerName('Nonexistent Customer');
    if (notFound.isEmpty) {
      print('   ✓ Correctly returned empty list for non-existent customer');
    } else {
      throw StateError('Unexpectedly found orders for a missing customer');
    }
    print('');

    // Step 9: Clean up - delete all test orders
    print('9. Cleaning up test data...');
    for (final order in orders) {
      await orderRepo.deleteById(order.id);
    }
    print('   ✓ All test orders deleted');

    print('\n=== Example completed successfully ===');
  } catch (e, stackTrace) {
    print('\n✗ Error: $e');
    print('Stack trace: $stackTrace');
    rethrow;
  } finally {
    // Step 10: Close connection
    print('\n10. Closing connection...');
    await connection.close();
    print('   ✓ Connection closed');
  }
}
